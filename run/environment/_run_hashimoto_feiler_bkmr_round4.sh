#!/usr/bin/env bash
# TEST_ONLY BKMR round4: base×keep_frac=0.40, log2 Model2 全显著入模, ≥3 VOC 跑 BKMR
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_bkmr_r4"
CKPT="${STUDY}/checkpoints/_shared/main"
cd "$ROOT"
mkdir -p "$LOGDIR"

echo "[0] clear shared checkpoints" | tee "${LOGDIR}/feiler_${STAMP}_driver.log"
rm -f "${CKPT}"/*.rds

echo "[1] shared full" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --shared-only --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1

echo "[2] fast BKMR if needed" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
# 若 shared 卡在慢 BKMR / 失败，用 TEST 快测补 step15
if [[ ! -f "${CKPT}/step15_bkmr_fit.rds" ]] && [[ -f "${CKPT}/step14_remove_outliers.rds" ]]; then
  Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true
fi

echo "[3] workers" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers.log" 2>&1

echo "[4] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true

echo "[5] export checklist" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1 || true

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
grep -E "Model2 显著|select_vocs|VOC pool|m2_sig|Exposure|KEEP|URX" \
  "${LOGDIR}/feiler_${STAMP}_shared.log" "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>/dev/null | tail -60 || true
