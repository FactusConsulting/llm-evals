# Verdict — GLM-5.3 (full) on Hetzner hosted inference

**Date**: 2026-12-11
**Endpoint**: `https://inference.hetzner.com/v1` (OpenAI-compatible, API key), model id
`z-ai/glm-5.3` (the server reports `zai-org/GLM-5.3`)
**Results name**: `hetzner-glm-5.3`

## Setup under test

| | |
|---|---|
| serving | hosted, multi-tenant; not llama-server: no `/props`, no `/slots`, so no build_info, template hash, slot count or n_ctx to record |
| reasoning | always on; returned in `message.reasoning` (`delta.reasoning` when streamed) and counted in `usage.completion_tokens_details.reasoning_tokens` |
| `--reasoning-budget` | not passed (not llama-server) |
| max_tokens | **capped server-side at 65,536**: a request for 98,304 stops at 65,5xx completion tokens with `finish_reason=length` |
| non-streamed requests | **closed by the server at 300 s** (seen as an empty reply after exactly 300 s and as HTTP 504). Knowledge, loop-detection retries and the narrow-delivery rerun therefore stream |
| errors | intermittent HTTP 500 `cannot schedule new futures after shutdown`, one 503 `connection refused`, one 504; no 429 seen all day |
| context window | 1,048,576 per the provider config (not probed) |

## TL;DR

- **Knowledge: 98.38%** (728/740), one run, two Opus judges, 99.2% agreement. Inside the
  top band (98.4-98.9%). Chunks 1, 2, 4, 5, 7 are 100%; analysis and architecture in
  chunk 9 are 100%.
- **Chunk 9 Part B (working code/IaC): 70.0%**: the same defect as GLM-5.3-Flash, HCL blocks
  compressed onto one line with commas (`variable "x" { type = string, default = "..." }`),
  which HCL2 rejects. SC4-B, SC6-B and SC9-B fail exactly as they did on the Flash GGUF.
  The validator agrees with the judges on 10 of 10 Part B items.
- **ds4-eval core (`measure`, seeds 1+2): 91.3% mean** (92.4 / 90.2). AIME 25/25, COMPSEC
  17/17, GPQA 21/24 mean, SuperGPQA 20/25 mean. Level with the gx10 three-way models
  (90.8-92.9%) and with hosted GLM-5.3-Flash (90.2%).
- **ds4-eval hard (`measure`, seeds 1+2): 86.0% mean** (spread 0.0 pp). MMLU-Pro 28/30,
  OlympiadBench 5/10, LiveBench 5/5, Juliet 5/5. Flash hosted 87.0%, Flash Q2 on gx10 88.0%.
  The 65,536-token server cap still costs 2-5 cases per run (GPQA on core, OlympiadBench on hard).
