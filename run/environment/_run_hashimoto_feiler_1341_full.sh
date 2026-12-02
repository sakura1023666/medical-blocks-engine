#!/usr/bin/env bash
# TEST_ONLY n=1341 Feiler full pipeline driver
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
cd "$ROOT"

FROM_BLOCK="${1:-remove_outliers}"

echo "[1/4] shared from ${FROM_BLOCK} → bkmr → …"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" \
  --shared-only \
  --no-skip \
  --from "$FROM_BLOCK" \
  > "${LOGDIR}/feiler_full_1341_shared_20261202.log" 2>&1

echo "[2/4] workers (RCS) + tail (qgcomp/subgroup/flowchart)"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" \
  --workers auto \
  --no-skip \
  > "${LOGDIR}/feiler_full_1341_workers_tail_20261202.log" 2>&1

echo "[3/4] Fig1 rebuild (individual OR forest)"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_full_1341_fig1_20261202.log" 2>&1 || true

echo "[4/4] Feiler full checklist export (Fig1-4, S1-S17, T1, S1-S7)"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_full_1341_export_20261202.log" 2>&1

echo "DONE"
ls "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Figures/pdf" | sort || true
ls "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Tables" | sort || true
if [[ -f "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv" ]]; then
  cat "${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv"
fi
