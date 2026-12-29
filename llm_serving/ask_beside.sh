#!/bin/bash
# [MAXTOK=32000] [SEEDS=5] ask_beside.sh <running job id> <request name> [parallel] [model key]: a small file goes to the Muse server of a job of ours that runs already (no extra card, nothing stopped).
# Takes URL, key and settings from the environment of that job's ask.py; same model, flags and limits. The key is never printed. Then: XZ=1 ./push.sh <request name>
srun --jobid=$1 --overlap --ntasks=1 --cpus-per-task=1 --gres=none --mem=0 bash -c '
A=$(for p in $(pgrep -u $USER -f "ask.py .* $4"); do tr "\0" "\n" < /proc/$p/environ 2>/dev/null | grep -qx "SLURM_JOB_ID=$1" && { echo $p; break; }; done); [ -n "$A" ] || { echo "no ask.py in job $1"; exit 1; }
while IFS= read -r -d "" v; do case $v in URL=*|VLLM_API_KEY=*|NGPU=*|FLAGS=*|WEIGHTS=*|GPU=*|SERVER=*|PATH=*) export "$v";; esac; done < /proc/$A/environ
cd '"$PWD"' && unset ONLY ASK_FIRST; python ask.py $2 $4 $3' _ $1 $2 ${3:-16} ${4:-muse-glimmer-1.5-medium}
