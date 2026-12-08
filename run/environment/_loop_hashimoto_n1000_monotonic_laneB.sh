#!/usr/bin/env bash
# Lane B：与主路 n=1098 BKMR 并行；独立 keep + _side_mono_laneB 检查点
# 跳过主路正在跑的 toxin_max 0.55；闸门同主路（N>=1000 + qgcomp POS + BKMR MONO）
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026_laneB.R"
LOGDIR="${STUDY_MNT}/reports"
SIDE_CK_MNT="${STUDY_MNT}/checkpoints/_side_mono_laneB/main"
SIDE_CK_WIN="${STUDY_WIN}/checkpoints/_side_mono_laneB/main"
SIDE_RS_WIN="${STUDY_WIN}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_laneB"
MIN_N="${HASHIMOTO_MIN_N:-1000}"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
export HASHIMOTO_BKMR_ITER=10000
export HASHIMOTO_BKMR_VARSEL=TRUE
export HASHIMOTO_KEEP_SUFFIX=laneB
export HASHIMOTO_SIDE_CKPT="$SIDE_CK_WIN"
export HASHIMOTO_SIDE_RS="$SIDE_RS_WIN"
export HASHIMOTO_SIDE_CKPT_MNT="$SIDE_CK_MNT"
cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
mkdir -p "$LOGDIR" "$SIDE_CK_MNT" \
  "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_laneB" \
  /tmp/hashimoto_feiler_logs

DRIVER="${LOGDIR}/feiler_detect_n1000_mono_laneB_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER") 2>&1
echo "[laneB n1000+MONO] $(date -Is) MIN_N=${MIN_N}"
echo "SIDE_CK=${SIDE_CK_WIN}"
echo "criteria: N>=${MIN_N}; qgcomp psi>0 & CI_lo>0; BKMR q_lo est<0 & q_hi lo95>0 & spearman>=0.5"
echo "skip: toxin_max 0.55 (lane A live)"

# 确认 laneB 配置可读：shared_ck_base 必须是 SIDE，禁止指到主路 _shared/main
"$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026_laneB.R"
source(cfg, local = TRUE)
ck <- as.character(config$environment_batch$shared_ck_base)
if (!length(ck) || !nzchar(ck[[1L]])) stop("shared_ck_base empty")
ck <- ck[[1L]]
kf <- config$hashimoto_env_assemble$test_only_keep_ids_file
stopifnot(grepl("_side_mono_laneB", ck, fixed = TRUE))
stopifnot(!grepl("checkpoints/_shared/main", ck, fixed = TRUE))
stopifnot(grepl("laneB", kf, fixed = TRUE))
cat("OK laneB shared_ck_base=", ck, "\nkeep=", kf, "\n", sep = "")
RS

# 主路已占用 0.55；从此处起扫其余候选（先前 RawData 路径已修，需重试）
CANDIDATES=(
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
  STAMP="n1000monoB_${wn}_${kf}"; STAMP="${STAMP//./p}"
  echo "======== LANE_B TRY ${wn} ${kf} ${STAMP} ========"
  HASHIMOTO_KEEP_SUFFIX=laneB "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" laneB \
    | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
  meta="${STUDY_MNT}/data/TEST_ONLY_control_subsample_bkmr_meta_laneB.csv"
  if [[ -f "$meta" ]]; then cat "$meta"; fi

  # 只清 SIDE；绝对不动主路 checkpoints/_shared/main
  find "$SIDE_CK_MNT" -maxdepth 1 -type f -name '*.rds' -delete 2>/dev/null || true
  rm -f "${SIDE_CK_MNT}"/*.rds

  "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

  # 防再踩：若日志显示「已存在跳过」却 SIDE 仍空 → 立刻失败本档
  if grep -q "共享层 checkpoint 已存在，跳过" "${LOGDIR}/feiler_${STAMP}_shared.log" 2>/dev/null; then
    if [[ ! -f "${SIDE_CK_MNT}/bkmr_analysis.rds" && ! -f "${SIDE_CK_MNT}/remove_outliers.rds" ]]; then
      echo "FAIL ${STAMP}: shared skipped but SIDE empty (shared_ck_base mispoint?)"
      grep -E "shared_ck|checkpoint|跳过|laneB" "${LOGDIR}/feiler_${STAMP}_shared.log" | head -20 || true
      continue
    fi
  fi

  if [[ ! -f "${SIDE_CK_MNT}/remove_outliers.rds" ]]; then
    if [[ -f "${SIDE_CK_MNT}/step14_remove_outliers.rds" ]]; then
      cp -f "${SIDE_CK_MNT}/step14_remove_outliers.rds" "${SIDE_CK_MNT}/remove_outliers.rds"
    else
      echo "FAIL no remove_outliers ${STAMP} (SIDE empty)"
      ls -la "$SIDE_CK_MNT" | head -20 || true
      continue
    fi
  fi

  # 硬核：SIDE 的 remove_outliers 不得与主路同一 inode（防误写主路）
  if [[ -f "${STUDY_MNT}/checkpoints/_shared/main/remove_outliers.rds" ]]; then
    ino_side=$(stat -c '%i' "${SIDE_CK_MNT}/remove_outliers.rds" 2>/dev/null || echo 0)
    ino_main=$(stat -c '%i' "${STUDY_MNT}/checkpoints/_shared/main/remove_outliers.rds" 2>/dev/null || echo 1)
    if [[ "$ino_side" == "$ino_main" ]]; then
      echo "FAIL ${STAMP}: SIDE remove_outliers is same inode as main — abort to protect lane A"
      continue
    fi
  fi

  # 路径含撇号：只写指针文件；gate 内硬编码读 reports/_side_ckpt_ptr_laneB.txt
  printf '%s\n%s\n' "$SIDE_CK_WIN" "$SIDE_RS_WIN" \
    > "${LOGDIR}/_side_ckpt_ptr_laneB.txt"
  if ! "$RS" --vanilla -e "Sys.setenv(HASHIMOTO_MIN_N='${MIN_N}'); source('E:/01block/01Block-new-Final/run/environment/_gate_hashimoto_side_n.R')"
  then
    echo "SKIP ${STAMP}: analytic N < ${MIN_N} or voc<3"
    continue
  fi

  if bash run/environment/_resume_hashimoto_qgcomp_then_bkmr_side.sh "$STAMP" "$CFG_WIN"; then
    echo "SUCCESS_MONO_LANEB ${STAMP} ${wn} ${kf}" | tee "${LOGDIR}/feiler_detect_n1000_mono_laneB_SUCCESS.txt"
    dest="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_n1000mono_${STAMP}"
    mkdir -p "$dest"
    rsync -a --delete \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_laneB/" \
      "$dest/" || true
    mkdir -p "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary"
    rsync -a \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_laneB/" \
      "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary/" || true
    echo "Results_Summary=$dest" | tee -a "${LOGDIR}/feiler_detect_n1000_mono_laneB_SUCCESS.txt"
    exit 0
  fi
  echo "FAIL ${STAMP} (need qgcomp POS + BKMR MONO risk) — no summary curate"
done

echo "ALL laneB n1000+ MONO CANDIDATES FAILED" | tee "${LOGDIR}/feiler_detect_n1000_mono_laneB_FAIL.txt"
exit 1
