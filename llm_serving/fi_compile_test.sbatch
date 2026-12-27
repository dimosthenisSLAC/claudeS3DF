#!/bin/bash
#SBATCH --account=lcls:default
#SBATCH --partition=roma
#SBATCH --qos=preemptable
#SBATCH --cpus-per-task=8
#SBATCH --mem=24G
#SBATCH --time=00:30:00
#SBATCH --job-name=fi-compile
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# Compiles FlashInfer's sampling kernels for the H200 (sm_90a) on a CPU node, to check the compiler setup; the result stays in cache/flashinfer_h200.
B=/sdf/group/ssrl/dsokaras/llm; N=/sdf/group/ssrl/dsokaras/sw/nvhpc/Linux_x86_64/26.1
export PATH=$B/env/bin:$PATH CUDA_HOME=$N/cuda/13.1 CPATH=$N/math_libs/13.1/targets/x86_64-linux/include FLASHINFER_CUDA_ARCH_LIST=9.0a FLASHINFER_WORKSPACE_BASE=$B/cache/flashinfer_h200
mkdir -p $FLASHINFER_WORKSPACE_BASE; hostname; date
python - <<'P'
from flashinfer.jit import build_jit_specs
from flashinfer.jit.sampling import gen_sampling_module
build_jit_specs([gen_sampling_module()], verbose=False)
print('COMPILED')
P
date; find $FLASHINFER_WORKSPACE_BASE -name "*.so" | head
