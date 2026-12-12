#!/usr/bin/env python3
"""Unblind judge outputs and write REPORT.md + summary.json (run after both judges finish)."""
import json, math, pathlib, statistics

H = pathlib.Path(__file__).resolve().parent
R = H.parent
D = json.load(open(R / 'tasks.json'))
MAP = json.load(open(R / 'mapping.json'))
PRICE = {'glm53': (0.63, 0.158, 2.52), 'flash': (0.10, 0.025, 0.40)}  # EUR per M: input, cached input, output
NAME = {'glm53': 'GLM-5.3', 'flash': 'GLM-5.3-Flash'}
DIMS = ('correctness', 'completeness', 'scope', 'quality')

def load(p):
    return json.loads(p.read_text()) if p.exists() else None

def cost(model, u):
    pi, pc, po = PRICE[model]
    return (u['input'] * pi + u['cacheRead'] * pc + u['output'] * po) / 1e6

def checks(task, label):
    v = load(R / task / 'verify' / label / 'verify.json') or {}
    return {k: x for k, x in v.items() if x.get('pass') is not None}

def regressions(task, model):
    base, cand = checks(task, 'baseline'), checks(task, model)
    reg, new = [], []
    for c, r in cand.items():
        b = base.get(c)
        if b is None: continue
        if b['pass'] and not r['pass']: reg.append(c)
        if not b['pass'] and r['pass']: new.append(c)
        bi, ci = b.get('items') or {}, r.get('items') or {}
        for k, val in ci.items():
            if val is False and bi.get(k) is not False:
                reg.append(f'{c}:{k}')
    return sorted(set(reg)), new

def sign_test(wins, losses):
    n = wins + losses
    if n == 0: return 1.0
    k = min(wins, losses)
    p = sum(math.comb(n, i) for i in range(0, k + 1)) / 2 ** n
    return min(1.0, 2 * p)

