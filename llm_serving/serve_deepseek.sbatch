#!/bin/bash
#SBATCH --account=lcls:default
#SBATCH --partition=hopper
#SBATCH --qos=preemptable
#SBATCH --nodelist=sdfhopper101
#SBATCH --gres=gpu:h200:4
#SBATCH --cpus-per-task=32
#SBATCH --mem=400G
#SBATCH --time=03:00:00
#SBATCH --open-mode=append
#SBATCH --job-name=deepseek-ask
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# sbatch serve_deepseek.sbatch <parallel> <request name> [<request name> ...]: one server on four H200 answers several files, one after the other (farm.py, ask.py).
# sdfhopper101 is the only H200 node with driver >= 580. The start takes about 10 minutes.
PAR=$1; shift; HERE=$HOME/claudeS3DF/llm_serving; KEY=deepseek-v4.1-flash
set -u; SRV=; B=/sdf/group/ssrl/dsokaras/llm; M=/sdf/data/ssrl/chemcat/dsokaras/models/DeepSeek-V4.1-Flash-1214
[ -e $M/CHECKED ] || { echo "model not complete"; exit 1; }
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
export XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton FLASHINFER_WORKSPACE_BASE=$B/cache/flashinfer_h200 HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 OMP_NUM_THREADS=4
export PATH=$B/env/bin:$PATH CUDA_HOME=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/cuda/13.1 VLLM_ENGINE_READY_TIMEOUT_S=7200
export CPATH=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/math_libs/13.1/targets/x86_64-linux/include      # curand.h; compiled kernels stay in cache/flashinfer_h200
hostname; date; nvidia-smi --query-gpu=name,driver_version,memory.used,memory.total --format=csv,noheader; ulimit -l; df -h /dev/shm | tail -1
DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1)
[ "$DRV" -ge 580 ] || { echo "driver $DRV is too old"; exit 1; }
[ "$DRV" -ge 595 ] || export LD_LIBRARY_PATH=$B/compat/cuda-compat
export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))')
PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
L=$B/logs/server-$SLURM_JOB_ID.log
F=(--tensor-parallel-size 4 --tokenizer-mode deepseek_v41 --reasoning-parser deepseek_v41 --engram-config '{"cpu_offload":true}' --language-model-only --max-model-len 163840 --max-num-seqs $PAR --gpu-memory-utilization 0.92 --enable-prefix-caching)
vllm serve "$M" --served-model-name $KEY --host 127.0.0.1 --port $PORT "${F[@]}" > $L 2>&1 &
SRV=$!
for i in $(seq 900); do
  curl -sf -m 3 http://127.0.0.1:$PORT/health >/dev/null && break
  kill -0 $SRV 2>/dev/null || { echo SERVER DIED; date; grep -iE 'error|exception' $L | cut -c1-400 | tail -25; exit 1; }
  sleep 10
done
curl -sf -m 3 http://127.0.0.1:$PORT/health >/dev/null || { echo NOT READY; tail -20 $L; exit 1; }
echo ready; date; nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader
grep -iE 'KV cache size|Maximum concurrency|Model loading took|attention backend|Engram' $L | cut -c1-240 | sort -u | head -20
export URL=http://127.0.0.1:$PORT NGPU=4 FLAGS="${F[*]}" WEIGHTS="maker's published checkpoint, unchanged"
export GPU="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader | head -1)"
export SERVER="vLLM $(python -c 'import importlib.metadata as m; print(m.version("vllm"))')"
for N in "$@"; do echo "== $N"; date; python $HERE/ask.py $N $KEY $PAR; done; date
