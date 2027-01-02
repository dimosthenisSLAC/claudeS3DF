#!/bin/bash
# levels.sh <request name> <file to wait for, or -> <level>...: one L40S per thinking level of Muse, same flags and load for all; starts when the other file is pushed, asks again after a preemption, pushes each level when complete
cd "$(dirname "$0")"; N=$1; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; L=/sdf/group/ssrl/dsokaras/llm/logs; export PYTHONPATH=$PWD SBATCH_ACCOUNT=lcls:xpplx4919
[ "$2" = - ] || until grep -q "pushed $2 " $L/keep-muse.log; do sleep 10; done
shift 2
one() {
  K=muse-glimmer-1.5-$1
  for try in $(seq 12); do
    $P farm.py release $N $K >/dev/null
    [ "$($P -c "import fileq; print(fileq.state('$N', '$K')[2])")" = 0 ] && break
    MAXTOK=128000 CTX=163840 sbatch --wait --qos preemptable -x sdfada008 -t 1:30:00 -J muse-level serve_ask.sbatch $N muse-$1 64 2>&1 | grep -v OS_VER
  done
  [ "$($P -c "import fileq; print(fileq.state('$N', '$K')[2])")" = 0 ] || { echo "$N $K not complete after $try tries"; return 1; }
  XZ=1 flock ~/.push_exchange.lock ./push.sh $N $K | tail -n 1 | sed "s/^/pushed $N $K | /"
}
for l in "$@"; do one $l & done; wait
