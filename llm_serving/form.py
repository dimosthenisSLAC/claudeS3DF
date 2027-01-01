"""form.py <file> ...: length and form only (does the answer parse as JSON, how many top-level entries); no content is shown"""
import json,sys,glob,re
for n in sys.argv[1:]:
    for f in sorted(glob.glob(f'/sdf/group/ssrl/dsokaras/llm/runs/{n}__muse-glimmer-1.5-medium/*.jsonl')):
        for a in sorted(map(json.loads,open(f)),key=lambda a:a['id']):
            t=a['answer'].strip(); m=re.search(r'```(?:json)?\s*(.*?)```',t,re.S); b=m.group(1) if m else t
            try: d=json.loads(b); r=f"JSON ok, {type(d).__name__} {len(d)}"+(' lists '+str([len(v) for v in d.values() if isinstance(v,list)]) if isinstance(d,dict) else '')
            except Exception as e:
                try: L=[json.loads(x) for x in b.splitlines() if x.strip()]; r=f'JSON lines ok, {len(L)}'
                except Exception: r='NOT JSON: '+str(e)[:60]
            print(n,a['id'],a['finish'],'tokens',a['tokens_out'],'characters',len(t),'|',r)
