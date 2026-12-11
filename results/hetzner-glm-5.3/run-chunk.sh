#!/usr/bin/env bash
set -euo pipefail
# Hetzner hosted inference (OpenAI-compatible). The key comes from the caller's
# environment (LLAMA_API_KEY); it is never written into this file.
: "${LLAMA_API_KEY:?export LLAMA_API_KEY with the Hetzner inference key}"
exec "$(dirname "$0")/../../run-chunk-validated.sh" \
  "$1" "$2" \
  "https://inference.hetzner.com/v1/chat/completions" \
  "$LLAMA_API_KEY" \
  "z-ai/glm-5.3"
