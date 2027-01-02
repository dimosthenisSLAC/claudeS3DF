# Open models on S3DF (notebook, started 2026-12-23)

Work for Paper A: files of questions in `workstation_exchange/s3df/requests`, answers in `s3df/answers`. Rules: `s3df/README.md` there.

**Use**

    sbatch serve_ask.sbatch <request name> <muse|nemotron>            # as many times as there are cards; they share the file
    python farm.py left|release|merge <request name> <key> [level]    # release after a job was cancelled, then submit again

Python: `/sdf/group/ssrl/dsokaras/llm/env/bin/python`. Models, logs and runs: `/sdf/group/ssrl/dsokaras/llm`. A running job does not come back to questions that are released behind it: submit another one at the end.

**Where jobs can run (2026-12-23)**
- ada, `ssrl:isaac`, normal: at most 2 GPUs, 14 CPUs, 140 GB for the whole account. 1 GPU + 2 CPUs + 24 GB fits beside other jobs.
- ada, `--qos preemptable`: a second limit of its own; others can cancel these jobs. Normal jobs cancel preemptable ones without a warning.
- ampere: `lcls:prjisaac01` has 1 node, 4 GPUs. sdfampere032 has driver 575, and vLLM for CUDA 13 fails there (error 803). Other nodes not tried.
- hopper: only sdfhopper101 lists a new driver (615), `lcls:default`, preemptable. Not tried yet (jobs queued there never started).
- blackwell (B200): no account. `ssrl:chemcat` is not among our accounts.
- SLURM's GPU_DRV feature is old for ada: it says 575, the nodes seen have 580. Dry run: `sbatch --test-only` says which jobs would be cancelled.
- sdfada008: a card with uncorrectable memory errors on 2026-12-23. Excluded with `-x sdfada008`.

**Software:** vLLM nightly 0.36.0rc1.dev735 (Muse 1.5 needs a build after 2026-12-21), CUDA 13.0, cuda-compat 13.2.2. Makers' NVFP4 weights run as W4A16, one card per copy. Nemotron also needs `fi_kernels` (precompiled FlashInfer), kept apart so that Muse's setup does not change.

**Speed:** Muse medium, prompts of 6,000 tokens, 96 in parallel: 18 answers per minute per L40S. Reading prompts takes a large part of it (about 3,000 tokens/s).

**Settings per file:** the context window must hold prompt + answer (16,000). `CTX=40960` for prompts up to 24,000 tokens, `CTX=45056` with parallel 40 for up to 28,000. Default 24,576.

**Order of files:** chain jobs with `-d afterany:<job>`; `scontrol update jobid=.. dependency=..` puts a file in between. One preemptable job per file costs nothing and often finds a spare card. After a preemption: `farm.py release`, or the open questions stay blocked.

**Nemotron (stopped by Dimos, 23 December 2026):** works since 18:40. Needs in `fi_kernels` also `flashinfer-jit-cache-sm89` (the package without `sm89` is an empty shell) and `CUDA_HOME` with nvcc 13.1. 29 answers per minute per L40S at a budget of 2,000, but all 138 answers used the budget up, on the workstation too. Trials with 8k, 16k and no budget are prepared (`nemotron-8k`, ...), not run.

**Done on 23 December 2026, Muse, one evening, 2 to 4 cards:** trial_steps, repeats_30, elements_main/goal/belief/twin2/repeats/manifest90, define_main/lean. No answer cut or empty.

**Deliver:** `./push.sh <request name>` merges, checks and pushes. Each line has `prompt_sha256`, made from the text that was sent; compare it with the request file.

**Later runs last:** `farm.py hold <name> <key> <run>`, then `UNHOLD=1 sbatch ...` for the job that may take them.

**Trial in front of a file:** `gate.py prepare <name> <key> <N>`, one job for the trial, then the other jobs with `GATE="<N> <needed>" GATE_FORM='<regex>' sbatch -d afterany:<trial job> ...`; they free the rest only if the trial passes. Same options in the environment for all of these steps: `GATE_ORDER=file` (first N lines, not only run 0), `GATE_LINES=all` (answers of several lines), `GATE_ARMS='{"arm": "regex", ...}'` (N and needed count per arm).

**Aborted requests (24 December 2026):** a server that is being stopped (preemption) returns its open requests as `finish: abort` with a partial or empty answer. 95 such lines of final_hard were pushed (b98bacda) and corrected two minutes later (d29c9d76). ask.py and farm.py now accept only `stop` and `length`; the raw lines stay in `runs/`.

**Times:** `card_minutes` in settings.json is the figure to use; wall times include pauses. 1.1 to 5.3 s per request on one card with 96 in parallel, depending on the length.

**Done in the night to 24 December 2026, Muse:** hard_dev, one_hard, one_levels, single_levels, each_levels, single_hard, def_hard, def_levels, plain_levels, infer_levels, clear_hard, clear_levels, final_plain, final_hard, need_hard, need_levels: complete. hard_dev2 (1,992 of 3,360) and levels_dev (384 of 1,536): runs 0 to 2 complete, the later runs dropped on request.

**Llama 4 Scout (in reserve, 24 December 2026):** Dimos: not in the paper for now, but ready for later, when more models are added. Dimos accepted Meta's licence and Meta granted access to the account.
- Weights: `models/Llama-4-Scout-17B-16E-Instruct-w4a16`, 65 GB, from RedHatAI/Llama-4-Scout-17B-16E-Instruct-quantized.w4a16, revision a4280ff637441ac5cbb20ef2c5aa3d37591c00ed, checksums verified. Llama 4 licence, no form. Made by Red Hat, not by Meta: say so in the paper. Meta has only BF16 (217 GB, does not fit); NVIDIA's NVFP4 has a form and a licence of its own.
- Start test (`llama_start_test.sbatch`, made-up questions): works on two L40S with the same vLLM, ready after 2.5 minutes, 32 GB of weights per card, 577 tokens/s with 32 at once.
- Memory for running requests: 124,500 tokens in all, so about 20 to 25 of our usual requests at once, not 96.
- It needs both cards of `ssrl:isaac`, so Muse pauses meanwhile.
- Still to do before a real run: an entry in ask.py and serve_ask.sbatch (two cards), the settings (Llama has no thinking mode), a trial of the answer form.

**Done on 24 December 2026, daytime, Muse:** held_levels, pool_clear, without_hard, without_levels, reuse, quote_dev: complete. quote_dev has long answers (median 2,954 tokens), 4.4 s per request on one card.

**strength (140), three_studies (256), strength_chance (70), linked_studies (256), 24 December 2026, Muse:** complete, 5 to 9 minutes each on one card; the last two as preemptable jobs. Their ids have the form `a|b|c`, not `a__b__c`; `merge` takes both, `hold` and `gate.py` still need `__`.

**Free capacity only:** the normal QoS of ssrl:isaac displaces running preemptable jobs of others when no card is free. This happened at 13:08 on 24 December 2026 (job 50915674, stopped after 3 hours) although the request ruled it out. For such a request use `--qos preemptable` from the start, in the sbatch line; the QoS cannot be changed later.

**Preemptable jobs that are stopped (24 December 2026):** `until_done.sh <request name> [parallel]` sends again what a preempted job left open, always as preemptable, and pushes only when the file is complete. `FIRST=<job ids>` for jobs already in the queue, `JOBS=2` for two cards, `CTX=` as usual. If a job ends for another reason with requests open, it stops and says so.

**Done on 24 December 2026, afternoon, Muse, preemptable only:** schema_short (616; 208 "three|def" ids skipped on request, replaced by schema_three), schema_three, schema_said, schema_dose, schema_long (`CTX=49152`, parallel 40, prompts up to about 27,000 tokens), schema_keep, schema_keep_again: complete. Our jobs were preempted often; `until_done.sh` finished the files.

**Evening of 24 December 2026, Muse, preemptable:** grounds (2,140), round2 (5,330, same settings as grounds; 14.6 MB, so plain .jsonl), latency (63): complete. latency: `until_done.sh latency 1`, one L40S, one request at a time: median 14.2 s, 6.7 to 64.9 s, 41 tokens/s.

**q15_studies (336), q15_bundles (36), 24 December 2026, Muse, preemptable:** long prompts. Studies up to 20,376 tokens: `CTX=40960`, parallel 40. Bundles up to 84,304 tokens: `CTX=106496`, parallel 12, one L40S. The model allows 1,048,576.

**q15_versions (248), 24 December 2026, Muse, preemptable:** long and short prompts mixed (up to 75,929 tokens), all with `CTX=106496`, parallel 16.

**q15_labels2 (112), q15_labels3 (336), 24 December 2026, Muse, preemptable:** `CTX=40960`, parallel 40.

**q19 files, night to 25 December 2026, Muse, preemptable:** q19_labels (540, `CTX=40960`, parallel 40), q19_bundles (108, up to 87,645 tokens, `CTX=106496`, parallel 12), q19_studies (540, up to 38,938 tokens, `CTX=65536`, parallel 40): complete. Sealed test: do not read or summarise the answers.

**e1_commitments (96), e2_belonging (48), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40: complete.

**e3_kinds (108), e4_whole (108), e6_partners (82), e7_partner_rule (57), 25 December 2026, Muse, preemptable:** complete. `CTX=65536`, parallel 40; e4_whole `CTX=68608`, parallel 24 (longest prompt 51,546 tokens + 151 added by the server + 16,000). e5_partners was stopped on request (faulty prompts) and not pushed; e6_partners replaces it.

**e8_kind_alone (27), e9_three_parts (54), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40: complete.

**e10_tryout (16), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40: complete. Its lines have no `seed`; ask.py now sends none in that case and the settings file says so (before, it expected a seed in the id and would have stopped).

**e11 to e19 files, 25 December 2026, Muse, preemptable:** e11_definitions (43), e13_pairs (30), e14_properties (80), e15_properties_round_1 (90), e16_pairs_only (30), e17_properties_revised (90), e18_pairs_corrected (3, replaces three ids of e16 in its own file), e19_pairs_from_properties (30): `CTX=65536`, parallel 40. e12_whole_round_2 (96, up to 70,804 tokens): `CTX=87040`, parallel 20. All complete.

**e22_properties_round_2 (72), 25 December 2026:** judged once; do not look at the answers beyond the usual checks (complete, not cut, hashes).

**e20_pairs_reworded (90), e21_pairs_final_candidates (60), e22_properties_round_2 (72), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40.

**e23_facts_trial (270), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40, `ASK_FIRST=learn` (asks the ids with this text first).

**e24_facts_closed (390), e25_facts_short (258), e26_copper_in_three (357), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40, two cards. `ASK_FIRST` takes several texts, separated by commas.

**e27_facts_fresh (90), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40. Judged once; do not read or quote the answers, automatic checks only.

**e28_rest_of_preparation (116), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40.

**e29_whole_round_3 (60, up to 58,312 tokens, `CTX=74752`, parallel 20), e30_round_3 (141, `CTX=65536`, parallel 40), 25 December 2026, Muse, preemptable.** Automatic checks only, do not read the answers.

**e31_names (378), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40, two cards. Automatic checks only, do not read the answers.

**e32_names2 (1,647, very short, parallel 96), e33_names_round_3 (189, parallel 40), 25 December 2026, Muse, preemptable:** `CTX=65536`. Automatic checks only, do not read the answers.

**e35_open (207), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40: complete. e34_rest (93) was stopped on request after 2 minutes (question text replaced) and not pushed; e36 replaces it.

**e36_facts (246), 25 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40: complete. Replaces e34_rest.

**e37_whole_round_4 (168), 25 December 2026, Muse, preemptable:** longest prompt 130,820 tokens (12 of about 445,000 characters), `CTX=147456`, parallel 12, two cards, 23 minutes: complete.

**e38_round_4 (927), 26 December 2026, Muse, preemptable:** `CTX=65536`, parallel 40, two cards, 26 minutes: complete. Agreed with the paper session: cut or empty answers are pushed as they are and listed, never repeated (there were none).

**e39_direct (288 prompts, 30 seeds each, 8,640 answers), 26 December 2026, Muse, preemptable:** lines have `seeds` (a list); farm.py makes one request per seed, id `<id>|<seed>`, first 10 seeds of all prompts first, plain and rules of a paper next to each other; the copies of a prompt stay on one card (about 90% prefix cache hits). Longest prompt 130,879 tokens: `CTX=147456`, parallel 64. First stage `SEEDS=10 CTX=147456 JOBS=2 ./until_done.sh e39_direct 64`: 2,880 complete, 135.8 card minutes; then the same without `SEEDS`. May be extended to 100 seeds: keep window and parallel, otherwise the merge refuses different settings.

e39_direct, all 30 seeds: complete, 8,640 answers, 332.7 card minutes in all; one job preempted, its 64 open requests asked again. 100 seeds: about 13 more card-hours. For more seeds under the same file name the answered ids are kept; under a new name only the new seeds should be listed, or everything is asked again.

**e40_fixed, e41_free, e42_rules, 26 December 2026, Muse, preemptable:** same form as e39 (`seeds`); all `CTX=147456 JOBS=2`, parallel 64 (e41: 12, 120 different prompts of about 100,000 tokens). Order: e40 A/B/N (`ONLY='fix|A,fix|B,fix|N'`: 12,520 complete, 219.0 card minutes), e41, e42 A.open + A.strict, e40 rest (C), e42 B.open, N.open, C.open. `ONLY` must be cumulative (earlier parts named again), because each push rewrites the whole answer file.

