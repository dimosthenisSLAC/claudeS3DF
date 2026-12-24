"""How the thinking ended in trial_steps, per Nemotron setting. Looks at lengths and endings only, not at the content of answers."""
import glob, json, os, statistics as st
import farm
for v in ('2k', '8k', '16k', 'nobudget'):
    d = f'{farm.RUNS}/trial_steps__nemotron-3.5-lightning-30b-{v}'
    A = [a for i, a in farm.answers(d).items() if '__outcome__' in i]
    if not A:
        continue
    forced = sum('The thinking budget is used up.' in a['reasoning'] for a in A)
    inside = sum(a['finish'] == 'length' and not a['answer'].strip() for a in A)       # cut while still thinking
    t = sorted(a['tokens_out'] for a in A)
    S = [json.load(open(f)) for f in glob.glob(d + '/*.settings.json')]
    print(v, dict(answers=len(A), ended_by_itself=len(A) - forced - inside, forced=forced, cut_in_thinking=inside, cut=sum(a['finish'] == 'length' for a in A), empty=sum(not a['answer'].strip() for a in A), no_reasoning=sum(not a['reasoning'].strip() for a in A),
                  out_median=st.median(t), out_max=t[-1], per_min=[round(60 * s['asked_in_this_run'] / max(1, s['seconds_of_this_run']), 1) for s in S], slowest_s=max(a['seconds'] for a in A)))
