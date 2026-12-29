#!/bin/bash
# [SEEDS=5] beside_deepseek.sh <request name> <parallel> <after>: a further file on the H200 server of until_done_deepseek.sh, once the file <after> is complete; pushed as ...-h200 when complete.
N=$1; PAR=$2; AFTER=$3; K=deepseek-v4.1-flash; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; R=/sdf/group/ssrl/dsokaras/llm/runs; cd "$(dirname "$0")"
left() { $P - $1 $K <<'Y'
import os, sys; sys.path.insert(0, '.'); import farm
n, k = sys.argv[1:]; print(sum(r['id'] not in A for r in farm.requests(n)) if (A := farm.answers(f'{farm.RUNS}/{n}__{k}')) is not None else -1)
Y
}
free() { $P - $N $K <<'Y'
import os, sys; sys.path.insert(0, '.'); import farm      # frees what was asked without an answer; only this script works on this file
n, k = sys.argv[1:]; d = f'{farm.RUNS}/{n}__{k}'
for i in farm.claimed(d) - set(farm.answers(d)): os.remove(f'{d}/claims/{i}')
Y
}
while [ "$(unset SEEDS; left $AFTER)" != 0 ]; do sleep 60; done
for try in $(seq 500); do
  L=$(left $N); [ "$L" = 0 ] && break
  J=$(squeue -h -u $USER -n deepseek-ask -t R -o %i | head -1)
  if [ -n "$J" ] && [ "$(grep -c '^== ' /sdf/group/ssrl/dsokaras/llm/logs/deepseek-ask-$J.out)" -gt 0 ]; then echo "$(date '+%d %T') $N open: $L, job $J"; free; ./ask_beside.sh $J $N $PAR $K 2>&1 | tail -n 1 | cut -c1-300; fi
  sleep 60
done
[ "$(left $N)" = 0 ] || { echo "$N still open"; exit 1; }
rm -rf $R/${N}__$K-h200; cp -a $R/${N}__$K $R/${N}__$K-h200; XZ=1 flock ~/.push_exchange.lock ./push.sh $N $K-h200
