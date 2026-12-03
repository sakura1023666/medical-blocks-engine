#!/usr/bin/env bash
# Continue after shared: workers (clinical_gate VOC) + Fig1 + Feiler export
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_risk_only"
cd "$ROOT"

echo "[3b] workers+tail" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" \
  --workers auto \
  --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers_tail.log" 2>&1

echo "[4] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true

echo "[5] export" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
ls "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Figures/pdf" | sort | head -40 || true
if [[ -f "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv" ]]; then
  cat "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv"
fi
