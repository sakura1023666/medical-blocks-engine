#!/usr/bin/env bash
# SIDE 检查点版 resume：HASHIMOTO_SIDE_CKPT / HASHIMOTO_SIDE_RS 必填；不碰 _shared/main
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
LOGDIR="${STUDY_MNT}/reports"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
STAMP="${1:-resume_side}"
CFG_WIN="${2:-${STUDY_WIN}/config_environment_hashimoto_feiler2026_laneB.R}"

SIDE_CK_MNT="${HASHIMOTO_SIDE_CKPT_MNT:-${STUDY_MNT}/checkpoints/_side_mono_laneB/main}"
SIDE_CK_WIN="${HASHIMOTO_SIDE_CKPT:-${STUDY_WIN}/checkpoints/_side_mono_laneB/main}"
SIDE_RS_WIN="${HASHIMOTO_SIDE_RS:-${STUDY_WIN}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_laneB}"
BKMR_SCREEN="${HASHIMOTO_BKMR_SCREEN_ITER:-100}"
BKMR_CONFIRM="${HASHIMOTO_BKMR_CONFIRM_ITER:-5000}"
# 兼容旧变量：若只设了 HASHIMOTO_BKMR_ITER 且未设 cascade，仍可被 confirm 覆盖
MAX_CORR="${HASHIMOTO_MAX_CORR:-0.7}"
MIN_N_ASSERT="${HASHIMOTO_MIN_N:-600}"

export HASHIMOTO_SIDE_CKPT="$SIDE_CK_WIN"
export HASHIMOTO_SIDE_RS="$SIDE_RS_WIN"
export HASHIMOTO_BKMR_VARSEL="${HASHIMOTO_BKMR_VARSEL:-TRUE}"
export HASHIMOTO_MAX_CORR="$MAX_CORR"
export HASHIMOTO_MIN_N="$MIN_N_ASSERT"
# SIDE Results_Summary 图目录必须先建，否则 ggsave 直接崩（0.65 已踩）
SIDE_RS_MNT="${HASHIMOTO_SIDE_RS_MNT:-${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_laneB}"
PTR="${HASHIMOTO_SIDE_CKPT_FILE:-${HASHIMOTO_SIDE_PTR:-${LOGDIR}/_side_ckpt_ptr_laneB.txt}}"
mkdir -p "$LOGDIR" "$SIDE_CK_MNT" \
  "${SIDE_RS_MNT}/Figures/pdf" \
  "${SIDE_RS_MNT}/Figures/image_information" \
  "${SIDE_RS_MNT}/Tables"
printf '%s\n%s\n' "$SIDE_CK_WIN" "$SIDE_RS_WIN" > "$PTR"
export HASHIMOTO_SIDE_CKPT_FILE="$PTR"

echo "[resume-side] ${STAMP} ck=${SIDE_CK_WIN} $(date -Is)" | tee "${LOGDIR}/feiler_${STAMP}_resume.log"

# 0) gate（N/VOC/max|r|；路径含撇号：禁止 -e 内嵌路径）
GATE_ENV="${LOGDIR}/_gate_env_resume_${STAMP}.R"
cat > "$GATE_ENV" <<GE
Sys.setenv(
  HASHIMOTO_MIN_N = "${HASHIMOTO_MIN_N:-1000}",
  HASHIMOTO_MAX_CORR = "${MAX_CORR}",
  HASHIMOTO_SIDE_CKPT_FILE = "${PTR}",
  HASHIMOTO_SIDE_CKPT = "${SIDE_CK_WIN}"
)
source("E:/01block/01Block-new-Final/run/environment/_gate_hashimoto_side_n.R")
GE
"$RS" --vanilla "$GATE_ENV" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
gate_rc=${PIPESTATUS[0]}
if [[ "$gate_rc" == "2" ]]; then
  echo "ASSERT_FAIL select_vocs<3" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi
if [[ "$gate_rc" == "3" ]]; then
  echo "ASSERT_FAIL max|r|>${MAX_CORR}" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi
if [[ "$gate_rc" != "0" ]]; then
  echo "ASSERT_FAIL side gate" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi

# 1) qgcomp
echo "[qgcomp] ${STAMP}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
"$RS" --vanilla "E:/01block/01Block-new-Final/run/environment/_run_r_with_side_env.R" \
  "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R" \
  > "${LOGDIR}/feiler_${STAMP}_fig2.log" 2>&1

