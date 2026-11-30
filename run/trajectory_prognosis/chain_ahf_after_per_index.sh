#!/usr/bin/env bash
# 主分析（per_index）跑完且 Sodium+eGFR 均 success 后，自动开跑交集≥3 第二套。
# 用法（后台）:
#   nohup bash run/trajectory_prognosis/chain_ahf_after_per_index.sh \
#     >/mnt/g/02block_result/67_AHF/logs/chain_intersect_ge3.log 2>&1 &
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
MAIN="/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177"
LOGDIR="${AHF_CHAIN_LOGDIR:-/tmp}"
mkdir -p "$LOGDIR"
POLL_SEC="${POLL_SEC:-300}"

ok_index() {
  local ix="$1"
  # 兼容 【success】前缀与 status json
  [[ -d "$MAIN/by_index/【success】${ix}" ]] && return 0
  local st="$MAIN/by_index/${ix}/_batch_status.json"
  if [[ -f "$st" ]] && grep -q '"status"[[:space:]]*:[[:space:]]*"success"' "$st" 2>/dev/null; then
    return 0
  fi
  return 1
}

echo "[$(date '+%F %T')] chain: wait main Sodium+eGFR success under $MAIN"
while true; do
  if ok_index Sodium && ok_index eGFR; then
    echo "[$(date '+%F %T')] main success detected → start intersect_ge3"
    break
  fi
  # 若主分析 batch 已死且仍无 success，继续等（worker 可能仍在跑）
  sleep "$POLL_SEC"
done

export AHF_TRAJ_COHORT=intersect_ge3
export SMOKE_NO_FEISHU=1
echo "[$(date '+%F %T')] prepare intersect_ge3"
Rscript run/trajectory_prognosis/prepare_ahf_trajectory_data.R \
  2>&1 | tee "$LOGDIR/ahf_prepare_intersect_ge3.log"

echo "[$(date '+%F %T')] batch intersect_ge3 shared+workers"
Rscript run/trajectory_prognosis/run_trajectory_prognosis_ahf_jlcm_batch.R \
  --no-skip --workers 2 \
  2>&1 | tee "$LOGDIR/ahf_batch_intersect_ge3.log"

echo "[$(date '+%F %T')] chain done"
