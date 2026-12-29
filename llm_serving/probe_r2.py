"""Made-up questions only: is the thinking level passed on, are the answers right, how long are they?   python probe_r2.py <served name> <key of ask.py> [...]"""
import concurrent.futures as cf, json, os, sys, time, urllib.request
import ask
U, K = os.environ['URL'], os.environ['VLLM_API_KEY']
def post(p, b):
    q = urllib.request.Request(U + p, json.dumps(b).encode(), {'Content-Type': 'application/json', 'Authorization': 'Bearer ' + K})
    return json.load(urllib.request.urlopen(q, timeout=1500))
Q = [('What is 17 x 23? Answer with the number only.', '391'), ('A train leaves at 9:40 and arrives at 11:55. How long is the trip? Answer like 1 h 05 min.', '2 h 15 min'),
     ('How many positive integers below 1000 are divisible by 7 but not by 5? Answer with the number only.', '114'), ('Three boxes are labelled Apples, Oranges, Mixed; every label is wrong. You draw an apple from the box labelled Mixed. What is in the box labelled Oranges? One word.', 'mixed'),
     ('What is the sum of all primes below 60? Answer with the number only.', '440'), ('In how many ways can 8 people sit at a round table if two of them must not sit side by side? Answer with the number only.', '3600')]
for key in sys.argv[2:] if __name__ == '__main__' else []:      # probe_qwen.py takes the questions from here
    M = ask.MODELS[key]; base = dict(model=M['served'], **M['think'])
    try:
        d = post('/tokenize', dict(base, messages=[dict(role='user', content='Hello')])); print(key, '| start of the prompt:', repr(post('/detokenize', dict(model=M['served'], tokens=d['tokens']))['prompt'])[:330], flush=True)
    except Exception as e: print(key, 'tokenize:', repr(e)[:200])
    def one(q):
        t = time.time(); d = post('/v1/chat/completions', dict(base, messages=[dict(role='user', content=q[0])], seed=1, **ask.sampling(M))); c = d['choices'][0]
        return q[1].lower() in (c['message']['content'] or '').lower().replace(',', ''), c['finish_reason'], d['usage']['completion_tokens'], round(time.time() - t, 1)
    with cf.ThreadPoolExecutor(6) as p: print(key, ask.sampling(M), M['think'], list(p.map(one, Q)), flush=True)