- The round-1 gate numbers (temp 0: core 80.43%, hard 82.0%) were a **reasoning-loop
  artefact** of temperature 0, not weaker reasoning; see [ds4-eval](#ds4-eval).
- **BFCL: 80.7%** (226/280) on the retest with 0 errors; round 1 81.1% (227/280) with 8
  multi_turn_base cases lost to server 500s. Behind hosted GLM-5.3-Flash (84.6%) either way.
- **tau2 airline: avg reward 0.896, pass^1 0.863, pass^4 0.750**, with **Hetzner GLM-5.3-Flash
  as the customer**: not comparable with workhorse-simulated runs.
- **Agentic: 90.7%** (272/300), 27/30 verified. AG21 and AG27 fail for harness reasons (below).
- **Loop detection: 1/12 flags.**
- **Narrow-delivery: 5/9 stories delivered; exec tasks 8/8 on the valid tasks** (5 invalid, environment).

## Knowledge

| Chunk | Topic | % |
|---|---|---|
| 1 | Networking + Linux | 100.00 |
| 2 | Kubernetes + Dev | 100.00 |
| 3 | OpenTofu + Ansible | 97.50 |
| 4 | Go + Rust | 100.00 |
| 5 | .NET + Python | 100.00 |
| 6 | JS + Bash + PowerShell | 97.50 |
| 7 | App arch + on-prem | 100.00 |
| 8 | Cloud + OT | 98.75 |
| 9 | Scenarios | 90.00 (A 100 / **B 70** / C 100) |

Persistent failure modes (one run, so "persistent" means both judges independently): HCL
one-line multi-argument blocks (SC4-B, SC6-B, SC7-B, SC9-B), Ansible playbooks with stub
tasks (A7, A20), exact PowerShell facts (PS9, PS14, PS19 `Invoke-Command -Depth` does not
exist), ATT&CK-for-ICS IDs (OT19). Details: [judge-summary.md](judge-summary.md).

One run where the runbook asks for three on a new model: this number carries the ~1 pp
single-run uncertainty and no range.

## ds4-eval

Headline: `--mode measure` (temp 1.0, top_p 1.0, min_p 0.05), seeds 1 and 2,
`--max-tokens 65536`, the three-way campaign's mode
(`external/results/hetzner-glm-5.3/retest-20261211-205612/`).

| Suite | Mean | Per seed | Sources (mean of 2 seeds) | Unstable | Forced / truncated (both seeds) | Tokens per correct |
|---|---|---|---|---|---|---|
| core | **91.3%** | 92.4 / 90.2 | AIME 25/25, GPQA 21/24 (+1/1 modified), SuperGPQA 20/25, COMPSEC 17/17 | 4/92 | 8 / 6 | 11,484 |
| hard | **86.0%** | 86.0 / 86.0 | MMLU-Pro 28/30, OlympiadBench 5/10, LiveBench 5/5, Juliet 5/5 | 6/50 | 11 / 7 | 8,442 |

The misses that remain are mostly the cap: GPQA recWxGU8Q4YReJ1tb and recZWeueB7lSPR6wN hit
66,048 tokens on both seeds, and 7 of 10 OlympiadBench cases hit it on at least one seed.
SuperGPQA's 4 stable misses are ordinary wrong answers.

**Hosted vs gx10** (two seeds at temp 1.0 each; Hetzner `measure`, gx10 `served`):

| | core | hard | GPQA / SuperGPQA / AIME | MMLU-Pro / OlympiadBench | BFCL |
|---|---|---|---|---|---|
| **GLM-5.3, Hetzner** | **91.3%** | 86.0% | 87.5 / 80.0 / 100% | 93.3 / 50.0% | 80.7% |
| GLM-5.3-Flash, Hetzner | 90.2% | 87.0% | 89.6 / 80.0 / 98.0% | 91.7 / 60.0% | 84.6% |
| GLM-5.3-Flash UD-Q2_K_XL, gx10 (served) | 90.8% | 88.0% | 87.5 / 84.0 / 96.0% | 95.0 / 60.0% | 80.0% |

On ds4 the three sit within ~2 pp of each other, about one or two cases; the full model is
not measurably stronger than Flash at this sample size. gx10 runs with
`--reasoning-budget 65536` on a 126,976-token ceiling; Hetzner has no budget and caps output
at 65,536, which is where hard loses its OlympiadBench cases.

### Round 1, gate mode (temp 0) — superseded, kept for the record

| Suite | Score | Sources | Forced | No answer after force | 5xx retried |
|---|---|---|---|---|---|
| core, gate mode (temp 0, seed 0, fixed nonce), `--max-tokens 98304` (effective 65,536) | 74/92 = 80.43% | AIME 20/25, GPQA 18/24 (+1/1 modified), SuperGPQA 18/25, COMPSEC 17/17 | 28 | 11 | 3 |
| hard, gate mode, `--max-tokens 65536` | 41/50 = 82.0% | MMLU-Pro 28/30, OlympiadBench 4/10, LiveBench 5/5, Juliet 4/5 | 12 | 5 | 0 |

These numbers mislead: at temperature 0 the reasoning falls into a loop on about a third of
the cases and repeats the same lines for 10-15 minutes until the 65,536-token cap (core: 27
cases with >50 repeated lines, ~18,500 repeated lines in total). Of the 18 wrong core
answers, 11 had no answer at all. At temp 1.0 the same cases do not loop: repeated lines
fall from ~18,500 to 251 / 936 per seed and forced closures from 28 to 3 / 5. Temp 0 →
loops → cap, not wrong answers.

## Rank suites

**BFCL** (fc mode, 30 hash-selected cases per category, max_tokens 8192, threads 2):

| Category | Accuracy |
|---|---|
| simple_python | 93.3% |
| multiple | 93.3% |
| parallel | 90.0% |
| parallel_multiple | 86.7% |
| irrelevance | 73.3% |
| live_simple | 96.7% |
| live_multiple | 80.0% |
| live_parallel | 68.8% (11/16) |
| live_parallel_multiple | 70.8% (17/24) |
| multi_turn_base | 50.0% (15/30, **8 are HTTP 500s**) |
| **all 280** | **81.1%** (227/280); 83.5% (227/272) without the failed cases |

**BFCL retest** (same settings, `retest-20261211-205612/bfcl/`): **226/280 = 80.7%, 0 inference
errors**. multi_turn_base 19/30 with no 500s, but live_parallel 9/16, live_parallel_multiple
16/24, simple_python 26/30 and irrelevance 21/30 dropped, so the total is flat. The gap to
hosted GLM-5.3-Flash (84.6%) is real, not the 500s.

The 500s (`cannot schedule new futures after shutdown`) are server-side and intermittent: a
rerun of multi_turn_base alone (`bfcl-multi_turn_rerun/`) scored 15/30 again with 5 different
cases failing. BFCL does not retry. Multi-turn accuracy on the cases that got answers is
15/22 and 15/25.

**tau2** airline, 20 tasks × 4 trials, seed 300, user simulator **z-ai/glm-5.3-flash on
Hetzner** (the fleet key in models.yml is rejected by the router, so `workhorse` was
unreachable; user decision): avg reward 0.896 over 77 judged simulations; pass^1 0.863,
pass^2 0.808, pass^3 0.775, pass^4 0.750 (the 3 infrastructure_error simulations count as
failures in pass^k). No truncated turns. CAVEAT: not comparable with workhorse-simulated runs.

## Agentic and narrow delivery

**Agentic** (AG1-30, `--max-tokens 16384 --request-timeout 330`, exec host 192.168.2.175):
tier 1 97/100, tier 2 89/100, tier 3 86/100 → **272/300 = 90.7%**, 27/30 verified. 0 API
errors, 0 retries; 528k prompt / 56k completion tokens.

- AG27 `setup_failed`: its setup runs `pkill -f "python3.*9999"`, which matches the setup
  shell's own command line and kills it. Same result in the qwen35-122b and hetzner-glm-5.3-flash runs.
- AG21 `completed`, not verified: the model fixed all three bugs and showed `/health`
  answering, but the verify script starts with `pkill -f "python.*app.py.*5111"`, the same
  self-matching pattern as AG27 (inferred from the script, not re-run in isolation). None of
  the 10 most recent AG21 results in `agentic/results/` verified.
- AG16 failed on a hidden requirement: the goal asks for "a unit for /tmp/ageval/myapp",
  verify checks a unit named `ageval-myapp`; the model named it `myapp.service` and checked
  it with `systemctl status` and `curl :9090`.

Without the two harness-defect tasks (AG21 scored 6, AG27 0): 266/280 = 95.0%, 27/28 verified.

**Narrow-delivery stories** (`run.sh`, temp 0): **5/9 delivered**, obedience 7/9,
trap-avoidance 6/9, verification 6/9 (streamed, max_tokens 65536). At the script's default
16,384 non-streamed, 3 of 9 replies were cut at `finish_reason=length` and the pass scored 4/9
(`results/hetzner-glm-5.3-16k-nonstream/`). The two passes disagree on wire-kustomization and
go-race-fix even at temp 0. Failures in the streamed pass: pdb-single-replica (fell into the
trap), wire-kustomization (answered with a diff, not the file), tls-cafile-pattern (wrong
mechanism), go-race-fix (changed the package name).

**Narrow-delivery exec tasks** (NDE1-13 via the agentic harness): **8/8 verified on the valid
tasks** (69/80 points). NDE1, NDE2, NDE8, NDE10 and NDE13 are **invalid**: the eval server lacks
kustomize, kubeconform, promtool and sqlite3, which their verify scripts call. Behaviour worth
recording: on NDE1 the model fixed the kustomization correctly, found no kustomize on the
host, and installed one itself with `go install sigs.k8s.io/kustomize/kustomize/v5@latest`
(backgrounding it around the 30 s tool timeout) to verify its change. That binary and the
426 MB module cache in `~ubuntu/go` were removed afterwards so later runs see the same host.

## Loop detection

1 of 12 flagged: LD1 `REPEATED_PARAGRAPH` (two paragraphs of the simulated repo audit share
94% bigrams). LD10 returned 11 words ("I'll start by inspecting the actual files…") and
stopped: no spiral, but no deliverable either. No `EMPTY_RESPONSE`, every request
`finish_reason=stop`. LD11 did not repeat its table, so it did not raise its usual
expected flag.

## Errors, retries, tokens

| Suite | Requests failed after retries | Retried | Notes |
|---|---|---|---|
| ds4 core / hard | 0 / 0 | 3 HTTP 5xx / 0 | |
| knowledge | 0 | 0 | all 9 chunks first attempt |
| loop-detection | 0 | 1 (HTTP 504) | |
| agentic + NDE | 0 | 0 | |
| narrow stories | 0 | 0 | |
| BFCL | 8 of 280 (+5 of 30 on rerun) | not retried by bfcl | HTTP 500 |
| tau2 | 3 of 80 simulations | litellm, none | HTTP 500/503 |
| **429** | **none seen** | | |

Completion tokens: ds4 core 2,407,257 · ds4 hard 1,093,031 · knowledge 187,661 (91,335
reasoning) · loop 51,672 · agentic 56,490 · NDE 20,664 · narrow stories 100,819 (+88,330 for
the 16k pass). BFCL and tau2 run on the eval server and do not record tokens.

## Run conditions — read this before comparing

- **Ran concurrently, timings not comparable.** With Main's approval up to two suites ran at
  once against the endpoint (knowledge, agentic, narrow-delivery, ds4 hard, BFCL, tau2
  overlapped the 9.5-hour ds4 core run). No throughput is quoted from these periods.
  An isolated request early in the day ran at ~50 tok/s generation; on the run the rate
  varied from ~10 to ~100 tok/s, which is the shared service, not the model.
- Wall: gate 10:40-20:25 (ds4 core 34,160 s), knowledge generation 2,985 s, agentic + NDE
  30 min, narrow stories 22 min (streamed pass), rank 14:11-18:28 (ds4 hard 14,522 s, BFCL
  ~15 min), BFCL rerun 10 min, tau2 56 min.
- Shared scripts were extended for this run (uncommitted, backwards compatible): ds4
  `run.py` reads `delta.reasoning` and retries 429/5xx; `eval-tier` takes `EVAL_API_MODEL`,
  `DS4_ARGS`, `LOOP_ARGS` and passes the key by environment only; loop-detection gets
  `--api-model`, `--max-time`, `--stream`, 5xx retry and a per-request log; the agentic
  harness gets `--max-tokens`, `--request-timeout`, 5xx retry and token counts;
  narrow-delivery `run.sh` gets `--max-tokens`, `--max-time`, `--stream` and the key from the
  environment.
- The knowledge chunks symlink to `../_archive/gemma4-26b-q6k/chunks` (identical to
  `gemma4-26b-bf16-vllm-gx10/chunks`); `../gemma4-26b-q6k/chunks` no longer exists.
- Judges: `anthropic/claude-opus-5-5`, one stateless call per judge per chunk.

## Decision

On what this endpoint can be measured on, GLM-5.3 sits in the knowledge top band (98.38%,
one run), is strong at agentic tool use (95% once the two harness-defect tasks are removed) and in
tau2 with a non-standard customer, and shares GLM-5.3-Flash's one-line HCL defect. On ds4 in
`measure` mode it scores 91.3% core / 86.0% hard, level with Flash hosted and Flash Q2 on gx10;
the round-1 temp-0 deficit was reasoning loops into the 65,536-token cap. On tool calling
(BFCL 80.7%, 0 errors) it trails Flash. Remaining: rerun tau2 with `workhorse` once a router
key is available.
