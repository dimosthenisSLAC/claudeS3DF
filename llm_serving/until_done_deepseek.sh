#!/bin/bash
# until_done_deepseek.sh <parallel> <request name> [...]: free capacity only (preemptable). One job at a time answers the files in this order; sent again after a preemption or the time limit.
# FIRST=<job id>: a job that is in the queue already.
# Each file is pushed as .xz when it is complete, while the job goes on with the next one. Stops when all are pushed, or when a job ends for another reason.
PAR=$1; shift; K=deepseek-v4.1-flash; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; cd "$(dirname "$0")"; TODO=("$@"); BAD=0; RUNS=/sdf/group/ssrl/dsokaras/llm/runs
left() { $P - $1 $K <<'Y'
import sys, os; sys.path.insert(0, '.'); import farm
A = farm.answers(f'{farm.RUNS}/{sys.argv[1]}__{sys.argv[2]}'); print(sum(r['id'] not in A for r in farm.requests(sys.argv[1])))
Y
}
name() { case " ${APART:-} " in *" $1 "*) rm -rf $RUNS/$1__$K-h200; cp -a $RUNS/$1__$K $RUNS/$1__$K-h200; echo $K-h200;; *) echo $K;; esac; }      # APART="<file> <file>": also run on Polaris, so the H200 answers get a name of their own
pushes() { local T=() n l; for n in "${TODO[@]}"; do l=$(left $n); if [ "$l" = 0 ]; then echo "$(date '+%d %T') $n complete"; XZ=1 flock ~/.push_exchange.lock ./push.sh $n $(name $n) || T+=($n); else T+=($n); fi; done; TODO=("${T[@]}"); }
cutcheck() { $P - $1 $K <<'Y'
import sys, json, glob; sys.path.insert(0, '.'); import farm
A = list(farm.answers(f'{farm.RUNS}/{sys.argv[1]}__{sys.argv[2]}').values())[:200]; c = sum(a['finish'] == 'length' for a in A)
print('wait' if len(A) < 200 else 'STOP' if c > 2 else 'fine', c, 'cut of the first', len(A))
Y
}
CHECK=${CHECK:-}      # CHECK=<request name>: agreed with the paper session: if more than 1% of its first 200 answers are cut, cancel our job and stop
guard() { [ -n "$CHECK" ] || return 0; local r=$(cutcheck $CHECK); case $r in fine*) echo "$(date '+%d %T') $CHECK $r"; CHECK=;; STOP*) echo "$(date '+%d %T') $CHECK $r, job $J cancelled"; scancel $J; exit 2;; esac; }
for try in $(seq 100); do
  pushes; [ ${#TODO[@]} = 0 ] && { echo ALL PUSHED; exit; }
  if [ -n "${FIRST:-}" ]; then J=$FIRST; FIRST=; else J=$(sbatch --parsable serve_deepseek.sbatch $PAR "${TODO[@]}") || exit 1; fi; echo "$(date '+%d %T') submitted $J: ${TODO[*]}"; sleep 20
  while Q=$(squeue -h -u $USER -o %i) || { sleep 60; continue; }; grep -qx $J <<< "$Q"; do sleep 60; guard; pushes; [ ${#TODO[@]} = 0 ] && break; done
  sleep 10; ST=$(sacct -nX -j $J -o state%20,elapsed | tail -n 1); for n in "${TODO[@]}"; do $P farm.py release $n $K; done; pushes
  echo "$(date '+%d %T') $J $ST | open: $(for n in "${TODO[@]}"; do echo -n "$n $(left $n) "; done)"
  [ ${#TODO[@]} = 0 ] && { echo ALL PUSHED; exit; }
  grep -qE "PREEMPTED|TIMEOUT" <<< "$ST" || { BAD=$((BAD+1)); [ $BAD -ge 2 ] && { echo "not a preemption, look at the logs"; tail -n 20 /sdf/group/ssrl/dsokaras/llm/logs/deepseek-ask-$J.out | cut -c1-400; exit 1; }; }
done
