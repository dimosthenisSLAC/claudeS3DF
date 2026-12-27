#!/bin/bash
#SBATCH --account=lcls:default
#SBATCH --partition=roma
#SBATCH --qos=preemptable
#SBATCH --requeue
#SBATCH --open-mode=append
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --time=1-00:00:00
#SBATCH --job-name=get-model
#SBATCH --output=/sdf/group/ssrl/dsokaras/llm/logs/%x-%j.out
# sbatch get_model.sbatch <repo> <revision> <folder>: download from Hugging Face, then compare every file with the published checksum. A stopped job goes on where it was.
# roma: its nodes reach huggingface.co; milano, torino, ada and ampere do not (tried 26 December 2026).
set -eu; REPO=$1 REV=$2 DST=$3; B=/sdf/group/ssrl/dsokaras/llm
T=$(mktemp -d "${TMPDIR:-/tmp}/get.XXXXXX"); trap 'rm -rf "$T"' EXIT
export PATH=$B/env/bin:$PATH HF_HOME=$T HF_HUB_DISABLE_TELEMETRY=1 HF_HUB_DISABLE_PROGRESS_BARS=1
hostname; date; curl -s -o /dev/null -m 20 --retry 3 https://huggingface.co || { echo "no way to huggingface.co from here"; exit 1; }; mkdir -p "$DST"
for k in 1 2 3 4 5; do hf download "$REPO" --revision "$REV" --local-dir "$DST" --max-workers 8 && break; [ $k -lt 5 ] || exit 1; sleep 60; done
date; du -sh "$DST"
python - "$REPO" "$REV" "$DST" <<'P'
import concurrent.futures as c, hashlib, os, sys
from huggingface_hub import HfApi
repo, rev, dst = sys.argv[1:]
S = HfApi().model_info(repo, revision=rev, files_metadata=True).siblings
def ok(s):
    p = os.path.join(dst, s.rfilename)
    if not os.path.exists(p) or os.path.getsize(p) != s.size: return s.rfilename, False
    if s.lfs: h, want = hashlib.sha256(), s.lfs.sha256
    else: h, want = hashlib.sha1(b'blob %d\0' % s.size), s.blob_id
    with open(p, 'rb') as f:
        while b := f.read(1 << 24): h.update(b)
    return s.rfilename, h.hexdigest() == want
with c.ThreadPoolExecutor(8) as p: R = list(p.map(ok, S))
bad = [n for n, o in R if not o]; print('files', len(R), 'checksum right', len(R) - len(bad), 'wrong', bad)
if bad: sys.exit(1)
open(os.path.join(dst, 'CHECKED'), 'w').write(f'{repo} {rev}\n')
P
date
