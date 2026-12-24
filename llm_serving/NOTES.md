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

**Llama 4 Scout:** gated by Meta (form and licence), about 55 to 60 GB in 4 bits by estimate, so two cards. Not downloaded; Dimos decides.
