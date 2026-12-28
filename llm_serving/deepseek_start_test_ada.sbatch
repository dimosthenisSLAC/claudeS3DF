#!/bin/bash
#SBATCH --account=lcls:xpplx4919
#SBATCH --partition=ada
#SBATCH --qos=preemptable
#SBATCH --exclude=sdfada008
#SBATCH --nodes=1
#SBATCH --gres=gpu:8
#SBATCH --cpus-per-task=24
#SBATCH --mem=360G
#SBATCH --time=01:00:00
#SBATCH --open-mode=append
#SBATCH --job-name=deepseek-ada
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# Does DeepSeek-V4.1-Flash-1214 also start on eight L40S of one ada node (LCLS may use only one H200 node at a time) and answer? Made-up questions only, nothing from the paper.
# Options: as on the H200, but tensor parallel 2 in 4 stages; tensor parallel 8 pads the experts by a third and does not fit (Engram tables in main memory); text only.
set -u; SRV=; B=/sdf/group/ssrl/dsokaras/llm; M=/sdf/data/ssrl/chemcat/dsokaras/models/DeepSeek-V4.1-Flash-1214
[ -e $M/CHECKED ] || { echo "model not complete"; exit 1; }
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
export XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton FLASHINFER_WORKSPACE_BASE=$B/cache/flashinfer_l40s HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 OMP_NUM_THREADS=4
export PATH=$B/env/bin:$PATH CUDA_HOME=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/cuda/13.1 VLLM_ENGINE_READY_TIMEOUT_S=7200
export CPATH=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/math_libs/13.1/targets/x86_64-linux/include      # curand.h; compiled kernels stay in cache/flashinfer_l40s
hostname; date; nvidia-smi --query-gpu=name,driver_version,memory.used,memory.total --format=csv,noheader; ulimit -l; df -h /dev/shm | tail -1
DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1)
[ "$DRV" -ge 580 ] || { echo "driver $DRV is too old"; exit 1; }
[ "$DRV" -ge 595 ] || export LD_LIBRARY_PATH=$B/compat/cuda-compat
export PYTHONPATH=$HOME/claudeS3DF/llm_serving/no_cutedsl      # Triton kernels instead of CuteDSL, which needs sm_90
export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))')
PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
L=$B/logs/server-$SLURM_JOB_ID.log
vllm serve "$M" --served-model-name deepseek --host 127.0.0.1 --port $PORT --tensor-parallel-size 2 --pipeline-parallel-size 4 --tokenizer-mode deepseek_v41 --reasoning-parser deepseek_v41 \
  --engram-config '{"cpu_offload":true}' --language-model-only --max-model-len ${CTX:-163840} --max-num-seqs 64 --gpu-memory-utilization 0.92 --enable-prefix-caching > $L 2>&1 &
SRV=$!
for i in $(seq 900); do
  curl -sf -m 3 http://127.0.0.1:$PORT/health >/dev/null && break
  kill -0 $SRV 2>/dev/null || { echo SERVER DIED; date; grep -iE 'error|exception' $L | cut -c1-400 | tail -25; exit 1; }
  sleep 10
done
curl -sf -m 3 http://127.0.0.1:$PORT/health >/dev/null || { echo NOT READY; tail -20 $L; exit 1; }
echo ready; date; nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader
grep -iE 'KV cache size|Maximum concurrency|Model loading took|attention backend|Engram' $L | cut -c1-240 | sort -u | head -20
URL=http://127.0.0.1:$PORT python - <<'P'
import concurrent.futures as c, json, os, time, urllib.request
def ask(q, n, **k):
    b = json.dumps(dict(model='deepseek', messages=[dict(role='user', content=q)], max_tokens=n, temperature=1.0, top_p=1.0, seed=1000, **k)).encode()
    r = urllib.request.Request(os.environ['URL'] + '/v1/chat/completions', b, {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + os.environ['VLLM_API_KEY']})
    t = time.time(); d = json.load(urllib.request.urlopen(r, timeout=1800)); m = d['choices'][0]['message']
    return m.get('content'), len(m.get('reasoning') or ''), d['choices'][0]['finish_reason'], d['usage']['prompt_tokens'], d['usage']['completion_tokens'], round(time.time() - t, 1)
print('answer, length of the reasoning, finish, tokens in, tokens out, seconds')
off = dict(chat_template_kwargs=dict(thinking=False))
print(ask('What is 17 times 23? Answer with the number only.', 50, **off))
print(ask('What is 17 times 23? Answer with the number only.', 4000))
print(ask('A train leaves at 14:35 and arrives at 17:10 after a stop of 20 minutes. How long was it moving? One line.', 8000))
print(ask('Explain in five sentences why copper is the usual catalyst for making ethylene from CO2 by electrolysis.', 8000))
text = ' '.join(f'Box {i} holds {(i * 7919) % 1000} screws.' for i in range(9000))
print('long prompt, right is', (4321 * 7919) % 1000, ask(text + '\n\nHow many screws does box 4321 hold? Answer with the number only.', 4000))
for n in (1, 16, 64):
    t = time.time()
    with c.ThreadPoolExecutor(n) as p: R = list(p.map(lambda i: ask(f'Write a short text about the number {i}.', 500, **off), range(n)))
    print(n, 'at once:', round(sum(r[4] for r in R) / (time.time() - t)), 'tokens/s')
P
date
