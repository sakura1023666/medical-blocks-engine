#!/usr/bin/env bash
# Resume from clinical_gate with VIF/cor OFF → keep Model2-sig VOCs for BKMR
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_bkmr_r4c"
CKPT="${STUDY}/checkpoints/_shared/main"
cd "$ROOT"
mkdir -p "$LOGDIR"

echo "[1] shared after parent_sum → clinical_gate…" | tee "${LOGDIR}/feiler_${STAMP}_driver.log"
# --from X = 恢复 X 检查点并从下一块开始；要重跑 gate 须 --from 上一步
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --shared-only --no-skip \
  --from environment_parent_sum \
  > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1

# If BKMR skipped or empty fit, run fast TEST BKMR
need_fast=0
if [[ ! -f "${CKPT}/step15_bkmr_fit.rds" ]]; then
  need_fast=1
else
  Rscript --vanilla /tmp/check_bkmr_fit_ok.R || need_fast=1
fi

if [[ "$need_fast" == "1" ]]; then
  echo "[2] fast BKMR" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
  Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1
  # continue shared after bkmr_fit
  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --shared-only --no-skip \
    --from bkmr_analysis \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true
fi

echo "[3] workers" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers.log" 2>&1

echo "[4] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1

echo "[5] export" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1 || true

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
tail -30 "${LOGDIR}/feiler_${STAMP}_fig1.log"
