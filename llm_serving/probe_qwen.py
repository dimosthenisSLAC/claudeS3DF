"""Made-up questions only, 128 at once: does a Qwen3.5 size load, finish, loop, how fast?   python probe_qwen.py <size> <result file>
The Qwen models are left out of ask.py on purpose: no request file may be answered by them before the main session says so."""
import concurrent.futures as cf, json, os, statistics as st, sys, time, urllib.request
from probe_r2 import Q
U, K = os.environ['URL'], os.environ['VLLM_API_KEY']; size, dst = sys.argv[1:]
S = dict(temperature=1.0, top_p=0.95, top_k=20, min_p=0.0, presence_penalty=1.5, max_tokens=128000)      # the maker's values for thinking mode, general text; limit of round 2
def post(p, b):
    q = urllib.request.Request(U + p, json.dumps(b).encode(), {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + K})
    return json.load(urllib.request.urlopen(q, timeout=3 * 3600))
base = dict(model='qwen', chat_template_kwargs=dict(enable_thinking=True))
d = post('/tokenize', dict(base, messages=[dict(role='user', content='Hello')])); start = post('/detokenize', dict(model='qwen', tokens=d['tokens']))['prompt']
def one(j):
    n, s = j; t = time.time(); d = post('/v1/chat/completions', dict(base, messages=[dict(role='user', content=Q[n][0])], seed=s, **S)); c = d['choices'][0]; m = c['message']; a, r = m.get('content') or '', m.get('reasoning') or ''
    return dict(question=n, seed=s, finish=c['finish_reason'], right=Q[n][1].lower() in a.lower().replace(',', ''), empty=not a.strip(), tokens=d['usage']['completion_tokens'], seconds=round(time.time() - t, 1), end_if_cut=(r + a)[-300:] if c['finish_reason'] != 'stop' else '')
t0 = time.time()
with cf.ThreadPoolExecutor(128) as p: R = list(p.map(one, [(n, s) for s in range(1, 23) for n in range(len(Q))]))      # 22 x 6 = 132
w = time.time() - t0; T = sorted(r['tokens'] for r in R)
out = dict(size=size, prompt_start=start, sampling=S, gpu=os.environ['GPU'], cards=int(os.environ['NGPU']), server=os.environ['SERVER'], flags=os.environ['FLAGS'], load_seconds=int(os.environ['LOAD']), answers=len(R), finished=sum(r['finish'] == 'stop' for r in R), right=sum(r['right'] for r in R),
           empty=sum(r['empty'] for r in R), median_tokens=st.median(T), p90_tokens=T[int(.9 * len(T))], longest=T[-1], wall_seconds=round(w, 1), tokens_per_second=round(sum(T) / w), one_answer_tokens_per_second=round(st.median(r['tokens'] / r['seconds'] for r in R if r['seconds']), 1))
json.dump(dict(out, each=R), open(dst, 'w'), indent=1, ensure_ascii=False); print(json.dumps(out), flush=True)
