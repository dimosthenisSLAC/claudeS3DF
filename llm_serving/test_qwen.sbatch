#!/bin/bash
#SBATCH --account=lcls:default
#SBATCH --partition=hopper
#SBATCH --qos=preemptable
#SBATCH --nodelist=sdfhopper101
#SBATCH --requeue
#SBATCH --nice=1000
#SBATCH --open-mode=append
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# sbatch --gres=gpu:h200:<n> ... test_qwen.sbatch <size> ...     loads each size once on <n> cards and asks made-up questions (probe_qwen.py); no request file. A size with a result is not done again.
HERE=$HOME/claudeS3DF/llm_serving; B=/sdf/group/ssrl/dsokaras/llm; O=${OUT:-$B/runs_test/qwen3.5}; mkdir -p $O; set -u; SRV=
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
export XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 PATH=$B/env/bin:$PATH VLLM_ENGINE_READY_TIMEOUT_S=7200
N=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1; export FLASHINFER_WORKSPACE_BASE=$T CUDA_HOME=$N/cuda/13.1 CPATH=$N/math_libs/13.1/targets/x86_64-linux/include      # the sampler is compiled at the first start; not in home
export NGPU=$(nvidia-smi -L | wc -l) GPU="$(nvidia-smi --query-gpu=name,driver_version --format=csv,noheader | head -1)" SERVER="vLLM $(python -c 'import importlib.metadata as m; print(m.version("vllm"))')"; [ $NGPU -gt 1 ] && export OMP_NUM_THREADS=4 || export OMP_NUM_THREADS=1
cd $HERE; echo "$(hostname) $NGPU x $GPU $SERVER"; BAD=0
for S in "$@"; do
  [ -s $O/$S.json ] && { echo "$S: has a result"; continue; }; M=/sdf/data/ssrl/chemcat/dsokaras/models/Qwen3.5-$S; [ -e $M/CHECKED ] || { echo "$S: not downloaded or not checked"; BAD=1; continue; }
  export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))'); PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
  F=(--tensor-parallel-size $NGPU --reasoning-parser qwen3 --language-model-only --max-model-len 163840 --max-num-seqs 128 --gpu-memory-utilization 0.92 --enable-prefix-caching)
  export URL=http://127.0.0.1:$PORT FLAGS="${F[*]}"; L=$B/logs/server-$SLURM_JOB_ID-qwen$S.log; echo "== $S | $FLAGS"; date; t=$SECONDS
  vllm serve "$M" --served-model-name qwen --host 127.0.0.1 --port $PORT "${F[@]}" > $L 2>&1 & SRV=$!
  OK=0; for i in $(seq 700); do curl -sf -m 3 $URL/health > /dev/null && { OK=1; break; }; kill -0 $SRV 2>/dev/null || break; sleep 3; done
  if [ $OK = 1 ]; then export LOAD=$((SECONDS-t)); echo "ready after $LOAD s"; grep -aiE 'KV cache size|unquantized' $L | sed 's/^([^)]*) *//' | cut -c1-240 | sort -u | head -4; python probe_qwen.py $S $O/$S.json.part && mv $O/$S.json.part $O/$S.json || { echo "$S: PROBE FAILED"; BAD=1; }
  else echo "$S: SERVER DID NOT START"; grep -aiE 'error|exception' $L | cut -c1-400 | tail -12; BAD=1; fi
  kill $SRV 2>/dev/null; wait $SRV 2>/dev/null; SRV=; sleep 10
done; date; exit $BAD
