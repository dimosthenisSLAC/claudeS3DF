#!/bin/bash
# push_part.sh <request name> <key>: pushes the answers there are now as s3df/answers/partial/<name>__<key>__part.jsonl.xz while the jobs go on; the complete file comes later with push.sh
set -e; N=$1; K=$2; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python; E=~/workstation_exchange; cd "$(dirname "$0")"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; mkdir $W/answers; ln -s $E/s3df/requests $W/requests; LLM_X=$W $P farm.py merge $N $K
S=$($P - $W/answers/${N}__$K $E/s3df/answers/partial/${N}__${K}__part $N <<'E'
import json, lzma, os, sys, time, hashlib, farm
b, o, n = sys.argv[1:]; A = [json.loads(l) for l in open(b + '.jsonl')]; R = {r['id']: hashlib.sha256(r['prompt'].encode()).hexdigest() for r in farm.requests(n)}
assert len({a['id'] for a in A}) == len(A) and all(R[a['id']] == a['prompt_sha256'] for a in A)
os.makedirs(os.path.dirname(o), exist_ok=True); q = {}
for a in A: q[a['id'].rsplit('|', 1)[0]] = q.get(a['id'].rsplit('|', 1)[0], 0) + 1
with lzma.open(o + '.jsonl.xz', 'wt') as f: f.writelines(json.dumps(a, ensure_ascii=False) + '\n' for a in A)
k = max(q.values()); t = f"{len(A)} of {len(R)} answers, {len(q)} prompts with an answer, {sum(v == k for v in q.values())} with {k}, {sum(a['finish'] == 'length' for a in A)} cut, {sum(not a['answer'].strip() for a in A)} empty"
json.dump(dict(partial=True, partial_note=t + ', state of ' + time.strftime('%Y-%m-%d %H:%M'), **json.load(open(b + '.settings.json'))), open(o + '.settings.json', 'w'), indent=1, ensure_ascii=False); print(t)
E
)
cd $E; git add s3df/answers/partial/${N}__${K}__part.*; git commit -qm "S3DF: $N, $K: PARTIAL, $S

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_014SPw8AhqhydpfwNemxDc33"; for i in 1 2 3 4 5; do git pull -q --rebase --autostash && git push -q && break; sleep $((3 * i)); done; [ -z "$(git log --oneline @{u}..)" ]; git log -1 --format='%h %s'
