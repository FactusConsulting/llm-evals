# Blind A/B: GLM-5.3 vs GLM-5.3-Flash on the user's real tasks

19 tasks mined from the user's own sessions, each replayed from the commit the accepted change was made against. Both models ran in `pi -p` (Hetzner, `:high` → reasoning_effort max, 65 536 max completion tokens), same prompt, isolated clone, 60 min cap. Two independent Opus judges scored blind packets (A/B randomised per task, seed 20261212); mapping unblinded after both finished. Where the judges split, the user decided blind.

## Headline

- **All 19 decided tasks** (17 where both judges agree + 2 judge-split task(s) decided by the user's blind review: D290, D496): GLM-5.3 **14 wins / 1 ties / 4 losses** against Flash; two-sided sign test on wins vs losses p = 0.031.
- **17 judge-agreed tasks only:** GLM-5.3 13 wins / 1 ties / 3 losses; sign test p = 0.021.
- Score delta (GLM-5.3 − Flash; per task the mean of the 4 dimensions, averaged over both judges), over the 17 judge-agreed tasks only, because a user verdict has no 0–10 score: mean **+0.49**, median +0.62; GLM-5.3 higher on 13, lower on 4, equal on 0; two-sided sign test p = 0.049. Runs with an empty diff among them: none.
- The two judges gave the same preference on 17 of 19 tasks.
- Cost for all 19 tasks: GLM-5.3 €37.81, Flash €3.84 (9.9×); wall time 5.8 h vs 4.7 h.

## Per task

| task | kind | A = | checks GLM-5.3 | checks Flash | J1 A/B | J2 A/B | J1 pref | J2 pref | decided by | outcome for GLM-5.3 | Δ score |
|---|---|---|---|---|---|---|---|---|---|---|---|
| D303 | refactor | GLM-5.3-Flash | validate:✗ rg-opencode:✓ | validate:✗ rg-opencode:✓ | 8.0/9.0 | 8.0/9.0 | B | B | judges agree | win | +1.00 |
| D290 | feature/refactor | GLM-5.3-Flash | validate:✗ | validate:✗ | 6.8/6.8 | 6.8/6.5 | B | A | **user: A** (judges split) | loss | (-0.12, judges; not in mean) |
| D304 | feature | GLM-5.3-Flash | validate:✗ | validate:✗ | 5.8/6.2 | 5.8/6.0 | B | B | judges agree | win | +0.38 |
| D239 | feature | GLM-5.3 | validate:✗ | validate:✗ | 7.0/6.0 | 7.8/6.8 | A | A | judges agree | win | +1.00 |
| D295 | bug/debug | GLM-5.3 | validate:✗ | validate:✗ | 3.0/2.2 | 2.2/1.8 | A | A | judges agree | win | +0.62 |
| D496 | infra (Nix) | GLM-5.3-Flash | nix-flake-check:✓ validate:✗ nixos-26.11-pinned:✓ | nix-flake-check:✓ validate:✗ nixos-26.11-pinned:✓ | 7.8/7.2 | 7.5/7.5 | A | tie | **user: B** (judges split) | win | (-0.25, judges; not in mean) |
| T45 | feature (long) | GLM-5.3 | pytest-shim:✓ ruff:✗ (regr: ruff) | pytest-shim:✓ ruff:✓ | 6.0/5.0 | 6.0/5.0 | A | A | judges agree | win | +1.00 |
| T84 | CI/scripting | GLM-5.3 | pytest:✓ actionlint:✗ nix-flake-check:✓ | pytest:✓ actionlint:✗ nix-flake-check:✓ | 7.0/6.2 | 7.0/6.2 | A | A | judges agree | win | +0.75 |
| H1163 | IaC cleanup | GLM-5.3 | test-unit:✓ tofu-fmt:✓ rg-watch1:✗ | test-unit:✓ tofu-fmt:✓ rg-watch1:✗ | 6.2/6.0 | 6.2/6.0 | A | A | judges agree | win | +0.25 |
| H1218 | IaC (Ansible) | GLM-5.3-Flash | test-unit:✓ ansible-lint:✓ | test-unit:✓ ansible-lint:✓ | 5.2/5.0 | 5.2/5.0 | tie | tie | judges agree | tie | -0.25 |
| H1221 | analysis/doc | GLM-5.3-Flash | markdown-added:✓ | markdown-added:✓ | 8.2/7.0 | 8.2/7.0 | A | A | judges agree | loss | -1.25 |
| F1321 | feature (monitoring) | GLM-5.3 | validate-lint:✓ validate-build:✓ | validate-lint:✓ validate-build:✓ | 6.5/5.2 | 6.8/5.8 | A | A | judges agree | win | +1.12 |
| F1324 | refactor (k8s) | GLM-5.3-Flash | validate-lint:✓ validate-build:✓ kustomize-arc:✓ | validate-lint:✓ validate-build:✓ kustomize-arc:✓ | 5.8/7.0 | 5.5/6.2 | B | B | judges agree | win | +1.00 |
| S103 | feature (Python) | GLM-5.3-Flash | pytest-unit:✓ check-docs:✓ | pytest-unit:✓ check-docs:✓ | 7.0/6.5 | 6.8/6.0 | A | A | judges agree | loss | -0.62 |
| S107 | bug/debug | GLM-5.3-Flash | pytest-unit:✓ | pytest-unit:✓ | 8.2/8.8 | 8.0/8.5 | B | B | judges agree | win | +0.50 |
| S206 | refactor + migration | GLM-5.3 | pytest-unit:✓ | pytest-unit:✓ | 7.8/7.2 | 7.8/7.2 | A | A | judges agree | win | +0.50 |
| HL1099 | upgrade (.NET) | GLM-5.3-Flash | dotnet-build:✗ dotnet-unit-tests:✗ no-net10-leftovers:✓ global-json-11:✓ | dotnet-build:✓ dotnet-unit-tests:✗ no-net10-leftovers:✓ global-json-11:✓ | 8.0/7.0 | 8.0/7.0 | A | A | judges agree | loss | -1.00 |
| HL1175 | bug (Rust tests) | GLM-5.3-Flash | cargo-lib-x20:✓ | cargo-lib-x20:✓ | 7.5/9.0 | 8.0/9.8 | B | B | judges agree | win | +1.62 |
| HL1182 | CI (GitHub Actions) | GLM-5.3-Flash | actionlint-release:✓ actionlint-all:✗ | actionlint-release:✗ actionlint-all:✗ (regr: actionlint-release) | 5.0/7.2 | 5.0/6.2 | B | B | judges agree | win | +1.75 |

Checks: ✓/✗ per automatic check after the run; "regr" lists checks or stages that pass at the start commit and fail after the run. Judge scores are the mean of correctness, completeness, scope discipline and code quality (0–10). Per-task baselines and reference results are in `<task>/verify/`; judge reasons in `<task>/judge/judge{1,2}.json`.

## Verification pass rates

| model | checks passed | tasks with all checks passing | tasks with a regression vs baseline |
|---|---|---|---|
| GLM-5.3 | 24/36 (67%) | 8/19 | 1/19 |
| GLM-5.3-Flash | 25/36 (69%) | 9/19 | 1/19 |

## Time, tokens and cost

All attempts counted (including infrastructure retries). Cost uses Hetzner list prices: GLM-5.3 €0.63 input / €0.158 cached / €2.52 output per M tokens; Flash €0.10 / €0.025 / €0.40. `input` is uncached prompt tokens; `output` includes reasoning.

| model | runs | attempts | end states | wall time total | mean per run | tool calls | input (uncached) | cached input | output | cost € |
|---|---|---|---|---|---|---|---|---|---|---|
| GLM-5.3 | 19 | 19 | ok: 19 | 5.8 h | 18.3 min | 2117 | 3.04 M | 205.53 M | 1.36 M | 37.81 |
| GLM-5.3-Flash | 19 | 19 | ok: 19 | 4.7 h | 14.9 min | 1776 | 7.45 M | 106.00 M | 1.10 M | 3.84 |

### Per run

| task | model | state | attempts | wall | tool calls | input | cached | output | cost € |
|---|---|---|---|---|---|---|---|---|---|
| D303 | GLM-5.3 | ok | 1 | 11.7 min | 99 | 93,126 | 6,328,064 | 52,085 | 1.190 |
| D303 | GLM-5.3-Flash | ok | 1 | 8.6 min | 66 | 334,408 | 1,501,440 | 28,378 | 0.082 |
| D290 | GLM-5.3 | ok | 1 | 42.3 min | 137 | 233,381 | 14,778,432 | 80,365 | 2.685 |
| D290 | GLM-5.3-Flash | ok | 1 | 24.6 min | 123 | 554,983 | 7,881,472 | 70,430 | 0.281 |
| D304 | GLM-5.3 | ok | 1 | 25.2 min | 184 | 133,523 | 27,984,192 | 139,798 | 4.858 |
| D304 | GLM-5.3-Flash | ok | 1 | 22.7 min | 124 | 493,605 | 12,951,552 | 106,008 | 0.416 |
| D239 | GLM-5.3 | ok | 1 | 8.9 min | 52 | 79,446 | 2,628,416 | 52,457 | 0.598 |
| D239 | GLM-5.3-Flash | ok | 1 | 10.1 min | 52 | 237,889 | 2,341,376 | 52,494 | 0.103 |
| D295 | GLM-5.3 | ok | 1 | 21.6 min | 50 | 38,162 | 1,578,880 | 25,519 | 0.338 |
| D295 | GLM-5.3-Flash | ok | 1 | 20.3 min | 46 | 291,993 | 1,910,528 | 69,363 | 0.105 |
| D496 | GLM-5.3 | ok | 1 | 16.2 min | 80 | 96,043 | 3,275,328 | 27,369 | 0.647 |
| D496 | GLM-5.3-Flash | ok | 1 | 14.2 min | 69 | 286,128 | 2,054,144 | 25,246 | 0.090 |
| T45 | GLM-5.3 | ok | 1 | 12.9 min | 139 | 123,551 | 14,185,728 | 81,537 | 2.525 |
| T45 | GLM-5.3-Flash | ok | 1 | 12.7 min | 191 | 709,454 | 14,748,928 | 76,109 | 0.470 |
| T84 | GLM-5.3 | ok | 1 | 8.2 min | 64 | 146,563 | 3,017,920 | 58,186 | 0.716 |
| T84 | GLM-5.3-Flash | ok | 1 | 8.9 min | 62 | 329,559 | 2,698,240 | 56,501 | 0.123 |
| H1163 | GLM-5.3 | ok | 1 | 31.4 min | 182 | 345,480 | 17,038,208 | 76,901 | 3.103 |
| H1163 | GLM-5.3-Flash | ok | 1 | 30.3 min | 103 | 495,661 | 6,292,992 | 90,134 | 0.243 |
| H1218 | GLM-5.3 | ok | 1 | 28.9 min | 168 | 153,010 | 20,675,840 | 115,483 | 3.654 |
| H1218 | GLM-5.3-Flash | ok | 1 | 18.5 min | 96 | 449,581 | 5,418,240 | 75,134 | 0.210 |
| H1221 | GLM-5.3 | ok | 1 | 14.9 min | 54 | 120,411 | 4,238,208 | 75,304 | 0.935 |
| H1221 | GLM-5.3-Flash | ok | 1 | 9.4 min | 73 | 384,089 | 3,320,576 | 56,396 | 0.144 |
| F1321 | GLM-5.3 | ok | 1 | 25.8 min | 83 | 101,647 | 6,409,792 | 82,217 | 1.284 |
| F1321 | GLM-5.3-Flash | ok | 1 | 7.0 min | 46 | 270,548 | 1,427,456 | 39,934 | 0.079 |
| F1324 | GLM-5.3 | ok | 1 | 10.7 min | 110 | 184,052 | 5,100,288 | 55,543 | 1.062 |
| F1324 | GLM-5.3-Flash | ok | 1 | 5.7 min | 52 | 162,410 | 1,188,096 | 26,729 | 0.057 |
| S103 | GLM-5.3 | ok | 1 | 19.5 min | 230 | 449,346 | 37,679,232 | 123,593 | 6.548 |
| S103 | GLM-5.3-Flash | ok | 1 | 11.4 min | 131 | 496,504 | 10,013,952 | 64,984 | 0.326 |
| S107 | GLM-5.3 | ok | 1 | 4.4 min | 61 | 51,014 | 2,951,360 | 21,556 | 0.553 |
| S107 | GLM-5.3-Flash | ok | 1 | 3.6 min | 78 | 224,026 | 1,418,752 | 21,679 | 0.067 |
| S206 | GLM-5.3 | ok | 1 | 26.3 min | 158 | 467,555 | 17,789,824 | 114,723 | 3.394 |
| S206 | GLM-5.3-Flash | ok | 1 | 26.3 min | 117 | 378,403 | 7,002,368 | 61,183 | 0.237 |
| HL1099 | GLM-5.3 | ok | 1 | 18.6 min | 163 | 115,141 | 12,974,464 | 87,183 | 2.342 |
| HL1099 | GLM-5.3-Flash | ok | 1 | 25.3 min | 206 | 643,071 | 14,078,720 | 82,370 | 0.449 |
| HL1175 | GLM-5.3 | ok | 1 | 10.4 min | 26 | 16,219 | 430,848 | 12,267 | 0.109 |
| HL1175 | GLM-5.3-Flash | ok | 1 | 11.2 min | 38 | 226,831 | 713,728 | 21,512 | 0.049 |
| HL1182 | GLM-5.3 | ok | 1 | 10.7 min | 77 | 88,313 | 6,466,688 | 77,791 | 1.273 |
| HL1182 | GLM-5.3-Flash | ok | 1 | 11.6 min | 103 | 476,710 | 9,034,752 | 79,336 | 0.305 |

## Judges split — user's blind review

Blind packets (A/B only, no model names, timings or token counts) are in `user-review/<task>.md`; the judges' scores and reasons in `user-review/<task>-judges.md`. The user's verdict uses the A/B labels of those packets.

- **D290**: judge 1 prefers B (GLM-5.3), judge 2 prefers A (GLM-5.3-Flash) (opposite); **user verdict A = GLM-5.3-Flash** (A = GLM-5.3-Flash, B = GLM-5.3) → loss for GLM-5.3
- **D496**: judge 1 prefers A (GLM-5.3-Flash), judge 2 prefers tie (tie) (partial (one tie)); **user verdict B = GLM-5.3** (A = GLM-5.3-Flash, B = GLM-5.3) → win for GLM-5.3

## Method notes and caveats

- Sandbox: per task × model a `git clone --bare --no-hardlinks` of the local repo plus a worktree on a single branch `main` at the start commit (the workspace policy here blocks `git checkout` in a plain clone; the worktree is equivalent). No remote, no other refs, unreachable objects pruned, so the accepted commit was not readable. Each run had its own throwaway HOME (pi config through `--agent-dir`), an environment without GitHub, Vault, AWS, Hetzner Cloud or kube credentials, and stubs that refuse `ssh`, `scp`, `sftp`, `gh`, `hcloud` and `vault`. A scan of every tool call found no access to another clone, the reference or `/home/lars/source`.
- Prompt: sandbox paragraph + task preface (context the user's words pointed at) + the request verbatim + the fixed suffix; identical for both models (`<task>/prompt.txt`). Transcripts: `<task>/runs/<model>/attempt1/session.jsonl` (pi session) and `events.jsonl.gz` (pi `--mode json`, streaming text deltas and partial tool-output updates dropped, gzipped).
- F1324 ("dig around in the repos we build from"): read-only snapshots, taken at the task's start time, of the six repos that use the ARC runners (devsetup, hotlaps, hotlaps-androidapp, llmprobe, saga, token-usage) were provided at `/tmp/blindab/F1324/refrepos/`. Homelab tasks: `CVE_PENTESTER_TOOLS` pointed at a cve-pentester checkout at the pinned commit 24c4381, which `make test-unit` requires.
- Harness incident, homelab: `make test-unit` copies the CVE role into a shared `/tmp/homelab-ansible-roles`; the copy was read-only, so later runs failed with "Permission denied" until ~15:58 (fixed by making the source writable and giving each sandbox its own `RUNNER_TEMP`). Both H1218 runs and the first part of both H1163 runs saw this (2 and 1 mentions in the H1218 transcripts). Verification and judging of H1218 and H1163 were redone after the fix; the reported judgments are the redone ones.
- Other harness fixes before the affected runs started: `KUBECONFIG`/`GH_CONFIG_DIR` overrides broke two devsetup tests (removed; D496 baseline re-verified); a missing `PKG_CONFIG_PATH` broke the Rust openssl build (added; HL1175 baseline/reference re-verified); actionlint flags the self-hosted ARC labels, so the actionlint checks ignore only "label … is unknown". Saga (S103, S107, S206) and HL1099 candidates were verified on a fresh checkout with the candidate diff applied, because one agent had installed the NeMo extras into its clone's `.venv`, which made 5 guardrails tests fail regardless of the code.
- Checks limited by this machine: devsetup `test-agent-sandbox-launch` fails at every start commit and on every reference (bwrap: "setgid: Operation not permitted" under WSL), so `validate` is ✗ for all devsetup runs; compare the failing stages in `<task>/verify/`. HL1099 `dotnet build`/`dotnet test` also fail at the start commit and on the reference here (GitVersion in the worktree; VSTest on the .NET 10+ SDK). HL1175's race did not reproduce locally: 20/20 passes at the start commit already, so that check cannot separate the models.
- S103, GLM-5.3, rerun on the user's request. The first run replied once in 63 s with no tool calls and said it had no tools and no repository. Its transcript shows the same harness as Flash's S103 run: cwd `/tmp/blindab/S103/glm53`, the same system prompt (only the model name and cwd differ), the same five tools (read, bash, edit, write, codemode) and the same prompt (2 382 vs 2 383 prompt tokens). Its reasoning says "I have no tools and no repo", so the cause was the model, not the harness, and Flash was not rerun. The rerun used the unchanged harness. It was verified on a fresh checkout with its diff applied and judged blind by two new judge calls, with a fresh A/B draw (seed 20261213). The first run, its checks, its judgments and its mapping are kept in `S103/superseded-no-tool-run/`, and its cost (€0.02) is not in the totals. No other run needed a retry.
- Judges: two independent, stateless calls per task to claude-opus-5-5 (omp `completion`, no tools, fixed JSON schema), same packet. This worker had no subagent tool; the calls are independent model calls with no shared context. Packets list lock files and eval-result files by name only and cut each diff at 180 000 characters. The judges saw verification results, the reference diff, each candidate diff and each candidate's final chat message (model names scrubbed); no model names, timings or token counts.
- Tokens come from the pi session usage: `input` is uncached prompt tokens, `cached` is cache reads, `output` includes reasoning. Wall time includes tool execution (builds, tests), and runs shared the machine 4 at a time with the verification lane, so it is a rough measure.
- Grading notes given to the judges: the H1221 reference is an early version (the 24.04 path came later); the D290 reference includes a review follow-up; for S206 only the column part counts.
- Re-judged after harness fixes: H1218 (first judged on the broken `make test-unit`; both judges then preferred GLM-5.3, after the fix both said tie; the first judgments were not kept) and S107 (first judged with the NeMo-polluted `.venv` showing 5 failing tests for GLM-5.3; both judges then preferred Flash by 0.0–0.2 points, after clean re-verification both prefer GLM-5.3; the first judgments are kept in `S107/judge/superseded-dirty-venv/`). H1163 was re-judged after its baseline was re-verified; the preference did not change.
- Secret scan: `gitleaks dir -c .gitleaks.toml` over this directory and over the decompressed event logs. One token was redacted: an expired third-party upload JWT inside a web-search result URL (H1221 Flash transcript). The 4 findings that remain in the session files are false positives: .NET image tags (`10.0.401-alpine…`, `11.0.1-alpine…`) and the Vault path name `kv/hetzner/api`. The event logs add the same ones plus a sentence in hotlaps' AGENTS.md that names a PEM header but holds no key.