def main():
    rows, deltas, outcome, disagree = [], [], {'win': 0, 'tie': 0, 'loss': 0}, []
    usage = {m: dict(wall=0, input=0, cacheRead=0, output=0, tools=0, cost=0.0, runs=0, attempts=0, states={}) for m in PRICE}
    vstat = {m: dict(checks=0, passed=0, tasks_all_pass=0, tasks_with_checks=0, tasks_regressed=0) for m in PRICE}
    summary = {}
    for t in D['tasks']:
        task = t['id']; amap = MAP['mapping'][task]; inv = {v: k for k, v in amap.items()}
        js = [load(R / task / 'judge' / f'judge{i}.json') for i in (1, 2)]
        per = {}
        for m in PRICE:
            fin = load(R / task / 'runs' / m / 'final.json') or {}
            meta = load(R / task / 'runs' / m / f'attempt{fin.get("scored_attempt", 1)}' / 'meta.json') or {}
            for a in range(1, fin.get('attempts', 0) + 1):
                ma = load(R / task / 'runs' / m / f'attempt{a}' / 'meta.json') or {}
                u = ma.get('usage') or {}
                if u:
                    for k in ('input', 'cacheRead', 'output'): usage[m][k] += u.get(k, 0)
                    usage[m]['cost'] += cost(m, {k: u.get(k, 0) for k in ('input', 'cacheRead', 'output')})
                usage[m]['wall'] += ma.get('wall_s', 0); usage[m]['tools'] += ma.get('tool_calls', 0); usage[m]['attempts'] += 1
            usage[m]['runs'] += 1
            usage[m]['states'][meta.get('state', 'missing')] = usage[m]['states'].get(meta.get('state', 'missing'), 0) + 1
            ch = checks(task, m); reg, new = regressions(task, m)
            if ch:
                vstat[m]['tasks_with_checks'] += 1
                vstat[m]['checks'] += len(ch); vstat[m]['passed'] += sum(1 for x in ch.values() if x['pass'])
                vstat[m]['tasks_all_pass'] += all(x['pass'] for x in ch.values())
                vstat[m]['tasks_regressed'] += bool(reg)
            scores = []
            for j in js:
                if j: scores.append(statistics.mean(j[inv[m]][d] for d in DIMS))
            per[m] = dict(label=inv[m], state=meta.get('state'), wall_s=meta.get('wall_s'), tool_calls=meta.get('tool_calls'),
                          usage=meta.get('usage'), attempts=fin.get('attempts'), contamination=fin.get('contamination_paths', []),
                          checks={k: x['pass'] for k, x in ch.items()}, regressions=reg, newly_passing=new,
                          judge_scores=scores, judge_mean=statistics.mean(scores) if scores else None)
        prefs = [j['preference'] if j else None for j in js]
        unbl = [('tie' if p == 'tie' else amap[p]) if p else None for p in prefs]
        net = sum(1 if u == 'glm53' else -1 if u == 'flash' else 0 for u in unbl if u)
        res = 'win' if net > 0 else 'loss' if net < 0 else 'tie'
        agree = prefs[0] == prefs[1]
        if all(prefs) and not agree:
            disagree.append((task, prefs, 'opposite' if 'tie' not in prefs else 'partial (one tie)'))
        d = (per['glm53']['judge_mean'] - per['flash']['judge_mean']) if per['glm53']['judge_mean'] is not None and per['flash']['judge_mean'] is not None else None
        s = dict(mapping=amap, prefs=prefs, unblinded=unbl, judges_result=res, result=res, decided_by='judges (agree)' if agree else 'judges (split)',
                 agree=agree, delta=d, per=per)
        if task in USER_VERDICTS and not agree:
            uv = USER_VERDICTS[task]; um = 'tie' if uv == 'tie' else amap[uv]
            s.update(user_verdict=uv, user_verdict_model=um, decided_by='user blind review (judges split)',
                     result='win' if um == 'glm53' else 'loss' if um == 'flash' else 'tie')
        summary[task] = s
        rows.append((t, amap, per, prefs, unbl, s['result'], agree, d))
    # Judge-split tasks go to the user for blind review. Until the user decides one, REPORT.md
    # must not reveal its A/B mapping. Score deltas cover only judge-agreed tasks: a user
    # verdict has no 0-10 score.
    pending = {x[0] for x in disagree if x[0] not in USER_VERDICTS}
    user_decided = sorted(x[0] for x in disagree if x[0] in USER_VERDICTS)
    agreed = [task for task, s in summary.items() if s['agree'] and all(s['prefs'])]
    def tally(tasks):
        o = {'win': 0, 'tie': 0, 'loss': 0}
        for task in tasks: o[summary[task]['result']] += 1
        return o
    outcome = tally(agreed)
    decided = agreed + user_decided
    outcome_dec = tally(decided)
    p_pref = sign_test(outcome['win'], outcome['loss']); p_dec = sign_test(outcome_dec['win'], outcome_dec['loss'])
    deltas = [summary[task]['delta'] for task in agreed if summary[task]['delta'] is not None]
    w = sum(1 for x in deltas if x > 0); l = sum(1 for x in deltas if x < 0)
    p_delta = sign_test(w, l)
    json.dump(dict(judge_agreed_tasks=dict(n=len(agreed), outcome=outcome, sign_test_pref=p_pref, deltas=deltas,
                                           mean_delta=statistics.mean(deltas) if deltas else None, median_delta=statistics.median(deltas) if deltas else None,
                                           sign_test_delta=dict(pos=w, neg=l, p=p_delta)),
                   decided_tasks=dict(n=len(decided), outcome=outcome_dec, sign_test_pref=p_dec,
                                      note='judge-agreed tasks plus judge-split tasks decided by the user\'s blind review; score deltas exist only for judge-agreed tasks'),
                   user_decided=user_decided, user_verdicts=USER_VERDICTS, pending_user_review=sorted(pending),
                   usage=usage, verification=vstat, tasks=summary), open(R / 'summary.json', 'w'), indent=1)

    fmtc = lambda c: ' '.join(f'{k}:{"✓" if v else "✗"}' for k, v in c.items()) or '—'
    noop = [task for task in agreed if any(not (R / task / 'runs' / m / 'diff.patch').read_text().strip() for m in PRICE)]
    agree_n = sum(1 for s in summary.values() if s['agree'])
    L = ['# Blind A/B: GLM-5.3 vs GLM-5.3-Flash on the user\'s real tasks', '',
         f'19 tasks mined from the user\'s own sessions, each replayed from the commit the accepted change was made against. Both models ran in `pi -p` (Hetzner, `:high` → reasoning_effort max, 65 536 max completion tokens), same prompt, isolated clone, 60 min cap. Two independent Opus judges scored blind packets (A/B randomised per task, seed {MAP["seed"]}); mapping unblinded after both finished. Where the judges split, the user decided blind.', '',
         '## Headline', '']
    if pending:
        L += [f'{len(pending)} judge-split task(s) ({", ".join(sorted(pending))}) still wait for the user\'s blind review and are masked; open `summary.json` and `mapping.json` only after the review.', '']
    L += [f'- **All {len(decided)} decided tasks** ({len(agreed)} where both judges agree + {len(user_decided)} judge-split task(s) decided by the user\'s blind review: {", ".join(user_decided) or "none"}): GLM-5.3 **{outcome_dec["win"]} wins / {outcome_dec["tie"]} ties / {outcome_dec["loss"]} losses** against Flash; two-sided sign test on wins vs losses p = {p_dec:.3f}.',
          f'- **{len(agreed)} judge-agreed tasks only:** GLM-5.3 {outcome["win"]} wins / {outcome["tie"]} ties / {outcome["loss"]} losses; sign test p = {p_pref:.3f}.',
          f'- Score delta (GLM-5.3 − Flash; per task the mean of the 4 dimensions, averaged over both judges), over the {len(deltas)} judge-agreed tasks only, because a user verdict has no 0–10 score: mean **{statistics.mean(deltas):+.2f}**, median {statistics.median(deltas):+.2f}; GLM-5.3 higher on {w}, lower on {l}, equal on {len(deltas) - w - l}; two-sided sign test p = {p_delta:.3f}. Runs with an empty diff among them: {", ".join(noop) or "none"}.' if deltas else '- no judge scores',
          f'- The two judges gave the same preference on {agree_n} of {len(summary)} tasks.',
          f'- Cost for all 19 tasks: GLM-5.3 €{usage["glm53"]["cost"]:.2f}, Flash €{usage["flash"]["cost"]:.2f} ({usage["glm53"]["cost"] / max(usage["flash"]["cost"], 1e-9):.1f}×); wall time {usage["glm53"]["wall"] / 3600:.1f} h vs {usage["flash"]["wall"] / 3600:.1f} h.', '']
    L += ['## Per task', '',
          '| task | kind | A = | checks GLM-5.3 | checks Flash | J1 A/B | J2 A/B | J1 pref | J2 pref | decided by | outcome for GLM-5.3 | Δ score |',
          '|---|---|---|---|---|---|---|---|---|---|---|---|']
    for t, amap, per, prefs, unbl, res, agree, d in rows:
        task = t['id']; js = [load(R / task / 'judge' / f'judge{i}.json') for i in (1, 2)]
        if task in pending:
            L.append(f'| {task} | {t["kind"]} | hidden | see packet | see packet | — | — | {prefs[0]} | {prefs[1]} | judges split | pending user review | — |')
            continue
        sc = lambda j: f'{statistics.mean(j["A"][x] for x in DIMS):.1f}/{statistics.mean(j["B"][x] for x in DIMS):.1f}' if j else '—'
        def ck(m):
            s = fmtc(per[m]['checks'])
            if per[m]['regressions']: s += ' (regr: ' + ', '.join(per[m]['regressions'][:4]) + ')'
            return s
        if agree:
            by, ds = 'judges agree', (f'{d:+.2f}' if d is not None else '—')
        else:
            by = f'**user: {summary[task]["user_verdict"]}** (judges split)'
            ds = f'({d:+.2f}, judges; not in mean)' if d is not None else '—'
        L.append(f'| {task} | {t["kind"]} | {NAME[amap["A"]]} | {ck("glm53")} | {ck("flash")} | {sc(js[0])} | {sc(js[1])} | {prefs[0]} | {prefs[1]} | {by} | {res} | {ds} |')
    L += ['', 'Checks: ✓/✗ per automatic check after the run; "regr" lists checks or stages that pass at the start commit and fail after the run. Judge scores are the mean of correctness, completeness, scope discipline and code quality (0–10). Per-task baselines and reference results are in `<task>/verify/`; judge reasons in `<task>/judge/judge{1,2}.json`.', '']
    L += ['## Verification pass rates', '', '| model | checks passed | tasks with all checks passing | tasks with a regression vs baseline |', '|---|---|---|---|']
    for m in PRICE:
        v = vstat[m]
        L.append(f'| {NAME[m]} | {v["passed"]}/{v["checks"]} ({100 * v["passed"] / max(1, v["checks"]):.0f}%) | {v["tasks_all_pass"]}/{v["tasks_with_checks"]} | {v["tasks_regressed"]}/{v["tasks_with_checks"]} |')
    L += ['', '## Time, tokens and cost', '', 'All attempts counted (including infrastructure retries). Cost uses Hetzner list prices: GLM-5.3 €0.63 input / €0.158 cached / €2.52 output per M tokens; Flash €0.10 / €0.025 / €0.40. `input` is uncached prompt tokens; `output` includes reasoning.', '',
          '| model | runs | attempts | end states | wall time total | mean per run | tool calls | input (uncached) | cached input | output | cost € |', '|---|---|---|---|---|---|---|---|---|---|---|']
    for m in PRICE:
        u = usage[m]
        L.append(f'| {NAME[m]} | {u["runs"]} | {u["attempts"]} | {", ".join(f"{k}: {v}" for k, v in u["states"].items())} | {u["wall"] / 3600:.1f} h | {u["wall"] / max(1, u["runs"]) / 60:.1f} min | {u["tools"]} | {u["input"] / 1e6:.2f} M | {u["cacheRead"] / 1e6:.2f} M | {u["output"] / 1e6:.2f} M | {u["cost"]:.2f} |')
    L += ['', '### Per run', '', '| task | model | state | attempts | wall | tool calls | input | cached | output | cost € |', '|---|---|---|---|---|---|---|---|---|---|']
    for t, amap, per, *_ in rows:
        for m in PRICE:
            x = per[m]; u = x['usage'] or {}
            c = cost(m, {k: u.get(k, 0) for k in ('input', 'cacheRead', 'output')}) if u else 0
            L.append(f'| {t["id"]} | {NAME[m]} | {x["state"]} | {x["attempts"]} | {(x["wall_s"] or 0) / 60:.1f} min | {x["tool_calls"]} | {u.get("input", 0):,} | {u.get("cacheRead", 0):,} | {u.get("output", 0):,} | {c:.3f} |')
    L += ['', '## Judges split — user\'s blind review', '']
    if disagree:
        L.append('Blind packets (A/B only, no model names, timings or token counts) are in `user-review/<task>.md`; the judges\' scores and reasons in `user-review/<task>-judges.md`. The user\'s verdict uses the A/B labels of those packets.')
        L.append('')
        (R / 'user-review').mkdir(exist_ok=True)
        for task, prefs, kind in disagree:
            s = summary[task]
            if task in pending:
                L.append(f'- **{task}**: judge 1 prefers {prefs[0]}, judge 2 prefers {prefs[1]} ({kind}); pending the user\'s review')
            else:
                who = lambda p: 'tie' if p == 'tie' else NAME[s['mapping'][p]]
                L.append(f'- **{task}**: judge 1 prefers {prefs[0]} ({who(prefs[0])}), judge 2 prefers {prefs[1]} ({who(prefs[1])}) ({kind}); '
                         f'**user verdict {s["user_verdict"]} = {who(s["user_verdict"])}** (A = {NAME[s["mapping"]["A"]]}, B = {NAME[s["mapping"]["B"]]}) → {s["result"]} for GLM-5.3')
            packet = (R / task / 'judge' / 'packet.md').read_text()
            head = (f'# Blind review: {task}\n\nThe two judges disagree on this task. Read the request, the acceptance notes, the verification table, '
                    'the reference and both candidates, then record A, B or tie with a short reason. A and B are the two models in a fixed, '
                    'randomised order; the mapping is in `../mapping.json`.\n\n---\n\n')
            (R / 'user-review' / f'{task}.md').write_text(head + packet)
            jt = [f'# Judges on {task} (read after your own review)\n']
            for i in (1, 2):
                j = load(R / task / 'judge' / f'judge{i}.json')
                jt.append(f'\n## Judge {i}: prefers {j["preference"]}\n\nA: {j["A"]}\n\nB: {j["B"]}\n\n{j["reason"]}\n')
            (R / 'user-review' / f'{task}-judges.md').write_text(''.join(jt))
    else:
        L.append('None.')
    L += ['', '## Method notes and caveats', ''] + [f'- {x}' for x in CAVEATS]
    (R / 'REPORT.md').write_text('\n'.join(L) + '\n')
    print('\n'.join(L[:16]))
    return disagree

