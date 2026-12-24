"""A file with a trial in front: the first N requests with run 0 are asked, the rest is on hold until enough trial answers have the form asked for.
    python gate.py prepare <NAME> <KEY> <N>                      puts everything but the trial on hold
    python gate.py check <NAME> <KEY> <N> <at least> <regex>     exactly one non-empty line that matches; frees the rest only if enough do. Looks at the form only."""
import json, os, re, sys
import farm


ARMS = json.loads(os.environ.get('GATE_ARMS') or '{}')            # GATE_ARMS='{"arm": "regex", ...}': N requests and <at least> count for each arm, each with its own form


def arm(i):
    return i.split('__')[1]


def trial(name, n):
    if ARMS:
        R = [r['id'] for r in farm.requests(name)]
        return [i for a in ARMS for i in [i for i in R if arm(i) == a][:n]]
    any_run = os.environ.get('GATE_ORDER') == 'file'             # GATE_ORDER=file: simply the first N lines, whatever the run
    return [r['id'] for r in farm.requests(name) if any_run or r['id'].split('__')[2] == '0'][:n]


def good(answer, rx):
    L = [l for l in answer.split('\n') if l.strip()]
    if os.environ.get('GATE_LINES') == 'all':                      # GATE_LINES=all: one or more lines, and every one must match
        return bool(L) and all(re.search(rx, l) for l in L)
    return len(L) == 1 and re.search(rx, L[0]) is not None


if __name__ == '__main__':
    what, name, key, n = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
    d, T = f'{farm.RUNS}/{name}__{key}', trial(name, n)
    if what == 'prepare':
        os.makedirs(d + '/claims', exist_ok=True)
        print('trial', len(T), 'on hold', sum(farm.claim(d, r['id'], 'hold') for r in farm.requests(name) if r['id'] not in set(T)))
    if what == 'check':
        A = farm.answers(d)
        have = [A[i] for i in T if i in A]
        passed = True
        for g, rx in (ARMS or {'': sys.argv[6]}).items():
            H = [a for a in have if not g or arm(a['id']) == g]
            ok = sum(good(a['answer'], rx) for a in H)
            passed = passed and len(H) == n and ok >= int(sys.argv[5])
            print(f'GATE {name} {g}: {ok} of {len(H)} trial answers have the form, {n} asked, {sys.argv[5]} needed')
        if os.environ.get('GATE_STRICT'):                        # GATE_STRICT=1: besides the form, every trial answer ended with stop and is not empty
            bad = sum(a['finish'] != 'stop' or not a['answer'].strip() for a in have)
            passed = passed and not bad
            print(f'GATE {name}: {bad} of {len(have)} trial answers cut or empty, 0 allowed')
        print(f'GATE {name}:', 'PASSED' if passed else 'FAILED, the rest stays on hold')
        if passed:
            freed = 0
            for i in farm.claimed(d) - set(A):
                try:
                    if open(f'{d}/claims/{i}').read() == 'hold':
                        os.remove(f'{d}/claims/{i}')
                        freed += 1
                except FileNotFoundError:
                    pass
            print('freed', freed)