**DeepSeek-V4.1-Flash-1214 on S3DF (trial asked for by Dimos, 26 December 2026; not part of the paper):** 510 GB, MIT licence, revision 1589ebaad349c28fa53ee02584ff0b48c1728522, in `/sdf/data/ssrl/chemcat/dsokaras/models/` (Dimos agreed; group space is too small). `get_model.sbatch` (milano, preemptable, goes on after a stop, checks all checksums, writes `CHECKED`), then `deepseek_start_test.sbatch`: four H200 on sdfhopper101 (driver 615, the other hopper nodes have 575), `lcls:default`, preemptable. vLLM recipe for H200: tensor parallel 4, Engram tables (about 183 GiB) in main memory, about 81 GiB of weights per card. FLASHINFER_MLA_SPARSE_DSV41 is for Blackwell only; leave the attention backend at its default.

Download jobs: only roma nodes reach huggingface.co (26 December 2026); milano, torino, ada and ampere time out, so `get_model.sbatch` runs on roma (`lcls:default`). e42 A.open + A.strict: 6,260 complete, 119.9 card minutes. e43_none (120, one card, parallel 12) and e44_intent (9,390; `ONLY` A.real, then + A.read, then all; parallel 64) go in before the rest of e42; group C of e40 runs beside them on one card.

DeepSeek-V4.1-Flash-1214 downloaded (40 minutes with the check): 85 files, all checksums right, `CHECKED` written, 476 GiB. Start test 51160167 waits for four free H200 on sdfhopper101. e45_formal (9,390; `ONLY` A.formal, then + A.formlong, then all) runs after e44, before the rest of e42.

e44_intent, first part (A.real): 3,130 complete, 62.5 card minutes. When it finished, group C of e40 held both cards after a resubmission; its second job (51167996) was cancelled so that e44 A.read gets a card. If the e40 script then stops with "not a preemption", start it again: open requests are asked again.

**e46_link (626 prompts, 10 seeds, 6,260 answers), 26 December 2026, Muse, preemptable:** longest prompt 40,940 tokens, `CTX=147456`, parallel 64, same settings as e44. New order from the paper session, without stopping what runs: e46 `ONLY='fix|A.link'`, e45 A.formal, e46 all (N.link), e44 A.read, e45 A.formlong, N groups of e44 and e45, rest of e42. e44 A.read and e40 C were already running.

e46_link, first part (A.link): 3,130 complete, 70.3 card minutes. e45 A.formal submitted next; e44 A.read (231 open) waits in front of it.

e44 A.real + A.read: 6,260 complete, 133.1 card minutes. e40 C now runs with `JOBS=1` (its script was restarted with `FIRST=51176728`, second job 51176729 cancelled after about a minute), so that the more urgent parts keep a card. Waiting in this order: e45 A.formal, e46 rest (N.link). If the e40 script stops with "not a preemption" and requests are open, start it again.

New order from the paper session (26 December, 22:50): e46 N.link first, then e45 A.formal, then e40 C. e40 C stopped by us at 22:53 with 1,408 open (job 51176728), so that N.link gets its card. Start again when e46 or e45 is done: `CTX=147456 JOBS=1 ./until_done.sh e40_fixed 64`. A follow-up file of the size of e46 may come tonight.

**e48_strict_control (313 prompts, 5 seeds, 1,565 answers), 26 December 2026, Muse, preemptable:** longest prompt 29,256 tokens, `CTX=147456`, parallel 64. Goes before everything else, then e40 C. The announced follow-up to e46 is cancelled. e46 N.link and e45 A.formal were almost complete at 23:22 and were left to finish.

e46_link: 6,260 complete, 99.6 card minutes. Note: while a job runs, `farm.py left` does not count requests that are being answered; 0 open can still mean a few long answers in work.

e45_formal, first part (A.formal): 3,130 complete, 68.1 card minutes. Running: e48, e40 C (one card each). Queued: e45 `ONLY='fix|A.formal,fix|A.formlong'`. Then e44 all, e45 all, rest of e42.

26 December, late: the paper session dropped e45 A.formlong, the N groups of e44 and e45 and the rest of e42 (B.open, N.open, C.open). Those answer files stay as pushed (e44 6,260, e45 3,130, e42 6,260). Left: e48, then e40 C. Next will be the first request of the final test, announced with a checksum.

e48_strict_control: 1,565 complete, 18.4 card minutes. Only e40 C is left (1,182 open at 23:40).

e40_fixed, all groups: 18,070 complete, 555.9 card minutes (27 December, 01:50; answer file is .xz). Nothing of the paper is open. DeepSeek start test 51160167 still waits for four H200.

**e50_rehearsal (427 prompts, 10 seeds, 4,270 answers), 27 December 2026, Muse, preemptable:** dress rehearsal before the final test; longest prompt 37,304 tokens, settings of e40 (`CTX=147456`, parallel 64). `XZ=1 ASK_FIRST='|sample|;|strict|,|plain|' CTX=147456 JOBS=2 ./until_done.sh e50_rehearsal 64`. New: `;` in `ASK_FIRST` separates steps; `XZ=1` hands the answers back as .xz whatever their size.

e50 `|sample` (1,200) complete and pushed at 02:27 as a partial file. **e51_rules (120 prompts, 10 seeds, 1,200 answers), 27 December 2026, Muse, preemptable:** longest prompt 37,366 tokens, settings of e50, runs before the rest of e50 (our two e50 jobs were stopped at 02:33 for it). e50 `|turned`, `|order`, `|words` (670) dropped by the paper session: blocked with `farm.py skip`; the complete e50 has 3,600 answers and 670 skipped.

**e52_listed (120 prompts, 10 seeds, 1,200 answers, longer answers), 27 December 2026, Muse, preemptable:** longest prompt 37,417 tokens, settings of e50 (16,000 tokens for reasoning and answer together). Order: e51, e52, rest of e50 (`ASK_FIRST='|strict|;|plain|'`).

e51_rules: 1,200 complete, 29.2 card minutes.

e52_listed: 1,200 complete, none cut, 34.1 card minutes. Rest of e50 running since 03:08.

**e53_gate19 (319 prompts, 10 seeds, 3,190 answers), 27 December 2026, Muse, preemptable:** decides whether the final test starts. Longest prompt 30,970 tokens, settings of e50. `XZ=1 ASK_FIRST='|listed|;|turned|;|order|;|words|;|plain|' CTX=147456 JOBS=2 ./until_done.sh e53_gate19 64`, and beside it `./push_first.sh e53_gate19 '|listed|'` (new: waits for all ids with a text, pushes the partial file). A second request of this kind (question 15, 11 papers) follows.

e50_rehearsal: 3,600 complete (670 skipped on request), 83.0 card minutes. e53 on both cards since 03:29.

**e54_gate15 (431 prompts, 10 seeds, 4,310 answers), 27 December 2026, Muse, preemptable:** second gate request, longest prompt 21,351 tokens, settings of e53. Order: e53 listed, e54 listed (1,680), each pushed when complete, then the other groups of both. For this the other groups of e53 are on hold (claims with the text `hold`): the e53 jobs end after listed and e54 takes the cards. After e54 listed: `python farm.py unhold e53_gate19 muse-glimmer-1.5-medium`, then start e53 again (same command as before).

e53 listed: 1,230 complete, pushed at 03:49 (partial file, 1,332 answers). The other 1,858 are on hold until e54 listed is complete.

e54 listed: 1,680 complete, pushed at 04:11 (partial file, 2,035 answers). Now: e53 freed and queued behind e54; e54 `|plain|` (1,680) on hold, so that the order is e54 turned/order/words, e53 turned/order/words/plain, e54 plain. When the e54 jobs end (the script then pushes a partial file): `python farm.py unhold e54_gate15 muse-glimmer-1.5-medium` and start e54 again (same command, `JOBS=2`).

e54 turned, order, words complete (2,630 answers pushed at 04:18). e53 rest on both cards; e54 plain freed and queued behind it.

e53_gate19: 3,190 complete, 76.5 card minutes. e54 plain on both cards since 04:39.

**e55_hard_lookalikes (291 prompts, 10 seeds, 2,910 answers), e56_hard_lookalikes_plain (582, 5 seeds, 2,910), e57_writer_contrasts (2, 4 seeds, 8 answers), 27 December 2026, Muse, preemptable:** settings of e53 (`XZ=1 CTX=147456`, parallel 64), longest prompt 31,319 tokens. Order: e54 plain, e57 (the waiting e55 and e56 jobs were held with `scontrol hold` until it started, then released), e55, e56. More small writer files (e58, e59, ...) follow. For the methods section: `s3df/MODEL_IDENTITY.md` in the exchange repository; weights computed on roma, equal to the Hugging Face sums.

Writer files (e57 and the ones after it): `MAXTOK=32000` in front of `until_done.sh` (new in ask.py, default 16,000). Judging files never set it. e57: `MAXTOK=32000 XZ=1 CTX=147456 JOBS=1 ./until_done.sh e57_writer_contrasts 64`.

e54_gate15: all five groups complete (4,310). e57 running since 04:56, then e55, e56.

e57: 8 complete, 3,047 to 8,512 tokens with reasoning, 3.9 card minutes. DeepSeek start test 51160167 started at 04:58 on sdfhopper101.

