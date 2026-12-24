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
