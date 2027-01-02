"""Send every request of a file to a local vLLM server; one answer line per id, never asked twice.
    python ask.py <request name> <model key> <parallel>      URL, VLLM_API_KEY and SLURM_JOB_ID come from the environment
Several jobs can work on the same file, see farm.py.
Prompts go out unchanged. Only technical failures are sent again; cut answers are kept."""
import asyncio, hashlib, itertools, json, os, sys, time
import aiohttp
import farm

SAMPLING = dict(temperature=1.0, top_p=0.95, top_k=64, max_tokens=int(os.environ.get('MAXTOK') or 16000))      # as in benchmark_steps/run.py; MAXTOK=32000 only for files that ask for it (e57 and the writer files after it)
END = '\n\nThe thinking budget is used up. I stop thinking now and give the final answer in exactly the form asked for.\n'
MODELS = {
    'muse-glimmer-1.5-medium': dict(repo='meta-models/Muse-Glimmer-1.5-30B-NVFP4', revision='10be8b0abc62ea899ac715f7d9ad29517b203604',
                                    think=dict(reasoning_effort='medium')),
}
NEMOTRON = dict(repo='nvidia/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-NVFP4', revision='bee7596271d1495f6992ae224aefde4410e816b8')
for name, budget in (('2k', 2000), ('8k', 8000), ('16k', 16000)):      # after the thinking there are always 14,000 tokens left for the answer, as with 2k
    MODELS['nemotron-3.5-lightning-30b-' + name] = dict(NEMOTRON, think=dict(thinking_token_budget=budget), budget_message=END, max_tokens=budget + 14000)
MODELS['nemotron-3.5-lightning-30b-nobudget'] = dict(NEMOTRON, think={}, max_tokens=None)      # None: up to the end of the context window

MODELS['deepseek-v4.1-flash'] = dict(repo='deepseek-ai/DeepSeek-V4.1-Flash-1214', revision='1589ebaad349c28fa53ee02584ff0b48c1728522', think=dict(chat_template_kwargs=dict(thinking=True)),
                                     sampling=dict(top_p=1.0, top_k=None))      # the maker's values; benchmark asked for by Dimos, 27 December 2026

# Second round of the comparison (plan 273f1fd of the main session, COMPARISON_RECORD.md in the exchange repository), 29 December 2026: all levels of both models, 128,000 tokens, H200, window 163,840, 128 at once
for e in ('low', 'high', 'max'):
    MODELS[f'deepseek-v4.1-flash-{e}-r2'] = dict(MODELS['deepseek-v4.1-flash'], served='deepseek-v4.1-flash', max_tokens=128000, think=dict(chat_template_kwargs=dict(thinking=True, reasoning_effort=e)))
for e in ('low', 'medium', 'high', 'xhigh'):
    MODELS[f'muse-glimmer-1.5-{e}-r2'] = dict(MODELS['muse-glimmer-1.5-medium'], served='muse-glimmer-1.5', max_tokens=128000, think=dict(reasoning_effort=e))

# Settings of the main session, 30 December 2026 (the maker's for thinking mode). 'only': no real questions before the wording is frozen, so only files whose name starts like this
for e in ('low', 'medium', 'xhigh'):
    MODELS[f'qwen3.8-27b-{e}'] = dict(repo='Qwen/Qwen3.8-27B', revision='37561816e66b5b9153b1b64c10968c18c1e6f4a0', served='qwen3.8-27b', max_tokens=128000, think=dict(reasoning_effort=e),
                                      sampling=dict(top_k=20, min_p=0.0, presence_penalty=0.0), only=('load_', 'e87_bar', 'e88_open_readers', 'e89_bar', 'e93_bar', 'e94_open', 'e95_lists', 'e96_ground', 'e97_sides_wide', 'e99_lists', 'e100_bar', 'e101_blocks', 'e102_direct', 'e104_bar', 'e105_bar', 'e106_bar', 'e107_sides_51', 'e109_bar', 'e110_fits_bar', 'e111_fits_wide', 'e112_fits_bar', 'e113_fits_wide', 'e114_bar', 'e115_outside_bar', 'e116_bar_added', 'e117_bar_1', 'e117_bar_2', 'e119_look', 'e119_bar_2', 'e120_kinds', 'e120_kinds_controls', 'e121_kinds', 'e121_kinds_controls', 'e122_kinds', 'e122_kinds_controls', 'e123_pairs', 'e124_kinds', 'e124_kinds_controls', 'e125_pairs', 'e125_pairs_rest', 'e126_kinds', 'e126_kinds_single'))      # e87 to e89, e93 to e97, e99 to e117, e119, e120, e121, e122, e123, e124, e125, e126: main session, 1 January 2027

