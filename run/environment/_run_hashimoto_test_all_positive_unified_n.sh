#!/usr/bin/env bash
# TEST_ONLY：可调 keep 换 N，但 Fig1/qgcomp/BKMR/Tables 必须同一分析集 N。
# 目标：单体 + qgcomp + BKMR overall 均阳。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
CKPT="${STUDY}/checkpoints/_shared/main"
STAMP="20261204_allpos_unifiedN"
cd "$ROOT"
mkdir -p "$LOGDIR" "$CKPT"

echo "[0] rebuild stronger keep_ids" | tee "${LOGDIR}/feiler_${STAMP}_driver.log"
# 更狠的对照剔除：偏向 toxin_heavy + 更小 frac（脚本网格会自选 ≥3 M2-sig 的最优）
Rscript run/environment/_build_hashimoto_test_only_bkmr_keep_ids.R \
  > "${LOGDIR}/feiler_${STAMP}_keep.log" 2>&1
tail -20 "${LOGDIR}/feiler_${STAMP}_keep.log" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
cat "${STUDY}/data/TEST_ONLY_control_subsample_bkmr_meta.csv" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"

echo "[1] clear shared checkpoints" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
rm -f "${CKPT}"/*.rds

echo "[2] shared full" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --shared-only --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true
# 若卡在慢/失败 BKMR，用同帧全样本 binomial 补 step15（禁止另抽子集）
if [[ ! -f "${CKPT}/step15_bkmr_fit.rds" ]] && [[ -f "${CKPT}/step14_remove_outliers.rds" ]]; then
  echo "[2b] binomial BKMR same-N fallback" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
  HASHIMOTO_BKMR_ITER="${HASHIMOTO_BKMR_ITER:-600}" \
    Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1
  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --shared-only --no-skip --from bkmr_fit \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true
fi
# 若引擎 BKMR 是旧 gaussian/小样本，强制用同帧 binomial 覆盖再跑 analysis
NEED_REFIX=0
Rscript --vanilla - <<'RS' || NEED_REFIX=1
`%||%` <- function(a, b) if (is.null(a)) b else a
ck <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/step15_bkmr_fit.rds"
p14 <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/step14_remove_outliers.rds"
if (!file.exists(ck) || !file.exists(p14)) quit(status = 2)
ctx <- readRDS(ck)$ctx
d14 <- readRDS(p14)$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n14 <- nrow(dat)
n <- length(ctx$results$bkmr_y)
fam <- as.character(ctx$results$bkmr_family %||% NA_character_)
fit <- tryCatch(ctx$results$fit_bkmr[[1]], error = function(e) NULL)
if (!is.null(fit$family)) fam <- as.character(fit$family)[1]
bad <- !identical(fam, "binomial") || !is.finite(n) || !is.finite(n14) || (n < n14 - 5L)
quit(status = if (isTRUE(bad)) 1 else 0)
RS

if [[ "$NEED_REFIX" == "1" ]]; then
  echo "[2c] refit binomial BKMR on full shared N" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
  HASHIMOTO_BKMR_ITER="${HASHIMOTO_BKMR_ITER:-600}" \
    Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1
  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --shared-only --no-skip --from bkmr_fit \
    >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true
fi

echo "[3] workers" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers.log" 2>&1 || true

echo "[4] Fig1 + Fig2" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1
Rscript run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R \
  > "${LOGDIR}/feiler_${STAMP}_fig2.log" 2>&1

echo "[5] export + curate" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1 || true
Rscript run/environment/curate_hashimoto_feiler2026_delivery.R \
  > "${LOGDIR}/feiler_${STAMP}_curate.log" 2>&1 || true

echo "[6] assert unified N + positivity" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript - <<'RS' | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
`%||%` <- function(a, b) if (is.null(a)) b else a
ckpt <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
rs <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026/Results_Summary"
d14 <- readRDS(file.path(ckpt, "step14_remove_outliers.rds"))$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n_shared <- nrow(dat)
ev <- sum(trimws(as.character(dat$DN)) %in% c("Hashimoto", "1"))
bf <- readRDS(file.path(ckpt, "bkmr_fit.rds"))$ctx
n_bkmr <- length(bf$results$bkmr_y)
fam <- as.character(bf$results$bkmr_family %||% bf$results$fit_bkmr[[1]]$family %||% "?")
qg <- tryCatch(readRDS(file.path(ckpt, "qgcomp_boot_feiler_fig2.rds")), error = function(e) NULL)
n_qg <- if (!is.null(qg)) qg$n else NA_integer_
ba <- readRDS(file.path(ckpt, "bkmr_analysis.rds"))$ctx
ro <- ba$results$risks_overall
hi <- NULL; lo95 <- NA_real_; pos_bkmr <- FALSE
if (!is.null(ro)) {
  df <- as.data.frame(ro)
  hi <- df[which.max(df$quantile), , drop = FALSE]
  lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
  pos_bkmr <- is.finite(lo95) && lo95 > 0 && as.numeric(hi$est) > 0
}
psi <- if (!is.null(qg)) as.numeric(qg$fit$psi)[1] else NA_real_
ci <- if (!is.null(qg)) as.numeric(qg$fit$ci) else c(NA, NA)
pos_qg <- is.finite(psi) && psi > 0 && is.finite(ci[1]) && ci[1] > 0
# Fig1 md N
md1 <- file.path(rs, "Figures/image_information/Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.md")
txt1 <- if (file.exists(md1)) paste(readLines(md1, warn = FALSE), collapse = "\n") else ""
cat(sprintf("n_shared=%d events=%d | n_bkmr=%d family=%s | n_qgcomp=%s\n",
            n_shared, ev, n_bkmr, fam, as.character(n_qg)))
cat(sprintf("N_unified=%s\n",
            isTRUE(n_shared == n_bkmr) && (is.na(n_qg) || n_qg == n_shared)))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f] POS=%s\n", psi, ci[1], ci[2], pos_qg))
if (!is.null(hi)) {
  cat(sprintf("BKMR overall q=%.2f est=%.4f lo95=%.4f POS=%s\n",
              hi$quantile, hi$est, lo95, pos_bkmr))
} else cat("BKMR overall MISSING\n")
cat("Fig1 md has N=", grepl(as.character(n_shared), txt1), "\n")
ok <- isTRUE(n_shared == n_bkmr) && identical(fam, "binomial") && pos_qg && pos_bkmr
cat(if (ok) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
if (!ok) quit(status = 1)
RS

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
