#!/usr/bin/env bash
# GLM-5.3-Flash UD-Q2_K_XL on gx10-59c7 (llama-server b12410): agentic AG1-30,
# narrow-delivery exec NDE1-13, narrow-delivery stories — sequentially, since the
# box serves one slot. Settings mirror the Hetzner GLM-5.3-Flash runs; see
# notes.txt for what differs. The key comes from Vault into the environment only.
set -uo pipefail
ROOT=/home/lars/source/llm-evals
HOST=https://gx10-59c7.lwa.dk
MODEL=glm5.3-flash
EXEC=ubuntu@192.168.2.175
AG=$ROOT/agentic/results/gx10-glm-5.3-flash-q2
ND=$ROOT/narrow-delivery/results/gx10-glm-5.3-flash-q2
mkdir -p "$AG" "$ND/exec" "$ND/stories"
LLAMA_API_KEY=$(vault kv get -mount=kv -field=api_key shared/inference) || exit 1
export LLAMA_API_KEY

snap() {  # phase marker: time, slot state, server token counters
  local tag=$1
  echo "== $tag $(date -Is)"
  curl -sS -m 20 -H @<(printf 'Authorization: Bearer %s\n' "$LLAMA_API_KEY") "$HOST/slots"; echo
  curl -sS -m 20 -H @<(printf 'Authorization: Bearer %s\n' "$LLAMA_API_KEY") "$HOST/metrics" \
    | grep -E '^llamacpp:(prompt_tokens_total|tokens_predicted_total|prompt_seconds_total|tokens_predicted_seconds_total|n_decode_total|requests_processing|requests_deferred|spec_decode_num_draft_tokens_total|spec_decode_num_accepted_tokens_total)'
} >> "$AG/phases.log" 2>&1

cd "$ROOT/agentic"
for t in 1 2 3; do
  snap "agentic-tier$t-start"
  python3 -u harness.py --model-url "$HOST" --model-name "$MODEL" --exec-host "$EXEC" \
    --tier "$t" --max-tokens 16384 --request-timeout 1200 --verbose \
    --output "$AG/agentic-tier$t.json" > "$AG/agentic-tier$t.log" 2>&1
  snap "agentic-tier$t-end"
done

for f in "$ROOT"/narrow-delivery/exec-tasks/NDE*.yaml; do
  id=$(basename "$f" .yaml)
  snap "exec-$id-start"
  python3 -u harness.py --model-url "$HOST" --model-name "$MODEL" --exec-host "$EXEC" \
    --task "$id" --max-tokens 16384 --request-timeout 1200 --verbose \
    --output "$ND/exec/$id.json" > "$ND/exec/$id.log" 2>&1
  snap "exec-$id-end"
done

snap "stories-start"
"$ROOT/narrow-delivery/run.sh" --model-url "$HOST" --model-name "$MODEL" \
  --max-tokens 65536 --stream --max-time 3600 --out "$ND/stories" > "$ND/stories.log" 2>&1
snap "stories-end"
echo "ALL DONE $(date -Is)" >> "$AG/phases.log"
