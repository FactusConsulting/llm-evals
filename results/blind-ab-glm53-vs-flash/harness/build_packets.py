#!/usr/bin/env python3
"""Build one blind judge packet per task: <task>/judge/packet.md.

A/B assignment per task comes from random.Random(SEED) over the tasks in tasks.json order;
it is written to mapping.json (root and per task), never into the packet. Packets carry the
request, acceptance notes, verification results, the reference diff and both candidate diffs
plus each candidate's final chat message, with no model names, timings or token counts.
"""
import json, random, re, subprocess, pathlib, fnmatch

SEED = 20261212
# S103 GLM-5.3 was rerun on the user's request (first run made no tool calls); its new
# packet gets a fresh A/B draw. The first S103 mapping is kept in S103/superseded-no-tool-run/.
RESEED = {'S103': 20261213}
H = pathlib.Path(__file__).resolve().parent
R = H.parent
D = json.load(open(R / 'tasks.json'))
MAX_DIFF = 180_000
SKIP_INLINE = ['*flake.lock', '*uv.lock', '*.lock', '*package-lock.json', '*pnpm-lock.yaml', '*/results/*', '*.min.js']
MODEL_WORDS = re.compile(r'glm[-_ ]?5(\.3)?([-_ ]?flash)?|z-ai/[\w.-]+|hetzner glm[\w .-]*', re.I)

def split_diff(diff):
    files, cur = [], None
    for line in diff.splitlines(keepends=True):
        if line.startswith('diff --git '):
            cur = [line]; files.append(cur)
        elif cur is not None:
            cur.append(line)
    return [''.join(f) for f in files]

def render_diff(diff):
    kept, skipped = [], []
    for f in split_diff(diff):
        m = re.match(r'diff --git a/(\S+) b/(\S+)', f)
        path = m.group(2) if m else '?'
        if any(fnmatch.fnmatch(path, p) or fnmatch.fnmatch('/' + path, p) for p in SKIP_INLINE):
            adds = sum(1 for l in f.splitlines() if l.startswith('+') and not l.startswith('+++'))
            dels = sum(1 for l in f.splitlines() if l.startswith('-') and not l.startswith('---'))
            skipped.append(f'{path} (+{adds}/-{dels}, generated/lock file, not shown)')
        else:
            kept.append(f)
    body = ''.join(kept)
    note = ''
    if len(body) > MAX_DIFF:
        note = f'\n[diff truncated: showing the first {MAX_DIFF} of {len(body)} characters]\n'
        body = body[:MAX_DIFF]
    out = '```diff\n' + (body or '(no changes)\n') + '```\n' + note
    if skipped:
        out += '\nNot shown inline: ' + '; '.join(skipped) + '\n'
    return out

def final_text(task, model):
    final = json.loads((R / task / 'runs' / model / 'final.json').read_text())
    sess = R / task / 'runs' / model / f'attempt{final["scored_attempt"]}' / 'session.jsonl'
    last = ''
    for line in sess.read_text(errors='replace').splitlines() if sess.exists() else []:
        try: e = json.loads(line)
        except Exception: continue
        m = e.get('message') if e.get('type') == 'message' else None
        if m and m.get('role') == 'assistant':
            t = ''.join(c.get('text', '') for c in m.get('content', []) if isinstance(c, dict) and c.get('type') == 'text').strip()
            if t: last = t
    return MODEL_WORDS.sub('[model]', last)[:20000] or '(no final message)'