# e140_efforts (main session, 2 January 2027): the other three levels of Muse on L40S, limit and window of round 2 and of the medium files since e100
for e in ('low', 'high', 'xhigh'):
    MODELS[f'muse-glimmer-1.5-{e}'] = dict(MODELS['muse-glimmer-1.5-medium'], max_tokens=128000, think=dict(reasoning_effort=e))
ONE_SEED = {'e140_efforts': 15500}      # the file names no seed, the message does: this one for every request


def sampling(M):
    S = dict(SAMPLING, max_tokens=M.get('max_tokens', SAMPLING['max_tokens'])) | M.get('sampling', {})
    return {k: v for k, v in S.items() if v is not None}


def seed(i):                       # case__level__seed__test, the workstation used 1000 + seed
    f = i.split('__')
    return 1000 + int(f[2]) if len(f) > 2 and f[2].isdigit() else None      # None: no seed is sent, the server draws at random


async def main(name, key, n):
    M, url, job = MODELS[key], os.environ['URL'], os.environ['SLURM_JOB_ID']
    if not name.startswith(M.get('only', '')):
        sys.exit(f'{key} may only answer files that start with {M["only"]}')
    d = f'{farm.RUNS}/{name}__{key}'
    os.makedirs(d + '/claims', exist_ok=True)
    dst, R = f'{d}/{job}.jsonl', farm.requests(name)
    if name in ONE_SEED:
        R = [dict(r, seed=ONE_SEED[name]) for r in R]
    done = set(farm.answers(d))
    todo = [r for r in R if r['id'] not in done]
    steps = [s.split(',') for s in os.environ.get('ASK_FIRST', '').split(';')]      # ASK_FIRST='<text>[,<text>][;<text>...]': ids with a text of the first step first, then those of the second, the rest in file order
    todo.sort(key=lambda r: next((i for i, s in enumerate(steps) if any(t in r['id'] for t in s)), len(steps)))
    print(f'{len(R)} requests, {len(done)} already answered, {len(todo)} open or with another job', flush=True)
    def my_share():                       # the next request that no job has claimed; the copies of one prompt are claimed together, so that they share the prefix cache of one card
        for _, g in itertools.groupby(todo, key=lambda r: r.get('group', r['id'])):
            yield from [r for r in g if farm.claim(d, r['id'], job)]
    queue, start, failed, times = my_share(), time.time(), {}, []
    stamp = time.strftime('%Y-%m-%dT%H:%M:%S%z')
    EARLIER.update(earlier(dst))
    out = open(dst, 'a')
    rule = f'{ONE_SEED[name]} for every request' if name in ONE_SEED else 'the seed of each line' if 'seed' in R[0] else '1000 + the seed in the id' if seed(R[0]['id']) is not None else 'none given, none sent'
    settings(M, dst, stamp, n, 0, 0, rule)
    async with aiohttp.ClientSession(timeout=aiohttp.ClientTimeout(total=6 * 3600), connector=aiohttp.TCPConnector(limit=0),
                                     headers={'Authorization': 'Bearer ' + os.environ['VLLM_API_KEY']}) as s:
        async def one(r):
            b = dict(model=M.get('served', key), messages=[dict(role='user', content=r['prompt'])], seed=r['seed'] if 'seed' in r else seed(r['id']), **sampling(M), **M['think'])
            if b['seed'] is None:
                del b['seed']
            for k in range(3):
                t = time.time()
                try:
                    async with s.post(url + '/v1/chat/completions', json=b) as h:
                        if h.status != 200:
                            raise RuntimeError(f'{h.status} {(await h.text())[:300]}')
                        d = await h.json()
                    c, u = d['choices'][0], d['usage']
                    if c['finish_reason'] not in farm.FINISHED:      # 'abort': the server is being stopped
                        raise RuntimeError('finish ' + str(c['finish_reason']))
                    out.write(json.dumps(dict(id=r['id'], answer=c['message'].get('content') or '', reasoning=c['message'].get('reasoning') or '', prompt_sha256=hashlib.sha256(b['messages'][0]['content'].encode()).hexdigest(),
                                                  finish=c['finish_reason'], tokens_in=u['prompt_tokens'],
                                              tokens_out=u['completion_tokens'], seconds=round(time.time() - t, 1)), ensure_ascii=False) + '\n')
                    out.flush()
                    times.append((time.time() - start, u['completion_tokens']))
                    if len(times) % 20 == 0:
                        print(f'{len(times)} answers {times[-1][0]:.0f} s', flush=True)
                    return
                except Exception as e:
                    failed[r['id']] = repr(e)[:300]
                    await asyncio.sleep(5 * (k + 1))

        async def worker():
            for r in queue:                       # shared by all workers
                await one(r)
        await asyncio.gather(*(worker() for _ in range(n)))
    wall = time.time() - start
    settings(M, dst, stamp, n, len(times), wall, rule)
    A = farm.answers(d)
    mine = [json.loads(l) for l in open(dst)]
    k = int(len(times) * 0.7)
    print(json.dumps(dict(answered_here=len(mine), cut=sum(a['finish'] == 'length' for a in mine), empty=sum(not a['answer'].strip() for a in mine), wall_s=round(wall),
                          per_min=round(60 * len(times) / max(wall, 1), 1), per_min_first_70pct=round(60 * k / times[k - 1][0], 1) if k else None, out_tok_s=round(sum(x[1] for x in times) / max(wall, 1)),
                          mean_out=round(sum(a['tokens_out'] for a in mine) / max(1, len(mine))), answered_by_all=len(A), of=len(R), failed={i: e for i, e in failed.items() if i not in A})), flush=True)


