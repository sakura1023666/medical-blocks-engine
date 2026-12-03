#!/usr/bin/env bash
# TEST_ONLY: resume mild 0.55 after shared BKMR — inject gate VOC, workers, Fig1, export
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_risk_mild"
CKPT="${STUDY}/checkpoints/_shared/main"
cd "$ROOT"

cat > /tmp/inject_gate_glm.R << 'EOF'
`%||%` <- function(a, b) if (is.null(a)) b else a
ck <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
nms <- c(
  "bkmr_analysis.rds", "bkmr_fit.rds", "remove_outliers.rds",
  "environment_voc_clinical_gate.rds",
  "step13_environment_voc_clinical_gate.rds", "step14_remove_outliers.rds",
  "step15_bkmr_fit.rds", "step16_bkmr_analysis.rds"
)
for (nm in nms) {
  p <- file.path(ck, nm)
  if (!file.exists(p)) next
  o <- readRDS(p)
  g <- unique(as.character(
    o$ctx$results$select_vocs_clinical_gate %||%
      o$ctx$results$select_vocs %||% character(0)
  ))
  g <- g[nzchar(g)]
  if (!length(g)) next
  o$ctx$results$select_vocs_glm <- g
  o$ctx$results$select_vocs_final <- g
  saveRDS(o, p)
  cat("patched", nm, "->", paste(g, collapse = ","), "\n")
}
EOF

echo "[2] inject clinical_gate -> select_vocs_glm" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript --vanilla /tmp/inject_gate_glm.R | tee -a "${LOGDIR}/feiler_${STAMP}_shared.log"

echo "[3] workers+tail" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers_tail.log" 2>&1

echo "[4] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true

echo "[5] export" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
echo "=== Fig1 ==="
grep -A20 "Overall rows\|Exposure" "${LOGDIR}/feiler_${STAMP}_fig1.log" | head -25 || true
echo "=== manifest ==="
MAN="${STUDY}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/Feiler2026_full_checklist_manifest.csv"
if [[ -f "$MAN" ]]; then
  awk -F, 'NR==1{next} {c[$NF]++} END{for (k in c) print k, c[k]}' "$MAN"
fi
