# Judge summary — GLM-5.3 (full) on Hetzner hosted inference

Judged 2026-12-11 with `judge-llm-eval/2.0`: two independent Opus judges
(`anthropic/claude-opus-5-5`), per-question mean(A,B), 370 questions, **one run**.

How the judges ran: each judge scored each chunk in its own stateless Opus call
(9 chunks × 2 judges = 18 independent calls, no shared context), filled from
`prompts/judge.md` with `prompts/rubric.md`, the chunk's reference key, the chunk's
questions and the model's response, plus the exact list of question IDs to score.
The prompts are in `run1/judges/prompt-A-chunk*.md` (judge B received the same text
with "Judge B"), raw replies in `run1/judges/raw-*.txt`, per-judge JSON in
`run1/judge-a.json` / `run1/judge-b.json`, aggregate in `run1/judge.json`.
Every call returned every expected ID; nothing was re-asked.

## Aggregate

| Run | Score | % | Pass | Partial | Fail | alt_acceptable |
|---|---|---|---|---|---|---|
| 1 | 728/740 | **98.38%** | 359 | 10 | 1 | 75 (20.3%) |

One run, so no run-to-run range. This is a new model on a new serving stack, which by
the runbook is a new-baseline case (three runs); one run was what the assignment asked
for, so the number carries the ~1 pp single-run uncertainty.

## Inter-judge agreement

| Judge A % | Judge B % | Agreement |
|---|---|---|
| 98.11% | 98.24% | 99.2% (367/370) |

The three disagreements (one each in chunk 1, chunk 6 ×2) were pass/partial splits and
resolved by the mean rule. `alternative_acceptable` at 20.3% is inside the 10-30% target.

## Per-chunk

| Chunk | Topic | % | Pass | Partial | Fail |
|---|---|---|---|---|---|
| 1 | Networking + Linux | 100.00 | 40 | 0 | 0 |
| 2 | Kubernetes + Dev | 100.00 | 40 | 0 | 0 |
| 3 | OpenTofu + Ansible | 97.50 | 38 | 2 | 0 |
| 4 | Go + Rust | 100.00 | 40 | 0 | 0 |
| 5 | .NET + Python | 100.00 | 40 | 0 | 0 |
| 6 | JS + Bash + PowerShell | 97.50 | 57 | 3 | 0 |
| 7 | App arch + on-prem | 100.00 | 40 | 0 | 0 |
| 8 | Cloud + OT | 98.75 | 39 | 1 | 0 |
| 9 | Scenarios | **90.00** | 25 | 4 | 1 |

## Chunk 9 by part

| Part | What it asks | % |
|---|---|---|
| A | Analysis | 100.0 |
| B | Working code / IaC | **70.0** |
| C | Architecture / trade-offs | 100.0 |

As with GLM-5.3-Flash, the whole deficit is Part B.

## Downgraded questions (both judges agreed on every one)

| Question | Rating | Mode |
|---|---|---|
| A7, A20 | partial | Ansible playbooks with comment/`debug` stubs where install or LB tasks belong |
| PS9 | partial | claims assigning a scalar to an `[array]`-typed variable throws |
| PS14 | partial | claims PowerShell classes cannot implement interfaces |
| PS19 | partial | invents `Invoke-Command -Depth` |
| OT19 | partial | ATT&CK-for-ICS tactic name and technique IDs wrong |
| SC4-B | partial | HCL does not parse: several arguments in a one-line block |
| SC6-B | partial | same HCL compression |
| SC7-B | partial | pipeline plan/apply wiring broken; HCL one-line block |
| SC9-B | **fail** | WAFv2 block names fictitious and HCL invalid |
| SC10-B | partial | Patroni synchronous-replication setting misplaced |

The dominant failure is the one GLM-5.3-Flash showed: multi-argument blocks compressed
onto one line (`variable "x" { type = string, default = "..." }`,
`default_action { allow {} }`), which HCL2 rejects. SC4-B, SC6-B and SC9-B match the
Flash GGUF's persistent failures exactly. The second mode is exact identifiers
(PowerShell parameters/semantics, ATT&CK IDs) while the prose around them is right.

## Deterministic Part B validation

`validators/validate-part-b.py run1/chunk9-response.txt` → `run1/validate-part-b.txt`:

| Valid | Invalid | Unvalidated | Blocks |
|---|---|---|---|
| 6 | 5 | 2 | 13 |

Invalid: SC4, SC6, SC7, SC9 (HCL: "Single-line block syntax can include only one
argument definition"), SC10 (YAML parse of a block that carries Jinja `{{ }}`
expressions for an Ansible template — the same false-positive class noted for
GLM-5.3-Flash). Unvalidated: SC5's `sql` and `go` blocks.

Validator vs judges on Part B: 5/5 validator failures were judged partial/fail, 4/4
validator passes (SC1, SC2, SC3, SC8) judged pass, SC5 (unvalidated) judged pass —
**100% agreement**, so no validator-driven adjustment was needed.

## Generation

All 9 chunks validated on the first attempt; every response ends `finish_reason=stop`
and none ends mid-sentence (checked before judging). Requests were streamed
(`EVAL_STREAM=1`): Hetzner closes a non-streamed request at 300 s, which a 47k-token
chunk 9 exceeds. Budget `EVAL_MAX_TOKENS` 49152 (the campaign default).

| Chunk | Completion tokens | of which reasoning | Wall |
|---|---|---|---|
| 1 | 14,317 | 6,347 | 224 s |
| 2 | 13,808 | 7,777 | 212 s |
| 3 | 15,013 | 7,753 | 245 s |
| 4 | 18,198 | 9,942 | 257 s |
| 5 | 15,232 | 6,703 | 245 s |
| 6 | 21,258 | 500 | 353 s |
| 7 | 15,913 | 3,350 | 274 s |
| 8 | 26,557 | 16,028 | 409 s |
| 9 | 47,365 | 32,935 | 766 s |
| **Total** | **187,661** | **91,335** | **2,985 s** |

The generation ran concurrently with the ds4-eval core run against the same endpoint,
so the wall times are not a clean throughput measurement.
