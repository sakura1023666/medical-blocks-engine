#!/usr/bin/env bash
# n=696 独立收口：不碰正在跑的 n=1099 主检查点。
# BKMR 10000 写到 side ckpt；overall 危险向阳性后才整理 KEEP/Results_Summary。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
SIDE_MNT="${STUDY_MNT}/checkpoints/_side_n696/main"
SIDE_WIN="${STUDY_WIN}/checkpoints/_side_n696/main"
ARCH_MNT="${STUDY_MNT}/checkpoints/_archive_n696_detect25/main_toxin35"
KEEP_MNT="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_n696_detect25_toxin35_20261207_1404/Results_Summary"
KEEP_WIN="${STUDY_WIN}/by_unit/Hashimoto_Env_Feiler2026/KEEP_n696_detect25_toxin35_20261207_1404/Results_Summary"
LOGDIR="${STUDY_MNT}/reports"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
cd "$ROOT"
mkdir -p "$SIDE_MNT" "$LOGDIR" "$KEEP_MNT"

if [[ ! -f "${SIDE_MNT}/remove_outliers.rds" ]]; then
  cp -a "${ARCH_MNT}/." "${SIDE_MNT}/"
fi
# qgcomp 在 KEEP 检查点里，归档主目录可能没有
QG_KEEP="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_n696_detect25_toxin35_20261207_1404/checkpoints/qgcomp_boot_feiler_fig2.rds"
if [[ -f "$QG_KEEP" && ! -f "${SIDE_MNT}/qgcomp_boot_feiler_fig2.rds" ]]; then
  cp -a "$QG_KEEP" "${SIDE_MNT}/"
fi

echo "[n696] BKMR start $(date -Is)" | tee "${LOGDIR}/feiler_n696_finish.log"
# WSL 前缀环境变量进不了 Windows Rscript；在 R 进程内 setenv 再 source。
"$RS" --vanilla -e "Sys.setenv(HASHIMOTO_SIDE_CKPT=\"${SIDE_WIN}\", HASHIMOTO_BKMR_ITER='10000', HASHIMOTO_BKMR_VARSEL='TRUE', MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final'); source('E:/01block/01Block-new-Final/run/environment/_fit_hashimoto_bkmr_test_fast.R')" \
  > "${LOGDIR}/feiler_n696_bkmr.log" 2>&1

echo "[n696] bkmr_analysis $(date -Is)" | tee -a "${LOGDIR}/feiler_n696_finish.log"
"$RS" --vanilla - <<RS | tee -a "${LOGDIR}/feiler_n696_finish.log"
\`%||%\` <- function(a, b) if (is.null(a)) b else a
ck <- "${SIDE_WIN}"
root <- "E:/01block/01Block-new-Final"
source(file.path(root, "R/utils.R"))
source(file.path(root, "Blocks/35_environment/bkmr/02block_bkmr_analysis.R"))
obj <- readRDS(file.path(ck, "bkmr_fit.rds"))
ctx <- obj$ctx
side_out <- file.path(dirname(ck), "bkmr_work")
ctx$output_dir <- side_out
ctx$output_dir_tables <- file.path(side_out, "Tables")
dir.create(ctx$output_dir_tables, recursive = TRUE, showWarnings = FALSE)
ctx <- block_bkmr_analysis(ctx)
out <- obj
out$ctx <- ctx
out$step <- "bkmr_analysis"
out$block <- "bkmr_analysis"
saveRDS(out, file.path(ck, "bkmr_analysis.rds"))
saveRDS(out, file.path(ck, "step16_bkmr_analysis.rds"))
ro <- ctx$results$risks_overall
if (is.null(ro)) quit(status = 2)
df <- as.data.frame(ro)
hi <- df[which.max(df$quantile), , drop = FALSE]
lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
pos <- is.finite(lo95) && lo95 > 0 && as.numeric(hi$est) > 0
cat(sprintf("BKMR q=%.2f est=%.4f lo95=%.4f POS=%s\n", hi$quantile, hi$est, lo95, pos))
quit(status = if (pos) 0 else 1)
RS
bk_rc=$?
if [[ "$bk_rc" != "0" ]]; then
  echo "ASSERT_FAIL n696 BKMR not risk-positive — skip summary" | tee "${LOGDIR}/feiler_n696_assert.txt"
  exit 1
fi

echo "[n696] curate Results_Summary $(date -Is)" | tee -a "${LOGDIR}/feiler_n696_finish.log"
run_side () {
  local src="$1" log="$2"
  "$RS" --vanilla -e "Sys.setenv(HASHIMOTO_SIDE_CKPT=\"${SIDE_WIN}\", HASHIMOTO_SIDE_RS=\"${KEEP_WIN}\", MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final'); source('${src}')" \
    > "$log" 2>&1
}
run_side "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig1_feiler.R" "${LOGDIR}/feiler_n696_fig1.log"
run_side "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R" "${LOGDIR}/feiler_n696_fig2.log"
run_side "E:/01block/01Block-new-Final/run/environment/export_hashimoto_feiler2026_full_checklist.R" "${LOGDIR}/feiler_n696_export.log"
run_side "E:/01block/01Block-new-Final/run/environment/curate_hashimoto_feiler2026_delivery.R" "${LOGDIR}/feiler_n696_curate.log"
run_side "E:/01block/01Block-new-Final/run/environment/redraw_hashimoto_fig_s1_feiler_style.R" "${LOGDIR}/feiler_n696_s1.log" || true

"$RS" --vanilla - <<RS | tee "${LOGDIR}/feiler_n696_assert.txt"
\`%||%\` <- function(a, b) if (is.null(a)) b else a
ck <- "${SIDE_WIN}"
rs <- "${KEEP_WIN}"
d <- readRDS(file.path(ck, "remove_outliers.rds"))$ctx
dat <- d$data$imputed %||% d$data$cleaned
n <- nrow(dat)
qg <- readRDS(file.path(ck, "qgcomp_boot_feiler_fig2.rds"))
psi <- as.numeric(qg$fit$psi)[1]
ci <- as.numeric(qg$fit$ci)
ba <- readRDS(file.path(ck, "bkmr_analysis.rds"))$ctx
hi <- as.data.frame(ba$results$risks_overall)
hi <- hi[which.max(hi$quantile), ]
lo95 <- hi$est - 1.96 * hi$sd
pdfs <- list.files(file.path(rs, "Figures/pdf"), pattern = "\\.pdf$")
tabs <- list.files(file.path(rs, "Tables"), pattern = "\\.xlsx$")
cat(sprintf("n=%d n_qg=%s n_bkmr=%d\n", n, as.character(qg$n), length(ba$results$bkmr_y)))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f]\n", psi, ci[1], ci[2]))
cat(sprintf("BKMR est=%.4f lo95=%.4f\n", hi$est, lo95))
cat(sprintf("pdf=%d xlsx=%d\n", length(pdfs), length(tabs)))
cat("Results_Summary=", rs, "\n")
ok <- isTRUE(n == qg$n) && isTRUE(n == length(ba$results$bkmr_y)) &&
  psi > 0 && ci[1] > 0 && lo95 > 0 && length(pdfs) >= 3 && length(tabs) >= 3
cat(if (ok) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
quit(status = if (ok) 0 else 1)
RS
echo "SUCCESS n696 summary" | tee -a "${LOGDIR}/feiler_n696_finish.log"
