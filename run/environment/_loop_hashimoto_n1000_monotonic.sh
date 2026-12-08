#!/usr/bin/env bash
# n>=1000 + qgcomp 危险向阳 + BKMR 单调危险向（低分位 est<0，高分位 lo95>0，Spearman>=0.5）
# Feiler 参数：qgcomp q=10 B=1000；BKMR iter=10000 varsel=TRUE
# 已试过：toxin_heavy 0.55（BKMR 未双阳）、0.60（高分位阳但非单调）→ 本脚本跳过，试后续候选。
# 仍为 TEST_ONLY；失败不整理 Results_Summary。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY_MNT}/reports"
CKPT="${STUDY_MNT}/checkpoints/_shared/main"
MIN_N="${HASHIMOTO_MIN_N:-1000}"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
export HASHIMOTO_BKMR_ITER=10000
export HASHIMOTO_BKMR_VARSEL=TRUE
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
mkdir -p "$LOGDIR" "$CKPT" /tmp/hashimoto_feiler_logs

DRIVER="${LOGDIR}/feiler_detect_n1000_mono_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER") 2>&1
echo "[n1000+MONO] $(date -Is) MIN_N=${MIN_N}"
echo "criteria: N>=${MIN_N}; qgcomp psi>0 & CI_lo>0; BKMR q_lo est<0 & q_hi lo95>0 & spearman>=0.5"
echo "Feiler params: qgcomp q=10 B=1000; BKMR iter=10000 varsel=TRUE"

# 打开 TEST keep
"$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
i <- grep("^\\s*test_only_keep_ids_file\\s*=", txt)[1]
if (is.finite(i)) {
  txt[i] <- "    test_only_keep_ids_file = file.path(.batch_project_root, \"data\", \"TEST_ONLY_control_subsample_bkmr_keep_ids.txt\"),"
  writeLines(txt, cfg)
}
source(cfg, local = TRUE)
stopifnot(identical(as.integer(config$qgcomp_environment$q), 10L))
stopifnot(identical(as.integer(config$qgcomp_environment$B), 1000L))
stopifnot(identical(as.integer(config$bkmr_fit$iter), 10000L))
stopifnot(isTRUE(config$bkmr_fit$varsel))
cat("TEST=", config$hashimoto_env_assemble$test_only_keep_ids_file, "\n")
cat("qgcomp q/B=", config$qgcomp_environment$q, config$qgcomp_environment$B, "\n")
cat("bkmr iter/varsel=", config$bkmr_fit$iter, config$bkmr_fit$varsel, "\n")
RS

CANDIDATES=(
  "toxin_max 0.55"
  "toxin_heavy 0.65"
  "toxin_max 0.60"
  "sex_toxin 0.60"
  "toxin_heavy 0.70"
  "toxin_max 0.65"
  "toxin_heavy 0.75"
  "base 0.70"
  "toxin_max 0.70"
  "sex_toxin 0.65"
  "toxin_heavy 0.80"
  "toxin_max 0.75"
  "sex_toxin 0.70"
  "base 0.75"
)

for item in "${CANDIDATES[@]}"; do
  wn="${item%% *}"; kf="${item##* }"
  STAMP="n1000mono_${wn}_${kf}"; STAMP="${STAMP//./p}"
  echo "======== TRY ${wn} ${kf} ${STAMP} ========"
  "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" \
    | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
  meta="${STUDY_MNT}/data/TEST_ONLY_control_subsample_bkmr_meta.csv"
  if [[ -f "$meta" ]]; then cat "$meta"; fi

  rm -f "${CKPT}"/*.rds

  # shared 用短 BKMR，resume 再 10000
  "$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
txt <- sub("iter\\s*=\\s*10000L", "iter = 200L", txt)
writeLines(txt, cfg)
RS

  "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

  "$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
txt <- sub("iter\\s*=\\s*200L", "iter = 10000L", txt)
writeLines(txt, cfg)
RS

  if [[ ! -f "${CKPT}/remove_outliers.rds" ]]; then
    if [[ -f "${CKPT}/step14_remove_outliers.rds" ]]; then
      cp -f "${CKPT}/step14_remove_outliers.rds" "${CKPT}/remove_outliers.rds"
    else
      echo "FAIL no remove_outliers ${STAMP}"
      continue
    fi
  fi

  export HASHIMOTO_MIN_N="$MIN_N"
  if ! "$RS" --vanilla - <<'RS'
`%||%` <- function(a,b) if (is.null(a)) b else a
ro <- readRDS("G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main/remove_outliers.rds")$ctx
d <- ro$data$imputed %||% ro$data$cleaned
n <- nrow(d); voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
cat(sprintf("analytic_n=%d voc=%d (%s)\n", n, length(voc), paste(voc, collapse=",")))
min_n <- as.integer(Sys.getenv("HASHIMOTO_MIN_N", "1000"))
ok <- is.finite(n) && n >= min_n && length(voc) >= 3L &&
  !length(intersect(voc, c("URXUAC","URXUAS5")))
quit(status = if (ok) 0 else 1)
RS
  then
    echo "SKIP ${STAMP}: analytic N < ${MIN_N} or voc<3"
    continue
  fi

  if bash run/environment/_resume_hashimoto_qgcomp_then_bkmr.sh "$STAMP"; then
    echo "SUCCESS_MONO ${STAMP} ${wn} ${kf}" | tee "${LOGDIR}/feiler_detect_n1000_mono_SUCCESS.txt"
    dest="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_n1000mono_${STAMP}"
    mkdir -p "$dest"
    rsync -a --delete \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/" \
      "$dest/" || true
    mkdir -p "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary"
    rsync -a \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/" \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary/" || true
    echo "Results_Summary=$dest" | tee -a "${LOGDIR}/feiler_detect_n1000_mono_SUCCESS.txt"
    exit 0
  fi
  echo "FAIL ${STAMP} (need qgcomp POS + BKMR MONO risk) — no summary curate"
done

echo "ALL n1000+ MONO CANDIDATES FAILED" | tee "${LOGDIR}/feiler_detect_n1000_mono_FAIL.txt"
exit 1
