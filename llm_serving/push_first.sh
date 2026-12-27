#!/bin/bash
# push_first.sh <request name> <text> [key]: waits until every id with this text has an answer, then pushes what is there (a partial file, as .xz); the jobs go on.
N=$1; T=$2; K=${3:-muse-glimmer-1.5-medium}; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; cd "$(dirname "$0")"
while :; do
  $P - $N "$T" $K <<'Y' && break
import sys; sys.path.insert(0, '.'); import farm
n, t, k = sys.argv[1:]; A = farm.answers(f'{farm.RUNS}/{n}__{k}')
sys.exit(any(t in r['id'] and r['id'] not in A for r in farm.requests(n)))
Y
  sleep 45
done
date +%T
for i in 1 2 3; do XZ=1 flock ~/.push_exchange.lock ./push.sh $N $K && break; sleep 20; done
$P - $N "$T" $K <<'Y'
import sys, json, lzma, hashlib, collections; sys.path.insert(0, '.'); import farm
n, t, k = sys.argv[1:]; Q = {r['id']: hashlib.sha256(r['prompt'].encode()).hexdigest() for r in farm.requests(n)}
A = [json.loads(l) for l in lzma.open(f'{farm.X}/answers/{n}__{k}.jsonl.xz', 'rt')]; S = [a for a in A if t in a['id']]
print(len(A), 'answers, hash right', sum(a.get('prompt_sha256') == Q[a['id']] for a in A), dict(collections.Counter(a['id'].split('|')[-2] for a in A)))
print(t, len({a['id'] for a in S}), 'of', sum(t in i for i in Q), 'cut', [a['id'] for a in S if a['finish'] == 'length'], 'empty', [a['id'] for a in S if not a['answer'].strip()])
Y
