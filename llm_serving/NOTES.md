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
- hopper: only sdfhopper101 lists a new driver (615), `lcls:default`, preemptable. Not tried yet.
- blackwell (B200): no account. `ssrl:chemcat` is not among our accounts.
- SLURM's GPU_DRV feature is old for ada: it says 575, the nodes seen have 580. Dry run: `sbatch --test-only` says which jobs would be cancelled.
- sdfada008: a card with uncorrectable memory errors on 2026-12-23. Excluded with `-x sdfada008`.

**Software:** vLLM nightly 0.36.0rc1.dev735 (Muse 1.5 needs a build after 2026-12-21), CUDA 13.0, cuda-compat 13.2.2. Makers' NVFP4 weights run as W4A16, one card per copy. Nemotron also needs `fi_kernels` (precompiled FlashInfer), kept apart so that Muse's setup does not change.

**Speed:** Muse medium, prompts of 6,000 tokens, 96 in parallel: 18 answers per minute per L40S. Reading prompts takes a large part of it (about 3,000 tokens/s).
