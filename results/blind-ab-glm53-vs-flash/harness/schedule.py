#!/usr/bin/env python3
"""Run every task x model through run_agent.sh, 4 at a time.

Retries a run only when it ended on a provider/infrastructure error (HTTP 5xx, connection,
rate limit), never on bad output. Each attempt is kept; the last one is the scored run.
Usage: schedule.py [task-id ...]
"""
import json, re, subprocess, sys, threading, time, pathlib
from concurrent.futures import ThreadPoolExecutor

H = pathlib.Path(__file__).resolve().parent
R = H.parent
TASKS = [t['id'] for t in json.load(open(R / 'tasks.json'))['tasks']]
INFRA = re.compile(r'\b5\d\d\b|429|rate.?limit|overloaded|ECONN|ETIMEDOUT|socket|fetch failed|network|gateway|upstream|provider', re.I)
MAX_ATTEMPTS = 3
lock = threading.Lock()

def log(msg):
    with lock:
        with open(R / 'harness' / 'schedule.log', 'a') as f:
            f.write(time.strftime('%H:%M:%S ') + msg + '\n')

def job(task, model):
    for attempt in range(1, MAX_ATTEMPTS + 1):
        log(f'start {task} {model} attempt{attempt}')
        subprocess.run([str(H / 'run_agent.sh'), task, model, str(attempt)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        mpath = R / task / 'runs' / model / f'attempt{attempt}' / 'meta.json'
        meta = json.loads(mpath.read_text()) if mpath.exists() else {'state': 'no_meta'}
        errs = ' '.join(meta.get('error_messages') or [])
        stderr = (mpath.parent / 'stderr.txt').read_text(errors='replace')[-4000:] if (mpath.parent / 'stderr.txt').exists() else ''
        infra = meta['state'] in ('provider_error', 'setup_failed', 'no_meta') or (
            meta['state'].startswith('exit_') and meta.get('assistant_turns', 0) == 0)
        infra = infra and (meta['state'] == 'setup_failed' or bool(INFRA.search(errs + ' ' + stderr)) or meta.get('assistant_turns', 0) == 0)
        log(f'end {task} {model} attempt{attempt} state={meta["state"]} wall={meta.get("wall_s")} infra_retry={infra and attempt < MAX_ATTEMPTS}')
        final = {'scored_attempt': attempt, 'attempts': attempt}
        if not (infra and attempt < MAX_ATTEMPTS):
            json.dump(final, open(R / task / 'runs' / model / 'final.json', 'w'))
            return
        time.sleep(30)

if __name__ == '__main__':
    tasks = sys.argv[1:] or TASKS
    jobs = [(t, m) for t in tasks for m in ('glm53', 'flash')]
    with ThreadPoolExecutor(4) as ex:
        for f in [ex.submit(job, t, m) for t, m in jobs]:
            f.result()
    log('all done')
