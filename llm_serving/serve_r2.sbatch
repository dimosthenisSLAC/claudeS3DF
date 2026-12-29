#!/bin/bash
#SBATCH --account=lcls:default
#SBATCH --partition=hopper
#SBATCH --qos=preemptable
#SBATCH --nodelist=sdfhopper101
#SBATCH --open-mode=append
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# Round 2 of the comparison (COMPARISON_RECORD.md in the exchange repository). Sent by r2.sh, which sets the cards, CPUs, memory and time.
# EXTRA="<file>:<key>:<number of seeds> ..." (environment): these come before all others
# serve_r2.sbatch <muse|deepseek> "<key of ask.py> ..." "<request file> ..."      same window (163,840) and 128 requests at once for both models; made-up questions first, then the files
WHICH=$1; KEYS=$2; FILES=$3; HERE=$HOME/claudeS3DF/llm_serving; B=/sdf/group/ssrl/dsokaras/llm; set -u; SRV=
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
export XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 PATH=$B/env/bin:$PATH
DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1); [ "$DRV" -ge 595 ] || { echo "driver $DRV"; exit 1; }
export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))'); PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
F=(--max-model-len 163840 --max-num-seqs 128 --gpu-memory-utilization 0.92 --enable-prefix-caching)
if [ $WHICH = deepseek ]; then
  M=/sdf/data/ssrl/chemcat/dsokaras/models/DeepSeek-V4.1-Flash-1214; [ -e $M/CHECKED ] || exit 1; NAME=deepseek-v4.1-flash; export NGPU=4 OMP_NUM_THREADS=4 WEIGHTS="maker's published checkpoint, unchanged"
  export FLASHINFER_WORKSPACE_BASE=$B/cache/flashinfer_h200 CUDA_HOME=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/cuda/13.1 VLLM_ENGINE_READY_TIMEOUT_S=7200 CPATH=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/math_libs/13.1/targets/x86_64-linux/include
  F=(--tensor-parallel-size 4 --tokenizer-mode deepseek_v41 --reasoning-parser deepseek_v41 --engram-config '{"cpu_offload":true}' --language-model-only "${F[@]}")
else
  M=$B/models/Muse-Glimmer-1.5-30B-NVFP4; NAME=muse-glimmer-1.5; export NGPU=1 OMP_NUM_THREADS=1 WEIGHTS="maker's NVFP4 checkpoint"
  F=(--reasoning-parser muse_glimmer --limit-mm-per-prompt '{"image":0,"video":0}' "${F[@]}")
fi
export URL=http://127.0.0.1:$PORT FLAGS="${F[*]}" GPU="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader | head -1)" SERVER="vLLM $(python -c 'import importlib.metadata as m; print(m.version("vllm"))')"
L=$B/logs/server-$SLURM_JOB_ID.log; echo "$(hostname) $GPU $SERVER | $FLAGS"; date
vllm serve "$M" --served-model-name $NAME --host 127.0.0.1 --port $PORT "${F[@]}" > $L 2>&1 & SRV=$!
for i in $(seq 900); do curl -sf -m 3 $URL/health > /dev/null && break; kill -0 $SRV 2>/dev/null || { echo SERVER DIED; grep -aiE 'error|exception' $L | cut -c1-400 | tail -25; exit 1; }; sleep 5; done
curl -sf -m 3 $URL/health > /dev/null || { echo NOT READY; exit 1; }
echo ready; date; cd $HERE; grep -aE 'Backends selected|KV cache size| linear +\|| moe +\||unquantized' $L | sed 's/^([^)]*) *//' | cut -c1-240 | sort -u | head -12
python probe_r2.py $NAME $KEYS
for x in ${EXTRA:-}; do IFS=: read N K S <<< "$x"; echo "== $N $K, first $S seeds"; date; SEEDS=$S python ask.py $N $K 128; done
for K in $KEYS; do for N in $FILES; do echo "== $N $K"; date; python ask.py $N $K 128; done; done; date
