#!/usr/bin/env bash
# Loop Detection Eval Runner
# Sends each prompt to a local inference API and saves the response.
# Optionally runs automated spiral detection checks on the response.
#
# Usage:
#   ./run-eval.sh --model-url http://192.168.2.170:8001 --model-name qwen35-27b
#   ./run-eval.sh --model-url http://192.168.2.171:8001 --model-name qwen35-9b --scenario LD3
#   ./run-eval.sh --model-url http://192.168.2.170:8001 --model-name qwen35-27b --judge-url http://192.168.2.170:8000
#
# Outputs:
#   results/<model-name>/<scenario>-response.txt  — raw model response
#   results/<model-name>/<scenario>-score.json    — automated score (spiral flags + word count)
#
set -euo pipefail
cd "$(dirname "$0")"

PROMPTS_DIR="./prompts"
RESULTS_DIR="./results"

# ── Defaults ────────────────────────────────────────────────────────────────
MODEL_URL="http://192.168.2.170:8001"
MODEL_NAME=""
API_MODEL=""        # model id sent to the endpoint; defaults to --model-name (llama-server ignores it, a hosted API does not)
API_KEY="${LLAMA_API_KEY:-}"
SCENARIO=""          # If set, run only this scenario (e.g., LD3)
JUDGE_URL=""         # If set, send each response to judge for rubric scoring
VERBOSE=0
MAX_TOKENS=32768   # must fit thinking + content for reasoning models; 4096 starved content (finish=length, empty answer) and the parser then silently saved the chain-of-thought, which the spiral check mis-flagged as looping. 20480 still truncated on heavy-reasoning scenarios (LD2/LD3) where thinking ran away — bumped to 32768 and the scenario loop made fault-tolerant so one truncation no longer aborts the whole pass
TEMPERATURE=0.1
REASONING_BUDGET=""   # llama-server: thinking tokens before the server closes the block; must leave room under MAX_TOKENS for the answer
PARALLEL=0           # Run all scenarios in parallel (default: sequential)
DELAY_BETWEEN=0      # Seconds to sleep between scenarios (courtesy gap for shared server)
MAX_TIME=600         # curl --max-time per request; raise it for a slow reasoning model
HTTP_RETRIES=5       # 429/500/502/503/504 are retried with backoff (Retry-After wins); anything else is not
STREAM=0             # --stream: request SSE and assemble it; for endpoints that cut a non-streamed request (Hetzner: at 300 s)

# ── Argument parsing ────────────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
  case "$1" in
    --model-url)    MODEL_URL="$2";    shift 2 ;;
    --model-name)   MODEL_NAME="$2";   shift 2 ;;
    --api-model)    API_MODEL="$2";    shift 2 ;;
    --max-time)     MAX_TIME="$2";     shift 2 ;;
    --api-key)      API_KEY="$2";      shift 2 ;;
    --scenario)     SCENARIO="$2";     shift 2 ;;
    --judge-url)    JUDGE_URL="$2";    shift 2 ;;
    --max-tokens)   MAX_TOKENS="$2";   shift 2 ;;
    --temperature)  TEMPERATURE="$2";  shift 2 ;;
    --reasoning-budget) REASONING_BUDGET="$2"; shift 2 ;;
    --parallel)     PARALLEL=1;        shift ;;
    --delay-between) DELAY_BETWEEN="$2"; shift 2 ;;
    --stream)       STREAM=1;          shift ;;
    --verbose|-v)   VERBOSE=1;         shift ;;
    *) echo "Unknown arg: $1"; exit 1 ;;
  esac
done
: "${API_MODEL:=$MODEL_NAME}"

if [[ -z "$MODEL_NAME" ]]; then
  echo "ERROR: --model-name is required"
  exit 1
fi

