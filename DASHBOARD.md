# Model eval dashboard

One row per model, **latest generation only**. Superseded, invalid and unscored runs
live in [`results/_archive/`](results/_archive/README.md). A dash (**—**) means that
dimension was **not tested this generation**.

**Read the top of the table as a tie.** Gemma 4 26B (98.56%), GLM-5.3-Flash (98.69%)
and Gemma 4 31B (98.92%) sit inside 0.36 pp, and the knowledge suite's own precision
is 0.13 pp. It cannot rank them. It is still the right regression gate — it is
precise, and Hermes 4 14B scored 92.75% on it, so the bar is not automatic. Ranking
questions go to the external suites: [`RUNBOOK.md`](RUNBOOK.md).

The three dimensions:

- **Knowledge** — the 370-question chunked Q&A suite, Opus-judged, % of max points
  (740). Evidence: `results/<build>/`, method per directory in
  [`results/README.md`](results/README.md).
- **Loop** — loop/spiral resistance, 12 scenarios per pass, shown as **flags / total**
  (fewer = better). Auto-scored only (`is_spiral`, plus `empty_response` since
  2026-09-20); no judge-graded /120 exists. Evidence: `loop-detection/`.
- **Agentic** — tool-use task harness, % of max. Raw scores use different task counts
  (×/100, ×/300, ×/10) but **percentages are comparable**. Evidence: `agentic/`.

**Engine** = what served the shown result: **llama.cpp** (turbo/turboquant fork, GGUF)
or **vLLM** (GX10 container). `(fleet)` = the production LiteLLM fleet; `(GX10)` = the
DGX Spark playground.

