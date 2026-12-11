# Judge summary — GLM-5.3-Flash on Hetzner's hosted inference API

Judged 2026-12-11 with `judge-llm-eval/2.0`: two independent Opus judges (Opus 5.5,
each its own Claude Code CLI session, `claude -p --model opus`, no shared context),
per-question mean(A,B), 370 questions. **One run** — the model already has a three-run
baseline (`glm5.3-flash-q2kxl-mtp-2x128k-gx10`, 98.69 %, range 0.13 pp); what changed is
the serving: Hetzner's hosted API (vLLM-style responses, served id `zai-org/GLM-5.3-Flash`,
weight precision not published) instead of a UD-Q2_K_XL GGUF on llama.cpp.

## Aggregate

| Run | Score | % | Pass | Partial | Fail | alt_acceptable |
|---|---|---|---|---|---|---|
| 1 | 729/740 | **98.51 %** | 359 | 11 | 0 | 47 (12.7 %) |

## Inter-judge agreement

| Judge A | Judge B | Agreement |
|---|---|---|
| 98.38 % (728/740) | 98.24 % (727/740) | 99.19 % (367/370) |

Three disagreements, all pass-vs-partial, all resolved to **pass** by mean(A,B):

- **R17** — A docked the Rust 2015 path-resolution rule in the edition sub-part; B passed it.
- **PS3** — B docked a non-existent `Select-Object -AsHashtable` parameter; A passed it.
- **PS19** — B docked the stated CLIXML serialization depth; A passed it.

Per-judge variance from the mean: A −0.13 pp, B −0.27 pp. `alternative_acceptable`:
A 37 (10 %), B 21 (5.7 %); B said it first had 12 and widened it after reading the
< 5 % warning in `judge.md` — flags only, no points changed. Both judges independently
doubted the reference on PS9 (`$null[0]`) and followed it.

## Per-chunk (%)

| Chunk | Topic | Hetzner run1 | Q2 gx10 three-run mean |
|---|---|---|---|
| 1 | Networking + Linux | 100.0 | 100.00 |
| 2 | Kubernetes + Dev | 100.0 | 99.17 |
| 3 | OpenTofu + Ansible | 97.5 | 99.17 |
| 4 | Go + Rust | 100.0 | 100.00 |
| 5 | .NET + Python | 100.0 | 99.17 |
| 6 | JS + Bash + PowerShell | 99.2 | 99.17 |
| 7 | App arch + on-prem | 100.0 | 99.58 |
| 8 | Cloud + OT | 98.8 | 98.75 |
| 9 | Scenarios | **88.3** | 91.11 |

## Chunk 9 by part

| Part | What it asks | Hetzner run1 | Q2 mean |
|---|---|---|---|
| A | Analysis | 100.0 | 100.0 |
| B | Working code / IaC | **65.0** | 73.3 |
| C | Architecture / trade-offs | 100.0 | 100.0 |

The whole deficit is Part B again: 7 of 10 Part B answers are partial. Analysis and
architecture are perfect.

## Failure modes

All eleven partials, both judges agreeing on every one:

| Mode | Questions |
|---|---|
| Code that does not parse: HCL with several arguments or nested blocks on one line (semicolons/commas) | SC4-B, SC6-B, SC9-B |
| Code that does not parse/compile for another reason | SC5-B (Go import block with commas), SC7-B (invalid GitLab CI YAML; one plan applied to all three environments) |
| Code that parses but is wrong | SC3-B (off-by-one slice breaks the digest comparison; ECR auth would crash), SC6-B (SG dependency cycle, missing RDS endpoint), SC2-B (wrong Route53 import-ID format / attribute names) |
| Placeholder or fictitious construct | A17 (`...` placeholder, non-existent `community.general.dns_record`), JS18 (`extends` comparison written in syntax that does not exist) |
| Semantics inverted | A14 (`when` on `import_tasks` vs `include_tasks` swapped) |
| Wrong exact identifiers | OT19 (ATT&CK for ICS technique-to-tactic mappings and IDs) |

The two modes that defined the self-hosted verdicts — one-line HCL compression and wrong
exact identifiers — are both here. They are model behaviour, not a quantisation artefact:
the hosted weights produce them too.

## Deterministic Part B validation

`validators/validate-part-b.py` on run1 chunk 9 (`run1/validate-part-b.txt`):
12 blocks, **5 valid, 5 invalid, 2 unvalidated** (SC5's `sql`/`go`, no parser).

| Scenario | Validator | Judges |
|---|---|---|
| SC4, SC6, SC9 (HCL) | invalid | partial — agree |
| SC7 (YAML) | invalid | partial — agree |
| SC10 (YAML) | second block invalid | pass — **validator false positive**: the block is the Jinja template `patroni.yml.j2` (`scope: {{ patroni_scope }}`), read as raw YAML. Checked by hand. |
| SC1, SC2, SC3, SC8 | valid | SC2-B, SC3-B partial on semantics, not syntax |

Validator agreement with judges on Part B: 9/10 scenarios; the one difference is the
template false positive. Judge A saw the validator output (it was in `run1/` when the
judges ran) and says so; B did not cite it.

## Comparison with the self-hosted runs

| | Q2 gx10 (llama.cpp) | Q4 2×GB10 (llama.cpp RPC) | **Hetzner hosted** |
|---|---|---|---|
| Knowledge | 98.69 % (mean of 3) | 98.38 % (1 run) | **98.51 %** (1 run) |
| Part B | 73.3 % | 75.0 % | 65.0 % |
| Agreement | 97.8–98.7 % | 99.2 % | 99.2 % |
| alt_acceptable | 27–33 % | 15.1 % | 12.7 % |

−0.18 pp against the Q2 mean, inside the < 1 pp single-run noise band. Part B's −8 pp is
one or two scenarios (each Part B is 10 % of the sub-scale); it does not show that the
hosted model writes worse code. The suite is saturated here: it confirms the hosted
endpoint serves the same model at the same level and cannot rank it against the GGUFs.
