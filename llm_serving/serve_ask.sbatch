#!/bin/bash
#SBATCH --account=ssrl:isaac
#SBATCH --partition=ada
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=2
#SBATCH --mem=24G
#SBATCH --time=02:30:00
#SBATCH --job-name=llm-ask
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# CTX=<prompt + 16000 tokens, and some room> sbatch ... for prompts of more than 8,000 tokens; the third argument (parallel) then 40
# sbatch serve_ask.sbatch <request name> <muse|nemotron|nemotron-8k|nemotron-16k|nemotron-nobudget> [parallel]
# One card, one server; several jobs may share one file (farm.py). 2 CPUs and 24 GB fit beside other jobs on the ada nodes.
set -u; SRV=
NAME=$1; WHICH=$2; PAR=${3:-96}
B=/sdf/group/ssrl/dsokaras/llm; X=$HOME/workstation_exchange/s3df; HERE=$HOME/claudeS3DF/llm_serving
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
export HOME_CACHE=$T XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 OMP_NUM_THREADS=1
export PATH=$B/env/bin:$PATH
DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1)
[ "$DRV" -ge 580 ] || { echo "driver $DRV is too old for CUDA 13"; exit 1; }      # ampere, December 2026: 575
if [ "$DRV" -lt 595 ]; then export LD_LIBRARY_PATH=$B/compat/cuda-compat; fi       # the library must not be older than the driver
export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))')      # other users share the node
PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
if [[ "$WHICH" = muse || "$WHICH" = muse-* ]]; then      # muse: medium; muse-low, muse-high, muse-xhigh: the other levels
  V=${WHICH#muse}; KEY=muse-glimmer-1.5${V:--medium}; M=$B/models/Muse-Glimmer-1.5-30B-NVFP4
  F=(--reasoning-parser muse_glimmer --limit-mm-per-prompt '{"image":0,"video":0}')
else
  V=${WHICH#nemotron}; KEY=nemotron-3.5-lightning-30b${V:--2k}; M=$B/models/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4
  export CUDA_HOME=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/cuda/13.1      # compiles what is not precompiled
  export VLLM_HUMMING_MOE_GEMM_TYPE=indexed PYTHONPATH=$B/fi_kernels FLASHINFER_WORKSPACE_BASE=$T   # precompiled kernels; home is full
  RC=$(python -c "import json,sys; sys.path.insert(0,'$HERE'); from ask import END; print(json.dumps(dict(reasoning_start_str='<think>',reasoning_end_str=END+'</think>')))")
  F=(--moe-backend humming --linear-backend humming --quantization modelopt_fp4 --mamba-backend flashinfer --reasoning-parser nemotron_v3 --reasoning-config "$RC")
fi
[ -z "${GATE:-}" ] || python $HERE/gate.py check $NAME $KEY $GATE "$GATE_FORM"      # GATE="60 58": trial size, needed
[ -z "${UNHOLD:-}" ] || python $HERE/farm.py unhold $NAME $KEY
cd $HERE; [ "$NAME" = @queue ] && W=$(python fileq.py next $KEY) || W=$NAME      # @queue: the files of the list of keep.py, in its order
[ -n "$W" ] && [ "$(python $HERE/farm.py left $W $KEY)" -gt 0 ] || { echo nothing left; exit 0; }
F+=(--max-model-len ${CTX:-24576} --max-num-seqs "$PAR" --gpu-memory-utilization 0.92 --enable-prefix-caching)
export URL=http://127.0.0.1:$PORT NGPU=1 FLAGS="${F[*]}" WEIGHTS="maker's NVFP4 checkpoint, run as W4A16 (4-bit weights, 16-bit arithmetic)"
export GPU="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader | head -1)" SERVER="vLLM $(python -c 'import importlib.metadata as m; print(m.version("vllm"))')"
echo "$(hostname) $GPU $SERVER"; date
vllm serve "$M" --served-model-name $KEY --host 127.0.0.1 --port $PORT "${F[@]}" > $B/logs/server-$SLURM_JOB_ID.log 2>&1 &
SRV=$!
for i in $(seq 240); do
  curl -sf -m 3 $URL/health >/dev/null && break
  kill -0 $SRV 2>/dev/null || { echo SERVER DIED; tail -60 $B/logs/server-$SLURM_JOB_ID.log; exit 1; }
  sleep 5
done
curl -sf -m 3 $URL/health >/dev/null || { echo SERVER NOT READY; exit 1; }
echo ready; date
if [ "$NAME" != @queue ]; then python $HERE/ask.py $NAME $KEY $PAR; else while N=$(python fileq.py next $KEY); [ -n "$N" ]; do echo "== $N"; date; python ask.py $N $KEY $PAR || sleep 20; done; fi
