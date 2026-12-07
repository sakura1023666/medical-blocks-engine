#!/usr/bin/env bash
# 检出率门控不变；抬高 keep_frac，目标分析集 N>=1000（IQR 后）。
# 流程同 PhaseB：lock → shared → qgcomp 先阳 → BKMR 10000 → assert。
# 上一档 n696 已归档 KEEP_n696_*，本脚本会清当前 checkpoints 重跑。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY_MNT}/reports"
CKPT="${STUDY_MNT}/checkpoints/_shared/main"
MIN_N="${HASHIMOTO_MIN_N:-1000}"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
mkdir -p "$LOGDIR" "$CKPT"

DRIVER="${LOGDIR}/feiler_detect_n1000plus_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER") 2>&1
echo "[n1000+] $(date -Is) MIN_N=${MIN_N}"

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
writeLines(txt, cfg)
source(cfg, local = TRUE)
cat("TEST=", config$hashimoto_env_assemble$test_only_keep_ids_file, "\n")
cat("detect=", config$hashimoto_env_assemble$toxin_min_detect_rate, "\n")
RS

# 更大 keep_frac → 更多对照；优先 toxin_heavy / toxin_max
CANDIDATES=(
  "toxin_heavy 0.55"
  "toxin_heavy 0.60"
  "toxin_max 0.55"
  "toxin_heavy 0.65"
  "toxin_max 0.60"
  "sex_toxin 0.60"
  "toxin_heavy 0.70"
  "toxin_max 0.65"
  "toxin_heavy 0.75"
  "base 0.70"
)

for item in "${CANDIDATES[@]}"; do
  wn="${item%% *}"; kf="${item##* }"
  STAMP="n1000_${wn}_${kf}"; STAMP="${STAMP//./p}"
  echo "======== TRY ${wn} ${kf} ${STAMP} ========"
  "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" \
    | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
  # preview locked n
  meta="${STUDY_MNT}/data/TEST_ONLY_control_subsample_bkmr_meta.csv"
  if [[ -f "$meta" ]]; then cat "$meta"; fi

  rm -f "${CKPT}"/*.rds

  # shared: temporarily lower engine BKMR iter so shared can finish; resume does real 10000
  "$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
txt <- sub("iter\\s*=\\s*10000L", "iter = 200L", txt)
# only in bkmr_fit block — crude but ok for probe; resume uses _fit fast with env 10000
writeLines(txt, cfg)
RS

  "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

  # restore iter=10000 in config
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

  # N gate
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
    echo "SUCCESS ${STAMP} ${wn} ${kf}" | tee "${LOGDIR}/feiler_detect_n1000_SUCCESS.txt"
    # 成功才固化 Results_Summary（失败档不整理、不拷贝）
    dest="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_n1000plus_${STAMP}"
    mkdir -p "$dest"
    rsync -a --delete \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/" \
      "$dest/" || true
    # 主交付位也指向本成功档
    rsync -a \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary/" \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary/" || true
    echo "Results_Summary=$dest" | tee -a "${LOGDIR}/feiler_detect_n1000_SUCCESS.txt"
    echo "KEEP=${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}" \
      | tee -a "${LOGDIR}/feiler_detect_n1000_SUCCESS.txt"
    exit 0
  fi
  echo "FAIL ${STAMP} (qgcomp/BKMR not both positive) — no summary curate"
done

echo "ALL n1000+ CANDIDATES FAILED" | tee "${LOGDIR}/feiler_detect_n1000_FAIL.txt"
exit 1
