#!/usr/bin/env bash
# run_agent.sh <task-id> <glm53|flash> <attempt>
# Fresh isolated clone in /tmp/blindab/<task>/<model>, then one `pi -p` run (60 min cap).
# Outputs: results/.../<task>/runs/<model>/attempt<N>/{events.jsonl,session.jsonl,stderr.txt,meta.json}
set -uo pipefail
task="$1" model="$2" attempt="${3:-1}"
H="$(cd "$(dirname "$0")" && pwd)"; R="$(dirname "$H")"
read -r repo start ref < <(python3 -c "import json,sys;t=[t for t in json.load(open('$R/tasks.json'))['tasks'] if t['id']=='$task'][0];print(t['repo'],t['start'],t['ref'])")
case "$model" in glm53) mid='z-ai/glm-5.3:high';; flash) mid='z-ai/glm-5.3-flash:high';; *) exit 2;; esac
clone=/tmp/blindab/$task/$model
home=/tmp/blindab/_home/$task-$model
out="$R/$task/runs/$model/attempt$attempt"
rm -rf "$home" "$out"; mkdir -p "$home" "$out"
"$H/setup_clone.sh" "/home/lars/source/$repo" "$start" "$clone" "$ref" || { echo '{"state":"setup_failed"}' > "$out/meta.json"; exit 3; }
prompt="$(cat "$R/$task/prompt.txt")"
t0=$(date +%s)
( cd "$clone" && timeout -k 30 3600 "$H/sbenv.sh" "$home" \
    pi -p --mode json --approve --agent-dir /home/lars/.pi/agent --session-dir "$home/pi-sessions" \
       --provider hetzner --model "$mid" "$prompt" < /dev/null ) 2> "$out/stderr.txt" \
    | grep --line-buffered -v -e '^{"type":"message_update"' -e '^{"type":"tool_execution_update"' > "$out/events.jsonl"
rc=${PIPESTATUS[0]}
t1=$(date +%s)
cp "$home"/pi-sessions/*.jsonl "$out/session.jsonl" 2>/dev/null || true
python3 - "$out" "$rc" "$t0" "$t1" "$mid" <<'EOF'
import json, sys, pathlib
out, rc, t0, t1, mid = pathlib.Path(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
u = dict(input=0, output=0, cacheRead=0, cacheWrite=0, reasoning=0)
tools = 0; turns = 0; last = None; errors = []
src = out / 'session.jsonl'
lines = src.read_text().splitlines() if src.exists() else []
for line in lines:
    try: e = json.loads(line)
    except Exception: continue
    m = e.get('message') if e.get('type') == 'message' else None
    if not m or m.get('role') != 'assistant': continue
    turns += 1
    for k in u: u[k] += (m.get('usage') or {}).get(k, 0) or 0
    tools += sum(1 for c in m.get('content', []) if isinstance(c, dict) and c.get('type') == 'toolCall')
    last = m
    if m.get('stopReason') == 'error': errors.append(m.get('errorMessage', ''))
state = 'timeout' if rc in (124, 137) else ('ok' if rc == 0 else f'exit_{rc}')
if last and last.get('stopReason') == 'error': state = 'provider_error'
json.dump(dict(model=mid, exit_code=rc, state=state, wall_s=t1 - t0, assistant_turns=turns, tool_calls=tools,
               usage=u, last_stop_reason=last and last.get('stopReason'), error_messages=errors[-5:]),
          open(out / 'meta.json', 'w'), indent=1)
print(out / 'meta.json', state, t1 - t0)
EOF
