"""The list of files of a model, first line first: /sdf/group/ssrl/dsokaras/llm/queue/<key>  (one request name per line)
    python fileq.py next <key>      the first file with a request nobody is asking; a file on hold is freed when it is its turn. Empty: nothing to do"""
import os, sys, farm
Q = '/sdf/group/ssrl/dsokaras/llm/queue'


def names(key):
    return [l.strip() for l in open(f'{Q}/{key}') if l.strip() and not l.startswith('#')]


def state(name, key):
    """free (nobody asks it), on hold, without an answer"""
    d = f'{farm.RUNS}/{name}__{key}'
    A, C, free, held, later, todo = farm.answers(d), farm.claimed(d), 0, [], [], 0
    for r in farm.requests(name):
        if r['id'] in A:
            continue
        todo += 1
        if r['id'] not in C:
            free += 1
        else:
            try:
                c = open(f"{d}/claims/{r['id']}").read()
                if c == 'hold':
                    held.append(r['id'])
                if c == 'later':                                 # second part of a file: its turn comes when nothing is free or on hold any more
                    later.append(r['id'])
                todo -= c == 'skip'                              # left out on purpose (farm.py skip): the file is complete without it
            except FileNotFoundError:
                free += 1
    return free, held or later, todo


def unhold(name, key, held):
    for i in held:
        try:
            p = f'{farm.RUNS}/{name}__{key}/claims/{i}'
            if open(p).read() in ('hold', 'later'):
                os.remove(p)
        except FileNotFoundError:
            pass


if __name__ == '__main__':
    for n in names(sys.argv[2]):
        free, held, _ = state(n, sys.argv[2])
        if held and not free:
            unhold(n, sys.argv[2], held)
        if free or held:
            print(n)
            break
