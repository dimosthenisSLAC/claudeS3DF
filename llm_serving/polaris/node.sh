#!/bin/bash
# node.sh <settings file>: started once per node by mpiexec; one part of the vLLM server
. "$1"; R=${PALS_RANKID:-${PMI_RANK:?no rank}}
IP=$(ip -4 -o addr show hsn0 | awk '{print $4}' | cut -d/ -f1 | head -1)
T=$(mktemp -d "$NODETMP/llm.XXXXXX"); P=; trap '[ -n "$P" ] && { kill $P; wait $P; } 2>/dev/null; rm -rf "$T"' EXIT; trap 'exit 1' TERM INT
export VLLM_HOST_IP=$IP GLOO_SOCKET_IFNAME=hsn0 NCCL_SOCKET_IFNAME=hsn XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton FLASHINFER_WORKSPACE_BASE=$T/flashinfer TMPDIR=$T
export HF_HOME=$D/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 OMP_NUM_THREADS=4 VLLM_ENGINE_READY_TIMEOUT_S=3000 VLLM_PP_LAYER_PARTITION=$PART
export PATH=$D/env/bin:$CUDA_HOME/bin:$PATH CPATH=$CUDA_HOME/include
[ -x /usr/bin/g++-14 ] && export CC=/usr/bin/gcc-14 CXX=/usr/bin/g++-14 NVCC_CCBIN=/usr/bin/g++-14      # the default g++ 7.5 is too old for the kernels compiled at the start
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY
echo "node $R $(hostname) $IP"; nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader | head -1; ulimit -l; free -g | sed -n 2p; df -h /dev/shm | tail -1
H=(); [ "$R" = 0 ] && H=(--host 127.0.0.1 --port $PORT) || H=(--headless)
vllm serve "$M" --served-model-name deepseek-v4.1-flash "${H[@]}" --nnodes $NN --node-rank $R --master-addr $HEAD --master-port $MPORT --tensor-parallel-size $TP --pipeline-parallel-size $PP \
  --tokenizer-mode deepseek_v41 --reasoning-parser deepseek_v41 --engram-config '{"cpu_offload":true}' --language-model-only --max-model-len 163840 --max-num-seqs $PAR --gpu-memory-utilization $MEM --enable-prefix-caching &
P=$!; wait $P