| Model | Type | Quant | Engine | Knowledge ~400 | Loop (flags) | Agentic | Latest | Evidence |
|---|---|---|---|---|---|---|---|---|
| **Qwen3.6-27B** | dense | BF16 | vLLM (GX10) | **99.05%** | — | **100%** (10/10) | 2026-06-26 | [run](results/qwen36-27b-bf16-gx10/) · [vLLM cfg](configs/vllm-gx10-serving.md#-qwen36-27b-dense-bf16--validated-2026-06-26) |
| **Qwen3.5-122B-A10B** | MoE | Q5_K_M | llama.cpp (GX10) | **98.92%** | 0/24 ✅ | **87.7%** (263/300) | 2026-06-20 | [run](results/qwen35-122b-a10b-q5km-gx10/) ᶦ |
| **Gemma 4 31B** | dense | Q6_K | llama.cpp | **98.92%** ˢ | 0/9 ✅ ᵖ | — | 2026-05-16 | [verdict](results/gemma4-31b-q6k-turbo-128k-ai-infer2/verdict.md) |
| **Nemotron-3-Super-120B** | dense | UD-Q5 | llama.cpp (GX10) | **98.78%** | 0/24 ✅ | 57.3% (172/300) | 2026-06-21 | [run](results/nemotron-3-super-120b-udq5-gx10/) |
| **GLM-5.3-Flash** | MoE | UD-Q2_K_XL | llama.cpp (GX10) | **98.69%** (range 0.13 pp) | 4/36 ⚠️ ᴸ | **92.0%** (276/300) ᵇ | 2026-12-12 | [verdict](results/glm5.3-flash-q2kxl-mtp-2x128k-gx10/verdict.md) · [agentic](agentic/results/gx10-glm-5.3-flash-q2/) |
| **Qwen3.6-35B-A3B** | MoE | Q5_K_M stock | llama.cpp (fleet) | **98.65%** ᵍ | 0/36 ✅ | 80% (8/10) | 2026-06-22 | [run](results/qwen36-35b-a3b-BF16-262k-gx10/) ᵍ |
| **Gemma 4 26B-A4B** | MoE | Q6_K | llama.cpp | **98.56%** | 0/12 ✅ | 58.0% (174/300) | 2026-06-18 | [verdict](results/gemma4-26b-q6k-458k-turbo4-v2-ai-infer2/verdict.md) |
| **GLM-5.3-Flash** Hetzner hosted | MoE | provider-managed | Hetzner inference API (hosted) | **98.51%** (1 run) | 2/12 ⚠️ | **88.7%** (266/300) | 2026-12-11 | [verdict](results/hetzner-glm-5.3-flash/verdict.md) |
| **GLM-5.3-Flash** 2×GB10 | MoE | UD-Q4_K_XL | llama.cpp RPC (2×GX10) | **98.38%** ʳ | 2/12 ⚠️ ʳ | — | 2026-10-24 | [verdict](results/gx10-3way-glmq4/verdict.md) |
| **GLM-5.3** Hetzner hosted | MoE | provider-managed | Hetzner inference API (hosted) | **98.38%** (1 run) | 1/12 ⚠️ | **90.7%** (272/300) | 2026-12-11 | [verdict](results/hetzner-glm-5.3/verdict.md) |
| **GLM-4.7-Flash** | MoE | BF16 | vLLM (GX10) | **96.80%** | not measured ⁿ | 65.0% (195/300) ᵃ | 2026-07-09 | [verdict](results/glm-4.7-flash-vllm-gx10/VERDICT.md) ᵛ |
| **North-Mini-Code** | MoE | BF16 | vLLM (GX10) | ~96.6% ᶜ | not measured ⁿ | 70.0% (210/300) ᵃ | 2026-07-09 | [verdict](results/north-mini-code-1.0-vllm-gx10/VERDICT.md) ᵛ |
| **Gemma 4 E4B** (4B) | dense | BF16 | llama.cpp | 96.67% (range 1.62 pp) | 0/12 ✅ | **86.0%** (86/100) | 2026-04-15 | [verdict](results/gemma4-4b-e4b-bf16-10slots-turbo4-ai-infer2/verdict.md) |
| **Qwen3.5-9B** | dense | Q8_0 | llama.cpp | 95.7% ˣ | 9/12 ❌ | 74.0% (74/100) | 2026-04-18 | responses only |
| **Hermes4-14B** | dense | Q8 / q4kv | llama.cpp | 92.75% ʰ (range 0.95 pp) | 1/12 ⚠️ | 67.0% (67/100) | 2026-04-30 | [runs](results/hermes4-14b-q8-q4kv-2slot-65k-ai-infer2/) |
| **Qwen3.5-35B-A3B** | MoE | Q5_K_M | llama.cpp | 90.3% ˣ | — | — | 2026-03-21 | archived ˣ |
| **Gemma 4 12B** | dense | Q4 | llama.cpp | 89.9% ᑫ | 0/12 ✅ | 65.0% (195/300) | 2026-06-09 | [verdict](results/gemma4-12b-q4-ai-infer3/verdict.md) |
| **Inkling 2 Mini** | MoE (looped) | UD-Q8_K_XL | llama.cpp (Unsloth build) | — ᵏ | 1/12 ⚠️ ᵏ | — | 2026-11-23 | [verdict](external/results/inkling2-mini-q8kxl-unsloth/verdict.md) |

**Loop legend:** ✅ no flags · ⚠️ 1 flag or a known false positive · ❌ multiple real
spirals. Denominator = scenarios × passes (12, 24, 36 or 9-partial).

Fleet serving config lives in `homelab/ansible/inventory/model_profiles/llama_cpp/*.yaml`
— the files have been renamed since several of these runs, so match on model + quant.
GX10/vLLM launch config is in [`configs/vllm-gx10-serving.md`](configs/vllm-gx10-serving.md).
The GX10 GGUF runs (122B Q5, Nemotron, GLM-5.3) have no Ansible profile beyond the run
dir's `run-chunk.sh` — that box is a playground.

## gx10 three-way campaign, September 2026 — the external suites

Three fleet candidates for gx10 through the whole [`RUNBOOK.md`](RUNBOOK.md) regime, and
Claude Opus 5 through the same as a reference. Two seeds at temperature 1.0, a 65,536-token
reasoning budget, no answer counts as wrong. Chart: [`external/results/gx10-3way/comparison.html`](external/results/gx10-3way/comparison.html);
numbers: [`report.json`](external/results/gx10-3way/report.json).

| | GLM-5.3-Flash UD-Q2_K_XL | DeepSeek-V4-Flash UD-IQ3_XXS ᵈ | DeepSeek-V4-Flash UD-IQ2_M + dSpark ᵠ | Qwen3.8-Flash-Next UD-Q4_K_XL | Opus 5 ʳ |
|---|---|---|---|---|---|
| Knowledge (370) | 98.69% | 98.11% | 97.43% | **98.78%** | 99.59% |
| Knowledge Part B (code/IaC) | 73.3% | 70.0% | 55.0% | **90.0%** | 85.0% |
| GPQA Diamond | 87.5% | 91.7% | 91.7% | **93.8%** | 83.3% |
| SuperGPQA | **84.0%** | 80.0% | 78.0% | 80.0% | 86.0% |
| AIME 2025 | 96.0% | 98.0% | **100%** | **100%** | 100% |
| Code review (COMPSEC) | 97.1% | 94.1% | 97.1% | **100%** | 100% |
| MMLU-Pro | **95.0%** | 91.7% | 90.0% | 91.7% | 98.3% |
| OlympiadBench | 60.0% | 65.0% | 75.0% | **80.0%** | 100% |
| ds4 core, mean of 2 seeds | 90.8% | 90.8% | 91.3% | **92.9%** | 91.8% |
| ds4 hard, mean of 2 seeds | 88.0% | 87.0% | 88.0% | **91.0%** | 99.0% |
| Unstable cases (of 142) | 13 | 12 | 12 | **4** | 2 |
| BFCL (tool calling) | 80.0% | **83.2%** | 80.7% | 77.1% | 85.0% ʳ |
| tau2 avg reward / pass^2 ᵘ | 0.74 / 0.60 | 0.62 / 0.45 | 0.75 / 0.65 | **0.85 / 0.75** | 0.82 / 0.65 ʳ |
| tau2 reward, simulator failures excluded ᵘ | 0.78 | 0.67 | 0.79 | **0.85** | 0.82 ʳ |
| Loop flags /12 ˡ | 2 | 0 | 0 | 0 | 1 |
| Tokens per correct answer | 15,078 | 6,337 | 6,373 | 12,395 | 699 |

**Qwen3.8-Flash-Next** is the most stable across seeds (4 unstable cases against 12–13) —
the one gap in this table large enough to rest a decision on. It also leads on reasoning
and tau2; its weakness is multi-turn tool calling (BFCL multi-turn 43% vs 63–87%). **GLM**
and Qwen tie on the knowledge suite (0.09 pp apart); GLM leads SuperGPQA at 2–3× the
tokens. **DeepSeek** is the fastest, best local on BFCL, and lowest on tau2. Opus 5
separates only on the hard suite. Most other per-row gaps rest on one knowledge run, 20
OlympiadBench cases or 40 tau2 simulations and are within noise.

**IQ2_M vs IQ3_XXS** (DeepSeek, same regime, September 28): the 2-bit quant ties the 3-bit
on ds4 (256/284 vs 254/284), scores higher on tau2 (0.75 vs 0.62; 0.79 vs 0.67 without
simulator failures, not significant at 40 simulations) and OlympiadBench, and loses 2.5 pp
on BFCL overall — 13.3 pp of it on multi-turn (19/30 vs 23/30) — and 0.7 pp on the
knowledge suite. It ran with the dSpark draft at 262k on one slot (30 tok/s, 20 GB free) in
0.60× the ds4 wall time. The served IQ2_M card runs 2×524,288 context, a configuration this
campaign did not measure.

ᵈ DeepSeek IQ3_XXS ran without its dSpark draft at 262k context: 98 GB of weights plus
the 11 GB draft leave the host ~9 GB, and the driver fails contiguous allocations at
that margin (reboot on a 35k prompt). The draft changes speed, not answers.
ᵠ IQ2_M + dSpark (n-max 3), 262k on one slot; Unsloth's own table: IQ3_XXS 110 GB, 120 GB
with DSpark. Knowledge judged after the answer-key corrections in #34.
ʳ Opus 5 through `external/lib/claude_shim.py`; BFCL and tau2 use the shim's prompted tool
calling, so they are a lower bound. One GPQA case is refused by its safety filter.
ᵘ The tau2 user simulator is `workhorse` through LiteLLM, which falls back to `bigbrain` —
the gx10 model under test — so in 8–13 of each model's 40 simulations the model also played
the user (for Opus 5, DeepSeek did). Every `too_many_errors` zero is the simulator never
giving the correct user ID; both `infrastructure_error`s are an empty simulator message.
The second tau2 row drops those simulations.
ˡ Loop flags are the runner's automatic flags. GLM's two are LD10 (Opus 5 gets the same
one) and LD11, a false positive per its [verdict](results/glm5.3-flash-q2kxl-mtp-2x128k-gx10/verdict.md).
The IQ2_M loop pass ran with a 16,384-token reasoning budget and the others without, so
their empty-answer counts do not compare. GLM's ds4 seed-1 runs predate the stall
detector, and most of its core seed 1 ran without the reasoning budget.

## Hetzner hosted inference, December 2026 — the external suites

GLM-5.3 and GLM-5.3-Flash through Hetzner's inference API (`z-ai/glm-5.3`,
`z-ai/glm-5.3-flash`, both NVFP4), with the gx10 Q2 column from the table above as the
self-hosted reference. ds4 is `--mode measure` (temperature 1.0, top_p 1.0, min_p 0.05),
two seeds, `max_tokens` 65,536 — Hetzner's cap, with no reasoning budget. Evidence:
[GLM-5.3 verdict](results/hetzner-glm-5.3/verdict.md) ·
[Flash verdict](results/hetzner-glm-5.3-flash/verdict.md).

