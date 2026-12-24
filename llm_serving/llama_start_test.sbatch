#!/bin/bash
#SBATCH --account=ssrl:isaac
#SBATCH --partition=ada
#SBATCH --gres=gpu:2
#SBATCH --cpus-per-task=6
#SBATCH --mem=64G
#SBATCH --time=00:45:00
#SBATCH --job-name=llama-test
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# Does Llama 4 Scout (4 bits) start on two L40S and answer? Made-up questions only, nothing from the paper. sbatch -x sdfada008 llama_start_test.sbatch
set -u; SRV=; B=/sdf/group/ssrl/dsokaras/llm; M=$B/models/Llama-4-Scout-17B-16E-Instruct-w4a16
T=$(mktemp -d "${TMPDIR:-/tmp}/llm.XXXXXX"); trap '[ -n "$SRV" ] && { kill $SRV; wait $SRV; } 2>/dev/null; rm -rf "$T"' EXIT
export XDG_CACHE_HOME=$T/xdg VLLM_CACHE_ROOT=$T/vllm TRITON_CACHE_DIR=$T/triton HF_HOME=$B/cache/hf HF_HUB_OFFLINE=1 VLLM_NO_USAGE_STATS=1 OMP_NUM_THREADS=1 PATH=$B/env/bin:$PATH
DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1)
[ "$DRV" -ge 580 ] || { echo "driver $DRV is too old"; exit 1; }
[ "$DRV" -ge 595 ] || export LD_LIBRARY_PATH=$B/compat/cuda-compat
export VLLM_API_KEY=$(python -c 'import secrets; print(secrets.token_hex(16))')
PORT=$(python -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
hostname; date
vllm serve "$M" --served-model-name llama --host 127.0.0.1 --port $PORT --tensor-parallel-size 2 --max-model-len 24576 --max-num-seqs 64 --gpu-memory-utilization 0.92 \
  --limit-mm-per-prompt '{"image":0}' > $B/logs/server-$SLURM_JOB_ID.log 2>&1 &
SRV=$!
for i in $(seq 420); do
  curl -sf -m 3 http://127.0.0.1:$PORT/health >/dev/null && break
  kill -0 $SRV 2>/dev/null || { echo SERVER DIED; grep -iE 'error|exception' $B/logs/server-$SLURM_JOB_ID.log | tail -15; exit 1; }
  sleep 5
done
curl -sf -m 3 http://127.0.0.1:$PORT/health >/dev/null || { echo NOT READY; tail -20 $B/logs/server-$SLURM_JOB_ID.log; exit 1; }
echo ready; date; nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader
grep -E 'KV cache size|Maximum concurrency|Model loading took' $B/logs/server-$SLURM_JOB_ID.log | cut -c1-200
URL=http://127.0.0.1:$PORT python - <<'P'
import concurrent.futures as c, json, os, time, urllib.request
def ask(q, n):
    b = json.dumps(dict(model='llama', messages=[dict(role='user', content=q)], max_tokens=n, temperature=1.0, top_p=0.95, seed=1000)).encode()
    r = urllib.request.Request(os.environ['URL'] + '/v1/chat/completions', b, {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + os.environ['VLLM_API_KEY']})
    d = json.load(urllib.request.urlopen(r, timeout=600)); return d['choices'][0]['message']['content'], d['choices'][0]['finish_reason'], d['usage']['completion_tokens']
print(ask('What is 17 times 23? Answer with the number only.', 50)); print(ask('Name the chemical symbol of copper and its atomic number, in one line.', 50))
t = time.time()
with c.ThreadPoolExecutor(32) as p: R = list(p.map(lambda i: ask(f'Write a short text about the number {i}.', 300), range(32)))
print('32 at once:', round(sum(r[2] for r in R) / (time.time() - t)), 'tokens/s')
P
