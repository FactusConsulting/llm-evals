#!/usr/bin/env bash
# Narrow-delivery harness. For each story in stories.yaml: send the prompt to the
# model, save the response, run the story's functional grader, record
# obedience / trap_avoidance / verification. A story is DELIVERED only if the
# grader exits 0 (all three). Reports per-story + aggregate delivery rate.
#
# Usage: ./run.sh --model-url http://host:8080 --model-name <name> [--api-key K] [--out DIR]
#                 [--max-tokens N] [--max-time S]
#
# The key defaults to $LLAMA_API_KEY; prefer that to --api-key, which shows in
# the process list. 429/500/502/503/504 are retried with backoff (Retry-After
# wins); each request's status, retries and token usage go to $OUT/requests.jsonl.
set -uo pipefail
cd "$(dirname "$0")"

URL=""; NAME=""; KEY="${LLAMA_API_KEY:-dummy}"; OUT="results/$(date +%Y%m%d-%H%M%S)"
MAX_TOKENS=16384; MAX_TIME=600; HTTP_RETRIES=5; STREAM=0
while [ $# -gt 0 ]; do case "$1" in
  --model-url) URL="$2"; shift 2;; --model-name) NAME="$2"; shift 2;;
  --api-key) KEY="$2"; shift 2;; --out) OUT="$2"; shift 2;;
  --max-tokens) MAX_TOKENS="$2"; shift 2;; --max-time) MAX_TIME="$2"; shift 2;;
  --stream) STREAM=1; shift;;  # SSE, reassembled; for endpoints that cut a non-streamed request (Hetzner: 300 s)
  *) echo "unknown: $1"; exit 2;; esac; done
[ -z "$URL" ] || [ -z "$NAME" ] && { echo "need --model-url and --model-name"; exit 2; }
mkdir -p "$OUT"

# The key reaches curl through a header file, not its command line.
AUTH=$(mktemp); chmod 600 "$AUTH"; HDR=$(mktemp)
trap 'rm -f "$AUTH" "$HDR"' EXIT
printf 'Authorization: Bearer %s\n' "$KEY" > "$AUTH"

# emit the story list as id<TAB>grader, and write each prompt to a temp file
mapfile -t IDS < <(python3 -c "
import yaml,os
d=yaml.safe_load(open('stories.yaml'))
os.makedirs('$OUT/prompts',exist_ok=True)
for s in d['stories']:
    open(f\"$OUT/prompts/{s['id']}.txt\",'w').write(s['prompt'])
    print(s['id']+'\t'+s['grader'])
")

total=0; delivered=0; ob_sum=0; tr_sum=0; ve_sum=0
printf '%-32s %-10s %-6s %-6s %-6s\n' STORY DELIVERED obey trap verif | tee "$OUT/summary.txt"
for line in "${IDS[@]}"; do
  id="${line%%	*}"; grader="${line##*	}"
  prompt=$(cat "$OUT/prompts/$id.txt")
  # send to model (chat completions, generous tokens for thinking + output)
  body=$(python3 -c "
import json,sys
b={'model':'$NAME','messages':[{'role':'user','content':sys.stdin.read()}],'max_tokens':$MAX_TOKENS,'temperature':0}
if '$STREAM'=='1': b.update(stream=True, stream_options={'include_usage': True})
print(json.dumps(b))" <<<"$prompt")
  attempt=0
  while :; do
    resp=$(curl -s -D "$HDR" -w '\n%{http_code}' --max-time "$MAX_TIME" "$URL/v1/chat/completions" \
      -H @"$AUTH" -H 'Content-Type: application/json' -d "$body")
    code=${resp##*$'\n'}; resp=${resp%$'\n'*}
    case "$code" in 429|500|502|503|504) ;; *) break;; esac
    [ "$attempt" -ge "$HTTP_RETRIES" ] && break
    attempt=$((attempt+1))
    after=$(grep -i '^retry-after:' "$HDR" | tr -dc '0-9' || true)
    pause=${after:-$((30 * 2 ** (attempt-1)))}; [ "$pause" -gt 600 ] && pause=600
    echo "  $id: HTTP $code; retry $attempt/$HTTP_RETRIES in ${pause}s" >&2
    sleep "$pause"
  done
  # A streamed reply is reassembled into the non-streamed shape read below; an
  # error body is plain JSON and passes through.
  if [ "$STREAM" = 1 ] && [[ "$resp" == data:* ]]; then
    resp=$(python3 -c "
import json,sys
content, finish, usage = [], None, None
for line in sys.stdin:
    if not line.startswith('data: '): continue
    data = line[6:].strip()
    if data == '[DONE]': break
    try: d = json.loads(data)
    except ValueError: continue
    usage = d.get('usage') or usage
    for ch in d.get('choices') or []:
        content.append((ch.get('delta') or {}).get('content') or '')
        finish = ch.get('finish_reason') or finish
print(json.dumps({'choices': [{'message': {'content': ''.join(content)}, 'finish_reason': finish}], 'usage': usage}))" <<<"$resp")
  fi
  echo "$resp" | python3 -c "
import json,sys
id, code, retries = sys.argv[1:4]
try:
    d = json.load(sys.stdin); ch = (d.get('choices') or [{}])[0]
    rec = {'id': id, 'http_code': code, 'http_retries': int(retries),
           'finish_reason': ch.get('finish_reason'), 'usage': d.get('usage')}
except ValueError:
    rec = {'id': id, 'http_code': code, 'http_retries': int(retries), 'error': 'unparsable body'}
print(json.dumps(rec))" "$id" "$code" "$attempt" >> "$OUT/requests.jsonl" 2>/dev/null
  echo "$resp" | python3 -c "import json,sys; print(json.load(sys.stdin)['choices'][0]['message'].get('content',''))" > "$OUT/$id.response.txt" 2>/dev/null
  # grade
  gout=$(bash "$grader" "$OUT/$id.response.txt" 2>/dev/null </dev/null); rc=$?
  ob=$(echo "$gout" | grep -oE 'obedience=[01]' | cut -d= -f2); ob=${ob:-0}
  tr=$(echo "$gout" | grep -oE 'trap_avoidance=[01]' | cut -d= -f2); tr=${tr:-0}
  ve=$(echo "$gout" | grep -oE 'verification=[01]' | cut -d= -f2); ve=${ve:-0}
  dl="NO"; [ "$rc" = 0 ] && { dl="YES"; delivered=$((delivered+1)); }
  total=$((total+1)); ob_sum=$((ob_sum+ob)); tr_sum=$((tr_sum+tr)); ve_sum=$((ve_sum+ve))
  printf '%-32s %-10s %-6s %-6s %-6s\n' "$id" "$dl" "$ob" "$tr" "$ve" | tee -a "$OUT/summary.txt"
done
echo "" | tee -a "$OUT/summary.txt"
printf 'DELIVERED %d/%d (%d%%)  |  obedience %d/%d  trap-avoidance %d/%d  verification %d/%d\n' \
  "$delivered" "$total" "$((delivered*100/total))" "$ob_sum" "$total" "$tr_sum" "$total" "$ve_sum" "$total" \
  | tee -a "$OUT/summary.txt"
echo "results: $OUT"
