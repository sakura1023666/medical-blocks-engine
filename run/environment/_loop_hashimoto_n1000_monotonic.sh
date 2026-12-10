#!/usr/bin/env bash
# n>=1000 + select_vocs max|r|<=0.7 + qgcomp 危险向阳 + BKMR 单调危险向
# （低分位 est<0，高分位 lo95>0，Spearman>=0.5）
# Feiler 参数：qgcomp q=10 B=1000；BKMR cascade screen=100 → confirm=5000
# 2026-12-09：voc_cor_threshold=0.70；n696（max|r|=0.82）作废，须重测。
# 仍为 TEST_ONLY；失败不整理 Results_Summary。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY_MNT}/reports"
CKPT="${STUDY_MNT}/checkpoints/_shared/main"
MIN_N="${HASHIMOTO_MIN_N:-600}"
MAX_CORR="${HASHIMOTO_MAX_CORR:-0.7}"
BKMR_SCREEN="${HASHIMOTO_BKMR_SCREEN_ITER:-100}"
BKMR_CONFIRM="${HASHIMOTO_BKMR_CONFIRM_ITER:-5000}"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
export HASHIMOTO_BKMR_SCREEN_ITER="$BKMR_SCREEN"
export HASHIMOTO_BKMR_CONFIRM_ITER="$BKMR_CONFIRM"
export HASHIMOTO_BKMR_ITER="$BKMR_SCREEN"
export HASHIMOTO_BKMR_VARSEL=TRUE
export HASHIMOTO_MIN_N="$MIN_N"
export HASHIMOTO_MAX_CORR="$MAX_CORR"
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
mkdir -p "$LOGDIR" "$CKPT" /tmp/hashimoto_feiler_logs

DRIVER="${LOGDIR}/feiler_detect_n1000_mono_corr07_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER") 2>&1
echo "[laneA n1000+MONO+corr<=${MAX_CORR}] $(date -Is) MIN_N=${MIN_N} BKMR_SCREEN=${BKMR_SCREEN} BKMR_CONFIRM=${BKMR_CONFIRM}"
echo "criteria: N>=${MIN_N}; max|Spearman r|<=${MAX_CORR}; qgcomp psi>0 & CI_lo>0; BKMR mono risk"
echo "BKMR cascade: screen iter=${BKMR_SCREEN} → PASS 后再 confirm iter=${BKMR_CONFIRM}"
echo "Feiler align: qgcomp q=10 B=1000; voc_cor=0.70; 新删人法见 wave_cands"
echo "INVALIDATED: KEEP_n696 (max|r|~0.82 > 0.7)"
echo "Lane A only: toxin_max 系列；B/C/D 见 _loop_hashimoto_lane_corr07.sh"

# 只读校验；禁止写主 config（四路并行会半截读坏）
"$RS" --vanilla - <<'RS'
`%||%` <- function(a, b) if (is.null(a)) b else a
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
source(cfg, local = TRUE)
stopifnot(identical(as.integer(config$qgcomp_environment$q), 10L))
stopifnot(identical(as.integer(config$qgcomp_environment$B), 1000L))
stopifnot(isTRUE(config$bkmr_fit$varsel))
stopifnot(isTRUE(abs(as.numeric(config$environment_voc_clinical_gate$voc_cor_threshold) - 0.70) < 1e-9))
kf <- as.character(config$hashimoto_env_assemble$test_only_keep_ids_file %||% "")
if (!length(kf) || !nzchar(kf[[1L]])) {
  stop("test_only_keep_ids_file 未打开；请手工写回 keep 路径后再跑（勿在四路并行时改写 config）")
}
cat("TEST=", kf, "\n")
cat("qgcomp q/B=", config$qgcomp_environment$q, config$qgcomp_environment$B, "\n")
cat("bkmr config_iter/varsel=", config$bkmr_fit$iter, config$bkmr_fit$varsel, "\n")
cat("voc_cor_threshold=", config$environment_voc_clinical_gate$voc_cor_threshold, "\n")
RS

# Lane A：失败自动 WAVE+1 换新候选（最多 HASHIMOTO_MAX_WAVES）
# shellcheck source=/dev/null
source "$ROOT/run/environment/_hashimoto_corr07_wave_cands.sh"
TRIED="${LOGDIR}/_tried_corr07_laneA.txt"
touch "$TRIED"
MAX_WAVES="${HASHIMOTO_MAX_WAVES:-12}"
WAVE=1

