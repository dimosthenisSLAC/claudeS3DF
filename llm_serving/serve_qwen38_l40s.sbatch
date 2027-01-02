#!/bin/bash
#SBATCH --account=ssrl:isaac
#SBATCH --partition=ada
#SBATCH --qos=preemptable
#SBATCH --exclude=sdfada008
#SBATCH --gres=gpu:2
#SBATCH --cpus-per-task=4
#SBATCH --mem=48G
#SBATCH --time=2:30:00
#SBATCH --job-name=qwen38
#SBATCH --open-mode=append
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# sbatch serve_qwen38_l40s.sbatch "<key of ask.py> ..." ["<request file> ..."]     Qwen3.8-27B on two L40S: made-up questions at each level (probe_r2.py), then the files, level by level
KEYS=$1; FILES=${2:-}; B=/sdf/group/ssrl/dsokaras/llm; set -u; SRV=; M=/sdf/data/ssrl/chemcat/dsokaras/models/Qwen3.8-27B; [ -e $M/CHECKED ] || { echo "not downloaded or not checked"; exit 1; }
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1); [ "$DRV" -ge 580 ] || { echo "driver $DRV is too old"; exit 1; }
[ "$DRV" -lt 595 ] && export LD_LIBRARY_PATH=$B/compat/cuda-compat
N=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1; export FLASHINFER_WORKSPACE_BASE=$T CUDA_HOME=$N/cuda/13.1 CPATH=$N/math_libs/13.1/targets/x86_64-linux/include
export XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 PATH=$B/env/bin:$PATH OMP_NUM_THREADS=4 NGPU=2 WEIGHTS="maker's 16-bit weights"
export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))'); PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
F=(--tensor-parallel-size 2 --reasoning-parser qwen3 --language-model-only --max-model-len 163840 --max-num-seqs 128 --gpu-memory-utilization 0.92 --enable-prefix-caching)
export URL=http://127.0.0.1:$PORT FLAGS="${F[*]}" GPU="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader | head -1)" SERVER="vLLM $(python -c 'import importlib.metadata as m; print(m.version("vllm"))')"
L=$B/logs/server-$SLURM_JOB_ID.log; echo "$(hostname) 2 x $GPU $SERVER | $FLAGS"; date; t=$SECONDS
vllm serve "$M" --served-model-name qwen3.8-27b --host 127.0.0.1 --port $PORT "${F[@]}" > $L 2>&1 & SRV=$!
for i in $(seq 700); do curl -sf -m 3 $URL/health > /dev/null && break; kill -0 $SRV 2>/dev/null || { echo SERVER DIED; grep -aiE 'error|exception' $L | cut -c1-400 | tail -15; exit 1; }; sleep 3; done
curl -sf -m 3 $URL/health > /dev/null || { echo NOT READY; exit 1; }
echo "ready after $((SECONDS-t)) s"; grep -aE 'KV cache size' $L | sed 's/^([^)]*) *//' | cut -c1-200 | head -2; cd $HOME/claudeS3DF/llm_serving
python probe_r2.py qwen3.8-27b $KEYS
if [ "$FILES" = @queue ]; then while N=$(python fileq.py next $KEYS); [ -n "$N" ]; do echo "== $N $KEYS"; date; python ask.py $N $KEYS 128 || sleep 20; done; FILES=; fi      # @queue: the files of the list of keep.py
for K in $KEYS; do for N in $FILES; do echo "== $N $K"; date; python ask.py $N $K 128; done; done; date