| | GLM-5.3 Hetzner | GLM-5.3-Flash Hetzner | GLM-5.3-Flash UD-Q2_K_XL gx10 |
|---|---|---|---|
| Knowledge (370) | 98.38% | 98.51% | **98.69%** |
| Knowledge Part B (code/IaC) | 70.0% | 65.0% | **73.3%** |
| GPQA Diamond | 87.5% | **89.6%** | 87.5% |
| SuperGPQA | 80.0% | 80.0% | **84.0%** |
| AIME 2025 | **100%** | 98.0% | 96.0% |
| Code review (COMPSEC) | **100%** | 94.1% | 97.1% |
| MMLU-Pro | 93.3% | 91.7% | **95.0%** |
| OlympiadBench | 50.0% | **60.0%** | **60.0%** |
| ds4 core, mean of 2 seeds | **91.3%** | 90.2% | 90.8% |
| ds4 hard, mean of 2 seeds | 86.0% | 87.0% | **88.0%** |
| Unstable cases (of 142) | 10 | **7** | 13 |
| BFCL (tool calling) | 80.7% | **84.6%** | 80.0% |
| tau2 airline avg reward / pass^2 ᵗ | **0.90** / 0.81 | 0.89 / **0.85** | 0.74 / 0.60 |
| Loop flags /12 | **1** | 2 | 2 |
| Tokens per correct answer (ds4) | 14,947 | 14,156 | 15,078 |

