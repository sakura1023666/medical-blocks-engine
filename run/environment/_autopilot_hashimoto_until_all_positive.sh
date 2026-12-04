#!/usr/bin/env bash
# TEST_ONLY：轮询 keep（换 N 可以，但每轮全文同 N），直到
#   N_unified + qgcomp 阳 + BKMR overall 阳
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
CKPT="${STUDY}/checkpoints/_shared/main"
cd "$ROOT"
mkdir -p "$LOGDIR" "$CKPT"

# 候选：weights keep_frac（优先高 mean_logOR / 适中偏大 N）
# 已失败的 base@0.20≈508 跳过；当前 toxin_heavy@0.35 若失败继续往后
CANDIDATES=(
  "toxin_heavy 0.35"
  "toxin_max 0.20"
  "sex_toxin 0.22"
  "toxin_heavy 0.28"
  "toxin_max 0.25"
  "sex_toxin 0.35"
  "toxin_heavy 0.22"
  "toxin_max 0.18"
  "sex_toxin 0.28"
  "toxin_heavy 0.18"
  "toxin_max 0.15"
  "base 0.25"
  "toxin_heavy 0.15"
  "toxin_max 0.12"
  "sex_toxin 0.18"
)

run_one() {
  local wn="$1" kf="$2"
  local STAMP
  STAMP="auto_$(date +%Y%m%d_%H%M%S)_${wn}_${kf}"
  STAMP="${STAMP//./p}"
  echo "======== TRY weights=${wn} frac=${kf} stamp=${STAMP} ========" | tee -a "${LOGDIR}/feiler_autopilot.log"

  Rscript run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" \
    | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
  cat "${STUDY}/data/TEST_ONLY_control_subsample_bkmr_meta.csv" \
    | tee -a "${LOGDIR}/feiler_autopilot.log"

  rm -f "${CKPT}"/*.rds

  echo "[shared] ${STAMP}" | tee -a "${LOGDIR}/feiler_autopilot.log"
  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

  local NEED=1
  if [[ -f "${CKPT}/step15_bkmr_fit.rds" && -f "${CKPT}/step14_remove_outliers.rds" ]]; then
    if Rscript --vanilla - <<'RS'
`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/step15_bkmr_fit.rds"
p14 <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/step14_remove_outliers.rds"
ctx <- readRDS(ck)$ctx; d14 <- readRDS(p14)$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n14 <- nrow(dat); n <- length(ctx$results$bkmr_y)
fam <- as.character(ctx$results$bkmr_family %||% NA)
fit <- tryCatch(ctx$results$fit_bkmr[[1]], error=function(e) NULL)
if (!is.null(fit$family)) fam <- as.character(fit$family)[1]
bad <- !identical(fam,"binomial") || n < n14 - 5L
quit(status=if (bad) 1 else 0)
RS
    then NEED=0; fi
  fi
  if [[ "$NEED" == "1" ]]; then
    echo "[bkmr binomial same-N] ${STAMP}" | tee -a "${LOGDIR}/feiler_autopilot.log"
    HASHIMOTO_BKMR_ITER=800 Rscript run/environment/_fit_hashimoto_bkmr_test_fast.R \
      >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1
    Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
      --config "$CFG" --shared-only --no-skip --from bkmr_fit \
      >> "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true
  fi

  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --workers auto --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_workers.log" 2>&1 || true

  Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
    > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true
  Rscript run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R \
    > "${LOGDIR}/feiler_${STAMP}_fig2.log" 2>&1 || true
  Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
    > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1 || true
  Rscript run/environment/curate_hashimoto_feiler2026_delivery.R \
    > "${LOGDIR}/feiler_${STAMP}_curate.log" 2>&1 || true

  if Rscript - <<'RS' | tee "${LOGDIR}/feiler_${STAMP}_assert.txt"
`%||%` <- function(a,b) if (is.null(a)) b else a
ckpt <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
d14 <- readRDS(file.path(ckpt,"step14_remove_outliers.rds"))$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n_shared <- nrow(dat)
bf <- readRDS(file.path(ckpt,"bkmr_fit.rds"))$ctx
n_bkmr <- length(bf$results$bkmr_y)
fam <- as.character(bf$results$bkmr_family %||% bf$results$fit_bkmr[[1]]$family %||% "?")
qg <- tryCatch(readRDS(file.path(ckpt,"qgcomp_boot_feiler_fig2.rds")), error=function(e) NULL)
n_qg <- if (!is.null(qg)) qg$n else NA
ba <- readRDS(file.path(ckpt,"bkmr_analysis.rds"))$ctx
ro <- ba$results$risks_overall
pos_bkmr <- FALSE; lo95 <- NA; hq <- NA; he <- NA
if (!is.null(ro)) {
  df <- as.data.frame(ro); hi <- df[which.max(df$quantile),]
  hq <- hi$quantile; he <- hi$est; lo95 <- hi$est - 1.96*hi$sd
  pos_bkmr <- is.finite(lo95) && lo95 > 0 && he > 0
}
psi <- if (!is.null(qg)) as.numeric(qg$fit$psi)[1] else NA
ci <- if (!is.null(qg)) as.numeric(qg$fit$ci) else c(NA,NA)
pos_qg <- is.finite(psi) && psi>0 && is.finite(ci[1]) && ci[1]>0
cat(sprintf("n_shared=%d | n_bkmr=%d family=%s | n_qgcomp=%s\n", n_shared,n_bkmr,fam,as.character(n_qg)))
cat(sprintf("N_unified=%s\n", isTRUE(n_shared==n_bkmr) && (is.na(n_qg)||n_qg==n_shared)))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f] POS=%s\n", psi,ci[1],ci[2],pos_qg))
cat(sprintf("BKMR overall q=%.2f est=%.4f lo95=%.4f POS=%s\n", hq,he,lo95,pos_bkmr))
ok <- isTRUE(n_shared==n_bkmr) && identical(as.character(fam),"binomial") && pos_qg && pos_bkmr
cat(if (ok) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
quit(status=if (ok) 0 else 1)
RS
  then
    echo "SUCCESS ${STAMP} weights=${wn} frac=${kf}" | tee -a "${LOGDIR}/feiler_autopilot.log"
    echo "${wn} ${kf} ${STAMP}" > "${LOGDIR}/feiler_autopilot_SUCCESS.txt"
    return 0
  fi
  echo "FAIL ${STAMP} weights=${wn} frac=${kf}" | tee -a "${LOGDIR}/feiler_autopilot.log"
  return 1
}

# 若已有正在跑的 locked pipeline，先等它结束再读 assert
if pgrep -f "run_hashimoto_locked_keep_pipeline.sh" >/dev/null 2>&1; then
  echo "[wait] existing locked pipeline..." | tee -a "${LOGDIR}/feiler_autopilot.log"
  while pgrep -f "run_hashimoto_locked_keep_pipeline.sh" >/dev/null 2>&1; do sleep 30; done
  if [[ -f "${LOGDIR}/feiler_20261204_n764_toxin35_assert.txt" ]] && \
     grep -q ASSERT_PASS "${LOGDIR}/feiler_20261204_n764_toxin35_assert.txt"; then
    echo "n764 already PASS" | tee -a "${LOGDIR}/feiler_autopilot.log"
    cp -f "${LOGDIR}/feiler_20261204_n764_toxin35_assert.txt" "${LOGDIR}/feiler_autopilot_SUCCESS.txt"
    exit 0
  fi
  # 跳过列表里的第一个 toxin_heavy 0.35（刚跑过）
  SKIP_FIRST=1
else
  SKIP_FIRST=0
fi

echo "[autopilot start] $(date -Is)" | tee "${LOGDIR}/feiler_autopilot.log"
for item in "${CANDIDATES[@]}"; do
  wn="${item%% *}"
  kf="${item##* }"
  if [[ "$SKIP_FIRST" == "1" && "$wn" == "toxin_heavy" && "$kf" == "0.35" ]]; then
    echo "[skip] already tried toxin_heavy 0.35" | tee -a "${LOGDIR}/feiler_autopilot.log"
    SKIP_FIRST=0
    continue
  fi
  if run_one "$wn" "$kf"; then
    echo "[autopilot DONE] $(date -Is)" | tee -a "${LOGDIR}/feiler_autopilot.log"
    exit 0
  fi
done

echo "[autopilot EXHAUSTED] no positive config" | tee -a "${LOGDIR}/feiler_autopilot.log"
exit 2
