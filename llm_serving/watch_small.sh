#!/bin/bash
# watch_small.sh <hours>: small Muse files w<number>_breadth of the paper session (settings of e70: MAXTOK=32000), each as soon as it is in the exchange repository.
# They go to our Muse servers that run already (ask_beside.sh; no extra card, nothing stopped); if none runs or waits, to a job of their own. Pushed when complete.
# Ends only after <hours> or when something fails. Light: one git pull every two minutes.
cd "$(dirname "$0")"; export MAXTOK=32000 CTX=147456 XZ=1; K=muse-glimmer-1.5-medium; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; X=~/workstation_exchange; END=$(( $(date +%s) + $1 * 3600 ))
left() { $P - $1 $K <<'Y'
import os, sys; sys.path.insert(0, '.'); import farm      # frees what was asked without an answer (only this script works on these files), prints how many are open
n, k = sys.argv[1:]; d = f'{farm.RUNS}/{n}__{k}'; A = farm.answers(d); R = farm.requests(n)
for i in farm.claimed(d) - set(A): os.remove(f'{d}/claims/{i}')
print(sum(r['id'] not in A for r in R))
Y
}
while [ $(date +%s) -lt $END ]; do
  flock ~/.push_exchange.lock git -C $X pull -q --rebase || { sleep 120; continue; }
  for f in $(ls $X/s3df/requests | grep -E '^w[0-9]+_breadth\.jsonl(\.xz)?$' | sort -V); do
    N=${f%%.*}; [ -e $X/s3df/answers/${N}__$K.jsonl.xz ] && continue
    $P - $N <<'Y' || { echo "$N: not of the announced form, not run"; exit 1; }
import sys; sys.path.insert(0, '.'); import farm
R = farm.requests(sys.argv[1]); print(sys.argv[1], len(R), 'answers wanted, longest prompt', max(len(r['prompt']) for r in R), 'characters')
sys.exit(not (len(R) == len({r['id'] for r in R}) <= 400 and all('seed' in r for r in R)))
Y
    for try in $(seq 12); do
      L=$(left $N); echo "$(date +%T) $N open: $L"; [ "$L" = 0 ] && break
      J=$(for j in $(squeue -h -u $USER -p ada -t R -o %i); do grep -qs '^ready' /sdf/group/ssrl/dsokaras/llm/logs/*-$j.out && echo $j; done)
      if [ -n "$J" ]; then for j in $J; do ./ask_beside.sh $j $N 64 2>&1 | tail -n 1 | cut -c1-300 & done; wait
      elif [ -n "$(squeue -h -u $USER -p ada -o %i)" ]; then sleep 90      # a server starts or waits for a card
      else JOBS=1 ./until_done.sh $N 64; fi
      sleep 5
    done
    [ "$(left $N)" = 0 ] || { echo "$N: still open after 12 tries"; exit 1; }
    [ -e $X/s3df/answers/${N}__$K.jsonl.xz ] || flock ~/.push_exchange.lock ./push.sh $N || { echo "$N: push failed"; exit 1; }
  done
  sleep 120
done; echo "time is over, no failure"
