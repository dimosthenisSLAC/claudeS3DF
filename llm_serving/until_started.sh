#!/bin/bash
# until_started.sh <script> [sbatch options]: submits, waits, submits again after a preemption (this cluster cancels preempted jobs, --requeue does nothing); ends with any other state and shows the log.
S=$1; shift; L=/sdf/group/ssrl/dsokaras/llm/logs
for try in $(seq 60); do
  J=$(sbatch --parsable "$@" $S) || exit 1; echo "$(date '+%d %T') submitted $J"; sleep 20
  while Q=$(squeue -h -u $USER -o %i) || { sleep 60; continue; }; grep -qx $J <<< "$Q"; do sleep 30; done
  sleep 10; ST=$(sacct -nX -j $J -o state%20,elapsed | tail -n 1); echo "$(date '+%d %T') $J $ST"
  grep -q PREEMPTED <<< "$ST" || { tail -n 45 $L/*-$J.out | cut -c1-900; exit; }
done
echo "60 rounds"; exit 1
