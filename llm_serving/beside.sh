#!/bin/bash
# beside.sh <job id> <command ...>: runs a command inside a job of ours, with URL, key and settings of its ask.py; the key is never printed. No extra card.
J=$1; shift; srun --jobid=$J --overlap --ntasks=1 --cpus-per-task=2 --gres=none --mem=0 bash -c '
A=$(pgrep -u $USER -f "^python [^ ]*ask.py " | head -1); [ -n "$A" ] || { echo "no ask.py in this job"; exit 1; }
while IFS= read -r -d "" v; do case $v in URL=*|VLLM_API_KEY=*|NGPU=*|FLAGS=*|WEIGHTS=*|GPU=*|SERVER=*|PATH=*) export "$v";; esac; done < /proc/$A/environ
cd '"$PWD"' && unset SEEDS ONLY ASK_FIRST MAXTOK; exec "$@"' _ "$@"