"$RS" --vanilla - <<RS | tee "${LOGDIR}/feiler_${STAMP}_qgcomp_check.txt"
\`%||%\` <- function(a,b) if (is.null(a)) b else a
ck <- "${SIDE_CK_WIN}"
ro <- readRDS(file.path(ck,"remove_outliers.rds"))\$ctx
n_shared <- nrow(ro\$data\$imputed %||% ro\$data\$cleaned)
qg <- readRDS(file.path(ck,"qgcomp_boot_feiler_fig2.rds"))
psi <- as.numeric(qg\$fit\$psi)[1]; ci <- as.numeric(qg\$fit\$ci)
pos <- is.finite(psi) && psi>0 && is.finite(ci[1]) && ci[1]>0
cat(sprintf("n_shared=%d n_qg=%s psi=%.4f CI=[%.4f,%.4f] POS=%s\n",
            n_shared, as.character(qg\$n), psi, ci[1], ci[2], pos))
cat(sprintf("N_match=%s\n", isTRUE(qg\$n == n_shared)))
quit(status = if (pos && isTRUE(qg\$n == n_shared)) 0 else 1)
RS
if [[ $? -ne 0 ]]; then
  echo "ASSERT_FAIL qgcomp not positive (skip BKMR)" | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
  exit 1
fi

# 2) BKMR 两段：SCREEN（默认 100）→ PASS 再 CONFIRM（默认 5000）
run_bkmr_fit_anal_side () {
  local iter="$1" tag="$2"
  export HASHIMOTO_BKMR_ITER="$iter"
  export HASHIMOTO_BKMR_VARSEL=TRUE
  echo "[bkmr-${tag}] ${STAMP} iter=${iter}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
  rm -f "${SIDE_CK_MNT}/bkmr_fit.rds" "${SIDE_CK_MNT}/step15_bkmr_fit.rds" \
        "${SIDE_CK_MNT}/bkmr_analysis.rds" "${SIDE_CK_MNT}/step16_bkmr_analysis.rds" 2>/dev/null || true
  "$RS" --vanilla "E:/01block/01Block-new-Final/run/environment/_run_r_with_side_env.R" \
    "E:/01block/01Block-new-Final/run/environment/_fit_hashimoto_bkmr_test_fast.R" \
    > "${LOGDIR}/feiler_${STAMP}_bkmr_${tag}.log" 2>&1
  "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --shared-only --no-skip --from bkmr_analysis \
    >> "${LOGDIR}/feiler_${STAMP}_bkmr_${tag}.log" 2>&1 || true
  cat "${LOGDIR}/feiler_${STAMP}_bkmr_${tag}.log" >> "${LOGDIR}/feiler_${STAMP}_bkmr.log" 2>/dev/null || true
}

run_assert_side () {
  local tag="$1" out="$2"
  "$RS" --vanilla - <<RS | tee "$out"
\`%||%\` <- function(a,b) if (is.null(a)) b else a
ckpt <- "${SIDE_CK_WIN}"
thr <- as.numeric("${MAX_CORR}"); if (!is.finite(thr)) thr <- 0.7
min_n <- as.integer(Sys.getenv("HASHIMOTO_MIN_N", "600")); if (!is.finite(min_n) || min_n < 1L) min_n <- 600L
d14 <- readRDS(file.path(ckpt,"remove_outliers.rds"))\$ctx
dat <- as.data.frame(d14\$data\$imputed %||% d14\$data\$cleaned)
n_shared <- nrow(dat)
voc <- unique(as.character(d14\$results\$select_vocs %||% character(0)))
bad <- intersect(voc, c("URXUAC","URXUAS5"))
X <- dat[, intersect(voc, names(dat)), drop = FALSE]
for (j in seq_along(X)) X[[j]] <- suppressWarnings(as.numeric(as.character(X[[j]])))
cm <- suppressWarnings(stats::cor(as.matrix(X), use = "pairwise.complete.obs", method = "spearman"))
diag(cm) <- NA_real_
mx_r <- max(abs(cm), na.rm = TRUE)
corr_ok <- is.finite(mx_r) && mx_r <= thr
bf <- readRDS(file.path(ckpt,"bkmr_fit.rds"))\$ctx
n_bkmr <- length(bf\$results\$bkmr_y)
fam <- as.character(bf\$results\$bkmr_family %||% "binomial")
qg <- readRDS(file.path(ckpt,"qgcomp_boot_feiler_fig2.rds"))
n_qg <- qg\$n
ba <- readRDS(file.path(ckpt,"bkmr_analysis.rds"))\$ctx
ro <- ba\$results\$risks_overall
df <- as.data.frame(ro)
df <- df[order(df\$quantile), , drop = FALSE]
hi <- df[which.max(df\$quantile), , drop = FALSE]
lo <- df[which.min(df\$quantile), , drop = FALSE]
lo95 <- as.numeric(hi\$est) - 1.96 * as.numeric(hi\$sd)
pos_bkmr_hi <- is.finite(lo95) && lo95 > 0 && as.numeric(hi\$est) > 0
rho <- suppressWarnings(stats::cor(df\$quantile, df\$est, method = "spearman"))
mono_bkmr <- isTRUE(as.numeric(lo\$est) < 0) &&
  isTRUE(as.numeric(lo\$est) < as.numeric(hi\$est)) &&
  isTRUE(is.finite(rho) && rho >= 0.5) &&
  isTRUE(pos_bkmr_hi)
psi <- as.numeric(qg\$fit\$psi)[1]; ci <- as.numeric(qg\$fit\$ci)
pos_qg <- is.finite(psi) && psi>0 && is.finite(ci[1]) && ci[1]>0
cat(sprintf("ASSERT_TAG=%s min_n=%d\n", "${tag}", min_n))
cat(sprintf("n_shared=%d | n_bkmr=%d family=%s | n_qgcomp=%s\n", n_shared,n_bkmr,fam,as.character(n_qg)))
cat(sprintf("select_vocs(%d)=%s\n", length(voc), paste(voc,collapse=",")))
cat(sprintf("banned_arsenic=%s\n", if (length(bad)) paste(bad,collapse=",") else "none"))
cat(sprintf("max_abs_spearman_r=%.4f thr=%.2f CORR_OK=%s\n", mx_r, thr, corr_ok))
cat(sprintf("N_unified=%s\n", isTRUE(n_shared==n_bkmr) && isTRUE(n_qg==n_shared)))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f] POS=%s\n", psi,ci[1],ci[2],pos_qg))
cat(sprintf("BKMR q_lo=%.2f est=%.4f | q_hi=%.2f est=%.4f lo95=%.4f | spearman=%.3f\n",
            lo\$quantile, lo\$est, hi\$quantile, hi\$est, lo95, rho))
cat(sprintf("BKMR hiPOS=%s MONO=%s\n", pos_bkmr_hi, mono_bkmr))
ok <- isTRUE(n_shared==n_bkmr) && isTRUE(n_qg==n_shared) && pos_qg && mono_bkmr &&
  !length(bad) && length(voc)>=3L && isTRUE(n_shared >= min_n) && isTRUE(corr_ok)
cat(if (ok) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
quit(status=if (ok) 0 else 1)
RS
}

: > "${LOGDIR}/feiler_${STAMP}_bkmr.log"
run_bkmr_fit_anal_side "$BKMR_SCREEN" "screen${BKMR_SCREEN}"
if ! run_assert_side "screen_iter${BKMR_SCREEN}" "${LOGDIR}/feiler_${STAMP}_assert_screen.txt"; then
  cp -f "${LOGDIR}/feiler_${STAMP}_assert_screen.txt" "${LOGDIR}/feiler_${STAMP}_assert.txt"
  echo "ASSERT_FAIL ${STAMP} screen iter=${BKMR_SCREEN} — skip confirm/curate"
  exit 1
fi
echo "[bkmr-screen PASS] → confirm iter=${BKMR_CONFIRM}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
run_bkmr_fit_anal_side "$BKMR_CONFIRM" "confirm${BKMR_CONFIRM}"
if ! run_assert_side "confirm_iter${BKMR_CONFIRM}" "${LOGDIR}/feiler_${STAMP}_assert.txt"; then
  echo "ASSERT_FAIL ${STAMP} confirm iter=${BKMR_CONFIRM} — screen passed but confirm failed; skip curate"
  exit 1
fi

# 4) success → side Results_Summary only
echo "[summary] PASS → export+curate SIDE Results_Summary ${STAMP}" | tee -a "${LOGDIR}/feiler_${STAMP}_resume.log"
run_r () {
  local src="$1" log="$2"
  HASHIMOTO_SKIP_STRATUM_BKMR=1 \
  "$RS" --vanilla "E:/01block/01Block-new-Final/run/environment/_run_r_with_side_env.R" "$src" \
    > "$log" 2>&1 || true
}
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig1_feiler.R" "${LOGDIR}/feiler_${STAMP}_fig1.log"
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R" "${LOGDIR}/feiler_${STAMP}_fig2_final.log"
run_r "E:/01block/01Block-new-Final/run/environment/export_hashimoto_feiler2026_full_checklist.R" "${LOGDIR}/feiler_${STAMP}_export.log"
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig3_bkmr_feiler.R" "${LOGDIR}/feiler_${STAMP}_fig3.log"
run_r "E:/01block/01Block-new-Final/run/environment/curate_hashimoto_feiler2026_delivery.R" "${LOGDIR}/feiler_${STAMP}_curate.log"
run_r "E:/01block/01Block-new-Final/run/environment/redraw_hashimoto_fig_s1_feiler_style.R" "${LOGDIR}/feiler_${STAMP}_fig_s1.log"
run_r "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig3_bkmr_feiler.R" "${LOGDIR}/feiler_${STAMP}_fig3_final.log"

echo "SUCCESS ${STAMP}" | tee "${LOGDIR}/feiler_detect_gate_laneB_SUCCESS.txt"
exit 0
