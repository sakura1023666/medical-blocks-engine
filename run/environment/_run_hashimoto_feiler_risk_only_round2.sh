#!/usr/bin/env bash
# TEST_ONLY risk-only round2: OR>1 gate + keep_frac=0.4 control drop
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
mkdir -p "$LOGDIR"
cd "$ROOT"
STAMP="20261203_risk_only"

echo "[1/5] shared full (assemble → … → bkmr)" | tee "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" \
  --shared-only \
  --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1

echo "[2/5] fast BKMR refill if needed" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
  > "${LOGDIR}/feiler_${STAMP}_bkmr_fast.log" 2>&1 || true

echo "[3/5] workers + tail" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" \
  --workers auto \
  --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers_tail.log" 2>&1

echo "[4/5] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true

echo "[5/5] Feiler full export" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
# gate VOC sanity
Rscript --vanilla -e '
ck <- "/mnt/g/02block_result/68_Hashimoto'\''s Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/environment_voc_clinical_gate.rds"
if (file.exists(ck)) {
  o <- readRDS(ck)
  cat("gate passed:", paste(o$ctx$results$select_vocs_clinical_gate, collapse=", "), "\n")
  cat("n imputed:", nrow(o$ctx$data$imputed %||% o$ctx$data$cleaned), "\n")
} else cat("no gate ckpt yet\n")
' || true
