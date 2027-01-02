#!/bin/bash
# push.sh <request name> [key]: collect the answers so far, check them, push them to the exchange repository
set -e
N=$1; K=${2:-muse-glimmer-1.5-medium}; P=/sdf/group/ssrl/dsokaras/llm/env/bin/python
cd "$(dirname "$0")"; $P farm.py merge $N $K
cd ~/workstation_exchange; F=s3df/answers/${N}__$K
S=$($P - $F.jsonl <<'PY'
import json, sys
A = [json.loads(l) for l in open(sys.argv[1])]
assert len(A) == len({a['id'] for a in A}), 'an id appears twice'
print(len(A), 'answers,', sum(a['finish'] == 'length' for a in A), 'cut,', sum(not a['answer'].strip() for a in A), 'empty,', sum(not a.get('reasoning', '').strip() for a in A), 'without reasoning,', sum('prompt_sha256' in a for a in A), 'with prompt hash')
PY
)
echo "$S"; A=$F.jsonl
if [ -n "$XZ" ] || [ "$(stat -c %s $A)" -gt 20000000 ]; then xz -T1 -kf $A; mv $A /sdf/group/ssrl/dsokaras/llm/runs/${N}__$K.merged; git rm -q --cached --ignore-unmatch $A; A=$A.xz; fi      # over 20 MB, or XZ=1: handed back as .xz
git add $A $F.settings.json
up() { for i in 1 2 3 4 5; do git pull -q --rebase --autostash && git push -q && return 0; sleep $((3 * i)); done; return 1; }      # somebody else may push between our pull and our push: once more
git diff --cached --quiet && { echo nothing new; [ -z "$(git log --oneline @{u}..)" ] || up; exit; }      # a commit of an earlier try that did not get through goes now
git commit -q -m "S3DF: $N, $K: $S

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_014SPw8AhqhydpfwNemxDc33"
up; git log --oneline -1
