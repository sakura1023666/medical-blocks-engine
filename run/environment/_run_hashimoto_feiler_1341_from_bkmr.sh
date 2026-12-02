#!/usr/bin/env bash
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOG="${STUDY}/reports"
cd "$ROOT"

echo "[0] fast BKMR" | tee "${LOG}/feiler_full_1341_driver_20261202.log"
Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
  > "${LOG}/feiler_full_1341_bkmr_fast_20261202.log" 2>&1

echo "[1] shared from bkmr_fit" | tee -a "${LOG}/feiler_full_1341_driver_20261202.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --shared-only --no-skip --from bkmr_fit \
  > "${LOG}/feiler_full_1341_shared_20261202.log" 2>&1

echo "[2] workers+tail" | tee -a "${LOG}/feiler_full_1341_driver_20261202.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOG}/feiler_full_1341_workers_tail_20261202.log" 2>&1

echo "[3] Fig1" | tee -a "${LOG}/feiler_full_1341_driver_20261202.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOG}/feiler_full_1341_fig1_20261202.log" 2>&1 || true

echo "[4] Feiler full export" | tee -a "${LOG}/feiler_full_1341_driver_20261202.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOG}/feiler_full_1341_export_20261202.log" 2>&1

echo DONE | tee -a "${LOG}/feiler_full_1341_driver_20261202.log"
ls "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Figures/pdf" | sort || true
ls "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Tables" | sort || true
test -f "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv" && \
  cat "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv"
