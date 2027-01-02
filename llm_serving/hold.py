"""hold.py <request name> <key>: every request that is not answered and not being asked goes on hold; the jobs finish what they are answering and then end or take their next file. Free again: farm.py unhold <name> <key>"""
import os, sys, farm
n, k = sys.argv[1:3]; d = f'{farm.RUNS}/{n}__{k}'; os.makedirs(d + '/claims', exist_ok=True); A = farm.answers(d)
print(n, k, 'on hold', sum(farm.claim(d, r['id'], 'hold') for r in farm.requests(n) if r['id'] not in A), 'answered', len(A))
