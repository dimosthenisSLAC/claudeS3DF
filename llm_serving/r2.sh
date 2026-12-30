#!/bin/bash
# [FIRST=<job id>] r2.sh <muse|deepseek> "<key> ..." "<request file> ...": free capacity only; one job at a time answers file by file, level by level; sent again after a preemption or the time limit.
# EXTRA="<file>:<key>:<number of seeds> ...": these come before all others.
# A file is pushed only when every request has an answer. Answers cut at the limit are listed (rule for them: COMPARISON_RECORD.md).
W=$1; KEYS=$2; FILES=$3; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; cd "$(dirname "$0")"; declare -A DONE; BAD=0; export EXTRA=${EXTRA:-}
[ $W = deepseek ] && RES="--gres=gpu:h200:4 --cpus-per-task=32 --mem=400G -t 6:00:00" || RES="--gres=gpu:h200:1 --cpus-per-task=8 --mem=48G -t 6:00:00"
state() { $P - $1 $2 <<'Y'
import sys; sys.path.insert(0, '.'); import farm
n, k = sys.argv[1:]; A = farm.answers(f'{farm.RUNS}/{n}__{k}'); I = [r['id'] for r in farm.requests(n)]
print(sum(i not in A for i in I), sum(A[i]['finish'] == 'length' or not A[i]['answer'].strip() for i in I if i in A))
Y
}
# squeue once failed with exit code 0 (30 December 2026): a job is gone only when squeue does not list it and sacct knows a final state
alive() { local Q S; Q=$(squeue -h -u $USER -o %i 2>&1) || return 0; grep -qi error <<< "$Q" && return 0; grep -qx $1 <<< "$Q" && return 0
  S=$(sacct -nX -j $1 -o state%20 2>/dev/null | tail -n 1); ! grep -qE "COMPLETED|FAILED|TIMEOUT|PREEMPTED|CANCELLED|OUT_OF_ME|NODE_FAIL|BOOT_FAIL|DEADLINE" <<< "$S"; }
pushes() { OPEN=0; local k n o c x S; for x in $EXTRA; do [ -n "${DONE[$x]:-}" ] && continue; IFS=: read n k S <<< "$x"; read o c <<< "$(SEEDS=$S state $n $k)"
  if [ "$o" = 0 ]; then echo "$(date '+%d %T') $n $k: all answered, cut or empty: $c"; SEEDS=$S XZ=1 flock ~/.push_exchange.lock ./push.sh $n $k && DONE[$x]=1 || OPEN=1; else OPEN=1; fi; done
  for k in $KEYS; do for n in $FILES; do [ -n "${DONE[$n$k]:-}" ] && continue; read o c <<< "$(state $n $k)"
  if [ "$o" = 0 ]; then echo "$(date '+%d %T') $n $k: all answered, cut or empty: $c"; XZ=1 flock ~/.push_exchange.lock ./push.sh $n $k && DONE[$n$k]=1 || OPEN=1; else OPEN=1; fi; done; done; }
for try in $(seq 200); do
  pushes; [ $OPEN = 0 ] && { echo ALL PUSHED; exit; }
  if [ -n "${FIRST:-}" ]; then J=$FIRST; FIRST=; else J=$(sbatch --parsable -J r2-$W $RES serve_r2.sbatch $W "$KEYS" "$FILES") || exit 1; fi; echo "$(date '+%d %T') job $J"; sleep 20
  while alive $J; do sleep 60; pushes; [ $OPEN = 0 ] && { echo ALL PUSHED; exit; }; done
  sleep 10; for x in $EXTRA; do IFS=: read n k S <<< "$x"; $P farm.py release $n $k > /dev/null; done; ST=$(sacct -nX -j $J -o state%20,elapsed | tail -n 1); for k in $KEYS; do for n in $FILES; do $P farm.py release $n $k > /dev/null; done; done; echo "$(date '+%d %T') $J $ST | $(for k in $KEYS; do for n in $FILES; do echo -n "$n $k open/cut: $(state $n $k); "; done; done)"
  grep -qE "PREEMPTED|TIMEOUT" <<< "$ST" || { pushes; [ $OPEN = 0 ] && { echo ALL PUSHED; exit; }; BAD=$((BAD+1)); [ $BAD -ge 2 ] && { echo "not a preemption, look at the logs"; tail -n 12 /sdf/group/ssrl/dsokaras/llm/logs/r2-$W-$J.out | cut -c1-300; exit 1; }; }
done