**e58_writer_predictions (12 prompts, 4 seeds, 48 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 24,553 tokens; in front of e56 (held until e58 has started). A small e59 may follow. DeepSeek start test: started 04:58, preempted 05:03 while loading (11 of 48 files; Engram tables were in main memory, no errors so far); requeued by itself.

Correction: the DeepSeek test was NOT requeued. The cluster has PreemptMode=CANCEL, `--requeue` does nothing after a preemption. New `until_started.sh deepseek_start_test.sbatch` submits it again each time; time limit now 1 h. At the stop 19 of 48 files were loaded after 5 minutes.

e55_hard_lookalikes: 2,910 complete. e58 running since 05:36, then e56. DeepSeek test: second try (51211334) preempted after 1 minute, resubmitted by the script.

e58_writer_predictions: 48 complete. e56 goes on.

**e59_writer_repairs (4 prompts, 4 seeds, 16 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`; took the card of the second e56 job (51210216, stopped 40 seconds after its start, nothing asked yet); a new one (51213952) waits. e56 watched with `FIRST=51210215,51213952`.

e59_writer_repairs: 16 complete. e56 goes on.

**e591_muse_wrote_15 (165 prompts, 10 seeds, 1,650 answers), 27 December 2026, Muse, preemptable:** judging file, limit 16,000, longest prompt 24,268 tokens, settings of e53; queued behind e56. sha256 starts with bd0d97a5ff17db0a (none was given). e592 of the same kind follows.

**e592_muse_wrote_19 (231 prompts, 10 seeds, 2,310 answers), 27 December 2026, Muse, preemptable:** judging file, limit 16,000, longest prompt 58,204 tokens (fits), settings of e591, queued behind it.

e591 and e592 withdrawn by the paper session (fault in some predictions), our jobs cancelled, nothing pushed. Corrected files come as e593 and e594, after a small writer file e60_writer_repairs (`MAXTOK=32000`, may go in front). e56 goes on.

**e60_writer_repairs (3 prompts, 4 seeds, 12 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, running since 06:13; took one e56 card (job 51213952 stopped, its 68 open requests freed with `farm.py release`), a new e56 job 51215677 waits.

e60_writer_repairs: 12 complete. e56 goes on.

**e593_muse_wrote_15 (160 prompts, 1,600 answers), e594_muse_wrote_19 (214, 2,140), 10 seeds, 27 December 2026, Muse, preemptable:** corrected files in place of e591 and e592; limit 16,000, longest prompt 24,268 tokens, settings of e53. Queued behind e56, e593 first.

e56_hard_lookalikes_plain: 2,910 complete. Then e593, e594.

e593_muse_wrote_15: 1,600 complete. Then e594.

**e61_writer_contrasts (2 prompts, 4 seeds, 8 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 23,468 tokens; takes the first free card, e594 is not stopped. sha256 starts with 2b2680ade7bfbce3 (sent back for comparison). e62 follows.

e594_muse_wrote_19: 2,140 complete. Then e61.

e61_writer_contrasts: 8 complete. Nothing of the paper is open; e62 follows.

**e62_writer (7 prompts, 4 seeds, 28 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 24,382 tokens. e63 (about 6 prompts) follows.

e62_writer: 28 complete. e63 follows.

**e63_writer (8 prompts, 4 seeds, 32 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 25,916 tokens. Perhaps one more small writer file, then two judging files of the size of e593 and e594.

e63_writer: 32 complete.

**e64_writer (1 prompt, 4 seeds, 4 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, 25,640 tokens. Two judging files follow later.

e64_writer: 4 complete. Nothing of the paper is open.

**e65_writer (1 prompt, 4 seeds, 4 answers), 27 December 2026, Muse, preemptable:** `MAXTOK=32000`, 25,654 tokens; repair of e64.

e65_writer: 4 complete. Nothing of the paper is open.

**e66_muse_wrote_15_again (187 prompts, 10 seeds, 1,870 answers), 27 December 2026, Muse, preemptable:** judging file, limit 16,000, longest prompt 23,634 tokens, settings of e593. A second file (coatings question) follows.

**e67_muse_wrote_19_again (178 prompts, 10 seeds, 1,780 answers), 27 December 2026, Muse, preemptable:** judging file, limit 16,000, longest prompt 23,298 tokens, settings of e66, queued behind it. Nothing more planned after it for the moment.

e66_muse_wrote_15_again: 1,870 complete. Then e67.

**DeepSeek start test, third try (51211854, 27 December, 08:25 to 08:35):** all 48 files loaded (71.7 GiB per H200, about 6 minutes with the Engram tables), then the server stopped: FlashInfer compiles its sampling kernels on the spot and nvcc did not find `curand.h`; in nvhpc it is under `math_libs/13.1`. Fixed with `CPATH`, checked on a CPU node (`fi_compile_test.sbatch`, 2 minutes); compiled kernels are kept in `cache/flashinfer_h200`. Submitted again.

e67_muse_wrote_19_again: 1,780 complete. Nothing of the paper is open.

**DeepSeek-V4.1-Flash-1214 works on S3DF (fourth try, 51227609, 27 December 2026, 08:40 to 08:50):** four H200 on sdfhopper101, preemptable, `deepseek_start_test.sbatch`. Ready after 9.5 minutes; 71.7 GiB of weights per card, Engram tables (4 x 47 GiB) in main memory, KV cache 12.5 M tokens (76 requests of 163,840 tokens at once). Made-up questions: with and without thinking answered, sums right; 80,046-token prompt with one number to find: right, 2.1 s. Speed, answers of up to 500 tokens without thinking: 154 tokens/s alone, 837 at 16 at once, 2,381 at 64 at once (one short measurement each, more at once not tried). Only sdfhopper101 has a new enough driver; the three tries before were preempted twice and stopped by the compiler once.

**DeepSeek benchmark (Dimos, 27 December 2026):** the judging files that Muse and Helium 5.x answered, same prompts and seeds, order from the paper session: e55, e56, e66, e67, e54, e53, e593, e594 (20,710 answers). `CHECK=e55_hard_lookalikes ./until_done_deepseek.sh 128 <files>`: one job on four H200 (`serve_deepseek.sbatch`, preemptable, 3 h) answers file after file, each pushed when complete (`__deepseek-v4.1-flash.jsonl.xz`), sent again after a preemption; stops if more than 2 of the first 200 answers of e55 are cut. Thinking on, temperature 1.0, top_p 1.0, 16,000 tokens. No repository access for the model (the paper session: the ISAAC API is not needed, every request holds its evidence). `s3df/DEEPSEEK_IDENTITY.md` in the exchange repository. The scoring is done by the paper session. e39 to e52 and the writer files are left out.

**DeepSeek benchmark, 28 December 2026, 09:45:** only 401 of 20,710 answers (e55, none cut, 257 s of asking in the one run that lasted, 11 minutes on 27 December); five jobs preempted. The sixth waited since 27 December 11:13 for `AssocGrpNodeLimit`: preemptable LCLS jobs may use one hopper node in all (`lcls:_preemptable_@hopper`, node=1), and two one-day jobs of another LCLS project hold it on sdfhopper002 until 29 December about 08:45 at the latest. Only `lcls:default` is allowed on hopper. Trying eight L40S on one ada node instead (`deepseek_start_test_ada.sbatch`, `lcls:xpplx4919`, preemptable; three ada nodes were idle).

DeepSeek on eight L40S, tensor parallel 8 (51377081): out of memory while the model is set up. The experts are padded to blocks of 128 (2304/8 = 288 becomes 384, a third more). Next: tensor parallel 2 (1152, no padding) with 4 pipeline stages, about 34 GiB per card expected.

Second try, tensor parallel 2 in 4 stages (51377932): the weights fit (35.0 to 36.0 GiB per card, loaded in 4 to 5 minutes, 3.35 GiB left for the KV cache), then a CuteDSL kernel (`dequant_gather_k_cutedsl`) did not compile: bf16x2 instructions need sm_90, the L40S is sm_89. vLLM has Triton versions of the same kernels; `no_cutedsl/sitecustomize.py` on PYTHONPATH makes it take them (installed vLLM unchanged). Third try with that.
**Not the same arithmetic on both cards:** the L40S runs the experts with `MarlinExperts [w=mxfp4, a=none]`, the H200 with `HummingIndexedExperts [w=float4e2m1, a=float8_e4m3fn]`. The weights are the same, the rounding inside is not. The 401 answers of e55 so far are from the H200. If the L40S are used, tell the paper session before mixing.

**L40S given up (51379179, 28 December, 10:05 to 10:11):** with the Triton kernels it got further, then FlashMLA stopped: its sparse attention runs only on SM90a and SM100f. vLLM's own attention for sm_80 (`specialized_decode/ampere`) is made for the A100's 164 KB of shared memory per SM and, as its comments say, other SM8x parts have less; not tried on the L40S. A100: two whole nodes would be needed, all are busy (a dry run would have cancelled others' jobs) and the driver is 575.
**H200, 10:15:** the LCLS place (one node for all preemptable LCLS jobs) was free for a short time and was taken again at 10:11 by two one-day jobs of the same LCLS project (sdfhopper001, until 29 December about 10:12 at the latest; two more of their jobs wait for these). Ours (51243094) has the higher priority (8378 against 8363) but needs four free cards on sdfhopper101 at that moment. sdfhopper003 was idle at 09:46 and 10:15; it cannot be used while the place is taken, and its driver is 575.57. NVIDIA's table allows cuda-compat 13.2 on drivers 570+, but on sdfampere032 (575) it failed with error 803; not tried on hopper.

**Polaris (ALCF), 28 December 2026:** Dimos wants the DeepSeek benchmark run by ourselves, now with the ModCon allocation at Argonne (balance about -1,485 node-hours; Dimos: may go further negative, hours are no concern). Aurora: vLLM support for DeepSeek 4.1 on Intel cards is an open pull request (75211), with kernels for a newer Intel chip. Polaris: 4 A100 per node, driver 580 since August 2026, and our vLLM build has an A100 path for this model (`specialized_decode/ampere`). A one-node test job in `debug` was accepted (8099318). Dimos started a Claude session on polaris-login-01, which gets its steps from here; ALCF allows only light, interactive agent use on login nodes, so everything heavy goes into PBS jobs. Folder `/eagle/ModCon/dsokaras/deepseek`. Steps sent: check, installation, model download with checksums. Queue limits: debug 2 nodes 1 h, preemptable 10 nodes 72 h, capacity 4 nodes 168 h.

Polaris, state at the first report: installation 8099329 (debug-scaling) and download 8099330 (preemptable, after it) queued; CUDA toolkits 13.0.1 to 13.4.2 with curand.h under `/soft/compilers/cudatoolkit`; capacity allows one running job per project, shared with all of ModCon. **Where the model can be cut on A100:** vLLM's A100 path refuses stages whose cut crosses a shared cache ("cross-stage cache relay requires packed FlashMLA"); computed with vLLM's own `get_pipeline_boundaries`: only cuts at layers 1, 2, 8, 14 and 20 of 40 are free. So layers 20 to 39 (about 36 GiB per card with four cards) stay in one stage. `polaris/start_test.pbs` (four nodes): first tensor parallel 8 over two nodes x 2 stages (20,20), then 4 x 4 stages (8,6,6,20). Not run yet.

Polaris, 28 December, 14:00 (S3DF time): installation done (8099329, 2 minutes): the same versions as here, torch 2.14.0+cu130, 4 x A100-SXM4-40GB per node, driver 580.65.06, CUDA works. So jobs of the overdrawn project do run, in debug (waited 32 minutes) and debug-scaling. Download 8099330 waits in preemptable (325 queued); a download-only job in debug (1 h, goes on where it stopped) comes first. Start test 8099404 is queued behind the download. Network: plain sockets first; the aws-ofi-nccl builds in /soft looked at do not fit CUDA 13.

**e68_writer_contrasts (3 prompts, 4 seeds, 12 answers), 28 December 2026, Muse, preemptable:** first file of the final test. `MAXTOK=32000`, longest prompt 38,580 tokens. sha256 starts with ef93727c8cb59514, as announced.
e68_writer_contrasts: 12 complete, 0 cut, 0 empty (73f5afa2), 4.2 card minutes. Nothing of the paper is open.

**e69_writer (8 prompts, 4 seeds, 32 answers), 28 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 39,439 tokens. sha256 starts with d61e76d11084a599, as announced. One more file of this kind follows.

**Rules for the DeepSeek files (paper session, 28 December 2026):** nothing in the eight files speaks against copying them to Argonne (published studies only). If it runs on Polaris: e55 again from the start, one type of card per file; the 401 answers from the H200 are kept apart and never mixed in (the same requests on both cards show what the card alone changes). Order e55, e56; the other six only if there is time. Settings are fixed on made-up questions or technical grounds only, never by looking at answers to these files, and stand in the settings file before e55 starts; prompts exactly as for Muse. The files of the final test follow later with the same settings, when the paper session says so. After the four-node test: send it the measured answers per hour.
Settings as fixed on 27 December, before the first answer: thinking on, temperature 1.0, top_p 1.0 (the maker's values), no top_k, max_tokens 16,000, seeds of the lines, no system prompt, no tools.
e69_writer: 32 complete, 0 cut, 0 empty (aa9c9f9d), 5.8 card minutes. Nothing of the paper is open; one more file of this kind follows.

**e70_writer (13 prompts, 4 seeds, 52 answers), 28 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 39,580 tokens. sha256 starts with ae4f3f132aa0c1a4, as announced.
Polaris, 16:00: model complete, 85 of 85 checksums right (114 MiB/s from Hugging Face); start test 8099494 waits for four free nodes.
e70_writer: 52 complete, 0 cut, 0 empty (af1acb2a), 5.6 card minutes. Nothing of the paper is open.
Polaris: the session there added a two-node test (8099647, debug: tensor parallel 4 x 2 stages, then 8 x 1; 0.96 of the memory) beside the four-node test 8099494, and installs flashinfer-cubin and flashinfer-jit-cache 0.7.7+cu130. Dimos asked it to do everything possible now; it watches the jobs itself.
**Padding of the experts, found by the Polaris session in `mxfp4.py`:** Marlin rounds the intermediate size up to 128 (tensor parallel 4: 576 to 640, 11 % more; 8: 288 to 384, a third more), Humming to 64 (4: nothing added; 8: 320). This explains the failure on eight L40S and the 71.7 GiB on the H200. Humming accepts the A100 (capability 7.5 and up), so the tight layouts with tensor parallel 4 take `--moe-backend humming`; tensor parallel 8 x 2 stages stays on vLLM's own choice.
**Benchmark job for Polaris (`polaris/bench.pbs`, with `ask.py` and `farm.py`):** one server, files one after the other, restart without asking twice, stop rule for cut answers. Tested here only with a stand-in server. The request files are not public (this repository is), so Dimos copies them with scp to `/eagle/ModCon/dsokaras/deepseek/exchange/requests/`.

**e71_writer (8 prompts, 4 seeds, 32 answers), 28 December 2026, Muse, preemptable:** `MAXTOK=32000`, longest prompt 40,986 tokens. sha256 starts with d2ee3ddc4b38c92b, as announced.
Polaris, 28 December: e55 and e56 are in `exchange/requests`, checksums right. Copied over an ssh connection that Dimos opened on sdfiana005 (control socket, at most 24 h); used only for question files there and answers back.
e71_writer: 32 complete, 0 cut, 0 empty (ae1fe38f), 2.5 card minutes. Nothing of the paper is open.

**e72_writer (1 prompt, 4 seeds, 4 answers), 28 December 2026, Muse, preemptable:** `MAXTOK=32000`, prompt 40,861 tokens. sha256 starts with 8276f2a8c34144d5, as announced.
e72_writer: 4 complete, 0 cut, 0 empty (7101de51), 1.3 card minutes. Nothing of the paper is open.

**e73_bysample (1,030 prompts, 10 seeds, 10,300 answers), 28 December 2026, Muse, preemptable:** settings of e55 (limit 16,000, `XZ=1 CTX=147456`, parallel 64), longest prompt 31,491 tokens, two jobs. sha256 starts with b7c5378e3d93b1cc, as announced. Two stages: `SEEDS=5` for all prompts, push, then the other five seeds (seed by seed would lose the prefix cache).

**e74_aside (4 prompts, 4 seeds, 16 answers), 28 December 2026, Muse, preemptable:** settings of e73 (limit 16,000), longest prompt 861 tokens, beside e73 on a third card (the limit of 2 cards is for normal priority only). sha256 starts with 9a6dafb48dc722bf (none was given).
e74: the limit of 2 L40S cards for `ssrl:isaac` counts preemptable jobs too (`AssocGrpGRES`); the entry above is wrong there. Job 51425825 cancelled; the 16 questions go to the running server of e73 job 51425692 with `ask_beside.sh` (first try stopped by my own time limit of 110 s, no answer lost).
e73: about 1,200 answers per card-hour at the start (1,300 tokens per answer instead of 1,000 for e55), so about 4 hours in all on two cards.
Polaris, 17:05: both start tests still wait (all nodes busy); the session there estimates about 17:45 for the two-node test.
e74_aside: 16 complete, 0 cut, 0 empty (48583a3f), on the server of an e73 job, settings equal to e55; its 3.9 card minutes are shared with e73.

**e75_aside (908 prompts, 10 seeds, 9,080 answers), 28 December 2026, Muse, preemptable:** settings of e73 (limit 16,000), longest prompt 31,524 tokens. sha256 starts with 3514daa8a9a5d675, as announced. Starts by itself when e73 is complete, in the same two stages. The long run (about 30,000 answers) comes after the paper session has read both, not before 29 December.

**e76_exact (219 prompts, 10 seeds, 2,190 answers), 28 December 2026, Muse, preemptable:** settings of e73, longest prompt 23,326 tokens. sha256 starts with 394bc1d798024b8e, as announced. Submitted at 18:10 while the first stage of e73 runs; it waits for our two cards (`AssocGrpGRES`) and so comes before the second stage of e73. e73 at 18:09: 3,340 of 5,150, now about 1,450 answers per card-hour.

**Polaris, first start tests (28 December, 17:15 to 18:01 our time):** no server yet, but clear causes.
- Four nodes, tensor parallel 8 x 2 stages, vLLM's own kernels: stopped by my limit of 1,500 s at 47 of 48 files; 20.89 GiB per card in stage 1, Engram in main memory. Fits. Loading 0.3 GB/s (each file on one Lustre target).
- Tensor parallel 4 x 4 and 4 x 2, Humming: "No compatible Humming input schema", MXFP8 inputs of the experts do not exist on SM80. Fix: `--quantization-config '{"moe":{"activation":null}}'` (BF16 inputs; MXFP8 is only vLLM's default, read in the same build here). Difference to the H200 run.
- Again in the queue: 8100015 (four nodes), 8100016 (two nodes), first try up to 2,700 s, files read ahead with 16 readers per node (`prewarm.sh`).
**From the paper session, 28 December, 18:30:** (1) when DeepSeek serves, also e76_exact with it, `SEEDS=5` (1,095 answers), result `e76_exact__deepseek-v4.1-flash.jsonl.xz`; the file is on Polaris. The Muse order stays e73, e76, e75. (2) Until Friday (1 January 2027) as few Claude tokens as possible: no message for a pushed file (a script there pulls every ten minutes); write only if a job fails, DeepSeek cannot run or a decision is needed.
Polaris: `--moe-backend marlin` is set by name for tensor parallel 8 x 2; the two 95 GiB files are spread over 32 targets and get their sha256 checked again in the next test (`logs/RESTRIPED_OK`), no benchmark before that.
e76_exact: 2,190 complete, 0 cut, 0 empty (e7cc7c23). e73 first stage: 5,150, 0 cut, 0 empty (db0466e2); second stage runs since 19:15.

**e77_clear (1,030 prompts, 10 seeds from 7200, 10,300 answers), 28 December 2026, Muse, preemptable:** settings of e73, longest prompt 31,476 tokens. sha256 starts with 5fc1114cf8fc5ce0, as announced. Order now: rest of e73, e77, e75, one after the other by itself, each in two stages.
Polaris, 20:03: two nodes are ruled out (8100016, tensor parallel 4 x 2, Humming with BF16 inputs: out of memory in stage 1 while the weights are repacked, 36.6 GiB in use). Files read ahead in 33 to 92 s, but loading still 907 s, so the disk is not the only limit. Both restriped files right (`RESTRIPED_OK`). 8100015 (four nodes, 8 x 2, first Marlin, then Humming with BF16 inputs) still waits.

**w1_breadth, w2_breadth, ... (23 to about 60 prompts, 4 seeds each), night of 28 December 2026, Muse:** settings of e70 (`MAXTOK=32000`). `watch_small.sh 13` looks every two minutes for a new file, sends it to our servers that run already (`ask_beside.sh`) and pushes it; ends in the morning (about 09:00) or when something fails. Card minutes of these files are shared with the big file on the same server.
w1_breadth: 92 complete, 0 cut, 0 empty (4c7419b9), 12 minutes on the two e73 servers. **w2_breadth withdrawn by the paper session** while it ran: stopped, 18 of 140 answers exist only in our runs folder, not pushed and not to be used. No more w files for now, `watch_small.sh` stopped. Order: e73, e77, e75.
e73_bysample: 10,300 complete (44994802). e77 follows by itself.
Polaris, 21:45: 8100015 (four nodes, tensor parallel 8 x 2, Marlin) loaded the model (21.25 GiB per card in stage 1, 13 GiB left for the KV cache, weights in 828 s) and crashed in vLLM's memory test before any question: with the cut at layer 20 the second stage starts exactly where the bounded replay starts, so an empty list of layers is run (`_run_layers`). Read in the code here: `--no-swa-bounded-replay` avoids it, and so does the cut 14,26. New tests: 8100477 (debug-scaling) and a copy 8100405 (preemptable), first without replay, then 14,26. Each node now gets an index with only the files of its own stage (5 to 6 minutes of loading expected). The session there writes when there is a result.

**DeepSeek-V4.1-Flash works on Polaris (8100477, second try, 28 December, about 23:00 our time):** four nodes (16 A100 40 GB), tensor parallel 8 x 2 stages (20,20), memory 0.90, 64 at once, window 163,840, `--moe-backend marlin --no-enable-extensible-kv-cache --no-swa-bounded-replay`. All made-up questions right (also 80,046 tokens long; sums 64 of 64). 61 / 238 / 476 tokens/s at 1 / 16 / 64. Ready after 10 min 51 s. KV cache 8.1 M tokens. With the extensible KV cache (vLLM's default) the first try ended in a CUDA illegal memory access in the warm-up; cause not found, so it is off.
Benchmark: `bench.pbs` c2c11732168ee7a3, `node_bench.sh` 06cffda89648d776 (on Polaris, frozen). Files: e76_exact with five seeds, e55, e56; 6,915 answers, about 640 per hour calculated, about 11 h. One 12 h job in preemptable, one 1 h job in debug-scaling as the first real test of the script.
e77_clear: first five seeds of all prompts pushed (5,150); the second half is not wanted (paper session), its jobs cancelled, answers of the second stage stay unpushed in the runs folder. e75 started. DeepSeek on Polaris: 8100786 (preemptable, 12 h) and 8100787 (debug-scaling, 1 h) queued.
Polaris, first benchmark job 8100787 (28 December, 23:21 to 00:10 our time; ended at its limit of 1 h): 548 of 1,095 answers of e76, 0 cut, 0 empty, no worker, CUDA or memory error. About 680 answers per hour, ready after 11 min 51 s. Tokens out: median 1,945, max 15,691. 8100786 (12 h) waits and goes on from there; 6,367 answers are open, about 9.4 h.
The H200 job on S3DF (51243094) is held (`scontrol release` undoes it), so that e55 and e56 are not answered on two types of cards.
**Correction:** the H200 job 51243094 was already running when I held it (start 28 December, 23:58; hold released). Decision: it goes on, all on H200 as before; e55 and e56 are pushed as `<file>__deepseek-v4.1-flash-h200`, apart from the Polaris run, which stays the agreed one. The other six files run only here, with the usual name.
H200 on S3DF, 29 December, 00:37 and 01:10: both jobs (51243094, 51455567) failed while loading, no answer given. Cause: `/sdf/data` (where the DeepSeek files are) gives "Remote I/O error" on reading, also on iana (file 3 of 48); `/sdf/group` (Muse) is fine. A check every ten minutes reads 2 GiB of four files; after three good rounds DeepSeek is submitted again by itself. The Polaris run is not touched by this.
e75_aside: 9,080 complete (714bae6f). No Muse request is open.
H200 on S3DF, 29 December: `/sdf/data` reads again; job 51476762 took e55 to 1,607 of 2,910, preempted 07:19 after 64 minutes; 51481183 waits.

**e78_phrase (908 prompts, 10 seeds from 7800, 9,080 answers), 29 December 2026, Muse, preemptable:** pushed by the paper session at 02:40 without a message, seen at 07:30; same form as e75, so settings and two stages of e75. Longest prompt 31,352 tokens, sha256 starts with c4eba7e90299fa00 (none was given). From now on a small loop tells this session of new request files.
e78_phrase: complete (d1859876 S3DF: e78_phrase, muse-glimmer-1.5-medium: 9080 answers, 0 cut, 0 empty, 0 without reasoning, 9080 with prompt hash).
Polaris, 29 December, 17:50 UTC: 8100786 still queued; the jobs running in preemptable had waited 8 to 28 days; `capacity` is taken by a ModCon colleague's job (one per project), so nothing submitted there. The session there no longer checks by itself, PBS mails Dimos. H200 on S3DF: 51481183 answers since 09:49; e55 1,607 of 2,910 before that, 3 cut and empty. Asked the paper session at 09:52, before any answer was pushed, whether the H200 run shall count instead of Polaris.
**Decision of the paper session, 29 December, 09:51 (their commit ef40b21), before any DeepSeek answer was pushed: the H200 run counts for all DeepSeek files**, e76 with five seeds included (from the start on H200); Polaris is only the check between machines. All H200 files are pushed as `<file>__deepseek-v4.1-flash-h200`, only when complete; cut and empty answers stay in. e76 runs on the same server once e56 is complete (`beside_deepseek.sh`).

**e79_words (72 prompts, 5 seeds from 7900, 360 answers), 29 December 2026, Muse, preemptable:** settings of e78 (limit 16,000), longest prompt 14,977 tokens; sha256 starts with eb13cc5a73e468f1 (none was given). DeepSeek job 51481183 preempted at 09:54, submitted again by the script.
e79_words: aedd5ae8 S3DF: e79_words, muse-glimmer-1.5-medium: 360 answers, 0 cut, 0 empty, 0 without reasoning, 360 with prompt hash
**DeepSeek on H200, 29 December, complete and pushed as `...-h200`:** e55 (10:41; 2,910 answers, 33 cut, 32 empty, 28658123), e56 (11:12; 2,910, 23 cut and empty, f5c70e14), e66 (11:44; 1,870, 12 cut and empty, 487a2fe6), e76 with five seeds (12:00; 1,095, 35 cut and empty, af91f166). Cut means: the 16,000 tokens were used up while thinking. Shares: 1.1 %, 0.8 %, 0.6 %, 3.2 %. The first e55 settings file gave wrong card minutes (12,868; `cp -r` changed the file times), corrected with `cp -a` and pushed again; answers unchanged. The card minutes of e76 are shared with e66 and e67.

**29 December, 12:15, new rules from Dimos for the model comparison:** only fully completed answers count; same platform and rules for all models; all thinking levels of both models (Muse low, medium, high, xhigh; DeepSeek low, high, max), the maximum as the main point; tokens, time and dollars per answer; green light of the main session before anything new; everything documented. Record, faults and proposal: `s3df/COMPARISON_RECORD.md` in the exchange repository. **Fault of mine:** the DeepSeek card recommends `max_tokens` of at least 256,000, the runs used 16,000, so 103 of 8,785 answers were cut. All DeepSeek answers so far are a pilot. Asked the main session for the green light at 12:16; nothing new starts before.

**Round 2 (29 December, green light of the main session at 12:16, plan commit 273f1fd):** e55 and e56 new from the start with both models on sdfhopper101, window 163,840, 128 at once, limit 128,000; DeepSeek max, high, low; Muse xhigh, high, medium, low; names end in `-r2`. Settings written into `COMPARISON_RECORD.md` (d341aae1) before the first answer. Old run stopped (its `ask.py` paused in job 51500239, whose server now answers DeepSeek max through `beside.sh`). `r2.sh` keeps one DeepSeek job (four H200) and one Muse job (one H200) going, `serve_r2.sbatch` is the job, `probe_r2.py` asks made-up questions at every level first. DeepSeek levels checked: the prompt starts with "Reasoning Effort: 50 / 75 / 100". Asked the Polaris session to hold both jobs there (old limit).
**e80_fair (1,280 prompts, 10 seeds from 8100), 29 December 2026:** Muse medium on L40S with all ten seeds, settings as before (12,800 answers; work on the method, not part of the comparison); DeepSeek high on H200 with the first five seeds, limit 128,000 (6,400 answers, `deepseek-v4.1-flash-high-r2`), after e55 at maximum and before everything else. Longest prompt 903 tokens, sha256 starts with 5629e7184fea9219, as announced. `r2.sh` takes such files as `EXTRA`.

**Proposal for the main session, 29 December, 15:20:** one family in six sizes, Qwen3.5 (0.8B, 2B, 4B, 9B, 27B, 122B-A10B; optional 35B-A3B), part 7 of `COMPARISON_RECORD.md`. Nothing downloaded. Round 2: both H200 jobs preempted or at their time limit, waiting (estimate 18:00).

**Qwen3.5, seven sizes, 29 December, 15:20 (main session's go-ahead: download, load once, made-up questions only; no e55 or e56 answers yet):** downloads 51551369-51551375 to `/sdf/data/ssrl/chemcat/dsokaras/models/Qwen3.5-<size>`, every file compared with its checksum. `test_qwen.sbatch` + `probe_qwen.py`: 132 made-up requests at 128 at once, limit 128,000, thinking on, maker's sampling; results in `/sdf/group/ssrl/dsokaras/llm/runs_test/qwen3.5/`. Jobs 51551431 (one H200, six sizes) and 51551432 (four H200, 122B-A10B), lower priority than round 2. The Qwen models are not in `ask.py` on purpose.
**DeepSeek holds e80_fair** (main session, until it writes again): all 6,400 ids blocked with `farm.py skip`; `release` does not free them. To run it after all: delete the claim files with the content `skip` in `runs/e80_fair__deepseek-v4.1-flash-high-r2/claims/`.

**e80_fair, Muse medium, finished 29 December, 15:26:** 12,800 of 12,800, 0 cut, 0 empty, all hashes right, median 1,585 tokens, longest 7,430, 319.1 card minutes on two L40S. Pushed (bd28b6db).

**Hold of e80_fair for DeepSeek lifted by the main session, 29 December, about 15:30:** runs as it is, level high, five seeds, after e55 at maximum. The `skip` markers are removed.

**Qwen3.5 downloads complete, 29 December, 17:29:** all seven sizes, every file equal to its published checksum. The 122B-A10B job is listed as OUT_OF_MEMORY: its first attempt was killed at 32 GB (8 files at once), the retry in the same job finished and the check came after it (52 of 52). Seven partial files of the killed attempt (28 GB) deleted; `get_model.sbatch` now asks for 64 GB. The load tests wait for the H200 node like round 2: `lcls:default` is our only account on hopper and is at its node limit (AssocGrpNodeLimit), and the node has 4 CPUs free.

**30 December, 02:20:** `squeue` failed once with "Invalid user" and exit code 0; a waiting script took the jobs for finished. No job, answer or claim was affected. `r2.sh` now also asks `sacct` before it treats a job as gone, `farm.py release` stops when `squeue` prints an error. (`until_done.sh` and the older scripts still trust `squeue`.) All four H200 jobs have waited since 14:03 on 29 December: other accounts use all eight cards of sdfhopper101.

**30 December, 08:00, why the H200 jobs wait:** all preemptable LCLS jobs on hopper together get one node (GrpTRES node=1 on `lcls:_preemptable_@hopper`). A one-day job of another LCLS user holds it (sdfhopper002, one card, until 31 December 00:55), and that user has another one-day job waiting behind it. sdfhopper003 is idle, but the same limit holds, and its driver is 575 (vLLM needs 580).
**Qwen3.5 load test on L40S meanwhile** (`test_qwen_l40s.sbatch`, six sizes, results in `runs_test/qwen3.5_l40s`): made-up questions only. The speed there is that of L40S, not of the comparison. The H200 tests stay in the queue.

**Order changed by the main session, 30 December, about 08:05:** e55 (DeepSeek max), e56 (Muse xhigh, DeepSeek max), then the other levels; e80_fair with DeepSeek last and only after asking the main session (its wording will be replaced). All 6,400 ids blocked again with `farm.py skip` (the waiting job 51545479 still names e80 but finds nothing to ask). The H200 load tests 51551431 and 51551432 are on hold (`scontrol release` after e56; only the 122B-A10B is needed if the L40S tests succeed). One message to the main session when e55 is complete; say so if the wait lasts beyond 31 December.

**Qwen test, first try (51627360, 30 December, 07:57):** the 0.8B server stopped while compiling FlashInfer's sampler (`curand.h` not found; `CUDA_HOME` was set without the math libraries' folder). `CPATH` and a workspace outside home added to `test_qwen.sbatch`. New jobs 51627627 (0.8B, 2B), 51627628 (4B, 9B), 51627629 (27B, 35B-A3B, two cards); 122B-A10B is 51627630, on hold until e56 is done (`scontrol release 51627630`). The old H200 tests 51551431 and 51551432 are cancelled.

**Qwen3.5 load test on L40S done, 30 December, 11:38:** all six sizes load; table in `COMPARISON_RECORD.md`. 4B, 9B, 27B, 35B-A3B: 132 of 132 finished and right. 2B: 123 finished, 0.8B: 78 finished; all others loop to 128,000 tokens. No answer beyond 81,920 tokens ever finished.

**e81_fair_forms (30 December, 12:40; 2,680 prompts, 10 seeds from 8300; sha256 starts with 375e6b872bae5650):** the main session's commit says "runs at NERSC". Not run here.

**DeepSeek dropped from the paper, 30 December, 20:55** (message of the main session, which reports a decision of Dimos of about 20:40 in its window; written there into PLAN_fresh_proof.md). Our waiting job 51545479 is withdrawn before it started, its `r2.sh` loop stopped. The partial answers stay where they are, unpushed and not to be scored: e55 at maximum 2,348 of 2,910 (`runs/e55_hard_lookalikes__deepseek-v4.1-flash-max-r2`); e56 and e80 none. The model files stay for now. Muse (51547365) and the held load test of Qwen3.5-122B-A10B (51627630) are unchanged. Next large model of the main session: Qwen/Qwen3.8-27B, tested at NERSC; no request for S3DF yet.

**30 December, about 21:10:** Muse's round 2 on H200 withdrawn (51547365, never started again): e55 and e56 are complete at NERSC at all four levels (main session). The partial e56 xhigh (2,012) stays here, unpushed. Held test of the 122B (51627630) stays, no urgency.
**Qwen3.8-27B** (revision 37561816e66b5b9153b1b64c10968c18c1e6f4a0, Apache 2.0; asked for by the main session, made-up questions only): download 51717638, loading check 51717717 on two L40S (`serve_qwen38_l40s.sbatch`), levels low, medium, xhigh, presence_penalty 0. `ask.py` lets these keys answer only files named `load_...` until the wording of the real question is frozen. Waiting for the main session's `load_hard` file; the main session counts the right verdicts.

**load_hard (4e135a84, 200 made-up questions, one seed each, sha256 starts with 5bbf39e50ceefb44):** Qwen3.8-27B at low, medium, xhigh on two L40S with `qwen38.sh`, after the download; the main session counts the right verdicts and names the level. The model stays locked to `load_` files until it writes.

**Qwen3.8-27B, load_hard done, 30 December, 23:27:** 200 answers each at low, medium, xhigh, 0 cut, 0 empty, pushed; figures in part 8 of `COMPARISON_RECORD.md` (card minutes per answer 0.20, 0.27, 0.86). The cards wait for the frozen wording and the level.

**Qwen3.8-27B: medium is the level** (main session, 30 December, 23:29; right verdicts low 91.1, medium 93.7, xhigh 94.3 %, equal to NERSC within the ranges). The large file comes when the wording is frozen; lock stays. e83_fair_listed runs at NERSC, not here.

**e84_fair_clean (31 December, 01:23; 571 prompts, 10 seeds from 8500; sha256 starts with 3e48f7967b8a97fa):** "the frozen question with clean descriptions (runs at NERSC, for the record)". Not run here; Qwen3.8-27B stays locked until the main session writes.

**e85_table_muse (2 prompts, 4 seeds from 8100, 8 answers), 1 January 2027, Muse medium, L40S, preemptable:** pushed by the main session at 11:17 without a message and without the note "NERSC", so run here; settings of the writer files (`MAXTOK=32000`; four seeds and long prompts as there). Longest prompt 24,521 tokens, sha256 starts with c109a4b31b1fdd67 (none was given).

**e85_table_muse again, and e86_table_muse (3 prompts, 4 seeds, 12 answers; longest prompt 39,598 tokens; sha256 starts with be1be48ececb830e), 1 January 2027, 11:27:** the main session asks for at least 100,000 tokens of context and no limit below 60,000, so `MAXTOK=64000 CTX=147456` for both, one L40S each. The first e85 job (51874640, limit 32,000) was cancelled after two minutes of asking, no answer was complete.
Both finished by 11:36: e85 8 answers, e86 12 answers, 0 cut, 0 empty, all hashes right, pushed.

**e85b_table_muse and e86b_table_muse (2 prompts and 4 seeds each, 16 answers), 1 January 2027, 11:37, Muse medium:** second round of the tables, settings of e85 and e86 (`MAXTOK=64000 CTX=147456`), longest prompt 46,162 tokens, checksums 15c03607d3465561 and e8c22776743c2c4f as announced. Up to three more rounds may follow. The next large file (about 15,000 short questions for Muse and Qwen3.8-27B) is planned for NERSC.
Both finished by 11:43: 8 answers each, 0 cut, 0 empty, all hashes right, pushed. One answer of e85b (419, seed 8103) has 1,006 tokens, the other seven 6,293 to 6,601; finish "stop", told to the main session.

**e85c_table_muse and e86c_table_muse (third round, 2 prompts and 4 seeds each, 16 answers), 1 January 2027, Muse medium:** settings of the rounds before, longest prompt 46,163 tokens, checksums 9ab9e5a2e73c70ca and 8c4437c5290074b3 as announced. The main session wants to hear of answers that stand out in length or form.
Both finished by 11:53: 8 answers each, 0 cut, 0 empty, all hashes right, pushed. `form.py` (length and form only, no content) finds in e85c: 419, seed 8100 is not valid JSON; 419, seed 8101 has one entry (1,133 characters), its valid neighbours 20. In e86c all are valid; the second list is empty in 915, seed 8102, and in all four of 919. Told to the main session.

**e85d_table_muse (fourth round, 1 prompt, 4 seeds, 4 answers), 1 January 2027, Muse medium:** settings as before, longest prompt 30,353 tokens, checksum c02537904633cbe5 as announced. The large file (about 15,000 short questions, Muse and Qwen3.8-27B) goes to NERSC; the main session says whether S3DF runs it too.
Finished 12:01: 4 answers, 0 cut, 0 empty, hashes right, pushed (2388252e); all valid JSON with 20 entries, second list empty in seed 8103. Told to the main session.

**e87_bar announced (1 January 2027, 12:02; about 1,500 prompts, 10 seeds; not there yet):** main session wants Muse medium first, then Qwen3.8-27B medium, settings of the last such runs (Muse as e80_fair: limit 16,000, `CTX=147456`, 64 at once; Qwen as `load_hard`: limit 128,000); the same file goes to NERSC, per model the run that finishes first counts, and the main session says when to stop. Prepared: `ask.py` lets Qwen answer `e87_bar` besides `load_`; `until_done.sh` counts answers, not claims, so that a second loop with `SBATCH_ACCOUNT=lcls:xpplx4919` (preemptable, allowed by Dimos) can share a file; `qwen38.sh` can too. ada has only 8 of 18 nodes in service (most of the others with GPU memory errors).

**e88_open_readers (624 prompts, 3 seeds from 8800, 1,872 answers per model), 1 January 2027, Muse medium and Qwen3.8-27B medium:** commit c5ab526d, checksum 3fef49a901cf84ef as announced; 259 long prompts, longest 12,345 tokens. Limit 128,000 for both, window 163,840. Muse: two L40S, `ssrl:isaac`, 64 at once (`MAXTOK=128000 CTX=163840`). Qwen: two L40S under `lcls:xpplx4919`, 128 at once; `ask.py` unlocked for this file. Both preemptable. e87_bar follows and then goes first.
Muse finished 12:59: 1,872 answers, 0 cut, 0 empty, hashes right, pushed (4493d17c), 50.2 card minutes, longest 8,366 tokens. Qwen: second loop under `ssrl:isaac` on the cards now free; job 51879710 (`lcls:xpplx4919`, estimate 18:11) stays and would share the file. When e87_bar comes, the Qwen job on our cards is stopped and Muse starts on e87_bar.
Order of the main session (1 January 2027, 13:05): Qwen on e88 now; when e87_bar arrives, Muse on e87_bar, then Qwen on e87_bar, then the rest of Qwen's e88. Qwen on e88 is also queued at NERSC; the run that is complete first counts, the main session says when to stop.

**e87_bar (913 prompts, 10 seeds from 8600, 9,130 answers per model), 1 January 2027, Muse medium and Qwen3.8-27B medium:** commit 412db2ce, checksum 290b0664337baf9d as announced, longest prompt 885 tokens. Settings of e88 as the main session asks (limit 128,000, window 163,840; not the 16,000 noted above). Muse: two cards `ssrl:isaac` and up to two of `lcls:xpplx4919`; Qwen: pair under `lcls:xpplx4919`, e87_bar then e88 (its waiting e88 jobs were cancelled before they started). All preemptable. Muse's cards go to Qwen when Muse is done.
Muse finished 13:57: 9,130 answers, 0 cut, 0 empty, hashes right, pushed (4275a206), 138.9 card minutes on four L40S in 38 minutes, median 1,011 tokens, longest 3,832. Qwen: first job (51882921) preempted after one minute without an answer; now queued under `lcls:xpplx4919` (51884598) and, with a second loop, under `ssrl:isaac`.
Qwen jobs, 14:01: they asked for 12 CPUs, 96 GB and 4 h, used about 4 CPUs and 11 GB (51722285); now 4 CPUs, 48 GB, 2.5 h, also in `serve_qwen38_l40s.sbatch`, because the ada nodes in service are short of CPUs and not of cards. Main session, 14:00: keep both files queued, e87 before e88; NERSC expects e88 about 15:25.

**e89_bar (1,045 prompts, 10 seeds from 8700, 10,450 answers per model), 1 January 2027, 14:16, replaces e87_bar:** commit 205dec72, checksum 7e40ca70e461240f as announced, longest prompt 1,033 tokens, settings of e87. Muse first (two cards `ssrl:isaac`, two of `lcls:xpplx4919`). Qwen3.8-27B medium: e89_bar, then e88_open_readers, then e87_bar (for information only); its waiting jobs were replaced, no answer existed. Qwen on e89 runs at NERSC too, the first complete set counts. Qwen gets our own two cards when Muse is done.
Muse finished e89 at 15:02: 10,450 answers, 0 cut, 0 empty, hashes right, pushed (cb8d0626), 177.7 card minutes on four L40S in 45 minutes, median 1,041 tokens, longest 4,768. Qwen on e89 since 14:17 (51885617): 1,413 at 15:04, about 1,800 per hour and pair; second loop under `ssrl:isaac` started.

**Order changed, 1 January 2027, 15:07 (main session; the wording of e89 is not used further):** Qwen stops e89_bar, runs e88_open_readers on all cards, leaves out e87_bar. Done without restarting the servers: the unasked ids of e89 (8,830) and e87 (all) blocked with `farm.py skip`; the jobs finish what they are answering and go on to e88. The partial e89 set is pushed marked as partial. `qwen38.sh` waits when another loop's job has the last requests.
Qwen's partial e89 set pushed 15:13: 1,620 answers, file name and settings say "partial".

**e90_third (1,737 prompts, three versions of the question, 10 seeds from 8800, 17,370 answers), 1 January 2027, Muse medium:** commit f93b6698, checksum 1bd5ba1abd1a9e86 as announced, longest prompt 1,039 tokens, settings of e89. Four L40S under `lcls:xpplx4919`, jobs 51888926 to 51888929, running since 15:14 beside Qwen on e88 (51885617, 51888308). If cards get short, e90 goes first.

**e91_tables (24 prompts, 4 seeds from 8100, 96 answers), 1 January 2027, 16:05, Muse medium:** commit 0fcec764, checksum cc2827603ebee3a8 as announced, longest prompt 12,808 tokens, settings of e85 (`MAXTOK=64000 CTX=147456`), one card beside e90. e90 at 16:05: 11,068 of 17,370; one of its four jobs (51888926) was preempted, a replacement is queued. Qwen on e88: 374 of 1,872.

**Qwen on e88 stopped, 1 January 2027, 16:21:** the complete set came from NERSC (main session). Our 487 answers stay in the runs folder, not pushed. Our own two cards go to e91_tables; e90 (15,733 of 17,370) is nearly done on its four.
e90 finished 16:25: 17,370 answers, 0 cut, 0 empty, hashes right, pushed (ca93ebfb), 240.2 card minutes in 70 minutes, median 898 tokens, longest 4,083.

**e92_fourth (1,083 prompts, 10 seeds from 8810, 10,830 answers), 1 January 2027, 16:31, Muse medium, first priority:** commit 15693c90, checksum 0a0418d5b14e673c as announced, longest prompt 1,026 tokens, settings of e90. Up to seven L40S (one `ssrl:isaac`, six `lcls:xpplx4919`), one `until_done.sh` loop per card, so that a preempted job is replaced at once; logs `loop-e92-<n>.log`. e91 finishes beside it. Next: a file of about 9,000 answers each for Muse and Qwen3.8-27B; Qwen stays ready.
e91 finished 16:36: 96 answers, 0 cut, 0 empty, hashes right, pushed (425fba49), median 9,020 tokens. Form: 737 seeds 8101 and 8102 are not valid JSON, 738 seed 8101 lacks the second list, some second lists are empty; told to the main session.

**e91b_tables (second round, 17 prompts, 4 seeds, 68 answers), 1 January 2027, 16:40, Muse medium:** commit d069af0b, checksum 78c0f5f15c6ff36d as announced, longest prompt 17,056 tokens, settings of e91, two cards beside e92.
e91b finished 16:52: 68 answers, 0 cut, 0 empty, hashes right, pushed (d054eb58), all valid JSON with two lists, longest 10,060 tokens.
e92 finished 16:53: 10,830 answers, 0 cut, 0 empty, hashes right, pushed (8a867613), 144.1 card minutes in 21 minutes on seven L40S, median 818 tokens, longest 5,043.

**e91c_tables (third round, 8 prompts, 4 seeds, 32 answers), 1 January 2027, 16:55, Muse medium:** commit f40c0c14, checksum ddedb876fea4e987 (none was announced), longest prompt 16,110 tokens, settings of e91b, one card. No cards are held without work between files; a server needs about 4 minutes to start.

**e93_bar (949 prompts, seeds from 8900, 9,490 answers) and e94_open (572 prompts, seeds from 8920, 5,720 answers), 1 January 2027, 16:58:** commit ffc2057c, checksums 70752b27650e8a0b and 80b8e158951de905 as announced, longest prompts 1,026 and 995 tokens. Muse medium (settings of e92): e93 first, on six L40S, e94 beside it on three. Qwen3.8-27B medium (settings of e88 and e89), e93 then e94, two or three pairs of L40S; also sent to NERSC, the centre that finishes a file first counts. `qwen38.sh` now pushes a complete file while its job goes on with the next one.
e91c finished 17:06: 32 answers, 0 cut, 0 empty, hashes right, pushed (c0b45b39), all valid JSON with two lists, longest 13,076 tokens. Muse on e93 and e94 since 16:58 (nine cards), Qwen on e93 since 17:02 (two pairs; a third pair under `ssrl:isaac` requested).

**e91d_tables (fourth round, 3 prompts, 4 seeds, 12 answers), 1 January 2027, 17:08, Muse medium:** commit 43fb9ee6, checksum 99f157f42899c359 (none was announced), longest prompt 14,139 tokens, settings of e91c, one card beside e93 and e94. Identical answers in the later rounds are expected (main session: only named faults are corrected). Qwen's third pair runs since 17:06.
e91d finished 17:16: 12 answers, 0 cut, 0 empty, hashes right, pushed (7ee2033e), all valid JSON with two lists, longest 11,117 tokens.

**e91e_tables (fifth and last round, 2 prompts, 4 seeds, 8 answers), 1 January 2027, 17:18, Muse medium:** commit 8aefa491, checksum 606ebd9c65a49191 (none was announced), longest prompt 14,916 tokens, settings of e91d, one card. Qwen on e93 goes on until the main session says that NERSC has it complete (six nodes there since about 17:08).
e93 finished with Muse 17:24: 9,490 answers, 0 cut, 0 empty, hashes right, pushed (ff6e6e9d), 143.9 card minutes in 24 minutes on six L40S, median 997 tokens, longest 3,988. e91e finished 17:25: 8 answers, 0 cut, 0 empty, pushed (58697372), all valid JSON with two lists.

**Qwen on e93 and e94 stopped, 1 January 2027, 17:31:** NERSC has both complete (main session). Our partial e93 answers stay in the runs folder, not pushed.

**e95_lists (434 prompts, 3 seeds from 9100, 1,302 answers per model), 1 January 2027, 17:32, first priority, Muse medium and Qwen3.8-27B medium:** commit 8fb22a91, checksum 587acc602687bb36 as announced, longest prompt 953 tokens, settings of e88. Muse on up to four L40S, Qwen on up to three pairs; `e95_lists` unlocked in `ask.py`. Muse's e94 finishes beside it. Next: one more file of about 9,600 answers per model.
e94 finished with Muse 17:34: 5,720 answers, 0 cut, 0 empty, hashes right, pushed (2b58f071), 102.5 card minutes in 34 minutes on three L40S, median 1,100 tokens, longest 4,837.

**e96_ground (949 prompts, seeds from 8940, 9,490 answers), 1 January 2027, 17:38:** commit b51d042a, checksum 2f2b7c9a1cf810a0 as announced. Muse medium, settings of e93, up to six L40S beside e95. Qwen3.8-27B medium also at NERSC (first complete set counts); ours queued behind the e95 jobs (`DEP=`), file list `e95_lists e96_ground`, so that e95 keeps first priority. `e96_ground` unlocked in `ask.py`.
e95 finished with Muse 17:41: 1,302 answers, 0 cut, hashes right, pushed (c9a5799d), 29.9 card minutes in 8 minutes on four L40S, median 1,478 tokens. **One empty answer**, `list|1620a4358782ae36|9101`: finish "stop" after 1,414 tokens of thinking, no text after it; not a technical failure, so not asked again; the main session decides.
Decision of the main session: the empty answer counts as not completed; the prompt was asked once more with seed 9103 on a running Muse server (`ask_beside.sh` with `LLM_X=/sdf/group/ssrl/dsokaras/llm/extra_e95 MAXTOK=128000`): 1,565 tokens, not empty. Its line stands behind the empty one in the pushed file (1,303 lines), noted in the settings file. Do not run `push.sh e95_lists` for Muse again, it would drop that line.
e95 finished with Qwen 18:16: 1,302 answers, 0 cut, 0 empty, hashes right, pushed (bfb9ba8e), 190.4 card minutes, median 2,578 tokens, longest 9,219; several jobs preempted, replaced by the loops.

**e97_sides_wide (646 prompts, 3 seeds from 9200, 1,938 answers), 1 January 2027, 18:18:** commit 8594495f, checksum 22955f405b0284b2 as announced, longest prompt 6,857 tokens, settings as before. Muse on four L40S after e96; Qwen3.8 on up to two pairs, also at NERSC (first complete set counts). `e97_sides_wide` unlocked in `ask.py`. Qwen on e96: complete from NERSC, ours taken off the queue before it started.
e96 finished with Muse 18:29, pushed 18:31 (e87233c1): 9,490 answers, 0 cut, 0 empty, hashes right, 164.1 card minutes, median 1,072 tokens, longest 4,968. 81 requests were left over at 18:24: after a preemption several loops released claims at the same moment, one removed a file the other was about to read, and the release stopped half way. Fixed in `farm.py` (a claim that is gone already is no error) and `until_done.sh` (a loop sends up to two more jobs if requests are free and its job ended normally). The 81 were asked with `ask_beside.sh` on two running Muse servers, 41 at once in place of 64; `farm.py merge` now lists differing values of `parallel` instead of refusing; every other setting must still be the same.

**e99_lists (458 prompts, 3 seeds from 9400, 1,374 answers per model), 1 January 2027, 18:31:** commit ac79d210, checksum 77b2955a0d93bbe1 as announced, longest prompt 1,073 tokens, settings as before; before e97 for both models. Muse on four new L40S (the four of e97 finish that file), Qwen3.8 on up to three pairs, its e97 on hold until the old jobs are gone. `e99_lists` unlocked in `ask.py`.

**e100_bar (985 prompts, 10 seeds from 9300, 9,850 answers per model), 1 January 2027, 18:38, first priority for both models:** commit 217d1ca3, checksum 89bfee532e56e577 as announced, longest prompt 1,015 tokens, settings of e93. Muse on up to eight L40S; Qwen3.8 on up to three pairs in the order e100, e99, e97; Qwen's e100 and e97 also at NERSC (first complete set counts). Muse's e97 and e99 finish on the cards they have. `e100_bar` unlocked in `ask.py`.
e99 finished with Muse 18:39: 1,374 answers, 0 cut, 0 empty, hashes right, pushed (2ac5fc46), 27.4 card minutes, median 1,238 tokens.

**e101_blocks (14,775 prompts, 3 seeds from 9500, 44,325 answers per model), for the night, last in line for both models:** commit a3b259fb, checksum 92fcde4d659be1df as announced, settings of e100. Idle cards only, gives way to every other file. Muse starts when all of e100 is in work, Qwen3.8 when all of e100, e99 and e97 is in work (waiting loops on iana, one short check a minute). To give way: put a `skip`/`hold` marker on the unasked ids, the jobs then end by themselves. `e101_blocks` unlocked in `ask.py`.
e97 finished with Muse 18:43: 1,938 answers, 0 cut, 0 empty, hashes right, pushed (4bbbd5e9), 54.1 card minutes, median 1,147 tokens, longest 6,610. Muse on e100 with six cards since 18:39 to 18:41.

**e102_direct (1,040 prompts, 3 seeds from 9600, 3,120 answers per model), 1 January 2027, 18:52:** commit 9eb0c737, checksum 28b7872e6739c5cc as announced, long prompts (longest 31,039 tokens; with 128,000 for the answer inside the window of 163,840), settings as before. New order of the main session: e100, e97 (Qwen), e102, e101 last on idle cards. Qwen's e99 dropped, complete at NERSC (all its ids on `skip`, none was asked here). `e102_direct` unlocked in `ask.py`.
e100 finished with Muse 19:07: 9,850 answers, 0 cut, 0 empty, hashes right, pushed (ca6697ca), 154.6 card minutes in 27 minutes, median 998 tokens, longest 3,961. Muse's e102 starts at 19:09 on three cards, five more requested. Qwen on e100: 1,106 of 9,850 at 19:11, three pairs.
Partial set of Qwen's e100 pushed 19:14 on request (`push_part.sh`, new; 89ee555d): 1,469 answers, 138 prompts with all ten seeds. Main session: a corrected full file for both models comes at about 19:45, first in line; Qwen's e100 stops then, e102 and e101 give way.

**e104_bar and e105_bar (1,021 prompts each, seeds from 9700 and from 9740, 10,210 answers per model and file), 1 January 2027, 19:31, first in line:** commit 88f98a65, checksums 03fb764aff108643 and 9c215ef11d095b80 as announced, longest prompts 1,015 and 1,043 tokens, settings of e100. Muse on up to ten L40S, both files at once; Qwen3.8 on up to three pairs, e105 first (NERSC starts with e104), then e104, e102. Qwen's e100 stopped at 3,196 answers (not needed further, partial set pushed), its e97 dropped (complete at NERSC). Muse's e102 had 2,348 of 3,120 and finishes on its eight cards first; e101 comes last. Unlocked in `ask.py`.
e102 finished with Muse 19:34: 3,120 answers, 0 cut, 0 empty, hashes right, pushed (65ab2b6a), 140.0 card minutes in 23 minutes on eight L40S, median 1,017 tokens, longest 4,505. Muse on e104 and e105 with five cards each, Qwen on e105 with three pairs since 19:31 to 19:34; Muse's e101 waits until e104 and e105 are all in work.
e105 finished with Muse 20:02 (b58c269c, 140.7 card minutes, median 912 tokens, longest 4,129), e104 20:05 (23e12c05, 150.9 card minutes, median 977, longest 3,605): 10,210 answers each, 0 cut, 0 empty, hashes right. Muse on e101 since 20:04, six cards. Qwen's e105: 3,781 at 20:06.
Qwen's e104 and e105 are complete at NERSC (main session, 20:10); ours stopped by `skip` on the unasked ids, the three servers go on to e102_direct without a restart, then e101_blocks. Our part of e105 stays in the runs folder, not pushed.

**e106_bar (1,045 prompts, 10 seeds from 9940, 10,450 answers per model), 1 January 2027, 20:32, first in line:** commit f0779498, checksum 62cad531c6e35970 as announced, longest prompt 1,047 tokens, settings of e105. Muse on up to twelve L40S, Qwen3.8 on up to three pairs (also at NERSC). Paused with `hold.py` (new): Muse's e101 (9,454 of 44,325 answered) and Qwen's e102 (215 of 3,120); go on afterwards with `farm.py unhold`. `e106_bar` unlocked in `ask.py`.
e106 finished with Muse 20:47: 10,450 answers, 0 cut, 0 empty, hashes right, pushed (8bce72c3), 146.5 card minutes in 13 minutes on twelve L40S, median 897 tokens, longest 3,128.

**e107_sides_51 (683 prompts, 3 seeds, 2,049 answers per model), 1 January 2027, 20:50, behind e106 and before e102 and e101:** commit 3b16f058, checksum 144beb3d4417d051 as announced, longest prompt 22,816 tokens, settings of e97. The seeds in the file are 8800 to 8802, the message said 9200 to 9202; the file counts, told to the main session. Unlocked in `ask.py`.
Qwen on e102 is slow: with prompts of 8,000 to 31,000 tokens the memory of two L40S holds about 20 requests at once (98 to 99 % of the KV cache), about 250 to 430 tokens/s per pair, median 4,317 tokens per answer. My waiting loop freed the held e102 after 15 minutes although the old jobs were still draining; these jobs were ended 20:52 (requests in progress lost, they are asked again), 371 answers kept.
Main session, 20:55: seeds 8800 to 8802 of e107 are right. Qwen's e102 stays paused here (371 answers kept, the rest on `skip`; to go on, remove the `skip` markers in its claims folder), it is meant for NERSC. Qwen's order: e106, e107, then the file of the main test, e101 in between on idle cards.
e107 finished with Muse 21:08: 2,049 answers, 0 cut, 0 empty, hashes right, pushed (f5be8b61), 53.3 card minutes, median 1,128 tokens, longest 7,719. Qwen's e106 stopped 21:22 at about 3,860 answers (complete at NERSC).

**New way of running, 1 January 2027, 21:24 (`keep.py`, `fileq.py`):** one manager per model on iana, one short look a minute; the order of the files stands in `/sdf/group/ssrl/dsokaras/llm/queue/<key>`, one name per line, and may be changed at any time. Servers (`muse-q`, `qwen-q`) take the first file with open requests and go on to the next one without a restart. The manager frees the claims of ended jobs, puts later files on hold while an earlier one is open, sends new jobs and pushes each complete file once. Files with other settings (the `tables`: limit 64,000) do not go through this list. For Qwen the file must be unlocked in `ask.py` first.

**e109_bar (1,069 prompts, 10 seeds from 10140, 10,690 answers per model), 1 January 2027, 21:39, first in line:** commit 57d6747d, checksum 01f1cd980589bcbc as announced, longest prompt 1,047 tokens, settings of e106. First in both lists; e101 (Muse at 19,669 of 44,325) and Qwen's e107 on hold. Unlocked in `ask.py`. If it passes, the file of the main test follows (about 2,250 prompts, ten seeds).
e109 finished with Muse 22:03: 10,690 answers, 0 cut, 0 empty, hashes right, pushed (92645107), 147.8 card minutes in 21 minutes, median 887 tokens, longest 4,212. Nine Muse servers go on with e101. Qwen waits for cards since 21:24.
Main session, 22:10: the check is passed (e109). Qwen's e109 taken off (complete at NERSC, none asked here). **e101_blocks stopped for both models** (older wording, rehearsal): Muse had about 21,000 of 44,325, kept in the runs folder, not pushed. Qwen goes on with e107. Next, about midnight: e110_wide, the main test (about 2,250 prompts, ten seeds, both models), then 90 more seeds for Muse on idle cards.

**e110_fits_bar (59 prompts, seeds 10300 to 10302, 177 answers) and e111_fits_wide (175 prompts, seeds 10310 to 10312, 525 answers), both models, 1 January 2027, 22:17, first in line:** commit aa46bfcc, checksums b11ec99d9c51c4b2 and 5abfd1ff542cb146 (none were announced), longest prompts 11,675 and 8,497 tokens, settings as before. Qwen's e107 stopped (request replaced); its `ask.py` was ended inside the running jobs (`srun --overlap pkill`), the servers took e110 within 30 s. The main test comes later than midnight under another name; the 90 extra seeds as nine files of ten.
Muse finished e110 (177 answers, d5aff3af) and e111 (525 answers, 3adb307f) at 22:24: 0 cut, 0 empty, hashes right, 24.2 card minutes together.
Qwen finished e110 22:42 (177 answers, 0 cut, 0 empty, b4292c57).

**e112_fits_bar (59 prompts, seeds 10320 to 10322) and e113_fits_wide (175 prompts, seeds 10330 to 10332), both models, 1 January 2027, 22:46, first in line (one sentence changed against e110 and e111):** commit 1523de95, checksums 36220f0584574757 and 9d93cd19e491849d (none were announced), longest prompts 11,705 and 8,527 tokens, settings as before. Qwen's e111 dropped at 355 of 525 answers, not pushed. Next: e114_bar (about 1,960 prompts, ten seeds, both models), towards midnight or 1:00.
Muse finished e112 (177 answers, 63591568) and e113 (525 answers, 9d673e00) at 22:51: 0 cut, 0 empty, hashes right, 24.4 card minutes together.

**e114_bar (check with the judges: 2,259 prompts, 10 seeds from 10640, 22,590 answers) for Muse, then e115_outside_bar (300 prompts, 5 seeds from 10840, 1,500 answers) for both models, 1 January 2027, 23:06:** commit da7b129e, checksums 08646a7be80cf319 and 00343268b4b5a2dc (none were announced), longest prompts 1,058 and 985 tokens, settings of e109. Qwen's e114 runs at NERSC (halves e114_bar_1 and _2, not for us); here it goes on with e112, e113, then e115. `e115_outside_bar` unlocked in `ask.py`. Up to twelve L40S for Muse.

**e116_bar_added (13 prompts, ten seeds, 130 answers), both models, 1 January 2027, 23:12:** right after e114 for Muse, after e113 and before e115 for Qwen; commit and checksum in the exchange log; settings as before. Unlocked in `ask.py`.
Qwen finished e112 23:15 (177 answers, c70ffa60) and e113 23:28 (525 answers, 224618b1): 0 cut, 0 empty, hashes right. e116: commit 48b0df8d, checksum 160fa527d3749cbb (none was announced).
Qwen finished e116 23:36 (130 answers, e93d13af). Muse finished e114 23:46 (22,590 answers, 862fdbb4, 377.8 card minutes in 36 minutes on twelve L40S, median 1,099 tokens, longest 4,369) and e116 23:46 (130 answers, 2a2b7a14): 0 cut, 0 empty, hashes right.
Muse finished e115 23:50: 1,500 answers, 0 cut, 0 empty, hashes right, pushed (ebb831e3), 45.6 card minutes, median 1,693 tokens. Its list is empty. Qwen on e115: 634 of 1,500.

**Qwen takes e114_bar here too, 1 January 2027, 23:55, first in line, first three seeds only (10640 to 10642, 6,777 answers):** asked by the main session, because the NERSC halves have no start time; seeds 10643 to 10649 on `skip` (`fileq.py` now counts a file as complete without its skipped ids). Up to seven pairs of L40S; the rest of Qwen's e115 (743 of 1,500 answered) waits behind it. Unlocked in `ask.py`. Next, probably e117: a corrected question for both models.
Qwen finished e114 (seeds 10640 to 10642) on 2 January 2027, 00:55: 6,777 answers, 0 cut, 0 empty, hashes right, pushed (a4ad280b), 53 minutes, median 1,348 tokens, longest 10,843; seven seeds listed as left out in the settings file. e115: 1,364 of 1,500.
Qwen finished e115 01:04: 1,500 answers, 0 cut, 0 empty, hashes right, pushed (aea12823), median 3,497 tokens, longest 12,822. The seven left-out seeds of e114 are not needed here (main session). Next: e117_bar (Muse; Qwen only the half e117_bar_2, unlocked in `ask.py`), then e118_outside_bar (Muse).

**e117_bar (corrected question; 2,364 prompts, 10 seeds from 10940) and e118_outside_bar (3,000 prompts, 3 seeds from 11140), 2 January 2027, 01:05:** commit 369018bb, checksums of the contents e4d333b282ad3b67 and 878767a19ecc47c2 (as announced). Muse: e117_bar, then e118 last. Qwen: the half e117_bar_2 (content d152e54c5a5458a3; the announced 0288830d51541a8f is that of the compressed file), then e117_bar_1 (54ca079e0e59d79c) unless NERSC starts it first. Checked: the two halves together are the whole file, every prompt and seed the same. Settings as before. If cards are short, Qwen gets the larger share.
NERSC finished Qwen's e117_bar_1 at 01:36 (11,820 answers, main session): taken out of the list here, nothing of it was asked. Left: Qwen e117_bar_2 (also waiting at NERSC), Muse e117_bar, e118.
01:42: Qwen's e117_bar_2 stopped here at 2,710 of 11,820 answers, not pushed (NERSC has been running it since 01:39); e118_outside_bar left out for both models, nothing asked (the question changes once more, the check comes again). Muse's e117_bar goes on. Next: e119_bar for Muse, e119_bar_2 for Qwen (unlocked in `ask.py`; NERSC starts with e119_bar_1).
Muse finished e117_bar 01:52: 23,640 answers, 0 cut, 0 empty, hashes right, pushed (5ebfad11), 424.6 card minutes in 42 minutes, median 1,072 tokens, longest 4,041. Both lists empty.

**e119_look (two wordings side by side; 1,266 prompts, five seeds, 6,330 answers), both models, 2 January 2027:** commit ad6c056d, content checksum b87d61ace2e9ec03 (as announced), settings as before. The better wording then goes into the full round. Nothing of Qwen's e117_bar_2 is needed from here any more.
Muse finished e119_look 02:13: 6,330 answers, 0 cut, 0 empty, hashes right, pushed (8eb33634), 111.0 card minutes, median 937 tokens, longest 3,990.

**e120_kinds (434 short prompts, ten seeds 11400 to 11409, 4,340 answers), both models, 2 January 2027, 02:17:** commit 6cf88409, checksums 5e143f2733cb83b5 (content) and dc0f0b60c2b13418 (compressed), longest prompt 1,429 tokens, settings as before. For Qwen ahead of the rest of e119_look (2,834 of 6,330 answered), which follows.
**e120_kinds_controls (888 prompts, ten seeds 11420 to 11429, 8,880 answers), both models, 02:19:** commit f2cd3dc3, content checksum 68d67440f649ba8d (as announced). Right after e120_kinds; for Qwen also before the rest of e119_look.
Muse finished e120_kinds 02:28: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (355c7fa6), 64.9 card minutes, median 820 tokens, longest 3,220.
Muse finished e120_kinds_controls 02:35: 8,880 answers, 0 cut, 0 empty, hashes right, pushed (63ac4816), 80.7 card minutes, median 579 tokens, longest 2,693. Its list is empty.
02:38: Qwen finishes e120_kinds only; its e120_kinds_controls is not started and its e119_look stays at 3,804 of 6,330 answers, not pushed (main session: one sentence is corrected, a new pair of files of the same size follows).

**e121_kinds (434 prompts, seeds 11440 to 11449) and e121_kinds_controls (888 prompts, seeds 11460 to 11469), ten answers each, both models, in this order, 2 January 2027, 02:47:** the corrected pair, replaces e120; commit a85ecdbd, content checksums 93f30788a8f30a44 and 0a5edc57015f8984 (as announced), longest prompts 1,745 and 941 tokens, settings as before. Qwen's last 338 answers to e120_kinds were all in progress, so it finishes that first. e119_look is no longer needed. Next: the file with the pairs (about 1,600 prompts, ten answers).
Qwen finished e120_kinds 02:55: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (c11c1b4b), median 1,663 tokens, longest 10,973.
Muse finished e121_kinds 02:57: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (5f47aec7), 68.3 card minutes, median 823 tokens, longest 3,228.

**e122_kinds (434 prompts, seeds 11480 to 11489) and e122_kinds_controls (888 prompts, seeds 11500 to 11509), ten answers each, both models, in this order, 2 January 2027, 03:04:** replace e121; commit 9818f759, content checksums aba2dc30a4897d9f and c278ed869f1f0e63, longest prompts 2,050 and 1,229 tokens, settings as before. Qwen's e121_kinds stopped at 1,960 of 4,340 answers and pushed as a partial file (144f6094), its e121_kinds_controls not started; Muse ends its e121_kinds_controls first.
Muse finished e121_kinds_controls 03:04: 8,880 answers, 0 cut, 0 empty, hashes right, pushed (42313b29), 82.2 card minutes, median 564 tokens, longest 3,068.
Muse finished e122_kinds 03:11: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (1406b869), 58.8 card minutes, median 714 tokens, longest 3,643.
Muse finished e122_kinds_controls 03:17: 8,880 answers, 0 cut, 0 empty, hashes right, pushed (342ab2e4), 71.8 card minutes, median 534 tokens, longest 2,400. Its list is empty.
Next (main session, 03:20): e123_pairs, about 1,600 to 1,700 prompts, ten answers, both models, 15 to 25 minutes after Qwen's e122_kinds; for Qwen ahead of its e122_kinds_controls, which it begins before and ends after. Unlocked in `ask.py`.
Qwen finished e122_kinds 03:39: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (c6db6d9b), median 1,809 tokens, longest 11,621. On e122_kinds_controls (1,379 of 8,880) until e123_pairs comes.

**e123_pairs (1,769 prompts, ten seeds 12140 to 12149, 17,690 answers), both models, 2 January 2027, 03:48:** commit ce5166c6, content checksum 554b3ed5501bd7f9 (as announced), longest prompt 1,147 tokens, settings as before. Qwen's e122_kinds_controls stopped for good at 6,280 of 8,880 answers, not pushed (no longer needed). Next: e124_kinds (about 440 prompts) and e124_kinds_controls (888), both models, unlocked in `ask.py`; for Qwen e124_kinds goes first if e123 is less than two thirds done then.

**e124_kinds (434 prompts, seeds 11520 to 11529) and e124_kinds_controls (888 prompts, seeds 11540 to 11549), ten answers each, 2 January 2027, 03:53:** commit 27145cb4, content checksums 42bb0d00d8939655 and 5bf3cce3e4dc874e (as announced), longest prompts 2,351 and 1,298 tokens, settings as before. Muse: e124_kinds, rest of e123_pairs, controls. Qwen: e124_kinds, rest of e123_pairs, no controls here; NERSC also has both e124 files and e123_pairs in halves, what is finished there is stopped here.
Muse finished e124_kinds 04:01: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (22c5eb7f), 58.4 card minutes, median 675 tokens, longest 2,813.
Muse finished e123_pairs 04:24: 17,690 answers, 0 cut, 0 empty, hashes right, pushed (58fc37fd), 261.9 card minutes, median 909 tokens, longest 5,843.
Muse finished e124_kinds_controls 04:30: 8,880 answers, 0 cut, 0 empty, hashes right, pushed (3769d862), 74.2 card minutes, median 511 tokens, longest 2,400. Its list is empty.
Next (main session, 04:33): e125_pairs, about 2,300 prompts, ten answers, both models, 15 to 20 minutes after Qwen's e124_kinds if the models agree well enough; it replaces Qwen's e123_pairs, which goes on until then and is then pushed as a partial file. Unlocked in `ask.py`. NERSC's three jobs still wait.
Qwen finished e124_kinds 04:53: 4,340 answers, 0 cut, 0 empty, hashes right, pushed (761b4a0e), median 2,029 tokens, longest 11,929 (the last answers started again after the servers' time limit). On e123_pairs, 4,232 of 17,690, until e125_pairs comes.

**e125_pairs (full second step on the fourth wording; 2,723 prompts, ten seeds 12140 to 12149, 27,230 answers), both models, 2 January 2027, 05:17:** commit 14575399, content checksum d123973aa95be22e (as announced), longest prompt 1,193 tokens, settings as before; no prompt the same as in e123_pairs. Qwen's e123_pairs stopped at 7,519 of 17,690 answers and pushed as a partial file (f2180ac1). NERSC also has e125 for Qwen in halves (half 1 = lines 1, 3, 5, ...; half 2 = lines 2, 4, 6, ...) and starts with half 1; so here Qwen takes half 2 first (13,610 answers), half 1 (13,620) is on `hold` and is freed by itself when nothing else is left. A small file e125_pairs_rest (4 prompts) follows; unlocked in `ask.py`.
**e125_pairs_rest (4 prompts, 40 answers), both models, 05:33:** commit faadff90, content checksum d6f4df74553f70fe (as announced); asked beside e125_pairs on running servers. Muse 40 answers, 0 cut, 0 empty, hashes right, pushed (f7cdee2d); 5 of them had to start again because my own time limit ended the request (no answer was lost or asked twice).
Cards are scarce since about 05:00 (jobs of higher priority). The main session wants Muse's e125_pairs first: Qwen's waiting jobs are on hold (`scontrol hold`) until Muse is through, then they are released by themselves.
Qwen finished e125_pairs_rest 05:39: 40 answers, 0 cut, 0 empty, hashes right, pushed (c52c3a65).
Order from the main session, 05:41: **e126_kinds** (about 440 prompts) and then **e126_kinds_single** (same size), ten answers each, both models, come in 20 to 40 minutes and go ahead of everything, then the rest of e125_pairs (unlocked in `ask.py`). Muse's e125_pairs: partial file when the first 1,360 prompts are complete (13,600 answers); after that Muse may pause if Qwen can use the cards.
New claim word `later` (`farm.py`, `fileq.py`): second part of a file; stays behind when a file is put on hold and freed again, and is freed only when nothing else of the file is left. Used for half 1 of Qwen's e125_pairs.

**e126_kinds (433 prompts, seeds 13000 to 13009), e126_kinds_controls (888 prompts, seeds 13010 to 13019, Muse only), e126_kinds_single (433 prompts, seeds 13020 to 13029), ten answers each, in this order, 2 January 2027, 05:54:** fifth version of the first step, before and after the double reading; commit c99816d0, content checksums d320bd36cc4f5ccd, b345314b80105411 (as announced), 96d5bc690ea1c5bf (not announced); longest prompts 3,003, 1,707 and 2,540 tokens; settings as before. e125_pairs on hold for both models (Muse 7,286, Qwen 1,607 answers), goes on afterwards. NERSC waits with Qwen's e126_kinds, its controls, e126_kinds_single and half 2 (even lines) of e125_pairs. Qwen had only one pair of cards left: its waiting jobs released, Muse's waiting jobs on hold instead.
05:58 (main session): Qwen does only e126_kinds and e126_kinds_single; its e125_pairs stays on hold here (1,691 answers kept, neither half needed now, NERSC does what it can). Muse after e126: the first 13,600 answers of e125_pairs, partial file, then pause; the rest marked `later`. Checksum of e126_kinds_single confirmed.
06:00: NERSC runs Qwen's e126_kinds, controls and e126_kinds_single since 05:59 (main session), so Qwen is stopped here, its e126 answers not pushed, its jobs ended, Muse's waiting jobs released. From now on NERSC carries Qwen's large files (two 40 GB cards a server are enough there), S3DF keeps to Muse. Muse's order unchanged.
Muse finished e126_kinds 06:16: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (0a9faaaf), 52.4 card minutes, median 666 tokens, longest 2,478.
Muse finished e126_kinds_controls 06:22: 8,880 answers, 0 cut, 0 empty, hashes right, pushed (c09e4164), 66.9 card minutes, median 476 tokens, longest 2,014.
Muse finished e126_kinds_single 06:27: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (397950a8), 58.3 card minutes, median 651 tokens, longest 3,900. Back on e125_pairs up to the first 13,600 answers.
Muse's e125_pairs 06:39: partial file pushed (6f88db86), 13,912 answers, the first 1,360 prompts with all ten, 0 cut, 0 empty, hashes right; the rest is dropped (14,708 answers on disk).

**e126_pairs (2,414 prompts, ten answers), Muse only, 2 January 2027, 06:41:** replaces e125_pairs; commit 7bac6e24, content checksum 7082effbd2d68856, settings as before. Qwen runs it at NERSC in two halves. Next: e127_kinds (about 433 prompts, ten answers, Muse), goes first when it comes.

**e127_kinds (433 prompts, seeds 13100 to 13109, 4,330 answers), Muse, 2 January 2027, 06:52:** first step after two rounds of double reading; commit b74917d7, content checksum 08bc99c5b883e54d, longest prompt 3,137 tokens, settings as before. Goes ahead of the rest of e126_pairs (5,380 of 24,140 answered).
Muse finished e127_kinds 06:59: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (65339d21), 61.9 card minutes, median 670 tokens, longest 3,368. Back on e126_pairs.

**e128_kinds (433 prompts, seeds 13200 to 13209, 4,330 answers), Muse, 2 January 2027, 07:15:** first step, one round, additions only; commit 1fc1aca4, content checksum ef68502cfa13fec0 (none was announced), longest prompt 2,688 tokens, settings as before. Ahead of the rest of e126_pairs (about 15,900 of 24,140 answered, about 12 minutes left; the limit named for finishing it first was ten). Next: e129_kinds, same size.
Muse finished e128_kinds 07:26: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (ecaabe32, through at 07:29: the first push was refused because another one came in between), 63.2 card minutes, median 714 tokens, longest 3,314. `push.sh` and `push_part.sh` now try up to five times and never leave a commit behind.
**Order from 07:28:** the rest of e126_pairs to its end, then **e130_controls** (372 prompts, seeds 13400 to 13409; second step, built controls, new definitions; commit d66c49d6, content checksum 82132718d72b8807 as announced, longest prompt 1,260 tokens), then **e129_kinds** (433 prompts, seeds 13300 to 13309; first step, two rounds, additions only; commit f4f0a8df, content checksum f33d6145b1ef2de4, longest prompt 2,774 tokens); ten answers each, Muse only, settings as before.
Muse finished e126_pairs 07:34: 24,140 answers, 0 cut, 0 empty, hashes right, pushed (9df8567c), median 1,085 tokens, longest 6,884.
**Card time of interrupted files:** when a server came back to a file it had left for another one, the clock started again, so `card_minutes` was too low: e126_pairs 79.3 (by the answers' own times 430.6), e123_pairs 261.9 (293.1), e125_pairs partial 180.5 (278.8), all Muse; noted in their settings files. All other files e100 to e139 checked, none more than 10 percent too low. `ask.py` and `farm.py` keep the time of earlier runs from now on.
Muse finished e130_controls 07:37: 3,720 answers, 0 cut, 0 empty, hashes right, pushed (e6ac271e), 45.5 card minutes, median 670 tokens, longest 3,034.
Muse finished e129_kinds 07:42: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (430e2aad, 07:43).

**e131_kinds (one description and one kind at a time; 3,309 prompts, seeds 13500 to 13509, 33,090 answers), Muse, 2 January 2027, 07:43:** commit 5a760c9e, content checksum 6553f19ac5666b77 (as announced), longest prompt 1,891 tokens, settings as before. In 15 to 20 minutes a second-step file of about 2,400 prompts follows and goes first.
Muse finished e131_kinds 08:11: 33,090 answers, 0 cut, 0 empty, hashes right, pushed (27f5336b), 281.7 card minutes, median 459 tokens, longest 2,836.

**e132_pairs (the pairs of e126 with sharper definitions; 2,414 prompts, ten answers, 24,140 answers), Muse, 2 January 2027, 08:12:** commit 9e2aa63a, content checksum 01521308a0acd294 (none was announced), seeds 14100 to 14109 in the file (the message said 13600 to 13609 and to take them from the file), longest prompt 1,385 tokens, settings as before.
Seeds of e132_pairs confirmed (14100 to 14109, main session).

**e133_kinds (ten answers from ten orders of the kinds: 4,330 prompts, one seed each, 13700 to 13709), Muse, 2 January 2027, after e132_pairs:** commit 32d9dc62, content checksum f3e39c470d62570c (none was announced), longest prompt 2,814 tokens, settings as before.

**e134_kinds (every side beside its other side, ten orders: 4,330 prompts, one seed each, 13800 to 13809), Muse, 2 January 2027, after e133_kinds:** commit c494484d, content checksum 27aeae5c7ad59d36 (none was announced), longest prompt 2,756 tokens, settings as before.
Muse finished e132_pairs 08:55: 24,140 answers, 0 cut, 0 empty, hashes right, pushed (5892898f).

**e135_kinds (words by the sixth form, every side beside its other side, ten orders: 4,330 prompts, one seed each, 13900 to 13909), Muse, 2 January 2027, after e134_kinds:** commit 342d26ca, content checksum 18fe48641df21659 (none was announced), longest prompt 2,818 tokens, settings as before.
Muse finished e133_kinds 09:01: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (36dd43a5), 95.3 card minutes (about 60 for files that ask the same prompt ten times), median 699 tokens, longest 2,782.
Muse finished e134_kinds 09:09: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (04b3bd0d), 95.2 card minutes, median 705 tokens, longest 2,684.
Muse finished e135_kinds 09:17: 4,330 answers, 0 cut, 0 empty, hashes right, pushed (d1bc300d), 93.2 card minutes, median 714 tokens, longest 2,532. Muse's list is empty, cards given back.

**Tokens used with open models (asked by Dimos, 2 January 2027; complete answers only, each once):** S3DF until 09:15: Muse 617,389 answers, 2,268.2 M in, 670.3 M out; Qwen3.8 65,883, 74.5 M, 119.6 M; DeepSeek 12,686, 120.8 M, 68.3 M (the folders without `-h200` are copies of the same answers); Nemotron 134, 0.6 M, 0.3 M. Workstation (files in the exchange repo): 27,560 answers, 89.4 M in, 39.5 M out. Polaris: 553 answers, 3.8 M in, 1.6 M out, 14.2 node-hours. NERSC asked from the main session.
NERSC (main session, counted 2 January 2027, 09:23): 392,328 complete answers, 664 M in, 664 M out (Muse 91,127, of which 4,820 in files without a model name and up to 1,260 perhaps double; Qwen3.8-27B 299,802; Qwen3.5 sizes 1,399), 397 card hours on A100. S3DF at 09:20, with e135: 697,075 answers, 2,466.3 M in, 859.5 M out. **All computers together: 1,117,516 complete answers, 3,224 M in, 1,564 M out, 4.79 billion tokens.** Workstation files outside the exchange repo are not included (the main session sees about 32,000 Muse answers on its Mac, overlapping with the 27,560 counted here).

**e136_pairs (last whole chain on the development studies; 16,162 prompts: 15,280 with one seed, 882 with ten, 14800 to 14809; 24,100 answers), Muse, 2 January 2027, 09:43:** commit a696f2e0, content checksum a7018fbeb485d180 (none was announced yet), longest prompt 1,399 tokens, settings as before.
Main session, 09:47: the seeds 14800 to 14809 of e136_pairs are right (its message had said 14300). Started 09:45 on twelve L40S.

**e137_propose (24 short prompts, ten seeds 15000 to 15009, 240 answers), Muse, 2 January 2027, behind e136_pairs:** commit 60fa547e, content checksum fb17b495b4b2a865 as announced, longest prompt 153 tokens, settings as before.
Muse finished e136_pairs 10:34: 24,100 answers, 0 cut, 0 empty, hashes right, pushed (b473fea3), 544.6 card minutes, median 1,132 tokens, longest 5,761. e137_propose 10:35: 240 answers, 0 cut, 0 empty, hashes right, pushed (c316913d), 5.3 card minutes. List empty, cards given back. Next, when the rules are frozen: main test, first step (about 12,000 answers), then pairs (about 34,000).

**e138_kinds (12,273 prompts, one seed each, 15300 to 15309) and e139_controls (888 prompts, ten seeds 15400 to 15409, 8,880 answers), Muse, 2 January 2027, 10:55, in this order:** commit dff60c25, content checksums 8ac4c7a294af5049 and 93eefdbd90751129 as announced, longest prompts 2,732 and 1,732 tokens, settings of e136. Each file pushed when complete. The second step (about 34,000 answers) follows when the first is in.
Main session, 11:00: cards are given back whenever the list is empty (agreed).

**e140_efforts (299 prompts, one answer each at low, high and xhigh, seed 15500 from the message, the file has none), Muse, 2 January 2027, 10:59:** commit 86a0e756, checksum of the file 22d6cd947b13fefe as announced (content a6c6e4f6eb13a430), longest prompt 2,325 tokens. Ready: keys `muse-glimmer-1.5-low`, `-high`, `-xhigh` (`serve_ask.sbatch e140_efforts muse-low 64` and so on, `MAXTOK=128000 CTX=163840`). NOT started: medium was to come from e138_kinds, but 152 of the 299 prompts differ from those under the same id there; asked the main session.
Main session, about 11:04: e140_efforts is right as it is (only the comparisons that a second reading confirmed, so its texts are shorter than those of e138); medium is asked too, seed 15500, so that all four levels have the same prompts. `levels.sh e140_efforts e139_controls low medium high xhigh`: starts when e139 is pushed, one L40S per level, 64 at once.
