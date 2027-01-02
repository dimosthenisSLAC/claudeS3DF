"""Several jobs share one file of requests. Folder runs/NAME__KEY/: JOB.jsonl (answers of one job), JOB.settings.json, claims/ID (the job that asks it).
    python farm.py left <NAME> <KEY>              how many requests nobody has answered or claimed
    python farm.py release <NAME> <KEY>           frees the claims of jobs that are gone; run it only by hand
    python farm.py skip <NAME> <KEY> <text>       no job asks the ids with this text any more; what is answered or being asked stays
    python farm.py hold <NAME> <KEY> <run>        ids of this run (third field) and later wait, running jobs go around them; unhold frees them (UNHOLD=1 sbatch ...)
    python farm.py merge <NAME> <KEY> [level]     checks and writes answers/NAME__KEY[__level].jsonl into the exchange repository"""
import collections, datetime, glob, json, lzma, os, subprocess, sys, time

RUNS = os.environ.get('LLM_RUNS') or '/sdf/group/ssrl/dsokaras/llm/runs'
X = os.environ.get('LLM_X') or os.path.expanduser('~/workstation_exchange/s3df')      # folder with requests/ and answers/; both are set on Polaris
FINISHED = ('stop', 'length')
LEVELS = ('outcome', 'free', 'verdict')                          # the order in which they are needed


def requests(name):
    p = f'{X}/requests/{name}.jsonl'
    f = open(p) if os.path.exists(p) else lzma.open(p + '.xz', 'rt')
    R = [json.loads(l) for l in f]
    only = tuple(t for t in os.environ.get('ONLY', '').split(',') if t)      # ONLY=<start>[,<start>]: only ids that start like this (first stage of a file)
    R = [r for r in R if r['id'].startswith(only)] if only else R
    if 'seeds' in R[0]:                                          # one prompt, many seeds: one request per seed, id|seed; SEEDS=n: only the first n seeds of each line
        n = int(os.environ.get('SEEDS', 0)) or None              # the first 10 seeds of all prompts come first; the copies of a prompt stay together (group)
        return [dict(id=f"{r['id']}|{s}", prompt=r['prompt'], seed=s, group=(r['id'], b)) for b in (0, 1) for r in pairs(R)
                for s in (r['seeds'][:n][:10] if b == 0 else r['seeds'][:n][10:])]
    rank = {l: i for i, l in enumerate(LEVELS)}
    return sorted(R, key=lambda r: rank.get(r['id'].split('__')[1], 9)) if name == 'repeats_30' else R      # every other file runs in its own order


def pairs(R):
    """direct|plain|X and direct|rules|X next to each other, otherwise file order: a partial file then has both halves of a paper equally far."""
    first = {}
    for i, r in enumerate(R):
        first.setdefault(half(r['id']), i)
    return sorted(R, key=lambda r: first[half(r['id'])])


def half(i):
    f = i.split('|')
    return tuple(f[:1] + f[2:])


def answers(d):
    A = {}
    for f in sorted(glob.glob(d + '/*.jsonl')):
        for k in range(20):                                      # a file that another node is writing can show unfinished blocks for a moment
            try:
                L = [json.loads(l) for l in open(f) if l.endswith('\n')]
                break
            except ValueError:
                if k == 19:
                    raise
                time.sleep(3)
        for a in L:
            if a.get('finish') in FINISHED:                      # 'abort': the server was stopped in the middle, a technical failure and not an answer
                A.setdefault(a['id'], a)
    return A


def claimed(d):
    return set(os.listdir(d + '/claims')) if os.path.isdir(d + '/claims') else set()


def claim(d, i, job):
    try:
        with open(os.open(f'{d}/claims/{i}', os.O_CREAT | os.O_EXCL | os.O_WRONLY), 'w') as f:
            f.write(job)
        return True
    except FileExistsError:
        return False


