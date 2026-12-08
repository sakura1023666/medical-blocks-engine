#!/usr/bin/env bash
# n=1183（toxin_heavy 0.60）按成功标准重导 Results_Summary，并同步 KEEP。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
UNIT_MNT="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026"
LIVE_RS="${UNIT_MNT}/Results_Summary"
KEEP_RS="${UNIT_MNT}/KEEP_n1000_toxin_heavy_0p60/Results_Summary"
LOGDIR="${STUDY_MNT}/reports"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
unset HASHIMOTO_SIDE_CKPT HASHIMOTO_SIDE_RS || true
cd "$ROOT"
mkdir -p "$LOGDIR" "$KEEP_RS"

run_r () {
  local src="$1" log="$2"
  echo "[run] $(basename "$src") $(date -Is)" | tee -a "${LOGDIR}/feiler_n1183_delivery.log"
  "$RS" --vanilla -e "Sys.setenv(MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final', HASHIMOTO_SKIP_STRATUM_BKMR='1'); source('${src}')" \
    > "$log" 2>&1
}

echo "[n1183] start $(date -Is)" | tee "${LOGDIR}/feiler_n1183_delivery.log"

"$RS" --vanilla -e '
`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "G:/02block_result/68_Hashimoto'\''s Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
ro <- readRDS(file.path(ck,"remove_outliers.rds"))$ctx
d <- ro$data$imputed %||% ro$data$cleaned
n <- nrow(d); voc <- paste(ro$results$select_vocs, collapse=",")
qg <- readRDS(file.path(ck,"qgcomp_boot_feiler_fig2.rds"))
ba <- readRDS(file.path(ck,"bkmr_analysis.rds"))$ctx
hi <- as.data.frame(ba$results$risks_overall); hi <- hi[which.max(hi$quantile),]
lo95 <- hi$est - 1.96*hi$sd
cat(sprintf("precheck n=%d voc=%s n_qg=%s n_bkmr=%d psi=%.4f BKMR_lo95=%.4f\n",
            n, voc, as.character(qg$n), length(ba$results$bkmr_y),
            as.numeric(qg$fit$psi)[1], lo95))
stopifnot(n == 1183L, as.integer(qg$n) == 1183L, length(ba$results$bkmr_y) == 1183L,
          as.numeric(qg$fit$psi)[1] > 0, lo95 > 0)
' | tee -a "${LOGDIR}/feiler_n1183_delivery.log"

# fig1/fig2 已可用；仍重跑保证与 export wipe 后一致
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig1_feiler.R" \
  "${LOGDIR}/feiler_n1183_fig1.log"
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R" \
  "${LOGDIR}/feiler_n1183_fig2.log"
run_r "E:/01block/01Block-new-Final/run/environment/export_hashimoto_feiler2026_full_checklist.R" \
  "${LOGDIR}/feiler_n1183_export.log"
run_r "E:/01block/01Block-new-Final/run/environment/redraw_hashimoto_fig_s1_feiler_style.R" \
  "${LOGDIR}/feiler_n1183_s1.log" || true
run_r "E:/01block/01Block-new-Final/run/environment/curate_hashimoto_feiler2026_delivery.R" \
  "${LOGDIR}/feiler_n1183_curate.log"

mkdir -p "$KEEP_RS"
rsync -a --delete "$LIVE_RS"/ "$KEEP_RS"/

"$RS" --vanilla -e '
`%||%` <- function(a,b) if (is.null(a)) b else a
rs <- "G:/02block_result/68_Hashimoto'\''s Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026/Results_Summary"
ck <- "G:/02block_result/68_Hashimoto'\''s Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
pdfs <- list.files(file.path(rs,"Figures/pdf"), pattern="\\.pdf$")
tabs <- list.files(file.path(rs,"Tables"), pattern="\\.xlsx$")
need_pdf <- c(
  "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf",
  "Figure 2. qgcomp mixture and Hashimoto.pdf",
  "Figure 3. BKMR overall mixture and Hashimoto.pdf",
  "Figure S1. Participant flowchart.pdf",
  "Figure S2. Correlation among environmental toxicants.pdf"
)
need_tab <- c(
  "Table 1. Baseline characteristics of participants by Hashimoto.xlsx",
  "Table S2. Individual toxicant associations with Hashimoto.xlsx",
  "Table S5. qgcomp mixture associations with Hashimoto.xlsx",
  "Table S6. BKMR posterior inclusion probabilities.xlsx"
)
md_dir <- file.path(rs,"Figures/image_information")
mds <- list.files(md_dir, pattern="Figure (1|2|3|S1|S2)\\.", full.names=TRUE)
txt <- paste(vapply(mds, function(f) paste(readLines(f, warn=FALSE), collapse="\n"), ""), collapse="\n")
bad_old <- grepl("n=676|URXUAC|URXUAS5", txt)
has_1183 <- grepl("1,183|1183", txt)
qg <- readRDS(file.path(ck,"qgcomp_boot_feiler_fig2.rds"))
ba <- readRDS(file.path(ck,"bkmr_analysis.rds"))$ctx
hi <- as.data.frame(ba$results$risks_overall); hi <- hi[which.max(hi$quantile),]
lo95 <- hi$est - 1.96*hi$sd
miss_pdf <- setdiff(need_pdf, pdfs)
miss_tab <- setdiff(need_tab, tabs)
cat(sprintf("pdf=%d tab=%d miss_pdf=%s miss_tab=%s\n",
            length(pdfs), length(tabs), paste(miss_pdf,collapse=";"), paste(miss_tab,collapse=";")))
cat(sprintf("md_has_1183=%s bad_old_token=%s\n", has_1183, bad_old))
cat(sprintf("qgcomp psi=%.4f BKMR lo95=%.4f\n", as.numeric(qg$fit$psi)[1], lo95))
ok <- !length(miss_pdf) && !length(miss_tab) && isTRUE(has_1183) && !isTRUE(bad_old) &&
  as.numeric(qg$fit$psi)[1] > 0 && lo95 > 0
cat(if (ok) "ASSERT_PASS n1183 delivery\n" else "ASSERT_FAIL n1183 delivery\n")
writeLines(c(
  sprintf("pdf=%d tab=%d", length(pdfs), length(tabs)),
  sprintf("miss_pdf=%s", paste(miss_pdf, collapse=";")),
  sprintf("miss_tab=%s", paste(miss_tab, collapse=";")),
  sprintf("md_has_1183=%s bad_old=%s", has_1183, bad_old),
  if (ok) "ASSERT_PASS" else "ASSERT_FAIL"
), "G:/02block_result/68_Hashimoto'\''s Thyroiditis/environment_v2_42248383/reports/feiler_n1183_assert.txt")
quit(status = if (ok) 0 else 1)
' | tee -a "${LOGDIR}/feiler_n1183_delivery.log"

echo "[n1183] SUCCESS $(date -Is)" | tee -a "${LOGDIR}/feiler_n1183_delivery.log"
echo "LIVE=$LIVE_RS"
echo "KEEP=$KEEP_RS"