def verify_table(task, amap):
    cols = [('start commit (baseline)', 'baseline'), ('accepted change (reference)', 'reference'), ('A', amap['A']), ('B', amap['B'])]
    data = {}
    for title, label in cols:
        p = R / task / 'verify' / label / 'verify.json'
        data[title] = json.loads(p.read_text()) if p.exists() else {}
    checks = list(dict.fromkeys(k for v in data.values() for k in v))
    fmt = lambda r: '—' if not r else ('n/a' if r.get('pass') is None else ('PASS' if r['pass'] else 'FAIL')) + (f" ({r.get('summary')})" if r.get('summary') else '')
    lines = ['| check | ' + ' | '.join(t for t, _ in cols) + ' |', '|---' * (len(cols) + 1) + '|']
    for c in checks:
        lines.append(f'| {c} | ' + ' | '.join(fmt(data[t].get(c)) for t, _ in cols) + ' |')
    base = data[cols[0][0]]
    extra = []
    for t in ('A', 'B'):
        for c in checks:
            bi = (base.get(c) or {}).get('items', {}) or {}
            ci = (data[t].get(c) or {}).get('items', {}) or {}
            if c in base and base[c].get('items') is not None and data[t].get(c):
                kind_pytest = all(v is False for v in list(bi.values()) + list(ci.values()))
                if kind_pytest:
                    newf = sorted(set(ci) - set(bi)); fixed = sorted(set(bi) - set(ci))
                else:
                    newf = sorted(k for k, v in ci.items() if v is False and bi.get(k) is not False)
                    fixed = sorted(k for k, v in ci.items() if v is True and bi.get(k) is False)
                if newf: extra.append(f'- {t}, {c}: newly failing vs baseline: ' + ', '.join(newf[:40]))
                if fixed: extra.append(f'- {t}, {c}: newly passing vs baseline: ' + ', '.join(fixed[:40]))
            files = (data[t].get(c) or {}).get('files')
            if files: extra.append(f'- {t}, {c}: ' + ', '.join(files[:30]))
            r = data[t].get(c) or {}
            if r.get('pass') is False and not r.get('items') and not files:
                log = R / task / 'verify' / amap[t] / f'{c}.log'
                if log.exists():
                    tail = [l for l in log.read_text(errors='replace').splitlines() if l.strip() and l.strip() != '--- stderr ---'][-15:]
                    extra.append(f'- {t}, {c} failed; last lines of its output:\n```text\n' + '\n'.join(tail)[-1500:] + '\n```')
    return '\n'.join(lines) + ('\n\nDetails:\n' + '\n'.join(extra) if extra else '') + '\n'

def main():
    rng = random.Random(SEED)
    mapping = {}
    for t in D['tasks']:
        a = rng.choice(['glm53', 'flash'])
        if t['id'] in RESEED:  # rerun tasks get a fresh draw from their own seed
            a = random.Random(RESEED[t['id']]).choice(['glm53', 'flash'])
        mapping[t['id']] = {'A': a, 'B': 'flash' if a == 'glm53' else 'glm53'}
    json.dump({'seed': SEED, 'method': 'random.Random(seed).choice over tasks in tasks.json order', 'reseeded': RESEED,
               'reseed_method': 'random.Random(reseed).choice for that task alone', 'mapping': mapping},
              open(R / 'mapping.json', 'w'), indent=1)
    for t in D['tasks']:
        task, amap = t['id'], mapping[t['id']]
        if not all((R / task / 'runs' / m / 'diff.patch').exists() for m in ('glm53', 'flash')):
            continue
        json.dump(amap, open(R / task / 'mapping.json', 'w'))
        src = f'/home/lars/source/{t["repo"]}'
        ref = subprocess.run(['git', '-C', src, 'diff', t['start'], t['ref']], capture_output=True, text=True, errors='replace').stdout
        (R / task / 'reference.diff').write_text(ref)
        prompt = (R / task / 'prompt.txt').read_text()
        p = [f'# Task {task} ({t["repo"]}, {t["kind"]})\n',
             '## What the agent was asked (identical prompt for both candidates)\n', '```text\n' + prompt + '```\n',
             '## Acceptance notes from the task author\n', t['criterion'] + '\n']
        if t.get('judge_note'): p.append('\nNote: ' + t['judge_note'] + '\n')
        p += ['\n## Automatic verification\n', 'Checks run after each attempt, in the same environment. Score changes relative to the start commit; a check that also fails at the start commit and on the accepted change says little.\n\n',
              verify_table(task, amap),
              '\n## Reference: what the user accepted — one valid solution, not a contract\n', render_diff(ref)]
        for lab in ('A', 'B'):
            m = amap[lab]
            diff = (R / task / 'runs' / m / 'diff.patch').read_text(errors='replace')
            p += [f'\n## Candidate {lab}: final message to the user\n', '```text\n' + final_text(task, m) + '\n```\n',
                  f'\n## Candidate {lab}: diff against the start commit (committed and uncommitted)\n', render_diff(diff)]
        (R / task / 'judge').mkdir(exist_ok=True)
        (R / task / 'judge' / 'packet.md').write_text(''.join(p))
        print(task, len(''.join(p)))

if __name__ == '__main__':
    main()
