#!/bin/bash
# [FIRST=<job id>] qwen38.sh "<key of ask.py> ..." "<request file> ...": Qwen3.8-27B on two L40S; one job at a time, sent again after a preemption or the time limit; a file is pushed when every request has an answer
KEYS=$1; FILES=$2; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; cd "$(dirname "$0")"; BAD=0; declare -A DONE; eval "$(grep -A1 '^alive()' r2.sh)"
pushes() { OPEN=0; for k in $KEYS; do for n in $FILES; do [ -n "${DONE[$n$k]:-}" ] && continue; o=$($P -c "import sys, farm; A = farm.answers(f'{farm.RUNS}/$n''__$k'); print(sum(r['id'] not in A for r in farm.requests('$n')))")
  if [ "$o" = 0 ]; then XZ=1 flock ~/.push_exchange.lock ./push.sh $n $k && DONE[$n$k]=1 || OPEN=1; else echo "$(date '+%d %T') $n $k: open $o"; OPEN=1; fi; done; done; }
for try in $(seq 50); do
  if [ -n "${FIRST:-}" ]; then J=$FIRST; FIRST=; else J=$(sbatch --parsable ${DEP:+-d $DEP} serve_qwen38_l40s.sbatch "$KEYS" "$FILES") || exit 1; DEP=; fi; echo "$(date '+%d %T') job $J"; sleep 20
  i=0; while alive $J; do sleep 60; i=$((i+1)); [ $((i%3)) = 0 ] && pushes > /dev/null; done; sleep 10; ST=$(sacct -nX -j $J -o state%20,elapsed | tail -n 1); echo "$(date '+%d %T') $J $ST"
  for k in $KEYS; do for n in $FILES; do $P farm.py release $n $k > /dev/null; done; done; pushes; [ $OPEN = 0 ] && { echo ALL PUSHED; exit; }
  # everything left is being asked by another loop's job: wait for it, send no new job
  while free=0; for k in $KEYS; do for n in $FILES; do free=$((free + $($P farm.py left $n $k))); done; done; [ $free = 0 ]; do sleep 60; pushes > /dev/null; [ $OPEN = 0 ] && { echo ALL PUSHED; exit; }; done
  grep -qE "PREEMPTED|TIMEOUT" <<< "$ST" || { BAD=$((BAD+1)); [ $BAD -ge 2 ] && { echo "not a preemption, look at the logs"; tail -n 12 /sdf/group/ssrl/dsokaras/llm/logs/qwen38-$J.out | cut -c1-300; exit 1; }; }
done
