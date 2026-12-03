#!/usr/bin/env bash
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_m2sig"
cd "$ROOT"

echo "[3] workers+tail" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers_tail.log" 2>&1 || true

echo "[4] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true

echo "[5] export" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1 || true

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
grep -A20 "Overall rows\|Exposure" "${LOGDIR}/feiler_${STAMP}_fig1.log" | head -30 || true
