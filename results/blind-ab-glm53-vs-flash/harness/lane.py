#!/usr/bin/env python3
"""Single sequential verification lane.

- Candidate runs: once runs/<model>/final.json exists, capture the diff against the start
  commit (committed + uncommitted + untracked-not-ignored) and then run verify.py on the clone.
- Baseline (start commit) and reference (accepted commit) get their own clones and checks.
Candidates take priority so clones are verified soon after their run ends.
Usage: lane.py <task order...>
"""
import json, re, subprocess, sys, time, pathlib

H = pathlib.Path(__file__).resolve().parent
R = H.parent
TASKS = {t['id']: t for t in json.load(open(R / 'tasks.json'))['tasks']}
ORDER = sys.argv[1:] or list(TASKS)

def log(msg):
    with open(H / 'lane.log', 'a') as f: f.write(time.strftime('%H:%M:%S ') + msg + '\n')

def sh(cmd, cwd=None):
    return subprocess.run(cmd, cwd=cwd, shell=True, capture_output=True, text=True, errors='replace')

def capture(task, model):
    t = TASKS[task]; clone = f'/tmp/blindab/{task}/{model}'; out = R / task / 'runs' / model
    sh('git add -A -N', clone)
    (out / 'diff.patch').write_text(sh(f'git diff {t["start"]}', clone).stdout)
    (out / 'diffstat.txt').write_text(sh(f'git diff --stat {t["start"]}', clone).stdout)
    (out / 'git-log.txt').write_text(sh(f'git log --oneline {t["start"]}..HEAD', clone).stdout)
    (out / 'git-status.txt').write_text(sh('git status --porcelain', clone).stdout)
    final = json.loads((out / 'final.json').read_text())
    sess = out / f'attempt{final["scored_attempt"]}' / 'session.jsonl'
    text = sess.read_text(errors='replace') if sess.exists() else ''
    other = 'flash' if model == 'glm53' else 'glm53'
    contamination = sorted(set(re.findall(rf'/tmp/blindab/{task}/(?:{other}|baseline|reference)\b', text))
                           | set(re.findall(r'/home/lars/source/[A-Za-z0-9._-]+', text)))
    final['contamination_paths'] = contamination
    (out / 'final.json').write_text(json.dumps(final, indent=1))

def verify(task, label, repo):
    out = R / task / 'verify' / label
    subprocess.run([str(H / 'verify.py'), task, repo, str(out), TASKS[task]['start']], capture_output=True)
    log(f'verified {task} {label}: ' + json.dumps({k: v['pass'] for k, v in json.load(open(out / 'verify.json')).items()}))

def todo():
    for task in ORDER:
        for model in ('glm53', 'flash'):
            d = R / task / 'runs' / model
            if (d / 'final.json').exists() and not (R / task / 'verify' / model / 'verify.json').exists():
                return ('cand', task, model)
    for task in ORDER:
        for label in ('baseline', 'reference'):
            if not (R / task / 'verify' / label / 'verify.json').exists():
                return ('fixed', task, label)
    return None

while True:
    item = todo()
    if item is None:
        if all((R / t / 'verify' / m / 'verify.json').exists() for t in ORDER for m in ('glm53', 'flash')):
            log('lane done'); break
        time.sleep(60); continue
    kind, task, x = item
    try:
        if kind == 'cand':
            capture(task, x); verify(task, x, f'/tmp/blindab/{task}/{x}')
        else:
            t = TASKS[task]; clone = f'/tmp/blindab/{task}/{x}'
            sh(f'{H}/setup_clone.sh /home/lars/source/{t["repo"]} {t["start"] if x == "baseline" else t["ref"]} {clone}')
            verify(task, x, clone)
            sh(f'rm -rf {clone} {clone}.git')
    except Exception as e:
        log(f'ERROR {item}: {e!r}')
        (R / task / 'verify' / x).mkdir(parents=True, exist_ok=True)
        (R / task / 'verify' / x / 'verify.json').write_text(json.dumps({'_error': {'pass': None, 'summary': repr(e)}}))
