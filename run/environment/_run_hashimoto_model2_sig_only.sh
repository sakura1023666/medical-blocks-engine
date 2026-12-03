#!/usr/bin/env bash
# TEST: 0.55 mild + Model2 显著才入模；从 clinical_gate 起重跑到导出
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_m2sig"
CKPT="${STUDY}/checkpoints/_shared/main"
cd "$ROOT"
mkdir -p "$LOGDIR"

# 清 gate 及之后
rm -f "${CKPT}"/environment_voc_clinical_gate.rds \
  "${CKPT}"/remove_outliers.rds \
  "${CKPT}"/bkmr_fit.rds \
  "${CKPT}"/bkmr_analysis.rds \
  "${CKPT}"/environment_characteristics.rds \
  "${CKPT}"/voc_correlation.rds \
  "${CKPT}"/qgcomp_environment.rds \
  "${CKPT}"/step13_*.rds "${CKPT}"/step14_*.rds "${CKPT}"/step15_*.rds \
  "${CKPT}"/step16_*.rds "${CKPT}"/step17_*.rds "${CKPT}"/step18_*.rds \
  "${CKPT}"/qgcomp_boot_feiler_fig2.rds 2>/dev/null || true

echo "[1] shared from after parent_sum → clinical_gate…" | tee "${LOGDIR}/feiler_${STAMP}_driver.log"
# --from X = 从 X 之后续跑，故用 parent_sum 以重跑 clinical_gate
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --shared-only --no-skip --from environment_parent_sum \
  > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

# 若 BKMR 因 min/慢挂住，用快拟合兜底
if [[ ! -f "${CKPT}/bkmr_fit.rds" ]]; then
  echo "[1b] fast BKMR fallback" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
  Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
    > "${LOGDIR}/feiler_${STAMP}_bkmr_fast.log" 2>&1 || true
  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --shared-only --no-skip --from bkmr_fit \
    > "${LOGDIR}/feiler_${STAMP}_shared_from_bkmr.log" 2>&1 || true
fi

echo "[2] inject glm vocs" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript --vanilla <<'EOF'
`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
for (nm in c("bkmr_analysis.rds","bkmr_fit.rds","remove_outliers.rds",
             "environment_voc_clinical_gate.rds",
             "step13_environment_voc_clinical_gate.rds","step14_remove_outliers.rds",
             "step15_bkmr_fit.rds","step16_bkmr_analysis.rds")) {
  p <- file.path(ck, nm)
  if (!file.exists(p)) next
  o <- readRDS(p)
  g <- unique(as.character(o$ctx$results$select_vocs %||% o$ctx$results$select_vocs_clinical_gate %||% character(0)))
  g <- g[nzchar(g)]
  if (!length(g)) next
  o$ctx$results$select_vocs_glm <- g
  o$ctx$results$select_vocs_final <- g
  saveRDS(o, p)
  cat("patched", nm, "->", paste(g, collapse=","), "\n")
}
EOF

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
grep -E "Model2 显著|通过:|终裁|OR>1" "${LOGDIR}/feiler_${STAMP}_shared.log" | tail -40 || true
grep -A20 "Overall rows\|Exposure" "${LOGDIR}/feiler_${STAMP}_fig1.log" | head -30 || true
