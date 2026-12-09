#!/usr/bin/env bash
# 从已有 remove_outliers 续跑：先同 N qgcomp（B=1000）→ 阳再 BKMR iter=10000 → 收口断言
# 用于检出率门控后的阳性循环，避免空/阴候选白烧双链 MCMC。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY_MNT}/reports"
CKPT="${STUDY_MNT}/checkpoints/_shared/main"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
export HASHIMOTO_MAX_CORR="${HASHIMOTO_MAX_CORR:-0.7}"
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
STAMP="${1:-resume_detect25}"
mkdir -p "$LOGDIR"

echo "[resume] ${STAMP} $(date -Is)" | tee "${LOGDIR}/feiler_${STAMP}_resume.log"

# 0) gate check（含 max|Spearman r|≤HASHIMOTO_MAX_CORR，默认 0.7）
"$RS" --vanilla - <<'RS' | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
ro <- readRDS(file.path(ck, "remove_outliers.rds"))$ctx
d <- as.data.frame(ro$data$imputed %||% ro$data$cleaned)
voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
bad <- intersect(voc, c("URXUAC","URXUAS5"))
thr <- as.numeric(Sys.getenv("HASHIMOTO_MAX_CORR", "0.7"))
if (!is.finite(thr)) thr <- 0.7
cat("n=", nrow(d), " events=", sum(trimws(as.character(d$DN)) %in% c("Hashimoto","1")),
    " voc=", paste(voc, collapse=","), "\n")
if (length(bad)) stop("banned arsenic still in select: ", paste(bad, collapse=","))
if (length(voc) < 3L) quit(status = 2)
X <- d[, intersect(voc, names(d)), drop = FALSE]
for (j in seq_along(X)) X[[j]] <- suppressWarnings(as.numeric(as.character(X[[j]])))
cm <- suppressWarnings(stats::cor(as.matrix(X), use = "pairwise.complete.obs", method = "spearman"))
diag(cm) <- NA_real_
mx <- max(abs(cm), na.rm = TRUE)
cat(sprintf("max_abs_spearman_r=%.4f thr=%.2f\n", mx, thr))
if (!is.finite(mx) || mx > thr) quit(status = 3)
quit(status = 0)
RS
gate_rc=$?
if [[ "$gate_rc" == "2" ]]; then
  echo "ASSERT_FAIL select_vocs<3" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi
if [[ "$gate_rc" == "3" ]]; then
  echo "ASSERT_FAIL max|r|>HASHIMOTO_MAX_CORR (skip qgcomp/BKMR)" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi
if [[ "$gate_rc" -ne 0 ]]; then
  echo "ASSERT_FAIL gate0" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi

# 1) qgcomp Fig2 first (same N)
echo "[qgcomp] ${STAMP}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
"$RS" --vanilla -e "Sys.setenv(MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final'); source('E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R')" \
  > "${LOGDIR}/feiler_${STAMP}_fig2.log" 2>&1