EARLIER = {}


def earlier(dst):
    """this server has asked the same file before (interrupted for another file): keep the time of those runs"""
    try:
        s = json.load(open(dst.replace('.jsonl', '.settings.json')))
        t = s.get('seconds_of_this_run') or max(0, os.path.getmtime(dst) - time.mktime(time.strptime(s['start'][:19], '%Y-%m-%dT%H:%M:%S')))      # 0: that run was stopped before its end
        return dict(first_start=s.get('first_start', s['start']), earlier_seconds=round(s.get('earlier_seconds', 0) + t, 1))
    except (OSError, ValueError, KeyError):
        return {}


def settings(M, dst, stamp, n, asked, wall, rule):
    json.dump(dict(model=M['repo'], revision=M['revision'], weights=os.environ.get('WEIGHTS', ''), server=os.environ.get('SERVER', ''), server_flags=os.environ.get('FLAGS', ''),
                   sampling=dict(sampling(M), seed=rule), thinking=dict(M['think'], **({'message_at_budget': M['budget_message']} if 'budget_message' in M else {})),
                   gpu=os.environ.get('GPU', ''), gpus=1, **({'cards_per_server': int(os.environ['NGPU'])} if int(os.environ.get('NGPU') or 1) > 1 else {}), parallel=n, start=stamp, end=time.strftime('%Y-%m-%dT%H:%M:%S%z'),
                   asked_in_this_run=asked, seconds_of_this_run=round(wall, 1), **EARLIER), open(dst.replace('.jsonl', '.settings.json'), 'w'), indent=1, ensure_ascii=False)


if __name__ == '__main__':
    asyncio.run(main(sys.argv[1], sys.argv[2], int(sys.argv[3])))