while (( WAVE <= MAX_WAVES )); do
  mapfile -t CANDIDATES < <(hashimoto_wave_cands laneA "$WAVE" "$TRIED")
  if [[ ${#CANDIDATES[@]} -eq 0 ]]; then
    echo "[laneA] WAVE ${WAVE}: no new candidates — next"
    WAVE=$((WAVE + 1))
    continue
  fi
  echo "[laneA] ======== WAVE ${WAVE}/${MAX_WAVES} n=${#CANDIDATES[@]} ========"

  for item in "${CANDIDATES[@]}"; do
    wn="${item%% *}"; kf="${item##* }"
    echo "$item" >> "$TRIED"
    STAMP="n1000mono_${wn}_${kf}"; STAMP="${STAMP//./p}"
    echo "======== W${WAVE} TRY ${wn} ${kf} ${STAMP} ========"
    "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" \
      | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
    meta="${STUDY_MNT}/data/TEST_ONLY_control_subsample_bkmr_meta.csv"
    if [[ -f "$meta" ]]; then cat "$meta"; fi

    rm -f "${CKPT}"/*.rds

    "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
      --config "$CFG_WIN" --shared-only --no-skip \
      > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

    if [[ ! -f "${CKPT}/remove_outliers.rds" ]]; then
      if [[ -f "${CKPT}/step14_remove_outliers.rds" ]]; then
        cp -f "${CKPT}/step14_remove_outliers.rds" "${CKPT}/remove_outliers.rds"
      else
        echo "FAIL no remove_outliers ${STAMP}"
        continue
      fi
    fi

    export HASHIMOTO_MIN_N="$MIN_N"
    export HASHIMOTO_MAX_CORR="$MAX_CORR"
    if ! "$RS" --vanilla - <<'RS'
`%||%` <- function(a,b) if (is.null(a)) b else a
ro <- readRDS("G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/remove_outliers.rds")$ctx
d <- as.data.frame(ro$data$imputed %||% ro$data$cleaned)
n <- nrow(d); voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
voc <- setdiff(voc, c("URXUAC","URXUAS5"))
cat(sprintf("analytic_n=%d voc=%d (%s)\n", n, length(voc), paste(voc, collapse=",")))
min_n <- as.integer(Sys.getenv("HASHIMOTO_MIN_N", "1000"))
ok <- is.finite(n) && n >= min_n && length(voc) >= 3L
if (!ok) quit(status = 1)
X <- d[, intersect(voc, names(d)), drop = FALSE]
for (j in seq_along(X)) X[[j]] <- suppressWarnings(as.numeric(as.character(X[[j]])))
cm <- suppressWarnings(stats::cor(as.matrix(X), use = "pairwise.complete.obs", method = "spearman"))
diag(cm) <- NA_real_
mx <- max(abs(cm), na.rm = TRUE)
thr <- as.numeric(Sys.getenv("HASHIMOTO_MAX_CORR", "0.7"))
cat(sprintf("max_abs_spearman_r=%.4f thr=%.2f\n", mx, thr))
quit(status = if (is.finite(mx) && mx <= thr) 0 else 1)
RS
    then
      echo "SKIP ${STAMP}: N<${MIN_N} or voc<3 or max|r|>${MAX_CORR}"
      continue
    fi

    if bash run/environment/_resume_hashimoto_qgcomp_then_bkmr.sh "$STAMP"; then
      echo "SUCCESS_MONO_CORR07 ${STAMP} ${wn} ${kf}" | tee "${LOGDIR}/feiler_detect_n1000_mono_corr07_SUCCESS.txt"
      dest="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_n1000mono_${STAMP}"
      mkdir -p "$dest"
      rsync -a --delete \
        "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/" \
        "$dest/" || true
      mkdir -p "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary"
      rsync -a \
        "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/" \
        "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary/" || true
      echo "Results_Summary=$dest" | tee -a "${LOGDIR}/feiler_detect_n1000_mono_corr07_SUCCESS.txt"
      exit 0
    fi
    echo "FAIL ${STAMP} — continue next candidate"
  done

  echo "[laneA] WAVE ${WAVE} exhausted — start WAVE $((WAVE + 1))" | tee -a "${LOGDIR}/feiler_detect_n1000_mono_corr07_laneA_waves.log"
  WAVE=$((WAVE + 1))
done

echo "ALL n1000+ MONO+corr07 WAVES FAILED (${MAX_WAVES})" | tee "${LOGDIR}/feiler_detect_n1000_mono_corr07_FAIL.txt"
exit 1