if __name__ == '__main__':
    what, name, key = sys.argv[1:4]
    d = f'{RUNS}/{name}__{key}'
    R, A = requests(name), answers(d)
    if what == 'left':
        C = claimed(d)
        print(sum(r['id'] not in A and r['id'] not in C for r in R))
    if what == 'release':
        q = None if os.environ.get('ONE_JOB') else subprocess.run(['squeue', '-h', '-u', os.environ['USER'], '-o', '%i'], capture_output=True, text=True, check=True)
        if q and q.stderr.strip():                               # squeue can fail with exit code 0; then nothing is released
            sys.exit('squeue: ' + q.stderr.strip())
        alive = set(q.stdout.split()) if q else set()
        n = 0
        for i in claimed(d) - set(A):
            try:                                                 # several loops release at the same time: one that is gone already is no error
                if open(f'{d}/claims/{i}').read() not in alive | {'skip', 'hold', 'later'}:
                    os.remove(f'{d}/claims/{i}')
                    n += 1
            except FileNotFoundError:
                pass
        print('released', n)
    if what == 'skip':
        os.makedirs(d + '/claims', exist_ok=True)
        I = [r['id'] for r in R if sys.argv[4] in r['id']]
        print('ids', len(I), 'blocked', sum(claim(d, i, 'skip') for i in I if i not in A), 'answered or being asked', sum(i in A or open(f'{d}/claims/{i}').read() != 'skip' for i in I))
    if what == 'hold':
        os.makedirs(d + '/claims', exist_ok=True)
        I = [r['id'] for r in R if int(r['id'].split('__')[2]) >= int(sys.argv[4])]
        n = sum(claim(d, i, 'hold') for i in I if i not in A)
        print('ids', len(I), 'on hold', n, 'answered or being asked', len(I) - n, 'earlier runs', len(R) - len(I))
    if what == 'unhold':
        n = 0
        for i in claimed(d) - set(A):
            try:
                if open(f'{d}/claims/{i}').read() == 'hold':
                    os.remove(f'{d}/claims/{i}')
                    n += 1
            except FileNotFoundError:                            # another job that starts now was faster
                pass
        print('freed', n)
    if what == 'merge':
        level = sys.argv[4] if len(sys.argv) > 4 else None
        ids = [r['id'] for r in R if level is None or r['id'].split('__')[1] == level]
        have, want = [A[i] for i in ids if i in A], set(ids)
        base = f'{X}/answers/{name}__{key}' + (f'__{level}' if level else '')
        with open(base + '.jsonl', 'w') as f:
            f.writelines(json.dumps(a, ensure_ascii=False) + '\n' for a in have)
        F = [f for f in sorted(glob.glob(d + '/*.jsonl')) if any(json.loads(l)['id'] in want for l in open(f) if l.endswith('\n'))]     # only jobs that gave answers here
        S = [json.load(open(f.replace('.jsonl', '.settings.json'))) for f in F]
        cards = []
        for s, f in zip(S, F):                                   # from the first question to the last answer of each card; starting the server (about 2 minutes) not counted
            a = [l for l in open(f) if l.endswith('\n') and json.loads(l).get('finish') in FINISHED]
            t0 = datetime.datetime.strptime(s['start'], '%Y-%m-%dT%H:%M:%S%z').timestamp()
            cards.append(dict(start=s.get('first_start', s['start']), minutes=round((os.path.getmtime(f) - t0 + s.get('earlier_seconds', 0)) / 60, 1), answers=len(a)))
        t0 = min(datetime.datetime.strptime(c['start'], '%Y-%m-%dT%H:%M:%S%z').timestamp() for c in cards)
        for s, f in zip(S, F):                                   # a job that still runs has not written its end yet
            s['end'] = max(s['end'], time.strftime('%Y-%m-%dT%H:%M:%S%z', time.localtime(os.path.getmtime(f))))
        vary = ('first_start', 'earlier_seconds', 'start', 'end', 'asked_in_this_run', 'seconds_of_this_run', 'gpu', 'parallel')      # parallel: questions sent at once, no property of the answer; listed in the settings if it was not the same everywhere
        same = [{k: v for k, v in s.items() if k not in vary} for s in S]
        assert all(s == same[0] for s in same), 'the jobs did not all use the same settings'
        out = dict(same[0], gpus=len(S), gpu=sorted({s['gpu'] for s in S}), start=min(s.get('first_start', s['start']) for s in S), end=max(s['end'] for s in S), note='one card per server; gpus counts the servers that took part' if 'cards_per_server' not in same[0] else 'several cards per server (cards_per_server); gpus counts the servers that took part; card_minutes counts every card',
                   cards=cards, card_minutes=round(sum(c['minutes'] for c in cards) * same[0].get('cards_per_server', 1), 1), first_question_to_last_answer_minutes=round((max(os.path.getmtime(f) for f in F) - t0) / 60, 1))
        out['parallel'] = S[0]['parallel'] if len({s['parallel'] for s in S}) == 1 else [s['parallel'] for s in S]      # in the order of 'cards'
        left = [i for i in ids if i not in A and os.path.exists(f'{d}/claims/{i}') and open(f'{d}/claims/{i}').read() == 'skip']
        if left:                                                 # left out on purpose, e.g. a file with only its first seeds
            out['left_out'] = dict(requests=len(left), by_seed=dict(sorted(collections.Counter(i.rsplit('|', 1)[-1] for i in left).items())))
        json.dump(out, open(base + '.settings.json', 'w'), indent=1, ensure_ascii=False)
        skipped = sum(i not in A and open(f'{d}/claims/{i}').read() == 'skip' for i in ids if os.path.exists(f'{d}/claims/{i}'))
        print(json.dumps(dict(asked=len(ids), answered=len(have), skipped=skipped, missing=len(ids) - len(have) - skipped, finish=collections.Counter(a['finish'] for a in have), empty=sum(not a['answer'].strip() for a in have))))