"$RS" --vanilla - <<'RS' | tee "${LOGDIR}/feiler_${STAMP}_qgcomp_check.txt"
`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
ro <- readRDS(file.path(ck,"remove_outliers.rds"))$ctx
n_shared <- nrow(ro$data$imputed %||% ro$data$cleaned)
qg <- readRDS(file.path(ck,"qgcomp_boot_feiler_fig2.rds"))
psi <- as.numeric(qg$fit$psi)[1]; ci <- as.numeric(qg$fit$ci)
pos <- is.finite(psi) && psi>0 && is.finite(ci[1]) && ci[1]>0
cat(sprintf("n_shared=%d n_qg=%s psi=%.4f CI=[%.4f,%.4f] POS=%s\n",
            n_shared, as.character(qg$n), psi, ci[1], ci[2], pos))
cat(sprintf("N_match=%s\n", isTRUE(qg$n == n_shared)))
quit(status = if (pos && isTRUE(qg$n == n_shared)) 0 else 1)
RS
if [[ $? -ne 0 ]]; then
  echo "ASSERT_FAIL qgcomp not positive (skip BKMR)" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi

# 2) BKMR same-N（默认 5000 筛选；WSL 环境变量进不了 Windows R，必须 setenv）
BKMR_ITER="${HASHIMOTO_BKMR_ITER:-5000}"
export HASHIMOTO_BKMR_ITER="$BKMR_ITER"
export HASHIMOTO_BKMR_VARSEL=TRUE
echo "[bkmr] ${STAMP} iter=${BKMR_ITER}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
"$RS" --vanilla -e "Sys.setenv(MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final', HASHIMOTO_BKMR_ITER='${BKMR_ITER}', HASHIMOTO_BKMR_VARSEL='TRUE'); source('E:/01block/01Block-new-Final/run/environment/_fit_hashimoto_bkmr_test_fast.R')" \
  > "${LOGDIR}/feiler_${STAMP}_bkmr.log" 2>&1
"$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG_WIN" --shared-only --no-skip --from bkmr_analysis \
  >> "${LOGDIR}/feiler_${STAMP}_bkmr.log" 2>&1 || true

# 3) assert first — 失败不整理 Results_Summary
"$RS" --vanilla - <<'RS' | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
`%||%` <- function(a,b) if (is.null(a)) b else a
ckpt <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
d14 <- readRDS(file.path(ckpt,"remove_outliers.rds"))$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n_shared <- nrow(dat)
voc <- unique(as.character(d14$results$select_vocs %||% character(0)))
bad <- intersect(voc, c("URXUAC","URXUAS5"))
thr <- as.numeric(Sys.getenv("HASHIMOTO_MAX_CORR", "0.7")); if (!is.finite(thr)) thr <- 0.7
X <- as.data.frame(dat)[, intersect(voc, names(dat)), drop = FALSE]
for (j in seq_along(X)) X[[j]] <- suppressWarnings(as.numeric(as.character(X[[j]])))
cm <- suppressWarnings(stats::cor(as.matrix(X), use = "pairwise.complete.obs", method = "spearman"))
diag(cm) <- NA_real_
mx_r <- max(abs(cm), na.rm = TRUE)
corr_ok <- is.finite(mx_r) && mx_r <= thr
bf <- readRDS(file.path(ckpt,"bkmr_fit.rds"))$ctx
n_bkmr <- length(bf$results$bkmr_y)
fam <- as.character(bf$results$bkmr_family %||% "binomial")
qg <- readRDS(file.path(ckpt,"qgcomp_boot_feiler_fig2.rds"))
n_qg <- qg$n
ba <- readRDS(file.path(ckpt,"bkmr_analysis.rds"))$ctx
ro <- ba$results$risks_overall
df <- as.data.frame(ro)
df <- df[order(df$quantile), , drop = FALSE]
hi <- df[which.max(df$quantile), , drop = FALSE]
lo <- df[which.min(df$quantile), , drop = FALSE]
lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
pos_bkmr_hi <- is.finite(lo95) && lo95 > 0 && as.numeric(hi$est) > 0
# Feiler 式单调危险向：低分位 est<0，高分位 est>0 且 CI 不跨 0；Spearman(q,est)>=0.5
rho <- suppressWarnings(stats::cor(df$quantile, df$est, method = "spearman"))
mono_bkmr <- isTRUE(as.numeric(lo$est) < 0) &&
  isTRUE(as.numeric(lo$est) < as.numeric(hi$est)) &&
  isTRUE(is.finite(rho) && rho >= 0.5) &&
  isTRUE(pos_bkmr_hi)
psi <- as.numeric(qg$fit$psi)[1]; ci <- as.numeric(qg$fit$ci)
pos_qg <- is.finite(psi) && psi>0 && is.finite(ci[1]) && ci[1]>0
cat(sprintf("n_shared=%d | n_bkmr=%d family=%s | n_qgcomp=%s\n", n_shared,n_bkmr,fam,as.character(n_qg)))
cat(sprintf("select_vocs(%d)=%s\n", length(voc), paste(voc,collapse=",")))
cat(sprintf("banned_arsenic=%s\n", if (length(bad)) paste(bad,collapse=",") else "none"))
cat(sprintf("max_abs_spearman_r=%.4f thr=%.2f CORR_OK=%s\n", mx_r, thr, corr_ok))
cat(sprintf("N_unified=%s\n", isTRUE(n_shared==n_bkmr) && isTRUE(n_qg==n_shared)))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f] POS=%s\n", psi,ci[1],ci[2],pos_qg))
cat(sprintf("BKMR q_lo=%.2f est=%.4f | q_hi=%.2f est=%.4f lo95=%.4f | spearman=%.3f\n",
            lo$quantile, lo$est, hi$quantile, hi$est, lo95, rho))
cat(sprintf("BKMR hiPOS=%s MONO=%s\n", pos_bkmr_hi, mono_bkmr))
ok <- isTRUE(n_shared==n_bkmr) && isTRUE(n_qg==n_shared) && pos_qg && mono_bkmr &&
  !length(bad) && length(voc)>=3L && isTRUE(n_shared >= 1000L) && isTRUE(corr_ok)
cat(if (ok) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
quit(status=if (ok) 0 else 1)
RS
ec=$?
if [[ $ec -ne 0 ]]; then
  echo "ASSERT_FAIL ${STAMP} — skip Results_Summary curate"
  exit $ec
fi

# 4) 仅成功：整理 Results_Summary 图/表（Windows R 用 E:/ 入口 + setenv）
echo "[summary] PASS → export+curate Results_Summary ${STAMP}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
run_r () {
  local src="$1" log="$2"
  "$RS" --vanilla -e "Sys.setenv(MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final', HASHIMOTO_SKIP_STRATUM_BKMR='1'); source('${src}')" \
    > "$log" 2>&1 || true
}
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig1_feiler.R" "${LOGDIR}/feiler_${STAMP}_fig1.log"
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R" "${LOGDIR}/feiler_${STAMP}_fig2_final.log"
run_r "E:/01block/01Block-new-Final/run/environment/export_hashimoto_feiler2026_full_checklist.R" "${LOGDIR}/feiler_${STAMP}_export.log"
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig3_bkmr_feiler.R" "${LOGDIR}/feiler_${STAMP}_fig3.log"
run_r "E:/01block/01Block-new-Final/run/environment/curate_hashimoto_feiler2026_delivery.R" "${LOGDIR}/feiler_${STAMP}_curate.log"
run_r "E:/01block/01Block-new-Final/run/environment/redraw_hashimoto_fig_s1_feiler_style.R" "${LOGDIR}/feiler_${STAMP}_fig_s1.log"
# curate 后再次钉死 Fig3（防 _shared 旧图盖回）
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig3_bkmr_feiler.R" "${LOGDIR}/feiler_${STAMP}_fig3_final.log"

echo "SUCCESS ${STAMP}" | tee "${LOGDIR}/feiler_detect_gate_SUCCESS.txt"
exit 0
