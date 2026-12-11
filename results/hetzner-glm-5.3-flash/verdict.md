# Verdict — GLM-5.3-Flash on Hetzner's hosted inference API

**Date**: 2026-12-11
**Endpoint**: `https://inference.hetzner.com` (OpenAI-compatible), model id `z-ai/glm-5.3-flash`,
served as `zai-org/GLM-5.3-Flash`
**Compared with**: the self-hosted GLM-5.3-Flash runs on gx10 — UD-Q2_K_XL on llama.cpp
(`results/glm5.3-flash-q2kxl-mtp-2x128k-gx10/`, knowledge 98.69 %, and the
`external/results/gx10-3way/glm/` campaign) and UD-Q4_K_XL over RPC (`results/gx10-3way-glmq4/`).

## Setup under test

| | |
|---|---|
| serving | hosted, multi-tenant; vLLM-style responses (`message.reasoning`, `kv_transfer_params`, `x-llm-d-flow-queue-duration-ms`) |
| weights / quant | not published |
| build_info, chat template, n_ctx | not available — no `/props`, no `/slots` (both 404) |
| thinking | always on: reasoning in `message.reasoning` / `delta.reasoning`, counted in `usage.completion_tokens_details.reasoning_tokens` |
| reasoning budget | none — not llama-server, `--reasoning-budget` not passed |
| max_tokens ceiling | 65,536 (Hetzner's cap; larger values are accepted and silently clamped) |
| non-streamed requests | **cut at 300 s** by the gateway with no body (seen on knowledge chunk 9, 3 × exactly 300 s) |
| sampling | knowledge 0.1 / top_p 0.95; ds4 gate mode (temperature 0, seed 0); loop 0.1; agentic 0.1; stories 0 |

## TL;DR

Hosted GLM-5.3-Flash is the same model as the self-hosted GGUFs on everything that is
precise enough to say so: knowledge **98.51 %** (Q2 mean 98.69 %, Q4 98.38 %), the same two
failure modes, the same perfect analysis and architecture parts. Where it differs it is
because the instrument differs: no reasoning budget and a 65,536-token ceiling instead of
llama.cpp's 65,536-token budget on a 126,976-token ceiling cost it on the hardest reasoning
(ds4 hard 82.0 % vs 88.0 %, OlympiadBench 5/10 with five unanswered). It is **4× faster**
(median ~87 tok/s on long generations vs ~22) and better on tool calling (BFCL 84.6 % vs
80.0 %; agentic 88.7 %, the second-best agentic score on the dashboard).

## Scores, per sub-scale

### Gate

| Suite | Result |
|---|---|
| Knowledge (370 q, 1 run, two Opus judges, mean(A,B)) | **729/740 = 98.51 %**, 359 pass / 11 partial / 0 fail, agreement 99.19 %, alt_acceptable 12.7 % |
| Knowledge chunk 9 Part A / B / C | 100 / **65.0** / 100 % |
| ds4-eval core, gate mode (92 cases) | **82/92 = 89.13 %** — 0 errors, 22 forced, 5 truncated |
| — GPQA Diamond | 20/24 = 83.3 % (+ 1/1 modified) |
| — SuperGPQA | 21/25 = 84.0 % |
| — AIME 2025 | 23/25 = 92.0 % |
| — COMPSEC (defensive code review) | 17/17 = 100 % |
| Loop detection (12 scenarios, 1 pass) | **2/12 flags, 0 empty** — LD11 (the known false positive: the cumulative table repeats by design) and LD1 (two simulated `gh issue list` output blocks share bigrams; structured listing, not a spiral) |

### Rank

| Suite | Result |
|---|---|
| ds4-eval hard, gate mode (50 cases) | **41/50 = 82.0 %** — 0 errors, 13 forced, 6 truncated |
| — MMLU-Pro | 26/30 = 86.7 % |
| — OlympiadBench | **5/10 = 50.0 %** — all five misses are unanswered (`?`, ceiling hit, forced closure failed) |
| — LiveBench | 5/5 = 100 % |
| — NIST Juliet | 5/5 = 100 % |
| BFCL, fc mode, 10 categories × ≤30 | **237/280 = 84.6 %** — 0 inference errors, 0 truncated |
| — simple_python / multiple / parallel / parallel_multiple | 93.3 / 96.7 / 90.0 / 96.7 % |
| — live_simple / live_multiple / live_parallel / live_parallel_multiple | 96.7 / 80.0 / 81.2 / 66.7 % |
| — irrelevance / multi_turn_base | 73.3 / 66.7 % |
| tau2 airline, 20 tasks × 4 trials ⚠️ | avg reward **0.8875**, pass^1 0.8875 / ^2 0.850 / ^3 0.825 / ^4 0.800, 80/80 ended by user_stop — **user simulator = Hetzner glm-5.3; not comparable with workhorse-simulated runs** |

### Own agentic suites

| Suite | Result |
|---|---|
| agentic (30 AG tasks) | **266/300 = 88.7 %**, 26/30 verified — tier 1 98 %, tier 2 84 %, tier 3 84 % |
| narrow-delivery exec (8 valid of 13) | **8/8 delivered**, 68/80 points — NDE1/2/8/10/13 invalid (the exec host lacks kustomize, kubeconform, promtool, sqlite3) |
| narrow-delivery stories (9) | **4/9 delivered** — obedience 4/9, trap-avoidance 6/9, verification 5/9; 3 of the 5 misses are empty answers (16,384-token budget spent reasoning) |

Agentic misses: AG15 (Ansible playbook) and AG16 (systemd unit) completed but failed
verification; AG21 (multi-file app) failed verification; AG27 is a setup failure on the
exec host (`pkill -f "python3.*9999"` kills its own setup shell), which every model on the
dashboard also scores 0 on, so the percentage stays comparable.

## Hosted vs self-hosted

| | Q2 gx10, llama.cpp | Q4 2×GB10, llama.cpp RPC | **Hetzner hosted** |
|---|---|---|---|
| Knowledge | 98.69 % (3 runs, range 0.13 pp) | 98.38 % (1 run) | **98.51 %** (1 run) |
| Part B (code/IaC) | 73.3 % | 75.0 % | 65.0 % |
| ds4 core | 90.8 % (2 seeds, temp 1.0) | 27/27 partial | 89.1 % (gate, temp 0) |
| ds4 hard | 88.0 % (2 seeds) | — | 82.0 % |
| GPQA Diamond / SuperGPQA / AIME | 87.5 / 84.0 / 96.0 % | — | 83.3 / 84.0 / 92.0 % |
| MMLU-Pro / OlympiadBench | 95.0 / 60.0 % | — | 86.7 / 50.0 % |
| COMPSEC | 97.1 % | — | 100 % |
| BFCL | 80.0 % (224/280) | — | **84.6 %** (237/280) |
| tau2 avg reward / pass^2 | 0.74 / 0.60 (workhorse sim, 2 trials) | — | 0.89 / 0.85 (glm-5.3 sim, 4 trials) — not comparable |
| Loop flags | 2/12 (campaign), 4/36 | 2/12 (one empty) | 2/12, **0 empty** |
| Agentic | not run | not run | **88.7 %** |
| Decode | ~22 tok/s | 13–15 tok/s | **~87 tok/s** median (35–99) |
| Tokens per correct ds4 answer | 15,078 | — | 23,300 |

Read the deltas this way:

- **Knowledge −0.18 pp** is inside the < 1 pp single-run noise band. Same model.
- **Part B −8 pp** is one or two scenarios (each is 10 % of the sub-scale). The failure modes
  are the self-hosted ones — HCL compressed onto one line (SC4/SC6/SC9), Go/YAML that does
  not parse (SC5/SC7). The hosted weights write the same code.
- **ds4 hard −6 pp and half the core misses are the budget more than the model.** 5 of 10 core
  misses (all four GPQA misses among them) and 6 of 9 hard misses are unanswered: the case
  ran to the 65,536-token ceiling and the forced closure could not recover an answer. On
  gx10 the same model ran with `--reasoning-budget 65536` on a 126,976-token ceiling, so
  llama.cpp cut the thinking and the model answered from what it had. The hosted API offers
  neither. 16 core and 4 hard
  cases show heavy repetition in the reasoning (> 500 repeated lines/sentences) — the
  looping that a reasoning budget exists to cut off. Gate mode is also temperature 0 against
  the campaign's two seeds at 1.0; one gate run is not a stability measure.
- **BFCL +4.6 pp** is the one rank number that moved up, and it is 13 cases; vLLM's tool-call
  parser against llama.cpp's is a plausible cause, not a measured one.

## Throughput

Measured from the runs, one request at a time per suite, two suites in flight against the
endpoint for most of the day (Main allowed up to two; no 429s were seen):

| | |
|---|---|
| decode, long ds4 generations (> 60 s, not forced) | median 86.6 tok/s core, 90.9 hard, range 35–100 |
| knowledge chunk 9, streamed | 38,309 completion tokens (22,760 reasoning) in 721 s ≈ 53 tok/s |
| knowledge chunks 1–8 | 135–275 s each |
| ds4 core | 6.6 h for 92 cases (gx10 Q2: 15–19 h per seed) |
| ds4 hard | 3.4 h for 50 cases (gx10 Q2: 9.5–9.8 h) |
| agentic | 24 min for 30 tasks |

## Errors and retries

| Suite | HTTP errors / retries |
|---|---|
| ds4 core, ds4 hard | 0 errors, 0 HTTP retries, 0 stalls |
| knowledge | chunk 9: 3 non-streamed attempts cut at 300 s (no body); succeeded streamed. Chunks 1–8: first attempt each |
| loop detection | 0 retries, 12/12 HTTP 200, all `finish_reason=stop` |
| agentic, narrow exec | 0 api_errors, 0 HTTP retries |
| narrow stories | 2 × HTTP 504 on one story, retried, then 200 |
| BFCL | 0 inference errors |
| tau2 | 80/80 simulations judged, 0 infrastructure errors |

No 429 was seen in any suite. No error was scored as a wrong answer.

## Token usage

| Suite | Completion tokens | Prompt tokens |
|---|---|---|
| ds4 core | 1,903,916 | 27,655 |
| ds4 hard | 961,640 | 13,560 |
| knowledge chunk 9 (streamed) | 38,309 | 3,948 |
| loop detection | 41,890 | 5,783 |
| agentic | 49,032 | 730,317 |
| narrow exec | 15,248 | 129,331 |
| narrow stories | 75,302 | 923 |

Knowledge chunks 1–8 went non-streamed through `run-chunk-validated.sh`, which does not
record usage; BFCL and tau2 run on the eval server through LiteLLM and do not either.

## Run conditions — read this before comparing

- **One knowledge run**, not three; the model has a three-run baseline. Judged by two Opus
  5.5 Claude Code CLI sessions (`claude -p --model opus`), each independent, under the
  `judge-llm-eval/2.0` rubric. Judge A saw `run1/validate-part-b.txt`, which was already in
  the run directory.
- **Chunk 9 was streamed** (`EVAL_STREAM=1`, added to `run-chunk-validated.sh` for this run);
  chunks 1–8 were not. Same payload and sampling; only the transport differs.
- **Chunks symlink** to `../_archive/gemma4-26b-q6k/chunks` (the path the contract names,
  `../gemma4-26b-q6k/chunks`, no longer exists under `results/`; the files are identical).
- **ds4**: `--mode gate --max-tokens 65536 --timeout 7200`, no `--reasoning-budget` (not
  llama-server). The runner was patched to read `delta.reasoning` and retry 429/5xx.
- **Ran concurrently, timings not comparable**: two suites ran against the endpoint at the
  same time for most of the day, and Hetzner's endpoint is multi-tenant; tok/s figures are
  what this client saw, not the model's capacity.
- **tau2**: the router key was invalid, so the user simulator is Hetzner `z-ai/glm-5.3`
  (another model, same provider). The `eval-tier rank` driver was stopped once ds4-hard was
  running and tau2/BFCL ran through the same wrapper logic with that override
  (`external/results/hetzner-glm-5.3-flash/rank-20261211-123838/STATUS`).
- **agentic**: `--max-tokens 16384 --request-timeout 1200`, non-streamed — every request
  stayed under the 300 s gateway cut (0 api_errors).
- **narrow-delivery stories**: `--max-tokens 16384`, non-streamed. Three empty answers are
  the budget; a larger budget through this runner would cross the 300 s cut. Read 4/9 as
  "4 delivered, 2 wrong, 3 not answered".
- **narrow-delivery exec**: scored on 8 of 13 tasks; the 5 invalid ones need tools the exec
  host does not have. The results directory is gitignored; the summary is copied to
  `narrow-delivery/` here.

## Decision

Hosted GLM-5.3-Flash is usable as a stand-in for the self-hosted model wherever speed
matters: same knowledge, same failure modes, 4× the decode rate, better tool calling. It
is not a better reasoner — without a reasoning budget it loses the hardest cases to
runaway thinking, so anything that drives it must stream (the 300 s cut) and should cap
`max_tokens` well under 65,536 with its own fallback for an answer-less stop.

Evidence: `run1/judge.json`, `run1/judge-{a,b}.json`, `run1/validate-part-b.txt`,
`judge-summary.md`, `narrow-delivery/`, `../../external/results/hetzner-glm-5.3-flash/STATUS`
(and the gate/rank directories under it), `agentic/results/hetzner-glm-5.3-flash/`,
`loop-detection/results/hetzner-glm-5.3-flash-20261211-113435/`.
