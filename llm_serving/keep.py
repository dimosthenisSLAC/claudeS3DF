"""python keep.py <muse|qwen> <most jobs>: one manager per model (on iana, one short look a minute). Reads the list of fileq.py again every time, so the order can be changed at any time.
Frees what ended jobs had claimed, puts the files behind the first open one on hold, keeps jobs in the queue while there is work, pushes each complete file once ('pushed <name>')."""
import math, os, subprocess, sys, time
import farm, fileq
W, N = sys.argv[1], int(sys.argv[2])
B = '/sdf/group/ssrl/dsokaras/llm'
KEY, JOB = dict(muse=('muse-glimmer-1.5-medium', 'muse-q'), qwen=('qwen3.8-27b-medium', 'qwen-q'))[W]
done, mine, bad = set(), [], 0


def run(c, **e):
    return subprocess.run(c, capture_output=True, text=True, env=dict(os.environ, **e))


def say(*a):
    print(time.strftime('%d %T'), *a, flush=True)


def submit(own):
    if W == 'muse':
        c = ['sbatch', '--parsable', '--qos', 'preemptable', '-x', 'sdfada008', '-t', '1:30:00', '-J', JOB, 'serve_ask.sbatch', '@queue', 'muse', '64']
        r = run(c, MAXTOK='128000', CTX='163840', SBATCH_ACCOUNT='lcls:xpplx4919')
    else:
        r = run(['sbatch', '--parsable', '-J', JOB, 'serve_qwen38_l40s.sbatch', KEY, '@queue'], **({} if own else dict(SBATCH_ACCOUNT='lcls:xpplx4919')))
    say('submitted', r.stdout.strip(), r.stderr.strip()[:200])
    if r.stdout.strip():
        mine.append(r.stdout.strip())


while True:
    try:
        first, free = None, 0
        for n in fileq.names(KEY):
            if n in done:
                continue
            run([sys.executable, 'farm.py', 'release', n, KEY])
            f, held, todo = fileq.state(n, KEY)
            if not todo:
                r = run(['flock', os.path.expanduser('~/.push_exchange.lock'), './push.sh', n, KEY], XZ='1')
                if r.returncode == 0:
                    done.add(n)
                    say('pushed', n, '|', ' '.join(r.stdout.split('\n')[-2:]).strip()[:200])
                else:
                    say('push failed', n, (r.stdout + r.stderr)[-400:])
                continue
            free += f + len(held)
            if first and f:
                say('on hold', n, run([sys.executable, 'hold.py', n, KEY]).stdout.strip())
            if not first and (f or held):
                first = n
        q = run(['squeue', '-h', '-u', os.environ['USER'], '-n', JOB, '-o', '%i %a'])
        if q.returncode == 0 and not q.stderr.strip():
            J = [l.split() for l in q.stdout.splitlines()]
            if free and len(J) < min(N, math.ceil(free / 50)):
                s = run(['sacct', '-nX', '-j', ','.join(mine[-20:]), '-o', 'jobid,state%20']).stdout if mine else ''
                bad = sum(x in s for x in ('FAILED', 'OUT_OF_ME')) and sum('FAILED' in l or 'OUT_OF_ME' in l for l in s.splitlines())
                if bad >= 3:
                    say('three jobs failed, look at the logs', s)
                    sys.exit(1)
                own = not any('isaac' in j[1] for j in J)
                for _ in range(min(N, math.ceil(free / 50)) - len(J)):
                    submit(own)
                    own = False
    except (subprocess.SubprocessError, OSError, ValueError) as e:
        say('once more in a minute:', repr(e)[:300])
    time.sleep(60)
