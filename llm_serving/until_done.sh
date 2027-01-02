#!/bin/bash
# [CTX=n] [ASK_FIRST=text in the ids to ask first] [FIRST=job ids, comma separated] [JOBS=n] until_done.sh <request name> [parallel]: free capacity only.
# Waits for the jobs, sends again what a preempted job left open (always --qos preemptable), pushes when the file is complete.
# SEEDS=n: for files with a list of seeds, only the first n seeds of each line (first stage; run it again without SEEDS for the rest).
# ONLY='<start>[,<start>]': only the ids that start like this (first stage; run it again without ONLY for the rest).
# MAXTOK=n: token limit for reasoning and answer together, default 16000 (writer files: 32000); CTX must hold the prompt and this.
# TLIM=h:mm:ss: time limit of a job (default 4:00:00; shorter ones often start sooner).
# SBATCH_ACCOUNT=<account>: a second loop on the same file under another account; the loop that sees the file complete pushes it.
# Stops without pushing if jobs ended for another reason than preemption or the time limit and requests are still open.
N=$1; PAR=${2:-96}; K=muse-glimmer-1.5-medium; J=${FIRST:-}; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; H=$(cd "$(dirname "$0")" && pwd); cd "$H"; eval "$(grep -A1 '^alive()' r2.sh)"
submit() { J=$(for i in $(seq ${JOBS:-1}); do sbatch --parsable --qos preemptable -x sdfada008 -t ${TLIM:-4:00:00} -J $N serve_ask.sbatch $N muse $PAR; done | paste -sd,); echo "$(date +%T) submitted $J"; }
[ -n "$J" ] || submit
for try in $(seq 100); do
  sleep 20
  while true; do up=0; for j in ${J//,/ }; do alive $j && up=1; done; [ $up = 0 ] && break; sleep 20; done
  sleep 10; ST=$(sacct -nX -j $J -o state%20 | sort | uniq -c | tr -s ' \n' ' '); $P farm.py release $N $K; L=$($P -c "import farm; A = farm.answers(f'{farm.RUNS}/$N''__$K'); print(sum(r['id'] not in A for r in farm.requests('$N')))")      # without an answer, also those that another loop's job is asking
  echo "$(date +%T) $J:$ST| open: $L"
  [ "$L" = 0 ] && { flock ~/.push_exchange.lock ./push.sh $N && $P - $N <<'Y'
import sys, os, json, hashlib, lzma; sys.path.insert(0, os.getcwd()); import farm
n = sys.argv[1]; Q = {r['id']: hashlib.sha256(r['prompt'].encode()).hexdigest() for r in farm.requests(n)}
p = f'{farm.X}/answers/{n}__muse-glimmer-1.5-medium.jsonl'
A = [json.loads(l) for l in (open(p) if os.path.exists(p) else lzma.open(p + '.xz', 'rt'))]
print(n, 'hash right', sum(a.get('prompt_sha256') == Q[a['id']] for a in A), 'of', len(A), '| requests', len(Q))
Y
    exit; }
  grep -qE "PREEMPTED|TIMEOUT" <<< "$ST" || { [ "$($P farm.py left $N $K)" != 0 ] && [ ${AGAIN:=0} -lt 2 ] && grep -q COMPLETED <<< "$ST"; } && AGAIN=$((${AGAIN:-0}+1)) || { echo "not a preemption or time limit, look at the logs"; exit 1; }
  submit
done
echo "100 rounds, still open"; exit 1
