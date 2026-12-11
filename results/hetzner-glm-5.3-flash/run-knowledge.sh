#!/usr/bin/env bash
# Knowledge suite, one run, against Hetzner's hosted GLM-5.3-Flash.
# Needs LLAMA_API_KEY in the environment (never written here).
set -uo pipefail
cd "$(dirname "$0")/../.."
MD=results/hetzner-glm-5.3-flash
: "${LLAMA_API_KEY:?}"
export EVAL_MAX_TOKENS="${EVAL_MAX_TOKENS:-49152}" EVAL_MAX_TIME="${EVAL_MAX_TIME:-3600}"
for i in 1 2 3 4 5 6 7 8 9; do
  out="$MD/run1/chunk$i-response.txt"
  [[ -s $out ]] && continue
  t0=$(date +%s)
  ./run-chunk-validated.sh $MD/chunks/chunk$i-*.txt "$out" \
    "https://inference.hetzner.com/v1/chat/completions" "$LLAMA_API_KEY" "z-ai/glm-5.3-flash" \
    2> "$MD/logs/chunk$i.log"
  echo "chunk$i rc=$? $(( $(date +%s) - t0 ))s"
done