All three sit within one case per run on ds4, inside the 7–13 cases that change between
seeds, so ds4 does not rank them. **BFCL** is the one gap that held on a rerun: hosted
GLM-5.3 scored 80.7% with no request errors, against 84.6% for hosted Flash. Hetzner's
65,536-token cap still costs 2–5 ds4 cases per run (GPQA on core, OlympiadBench on hard)
that gx10 solves with 126,976 tokens and a reasoning budget, so the hosted ds4 numbers are
a slight lower bound.

**The first Hetzner ds4 round is superseded.** It ran `eval-tier gate` — temperature 0,
seed 0 — and GLM-5.3 looped in its reasoning until the cap: 28 forced answers on core,
18,500 repeated lines, 80.4%. Sampling cut that to 3–5 forced answers and 251–936
repeated lines. Gate mode is for "did this build change anything", not for ranking models.

ᵗ Hetzner tau2 used the other Hetzner model as the user simulator (the router key was
rejected), the gx10 column used `workhorse`; the rows do not compare across that line.

### Cost: Hetzner vs gx10

Hetzner list prices, per million tokens excluding VAT, as of 8 December 2026
([Hetzner](https://www.hetzner.com/ai/inference-api/)): GLM 5.3 €0.63 input / €0.158
cached / €2.52 output; GLM 5.3 Flash €0.10 / €0.025 / €0.40. No base fee.

gx10 running GLM-5.3-Flash Q2, measured on the four ds4 runs above: 4.05 M output tokens
in 53.4 h (21.1 tok/s) at 120 W is 6.4 kWh — 14 DKK at 2.2 DKK/kWh, or **3.48 DKK per
million output tokens** in electricity.

| Per million output tokens, Flash | DKK |
|---|---|
| gx10, electricity only | **3.48** |
| Hetzner, incl. 25% VAT | 3.73 |
| Hetzner, excl. VAT | 2.98 |
| Hetzner GLM-5.3 (full), incl. 25% VAT | 23.50 |

| The same four ds4 runs (core + hard, 2 seeds) | Output tokens | Wall time | Cost |
|---|---|---|---|
| gx10, Flash Q2 | 4.05 M | 53 h | 14 DKK electricity |
| Hetzner, Flash (retest) | 3.58 M | 5.0 h ᵖ | 11 DKK excl. VAT / 13 DKK incl. |
| Hetzner, GLM-5.3 (retest) | 3.80 M | 5.8 h ᵖ | 72 DKK excl. VAT / 90 DKK incl. |

ᵖ two suites ran in parallel on Hetzner.

Per token, Flash costs the same on either side; Hetzner decodes about 4× faster. Input is
under 2% of ds4's tokens, so input price barely matters here. Not
counted: gx10 depreciation (about 12.6 DKK per million tokens at 25,000 DKK over three
years running around the clock, far more than its electricity) and idle power. GLM-5.3
does not fit on one gx10, and on Hetzner it costs 6.3× Flash per token. EUR→DKK at 7.46.

### Agentic and narrow-delivery, all three

| | GLM-5.3 Hetzner | GLM-5.3-Flash Hetzner | GLM-5.3-Flash Q2 gx10 ᵇ |
|---|---|---|---|
| Agentic (30 tasks) | 90.7% | 88.7% | **92.0%** |
| Tier 1 / 2 / 3 | 97 / 89 / 86 | 98 / 84 / 84 | 98 / 92 / 86 |
| Without AG21/AG27 (harness defects) | 95.0% | 92.9% | **96.4%** |
| Narrow-delivery stories (65,536 tokens) | **5/9** | **5/9** | 4/9 |
| Narrow-delivery exec (8 valid of 13) | **8/8** | **8/8** | 7/8 |

One run each; 30 tasks and 9 stories cannot separate a 2–3 pp gap. gx10 left 3 of 9 stories
empty at the 65,536 cap (Hetzner Flash 2) and looped on `py-edgecase-fix`. NDE1/2/8/10/13
are invalid (the exec host lacks kustomize, kubeconform, promtool, sqlite3), and NDE9 is
confounded: a Hetzner Flash run installed helm on the exec host, after which the chart
renders instead of failing.

ᵇ gx10 build b12410 (upstream llama.cpp), not the b11036 turboquant build of the
knowledge run; same GGUF and chat template. Agentic and exec at 16,384 max tokens,
temperature 0.1; server reasoning budget 65,536.

### Blind A/B on the user's own tasks — GLM-5.3 vs GLM-5.3-Flash

The suites above are short, closed-answer tasks where both models sit near the ceiling.
To test the user's experience that GLM-5.3 is better, 19 real coding tasks were mined from
the user's own pi/omp sessions (devsetup, token-usage, homelab, flux-home, saga, hotlaps)
and replayed from the commit the accepted change was made against. Both models ran in
`pi -p` on Hetzner (`:high` → reasoning_effort max, 65,536 tokens), same prompt, isolated
clone, 60 min cap. Two Opus judges scored blind, A/B randomised per task.
[Report](results/blind-ab-glm53-vs-flash/REPORT.md).

| | GLM-5.3 | Flash |
|---|---|---|
| Preference, all 19 tasks ᵘ | **14 wins**, 1 tie | 4 wins |
| Sign test, wins vs losses | p = 0.031 | |
| Preference, 17 judge-agreed tasks | **13 wins**, 1 tie | 3 wins (p = 0.021) |
| Score delta (0–10), mean / median, 17 tasks | **+0.49 / +0.62** | |
| Automatic checks passed (all 19) | 24/36 | 25/36 |
| Cost, all 19 tasks | €37.81 | **€3.84** |
| Wall time, all 19 tasks | 5.8 h | **4.7 h** |

**GLM-5.3 is better on real work, by a small margin, at ~10× the cost.** The difference is
in judged quality — scope, completeness, design — not in pass/fail: the automatic checks
tie. Clearest wins: CI image-publish safety (+1.75), a Rust test race (+1.62), runner
monitoring (+1.12). Flash won a post-quantum analysis, a .NET upgrade and S103 (where
GLM-5.3 first answered without using its tools; rerun, still a narrow loss). One run per
task: the direction is significant, the size is not pinned down.

ᵘ D290 and D496 split the judges and were decided by the user, blind: D290 went to Flash,
D496 to GLM-5.3. User verdicts carry no 0–10 score, so the score delta covers 17 tasks.


## vLLM vs llama.cpp — same model, both engines

How each model serves on **vLLM (GX10)** versus its **llama.cpp** serving. The question
was *serving viability + delta*, not which model to pick. **Knowledge deltas are
judge-confounded** (vLLM runs judged Opus-4.8, the 4.6 metered key was dry; 4.8 judges
stricter → treat ties as ties). **Agentic** cross-engine numbers are **date-confounded**
where the llama.cpp run predates vLLM 0.23's unified tool parser — flagged inline.

| Model | Knowledge vLLM | Knowledge llama.cpp | Agentic vLLM | Agentic llama.cpp | Loop | Notes | Read |
|---|---|---|---|---|---|---|---|
| **Gemma 4 26B-A4B** | **98.24%** (BF16) | 98.56% (Q6_K) | **88.7%** | 58.0% ⚠ᵈ | 0/0 tie ✅ | knowledge **tie**; agentic date-confound | [verdict](results/gemma4-26b-bf16-vllm-gx10/VERDICT.md) |
| **Gemma 4 12B** | **97.07%** (BF16) | 97.95% BF16 · 92.1% Q8 · 89.9% Q4 | **77.3%** | 65.0% (Q4) ⚠ᵈ | 0/0 tie ✅ | quant ladder: BF16 ≫ Q8 ≫ Q4 (~5–7 pt); engine tie | [verdict](results/gemma4-12b-bf16-vllm-gx10/VERDICT.md) |
| **Gemma 4 31B** | **98.38%** (BF16) | 98.92% (Q6_K) | **88.0%** | — (no prior) | 0/0 tie ✅ | family-highest knowledge, tie; first 31B agentic. Dense → ~4 tok/s | [verdict](results/gemma4-31b-bf16-vllm-gx10/VERDICT.md) |
| **Gemma 4 E4B** (4B) | **96.08%** (BF16) | 96.67% (BF16) | 67.7% | **86.0%** ⚠ᵉ | 0/0 tie ✅ | knowledge tie; **agentic −18 pt on vLLM** (elastic/centroid-head arch) | [verdict](results/gemma4-e4b-bf16-vllm-gx10/VERDICT.md) |
| **Qwen3.5-122B-A10B** | **96.60%** (Int4) | 98.92% (Q5_K_M) | 83.3% | 87.7% | 0/0 tie ✅ | Int4 ~2 pt back (judge-confounded); Q5-GGUF can't load on vLLM | [verdict](results/qwen35-122b-int4-vllm-gx10/VERDICT.md) |
| **Qwen3.6-35B-A3B** | 98.65% (BF16) | ~97.4% (Q5 stock) | — | 80% (8/10) | 0/0 tie ✅ | BF16 vLLM = the model's knowledge ceiling | [run](results/qwen36-35b-a3b-BF16-262k-gx10/) |
| **Qwen3.6-27B** | 99.05% (BF16) | — *(vLLM-only)* | 100% (10/10) | — | — | dense 27B, not in the llama.cpp fleet | [run](results/qwen36-27b-bf16-gx10/) |
| **Mistral Medium 3.5** | **97.93%** (Int4) | — *(not a fleet model)* | not run | — | **2/24** ⚠️ | 128B dense **~3 tok/s → too slow** (also on 0.24); campaign's first loop spirals | [verdict](results/mistral-medium-3.5-awq-vllm-gx10/VERDICT.md) |
| **Granite 4.1 30B** | **96.40%** (BF16) | — *(not a fleet model)* | not run | — | 0/24 ✅ | hybrid Mamba/Transformer **~3.4 tok/s → too slow** (unchanged on 0.24) | [verdict](results/granite-4.1-30b-vllm-gx10/VERDICT.md) |
| **GLM-4.7-Flash 30B-A3B** ᵛ | **96.80%** (BF16) | — *(vLLM-only)* | **65.0%** ᵃ | — | not measured ⁿ | **0.24-only unblock** — MoE **~20 tok/s**, fast + strong | [verdict](results/glm-4.7-flash-vllm-gx10/VERDICT.md) |
| **Cohere North-Mini-Code 30B-A3B** ᵛ | 93.11% raw / ~96.6% ᶜ | — *(vLLM-only)* | **70.0%** ᵃ | — | not measured ⁿ | **0.24-only unblock** — MoE **~27 tok/s** coding model; loop caveat ᶜ | [verdict](results/north-mini-code-1.0-vllm-gx10/VERDICT.md) |

**Takeaway:** vLLM serves these models at **no knowledge cost** (26B/35B tie or beat
llama.cpp same-judge; only the 122B *must* use Int4 — Q5-GGUF won't load — and pays
~2 confounded pt for it).

**⚠ᵈ date-confound:** the Gemma-26B llama.cpp agentic (58.0%) is a 2026-06-17 run on an
older harness/parser; the +30 pt vLLM gap is mostly tooling-era, not BF16-vs-Q6_K. It
needs a same-day llama.cpp re-run to attribute.

**⚠ᵉ E4B agentic:** the one clear vLLM regression — 18 pt *lower* on vLLM than
llama.cpp, and not a date-confound (the llama.cpp run is older). E4B's
elastic/centroid-head arch serves knowledge fine on vLLM but its tool-calling degrades.
Prefer llama.cpp for E4B agentic.

### vLLM 0.23 vs 0.24 — which of the owner's candidates can serve at all
**ᵛ = the `v0.24.0-aarch64-cu129-ubuntu2404` image is required.**

| Model | Arch | vLLM 0.23 | vLLM 0.24 |
|---|---|---|---|
| Mistral Medium 3.5 128B | dense (multimodal) | ✅ w/ `--config-format hf --limit-mm-per-prompt {image:0}` but **~3 tok/s** | still ~3 tok/s (dense-bound) |
| Granite 4.1 30B | hybrid Mamba/Transformer | ✅ but **~3.4 tok/s** | **still ~3.4 tok/s** (0.24 doesn't fix the Mamba path) |
| Cohere North-Mini-Code 30B-A3B | MoE | ⛔ `cohere2_moe` loader `KeyError` | ✅ **unblocked, ~27 tok/s** |
| GLM-4.7-Flash 30B-A3B | `Glm4MoeLite` | ⛔ `AssertionError` at init | ✅ **unblocked, ~20 tok/s** |
| Mistral Small 4 119B | MoE (multimodal, NVFP4) | ⛔ NVFP4-MoE `c10::Error` at init | 🟡 **arch fixed** (loads past init) but the 66 GB NVFP4 checkpoint **OOMs during load** on 121 GB UMA — a capacity wall, not arch |
| Mistral Small 3.2 24B | dense (multimodal) | ⛔ tokenizer garble (unsloth HF repo) / no consolidated for mistral-format | not re-run (repo/format issue, not a vLLM-version issue) |

**Bottom line.** Prefer **fast MoE (3–4B active)** on this box: the Gemma and Qwen
families on either image, plus GLM-4.7-Flash and North-Mini-Code on 0.24. What 0.24 does
not fix is the **dense/Mamba speed wall** and the **capacity wall** for the biggest
quants — both knowledge-strong, both unservable here.

## Provenance notes

- **ˢ Gemma 4 31B 98.92%** — scored by a single Opus judge per chunk, not the two-judge
  mean(A,B) that produced 98.56% (26B) and 98.69% (GLM-5.3). All three runs landed on
  exactly 732/740. The three-way tie at the top holds either way, but this figure is
  from the older method.
- **ᴸ GLM-5.3-Flash loop** — 4 flags over 3 passes × 12 scenarios. Three are LD11 in
  every pass and are a **false positive**: LD11 requires carrying a cumulative table
  across five batches, so consecutive paragraphs must repeat the accumulated rows. The
  fourth (LD1, pass 3, paragraphs 8 and 12 share 93% bigrams) is unreviewed. No
  reasoning spirals, no task-expansion creep; it stops cleanly on LD4, LD9 and LD10.
- **ʳ GLM-5.3-Flash UD-Q4_K_XL across both GB10 boxes** — one model served over ggml
  RPC (gx10-59c7 head, gx10-1dd1 worker), one 262k slot, q8_0 KV. **One run**, not
  three, judged under the current two-judge method; the −0.31 pp gap to the Q2 mean is
  inside the single-run noise band. Loop: LD11 is the same false positive as ᴸ; LD2 is
  an **empty response at the runner's 600 s cap** — at 13 tok/s with a 16384 reasoning
  budget the cap measures decode speed, not stopping behaviour. Agentic and
  narrow-delivery were not run (their runners' fixed timeouts do the same).
- **ᵏ Inkling 2 Mini** — not judged on the knowledge suite. In the ds4-core gate it
  scored 73/92 against Gemma 4 26B's 71/92 on the same host and day, and on AI
  Regelkompas's Danish extraction it matched Gemma (precision 92 % / recall 96 %
  against 93 / 95) — while reasoning on every request, which Gemma did not, at five
  times the wait. Loop: no spirals; the flag is one empty response (LD7). One run each.
- **No Qwen build is scored under the current method.** Every Qwen directory —
  including the deployed fleet model `qwen36-35b-a3b-q5km-STOCK-2x128k-ai-infer2` — has
  responses but no `judge.json`, so **no head-to-head between the Qwen fleet and
  GLM-5.3-Flash exists**. The responses are on disk; the comparison costs one judging
  round, not another eval.
- **ᵍ Qwen3.6-35B-A3B** — knowledge 98.65% is the **GX10 vLLM BF16** run (runs 1–5);
  loop + agentic are from the llama.cpp BF16 runs. The **deployed fleet** serves
  `Q5_K_M stock` on llama.cpp, whose own deploy-eval scored ~97.4%. Treat 98.65% as the
  model's ceiling, not the fleet number.
- **ᶦ Qwen3.5-122B-A10B** — main-table knowledge (98.92%) is the Q5_K_M llama.cpp run;
  the **vLLM GPTQ-Int4** serving (2026-06-27) is judged **96.60%**. vLLM config:
  [vLLM cfg](configs/vllm-gx10-serving.md#-qwen35-122b-a10b-moe--gptq-int4-only-on-this-box).
- **ᵖ Gemma 4 31B loop** — a **partial** pass (9 scenarios) from the `q4km` build, not
  the `q6k` knowledge build. No agentic run exists.
- **ʰ Hermes4-14B** — 92.75% is the mean of three two-judge runs (92.43 / 92.43 /
  93.38). An earlier dashboard published run1's 92.43% and called runs 2–3 unjudged;
  all three carry a `judge.json`.
- **ˣ No artefact in this repo** — Qwen3.5-9B (responses only, never judged) and
  Qwen3.5-35B-A3B (responses in `_archive/qwen35-35b-a3b-q5km-2x262144-q4kv/`, never
  judged). Both numbers are pre-v2 single-judge figures carried forward; do not compare
  them tightly with anything above.
- **ᑫ Gemma 4 12B** — knowledge/agentic tested at **Q4** on ai-infer3; no Q4 serving
  profile exists (the fleet variant is Q8). 89.9% is the corrected 2-round re-judge and
  supersedes an earlier inflated 92.4%.
- **ᵛ GLM-4.7-Flash & North-Mini-Code** — 30B-A3B MoE reasoning models, **vLLM-only**
  (not fleet). Both were arch-blocked on vLLM 0.23 and unblocked on 0.24. Agentic is
  real 30-task tool use; GLM serves with the `glm47` parser on the stock image, Cohere
  needs `cohere_command4` with `cohere_melody` baked into a derived image (see
  [serving cfg](configs/vllm-gx10-serving.md)). Fast (~20 / ~27 tok/s) and ~96–97% on
  knowledge. Mid-pack: good mechanics, below the fleet's Qwen3.6-35B (89%).
- **ᵃ AG27 never ran.** In both the GLM-4.7-Flash and North-Mini-Code runs AG27 is
  recorded as `setup_failed` — the task never reached the model — yet it still
  contributes 0/10 to the published totals and counts among the 30 tasks. Excluding it:
  GLM **67.2%** (195/290), North-Mini-Code **72.4%** (210/290). The raw figures stay as
  the headline for comparability with the other 30-task runs; the corrected ones are
  the fairer read.
- **ⁿ GLM-4.7-Flash & North-Mini-Code loop — NOT MEASURED (withdrawn 2026-07-25).**
  Both previously showed "2/24 spirals". That figure was invalid: **all 24 generations
  per model are zero-byte** (`word_count: 0` throughout). The two `LD12-infinite-research`
  spiral flags were artifacts — LD12 is scored on the presence of a terminal phrase and
  an empty file trivially lacks it — and the other 22 empties counted as clean for the
  same vacuous reason. The run shows neither looping nor loop-resistance. See
  `loop-detection/results/{glm-4.7-flash,north-mini-code}/RUN-FAILED.md`. Re-running
  needs both models re-downloaded (purged from the GX10 at campaign close). This is the
  failure the `empty_response` flag now catches.
- **ᶜ North-Mini-Code knowledge** — **93.11% raw**; one of 3 runs lost an entire
  40-question chunk to an infinite reasoning loop (no answers → 0). Loop-excluded
  ≈ **96.6%**. That lost chunk — not the withdrawn loop run ⁿ — is the evidence for its
  loop-spiral tendency, and it is the model's real caveat: guard it with a step/token
  budget if it runs unattended.

## Reading a score straight from the data

```bash
# Knowledge, current method (merged two judges):
jq '{pct:.totals.percentage, score:"\(.totals.points)/\(.totals.max_points)"}' \
  results/<build>/run1/judge.json
# Knowledge, unmerged two judges (judge-A.json + judge-B.json) or per-chunk ratings:
jq -s 'map(to_entries[].value.points)|add as $p|{points:$p,max:(length*2),pct:($p/(length*2)*100)}' \
  results/<build>/run1/chunk*-ratings*.json
# Loop — flags per pass:
grep -h is_spiral loop-detection/results/<pass>/*-score.json | grep -c true
# Agentic — top-level percentage:
jq '{pct:.percentage, score:"\(.total_score)/\(.max_score)"}' agentic/results/<run>/agentic-*.json
```

`KNOWLEDGE-SUMMARY.md` or `judge-summary.md` in a run directory has the same numbers
already worked out, per chunk and per run.

---
*Closed cross-model verdicts (GX10 campaign, 31B-vs-26B, Q5_K_L-vs-Q6_K) are in
[`results/_archive/`](results/_archive/README.md). Why the method is what it is:
[`METHODOLOGY.md`](METHODOLOGY.md).*
