#!/bin/bash
#SBATCH --account=ssrl:isaac
#SBATCH --partition=ada
#SBATCH --qos=preemptable
#SBATCH --exclude=sdfada008
#SBATCH --requeue
#SBATCH --open-mode=append
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# The load test of test_qwen.sbatch on L40S (results in a folder of their own; the speed is that of L40S, not of the comparison): sbatch --gres=gpu:<n> ... test_qwen_l40s.sbatch <size> ...
export OUT=/sdf/group/ssrl/dsokaras/llm/runs_test/qwen3.5_l40s
B=/sdf/group/ssrl/dsokaras/llm; DRV=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader | head -1 | cut -d. -f1); [ "$DRV" -ge 580 ] || { echo "driver $DRV is too old"; exit 1; }
[ "$DRV" -lt 595 ] && export LD_LIBRARY_PATH=$B/compat/cuda-compat      # as in serve_ask.sbatch
export CUDA_HOME=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1/cuda/13.1
exec bash $HOME/claudeS3DF/llm_serving/test_qwen.sbatch "$@"