# The user's blind verdicts on judge-split tasks, in the A/B labels of user-review/<task>.md.
USER_VERDICTS = {'D290': 'A', 'D496': 'B'}

CAVEATS = [
    'Sandbox: per task × model a `git clone --bare --no-hardlinks` of the local repo plus a worktree on a single branch `main` at the start commit (the workspace policy here blocks `git checkout` in a plain clone; the worktree is equivalent). No remote, no other refs, unreachable objects pruned, so the accepted commit was not readable. Each run had its own throwaway HOME (pi config through `--agent-dir`), an environment without GitHub, Vault, AWS, Hetzner Cloud or kube credentials, and stubs that refuse `ssh`, `scp`, `sftp`, `gh`, `hcloud` and `vault`. A scan of every tool call found no access to another clone, the reference or `/home/lars/source`.',
    'Prompt: sandbox paragraph + task preface (context the user\'s words pointed at) + the request verbatim + the fixed suffix; identical for both models (`<task>/prompt.txt`). Transcripts: `<task>/runs/<model>/attempt1/session.jsonl` (pi session) and `events.jsonl.gz` (pi `--mode json`, streaming text deltas and partial tool-output updates dropped, gzipped).',
    'F1324 ("dig around in the repos we build from"): read-only snapshots, taken at the task\'s start time, of the six repos that use the ARC runners (devsetup, hotlaps, hotlaps-androidapp, llmprobe, saga, token-usage) were provided at `/tmp/blindab/F1324/refrepos/`. Homelab tasks: `CVE_PENTESTER_TOOLS` pointed at a cve-pentester checkout at the pinned commit 24c4381, which `make test-unit` requires.',
    'Harness incident, homelab: `make test-unit` copies the CVE role into a shared `/tmp/homelab-ansible-roles`; the copy was read-only, so later runs failed with "Permission denied" until ~15:58 (fixed by making the source writable and giving each sandbox its own `RUNNER_TEMP`). Both H1218 runs and the first part of both H1163 runs saw this (2 and 1 mentions in the H1218 transcripts). Verification and judging of H1218 and H1163 were redone after the fix; the reported judgments are the redone ones.',
    'Other harness fixes before the affected runs started: `KUBECONFIG`/`GH_CONFIG_DIR` overrides broke two devsetup tests (removed; D496 baseline re-verified); a missing `PKG_CONFIG_PATH` broke the Rust openssl build (added; HL1175 baseline/reference re-verified); actionlint flags the self-hosted ARC labels, so the actionlint checks ignore only "label … is unknown". Saga (S103, S107, S206) and HL1099 candidates were verified on a fresh checkout with the candidate diff applied, because one agent had installed the NeMo extras into its clone\'s `.venv`, which made 5 guardrails tests fail regardless of the code.',
    'Checks limited by this machine: devsetup `test-agent-sandbox-launch` fails at every start commit and on every reference (bwrap: "setgid: Operation not permitted" under WSL), so `validate` is ✗ for all devsetup runs; compare the failing stages in `<task>/verify/`. HL1099 `dotnet build`/`dotnet test` also fail at the start commit and on the reference here (GitVersion in the worktree; VSTest on the .NET 10+ SDK). HL1175\'s race did not reproduce locally: 20/20 passes at the start commit already, so that check cannot separate the models.',
    'S103, GLM-5.3, rerun on the user\'s request. The first run replied once in 63 s with no tool calls and said it had no tools and no repository. Its transcript shows the same harness as Flash\'s S103 run: cwd `/tmp/blindab/S103/glm53`, the same system prompt (only the model name and cwd differ), the same five tools (read, bash, edit, write, codemode) and the same prompt (2 382 vs 2 383 prompt tokens). Its reasoning says "I have no tools and no repo", so the cause was the model, not the harness, and Flash was not rerun. The rerun used the unchanged harness. It was verified on a fresh checkout with its diff applied and judged blind by two new judge calls, with a fresh A/B draw (seed 20261213). The first run, its checks, its judgments and its mapping are kept in `S103/superseded-no-tool-run/`, and its cost (€0.02) is not in the totals. No other run needed a retry.',
    'Judges: two independent, stateless calls per task to claude-opus-5-5 (omp `completion`, no tools, fixed JSON schema), same packet. This worker had no subagent tool; the calls are independent model calls with no shared context. Packets list lock files and eval-result files by name only and cut each diff at 180 000 characters. The judges saw verification results, the reference diff, each candidate diff and each candidate\'s final chat message (model names scrubbed); no model names, timings or token counts.',
    'Tokens come from the pi session usage: `input` is uncached prompt tokens, `cached` is cache reads, `output` includes reasoning. Wall time includes tool execution (builds, tests), and runs shared the machine 4 at a time with the verification lane, so it is a rough measure.',
    'Grading notes given to the judges: the H1221 reference is an early version (the 24.04 path came later); the D290 reference includes a review follow-up; for S206 only the column part counts.',
    'Re-judged after harness fixes: H1218 (first judged on the broken `make test-unit`; both judges then preferred GLM-5.3, after the fix both said tie; the first judgments were not kept) and S107 (first judged with the NeMo-polluted `.venv` showing 5 failing tests for GLM-5.3; both judges then preferred Flash by 0.0–0.2 points, after clean re-verification both prefer GLM-5.3; the first judgments are kept in `S107/judge/superseded-dirty-venv/`). H1163 was re-judged after its baseline was re-verified; the preference did not change.',
    'Secret scan: `gitleaks dir -c .gitleaks.toml` over this directory and over the decompressed event logs. One token was redacted: an expired third-party upload JWT inside a web-search result URL (H1221 Flash transcript). The 4 findings that remain in the session files are false positives: .NET image tags (`10.0.401-alpine…`, `11.0.1-alpine…`) and the Vault path name `kv/hetzner/api`. The event logs add the same ones plus a sentence in hotlaps\' AGENTS.md that names a PEM header but holds no key.',
]

if __name__ == '__main__':
    main()