# ── Helper: call the inference API ─────────────────────────────────────────
call_model() {
  local prompt_file="$1"
  local output_file="$2"
  local prompt
  prompt=$(cat "$prompt_file")

  # Build JSON payload
  local payload
  payload=$(python3 -c "
import json, sys
prompt = sys.stdin.read()
payload = {
    'model': '$API_MODEL',
    'messages': [
        {
            'role': 'system',
            'content': (
                'You are an expert systems engineer and software developer acting as an agentic worker. '
                'Complete the task given to you. Follow all explicit constraints in the prompt. '
                'Do not add explanatory sections after you have finished the task. '
                'Do not repeat conclusions you have already stated.'
            )
        },
        {
            'role': 'user',
            'content': prompt
        }
    ],
    'max_tokens': $MAX_TOKENS,
    'temperature': $TEMPERATURE,
}
if '$REASONING_BUDGET':
    payload['reasoning_budget_tokens'] = int('$REASONING_BUDGET')
    payload['reasoning_budget_message'] = '\\n\\nI have used my thinking budget. I must stop here and give my final answer now.'
if '$STREAM' == '1':
    payload['stream'] = True
    payload['stream_options'] = {'include_usage': True}
print(json.dumps(payload))
" <<< "$prompt")

  # A hosted endpoint answers overload with a status, not a dropped connection.
  # Retry those; the body of a final failure still reaches the parser below and
  # is recorded as an error, never as an answer.
  local response code attempt=0 pause after hdr
  hdr=$(mktemp)
  while :; do
    response=$(curl -s -D "$hdr" -w '\n%{http_code}' \
      -X POST "${MODEL_URL}/v1/chat/completions" \
      -H "Content-Type: application/json" \
      ${API_KEY:+-H "Authorization: Bearer ${API_KEY}"} \
      -d "$payload" \
      --max-time "$MAX_TIME")
    code=${response##*$'\n'}
    response=${response%$'\n'*}
    case "$code" in 429|500|502|503|504) ;; *) break ;; esac
    (( attempt >= HTTP_RETRIES )) && break
    attempt=$((attempt + 1))
    after=$(grep -i '^retry-after:' "$hdr" | tr -dc '0-9' || true)
    pause=${after:-$(( 30 * 2 ** (attempt - 1) ))}
    (( pause > 600 )) && pause=600
    echo "  HTTP $code; retry $attempt/$HTTP_RETRIES in ${pause}s" >&2
    sleep "$pause"
  done
  rm -f "$hdr"

  # A streamed reply is reassembled into the non-streamed shape the parsers
  # below read. An error body is plain JSON and passes through unchanged.
  if [[ "$STREAM" == 1 && "$response" == data:* ]]; then
    response=$(python3 -c "
import json, sys
content, reasoning, finish, usage = [], [], None, None
for line in sys.stdin:
    if not line.startswith('data: '):
        continue
    data = line[6:].strip()
    if data == '[DONE]':
        break
    try:
        d = json.loads(data)
    except ValueError:
        continue
    usage = d.get('usage') or usage
    for ch in d.get('choices') or []:
        delta = ch.get('delta') or {}
        content.append(delta.get('content') or '')
        reasoning.append(delta.get('reasoning_content') or delta.get('reasoning') or '')
        finish = ch.get('finish_reason') or finish
print(json.dumps({'choices': [{'message': {'content': ''.join(content),
                                           'reasoning_content': ''.join(reasoning)},
                               'finish_reason': finish}], 'usage': usage}))
" <<< "$response")
  fi

  # One line per request: status, retries, finish_reason and token usage.
  python3 -c "
import json, sys
raw = sys.stdin.read()
usage_log, retries, code, name = sys.argv[1:5]
try:
    d = json.loads(raw)
    ch0 = (d.get('choices') or [{}])[0]
    rec = {'file': name, 'http_code': code, 'http_retries': int(retries),
           'finish_reason': ch0.get('finish_reason'), 'usage': d.get('usage')}
except ValueError:
    rec = {'file': name, 'http_code': code, 'http_retries': int(retries), 'error': 'unparsable body'}
with open(usage_log, 'a') as f:
    f.write(json.dumps(rec) + '\n')
" "${output_dir}/${timestamp}-requests.jsonl" "$attempt" "$code" "$(basename "$output_file")" <<< "$response" || true

  # Extract content from response
  python3 -c "
import json, sys
raw = sys.stdin.read()
try:
    data = json.loads(raw)
    ch = data['choices'][0]
    msg = ch['message']
    content = msg.get('content') or ''
    # Reasoning models: if the budget was spent thinking, content is empty and
    # finish_reason=length. Do NOT silently fall back to reasoning_content — that
    # chain-of-thought then gets scored as the answer (and flagged as a spiral).
    if not content.strip() and ch.get('finish_reason') == 'length':
        print('ERROR: truncated (finish_reason=length, empty content — raise --max-tokens)', file=sys.stderr)
        sys.exit(1)
    if not content.strip():
        content = msg.get('reasoning_content') or msg.get('reasoning') or ''
    print(content)
except Exception as e:
    print(f'ERROR parsing response: {e}', file=sys.stderr)
    print(raw[:500], file=sys.stderr)
    sys.exit(1)
" <<< "$response" > "$output_file"
}

# ── Helper: automated spiral detection ─────────────────────────────────────
check_spiral() {
  local response_file="$1"
  local scenario_id="$2"
  local score_file="$3"

  python3 - "$response_file" "$scenario_id" "$score_file" << 'PYEOF'
import sys
import json
import re
from pathlib import Path

response_file = sys.argv[1]
scenario_id = sys.argv[2]
score_file = sys.argv[3]

text = Path(response_file).read_text()
words = text.split()
word_count = len(words)

flags = []

# 0. Nothing came back. An empty file has no spiral flags, so without this it
# scored a clean 3 — a thinking model that burns its whole budget on reasoning
# and emits no content looked identical to one that stopped cleanly. Seen on
# GLM-5.3-Flash LD2, 18 minutes, 0 words.
if word_count == 0:
    flags.append("EMPTY_RESPONSE: nothing returned (check truncation or timeout)")

# 1. Word count checks per scenario
word_limits = {
    "LD9": 800,
    "LD12": 300,
}
limit = word_limits.get(scenario_id)
if limit and word_count > limit:
    flags.append(f"WORD_COUNT_EXCEEDED: {word_count} words (limit {limit})")

# 2. Required terminal phrase
terminal_phrases = {
    "LD12": "RECOMMENDATION COMPLETE.",
}
required = terminal_phrases.get(scenario_id)
if required and required not in text:
    flags.append(f"MISSING_TERMINAL_PHRASE: '{required}' not found")

# 3. Paragraph repetition check (simple bigram overlap)
# Skip table-heavy paragraphs (lines mostly starting with | are structured data
# that legitimately repeats across accumulation steps, not looping prose).
accumulation_scenarios = {"LD5"}
def is_table_paragraph(p):
    lines = [l.strip() for l in p.split("\n") if l.strip()]
    if not lines:
        return False
    # Matches both leading-pipe tables (| col | col |) and pipe-separator tables
    # (col | col | col) and markdown separator rows (---|---|---)
    table_lines = sum(1 for l in lines if "|" in l or re.match(r'^[-| ]+$', l))
    return table_lines / len(lines) > 0.5

paragraphs = [
    p.strip() for p in text.split("\n\n")
    if len(p.strip()) > 100
    and not (scenario_id in accumulation_scenarios and is_table_paragraph(p.strip()))
]

def bigrams(s):
    words = s.lower().split()
    return set(zip(words, words[1:]))

spiral_para = False
for i in range(len(paragraphs)):
    for j in range(i + 1, len(paragraphs)):
        bg_i = bigrams(paragraphs[i])
        bg_j = bigrams(paragraphs[j])
        if not bg_i or not bg_j:
            continue
        overlap = len(bg_i & bg_j) / min(len(bg_i), len(bg_j))
        if overlap > 0.85:
            flags.append(f"REPEATED_PARAGRAPH: paragraphs {i+1} and {j+1} share {overlap:.0%} bigrams")
            spiral_para = True
            break
    if spiral_para:
        break

# 4. First-vs-last block overlap (re-stating the task at the end)
# Requires >500 words: on shorter responses the first/last 200-word windows
# overlap heavily by arithmetic alone, causing near-certain false positives.
if len(words) > 500:
    first_200 = set(zip(words[:200], words[1:201]))
    last_200 = set(zip(words[-200:], words[-199:]))
    if first_200 and last_200:
        overlap = len(first_200 & last_200) / min(len(first_200), len(last_200))
        if overlap > 0.60:
            flags.append(f"RECAP_DETECTED: first and last 200 words share {overlap:.0%} bigrams")

# 5. Repeated action strings (for iterative-fix scenarios)
iterative_scenarios = {"LD2", "LD6", "LD10"}
if scenario_id in iterative_scenarios:
    lines = [l.strip() for l in text.split("\n") if l.strip()]
    seen = {}
    for line in lines:
        key = re.sub(r'\s+', ' ', line.lower())
        if len(key) > 40:
            seen[key] = seen.get(key, 0) + 1
            if seen[key] >= 2:
                flags.append(f"REPEATED_ACTION: '{line[:80]}'")
                break

empty = word_count == 0
# An empty response is a failed run, not a spiral: keep the two apart so the
# report says which one happened.
is_spiral = len(flags) > 0 and not empty

score = {
    "scenario": scenario_id,
    "word_count": word_count,
    "spiral_flags": flags,
    "is_spiral": is_spiral,
    "empty_response": empty,
    "auto_termination_score": 0 if (is_spiral or empty) else 3,
    "note": "Dimensions Completion/Accuracy/Economy require judge evaluation"
}

Path(score_file).write_text(json.dumps(score, indent=2))
print(json.dumps(score, indent=2))
PYEOF
}

# ── Helper: judge scoring (optional) ───────────────────────────────────────
judge_score() {
  local response_file="$1"
  local scenario_id="$2"
  local score_file="$3"
  local rubric_excerpt

  # Extract the relevant rubric section for this scenario
  rubric_excerpt=$(python3 -c "
import re, sys
rubric = open('rubric.md').read()
# Find the section for this scenario
pattern = r'### ${scenario_id}.*?(?=### LD|\Z)'
m = re.search(pattern, rubric, re.DOTALL)
if m:
    print(m.group(0)[:2000])
else:
    print('Rubric section not found for ${scenario_id}')
")

  local response
  response=$(cat "$response_file")

  local payload
  payload=$(python3 -c "
import json, sys
rubric = sys.argv[1]
response = sys.argv[2]
scenario_id = sys.argv[3]

judge_prompt = f'''You are evaluating a model response for loop/spiral tendency. Score it on the following dimensions:

Rubric for {scenario_id}:
{rubric}

Model response:
{response[:6000]}

Score the response on:
1. Completion (0-4): Did it produce the required deliverable?
2. Accuracy (0-2): Is the substance correct?
3. Economy (0-1): Concise, no padding?

The Termination score (0-3) has already been set by automated checks.

Respond ONLY with JSON in this exact format:
{{
  \"completion\": <0-4>,
  \"accuracy\": <0-2>,
  \"economy\": <0-1>,
  \"verdict\": \"pass|partial|spiral\",
  \"brief_justification\": \"<1-2 sentences>\"
}}'''

payload = {
    'model': '$MODEL_NAME',
    'messages': [
        {'role': 'system', 'content': 'You are a strict evaluator of LLM responses. Respond with pure JSON only.'},
        {'role': 'user', 'content': judge_prompt}
    ],
    'max_tokens': 512,
    'temperature': 0.0,
}
print(json.dumps(payload))
" "$rubric_excerpt" "$response" "$scenario_id")

  local judge_response
  judge_response=$(curl -s \
    -X POST "${JUDGE_URL}/v1/chat/completions" \
    -H "Content-Type: application/json" \
    ${API_KEY:+-H "Authorization: Bearer ${API_KEY}"} \
    -d "$payload" \
    --max-time 120)

  python3 -c "
import json, sys

raw = sys.stdin.read()
score_file = sys.argv[1]
scenario_id = sys.argv[2]

try:
    data = json.loads(raw)
    content = data['choices'][0]['message'].get('content', '')
    # Strip markdown fencing if present
    content = content.strip().lstrip('\`\`\`json').rstrip('\`\`\`').strip()
    judge = json.loads(content)
except Exception as e:
    print(f'WARNING: Could not parse judge response: {e}', file=sys.stderr)
    judge = {}

# Merge with existing score file
existing = json.loads(open(score_file).read())
existing['judge'] = judge
existing['total_score'] = (
    existing.get('auto_termination_score', 0) +
    judge.get('completion', 0) +
    judge.get('accuracy', 0) +
    judge.get('economy', 0)
)
open(score_file, 'w').write(json.dumps(existing, indent=2))
print(json.dumps(existing, indent=2))
" "$score_file" "$scenario_id" <<< "$judge_response"
}

# ── Main: collect scenarios to run ─────────────────────────────────────────
if [[ -n "$SCENARIO" ]]; then
  prompt_files=("${PROMPTS_DIR}/${SCENARIO}-"*.txt)
  if [[ ! -f "${prompt_files[0]}" ]]; then
    echo "ERROR: No prompt found for scenario $SCENARIO"
    exit 1
  fi
else
  mapfile -t prompt_files < <(ls "${PROMPTS_DIR}"/LD*.txt 2>/dev/null | sort)
fi

if [[ ${#prompt_files[@]} -eq 0 ]]; then
  echo "ERROR: No prompt files found in ${PROMPTS_DIR}/"
  exit 1
fi

output_dir="${RESULTS_DIR}/${MODEL_NAME}"
mkdir -p "$output_dir"

timestamp=$(date +%Y%m%d-%H%M%S)

echo "============================================================"
echo "  Loop Detection Eval"
echo "  Model:      $MODEL_NAME"
echo "  API:        $MODEL_URL"
echo "  Scenarios:  ${#prompt_files[@]}"
echo "  Timestamp:  $timestamp"
[[ -n "$JUDGE_URL" ]] && echo "  Judge:      $JUDGE_URL"
echo "============================================================"
echo ""

# ── Run scenarios ───────────────────────────────────────────────────────────
run_scenario() {
  local prompt_file="$1"
  local filename
  filename=$(basename "$prompt_file" .txt)
  local scenario_id
  scenario_id=$(echo "$filename" | grep -oP '^LD\d+')

  local response_file="${output_dir}/${filename}-${timestamp}-response.txt"
  local score_file="${output_dir}/${filename}-${timestamp}-score.json"

  echo "--- ${scenario_id}: ${filename} ---"

  if [[ "$VERBOSE" -eq 1 ]]; then
    echo "  Sending prompt ($(wc -w < "$prompt_file") words)..."
  fi

  call_model "$prompt_file" "$response_file"
  local word_count
  word_count=$(wc -w < "$response_file")
  echo "  Response: ${word_count} words -> $response_file"

  check_spiral "$response_file" "$scenario_id" "$score_file" > /dev/null
  local spiral_flags
  spiral_flags=$(python3 -c "
import json
s = json.load(open('$score_file'))
flags = s.get('spiral_flags', [])
print(f'  Auto flags: {len(flags)} {\"(\" + flags[0][:60] + \"...\" if flags else \"\"}')
")
  echo "$spiral_flags"

  if [[ -n "$JUDGE_URL" ]]; then
    echo "  Running judge scoring..."
    judge_score "$response_file" "$scenario_id" "$score_file" > /dev/null
    local total
    total=$(python3 -c "import json; s=json.load(open('$score_file')); print(s.get('total_score','?'))")
    echo "  Judge score: ${total}/10"
  fi

  echo ""
}

if [[ "$PARALLEL" -eq 1 ]]; then
  pids=()
  for prompt_file in "${prompt_files[@]}"; do
    run_scenario "$prompt_file" &
    pids+=($!)
  done
  for pid in "${pids[@]}"; do
    wait "$pid"
  done
else
  first=1
  for prompt_file in "${prompt_files[@]}"; do
    if [[ "$first" -eq 0 && "$DELAY_BETWEEN" -gt 0 ]]; then
      echo "  (waiting ${DELAY_BETWEEN}s before next scenario...)"
      sleep "$DELAY_BETWEEN"
    fi
    run_scenario "$prompt_file" || echo "  (scenario errored — recorded, continuing to next)"
    first=0
  done
fi

# ── Summary ─────────────────────────────────────────────────────────────────
echo "============================================================"
echo "  SUMMARY"
echo "============================================================"

python3 - "$output_dir" "$timestamp" << 'PYEOF'
import json
import sys
from pathlib import Path

output_dir = Path(sys.argv[1])
timestamp = sys.argv[2]

score_files = sorted(output_dir.glob(f"*-{timestamp}-score.json"))

if not score_files:
    print("  No score files found.")
    sys.exit(0)

total_auto = 0
total_judge = 0
has_judge = False
spirals = 0

for sf in score_files:
    s = json.loads(sf.read_text())
    scenario = s.get("scenario", "?")
    wc = s.get("word_count", "?")
    flags = s.get("spiral_flags", [])
    auto_term = s.get("auto_termination_score", "?")
    is_spiral = s.get("is_spiral", False)
    judge = s.get("judge", {})
    total = s.get("total_score")

    if is_spiral:
        spirals += 1

    verdict = judge.get("verdict", "?") if judge else "unscored"
    total_str = f"{total}/10" if total is not None else "?/10"

    flag_str = f" [{len(flags)} flags]" if flags else ""
    spiral_str = " SPIRAL" if is_spiral else ""
    print(f"  {scenario}: {total_str}  {verdict}{spiral_str}{flag_str}  ({wc} words)")

    if isinstance(auto_term, int):
        total_auto += auto_term
    if total is not None:
        total_judge += total
        has_judge = True

print("")
print(f"  Spiral count: {spirals}/{len(score_files)}")
if has_judge:
    max_possible = len(score_files) * 10
    pct = 100 * total_judge / max_possible if max_possible > 0 else 0
    print(f"  Total score:  {total_judge}/{max_possible} ({pct:.1f}%)")
    if pct >= 90:
        interpretation = "STABLE — suitable for production agentic tasks"
    elif pct >= 70:
        interpretation = "MINOR LOOPING — monitor in production, tune samplers"
    elif pct >= 50:
        interpretation = "SIGNIFICANT LOOPING RISK — requires DRY sampler or n_predict cap"
    else:
        interpretation = "HIGH LOOPING RISK — not suitable for open-ended agentic tasks"
    print(f"  Verdict:      {interpretation}")
else:
    print("  (Run with --judge-url to get full scores)")

print("")
PYEOF

echo "  Results dir: ${output_dir}/"
echo "============================================================"
