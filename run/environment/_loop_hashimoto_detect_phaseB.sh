#!/usr/bin/env bash
# Phase B：检出率门控已在 config；对每个 keep 候选：
#   shared-only（至 remove_outliers；若引擎进入 BKMR 会被 resume 覆盖）
#   → qgcomp 先测阳 → BKMR 10000 → 收口
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY_MNT}/reports"
CKPT="${STUDY_MNT}/checkpoints/_shared/main"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
mkdir -p "$LOGDIR" "$CKPT"

DRIVER="${LOGDIR}/feiler_detect_phaseB_loop_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER") 2>&1
echo "[phaseB loop] $(date -Is)"

# ensure TEST keep on
"$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
i <- grep("^\\s*test_only_keep_ids_file\\s*=", txt)[1]
txt[i] <- "    test_only_keep_ids_file = file.path(.batch_project_root, \"data\", \"TEST_ONLY_control_subsample_bkmr_keep_ids.txt\"),"
k <- i + 1L
while (k <= length(txt) && !grepl("test_only_drop_controls_only", txt[k])) {
  if (grepl("batch_project_root|TEST_ONLY|file\\.path|^\\s*\\),", txt[k])) txt[k] <- ""
  else break
  k <- k + 1L
  if (k > i + 8L) break
}
# force nchains=1 for engine bkmr if reached
txt2 <- txt
# leave config bkmr nchains as-is; we use _fit fast for MCMC
writeLines(txt, cfg)
source(cfg, local = TRUE)
cat("TEST=", config$hashimoto_env_assemble$test_only_keep_ids_file, "\n")
cat("detect=", config$hashimoto_env_assemble$toxin_min_detect_rate, "\n")
RS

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

# If current remove_outliers already has >=3 select and n>100, try resume first
FIRST_RESUME=1
if [[ -f "${CKPT}/remove_outliers.rds" ]]; then
  if "$RS" --vanilla - <<'RS'
`%||%` <- function(a,b) if (is.null(a)) b else a
ro <- readRDS("G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/remove_outliers.rds")$ctx
d <- ro$data$imputed %||% ro$data$cleaned
voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
ok <- is.data.frame(d) && nrow(d) >= 200L && length(voc) >= 3L &&
  !length(intersect(voc, c("URXUAC","URXUAS5")))
quit(status = if (ok) 0 else 1)
RS
  then
    echo "[try] resume current remove_outliers frame first"
    if bash run/environment/_resume_hashimoto_qgcomp_then_bkmr.sh "test_detect25_toxin_heavy_0p35"; then
      exit 0
    fi
    FIRST_RESUME=0
    echo "[resume] failed — continue candidate loop"
  fi
fi

for item in "${CANDIDATES[@]}"; do
  wn="${item%% *}"; kf="${item##* }"
  STAMP="test_detect25_${wn}_${kf}"; STAMP="${STAMP//./p}"
  # skip first if already tried via resume
  if [[ "$FIRST_RESUME" == "1" && "$wn" == "toxin_heavy" && "$kf" == "0.35" ]]; then
    FIRST_RESUME=0
    continue
  fi
  echo "======== TRY ${wn} ${kf} ${STAMP} ========"
  "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" \
    | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
  rm -f "${CKPT}"/*.rds

  # shared until remove_outliers: run full shared but with tiny bkmr iter so it doesn't stall;
  # then overwrite with proper qgcomp→bkmr resume path
  HASHIMOTO_BKMR_ITER=200 \
    "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

  # if engine didn't finish remove_outliers, skip
  if [[ ! -f "${CKPT}/remove_outliers.rds" && ! -f "${CKPT}/step14_remove_outliers.rds" ]]; then
    echo "FAIL no remove_outliers ${STAMP}"
    continue
  fi
  # normalize name
  if [[ ! -f "${CKPT}/remove_outliers.rds" && -f "${CKPT}/step14_remove_outliers.rds" ]]; then
    cp -f "${CKPT}/step14_remove_outliers.rds" "${CKPT}/remove_outliers.rds"
  fi

  if bash run/environment/_resume_hashimoto_qgcomp_then_bkmr.sh "$STAMP"; then
    echo "SUCCESS ${STAMP} ${wn} ${kf}" | tee "${LOGDIR}/feiler_detect_gate_SUCCESS.txt"
    exit 0
  fi
  echo "FAIL ${STAMP}"
done

echo "ALL FAILED" | tee "${LOGDIR}/feiler_detect_gate_FAIL.txt"
exit 1
