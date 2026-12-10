#!/usr/bin/env bash
# 侧路 B/C/D：N>=1000 + max|r|<=0.7 + qgcomp 阳 + BKMR 单调
# 用法：_loop_hashimoto_lane_corr07.sh laneB|laneC|laneD
# BKMR cascade：SCREEN 默认 100 → PASS 后再 CONFIRM 默认 5000
set -euo pipefail
LANE="${1:?need laneB|laneC|laneD|laneE|laneF}"
case "$LANE" in
  laneB|laneC|laneD|laneE|laneF) ;;
  *) echo "LANE must be laneB|laneC|laneD|laneE|laneF"; exit 2 ;;
esac
shift || true

ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026_${LANE}.R"
LOGDIR="${STUDY_MNT}/reports"
SIDE_CK_MNT="${STUDY_MNT}/checkpoints/_side_mono_${LANE}/main"
SIDE_CK_WIN="${STUDY_WIN}/checkpoints/_side_mono_${LANE}/main"
SIDE_RS_MNT="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_${LANE}"
SIDE_RS_WIN="${STUDY_WIN}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_${LANE}"
PTR="${LOGDIR}/_side_ckpt_ptr_${LANE}.txt"
MIN_N="${HASHIMOTO_MIN_N:-600}"
MAX_CORR="${HASHIMOTO_MAX_CORR:-0.7}"
BKMR_SCREEN="${HASHIMOTO_BKMR_SCREEN_ITER:-100}"
BKMR_CONFIRM="${HASHIMOTO_BKMR_CONFIRM_ITER:-5000}"

export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
export HASHIMOTO_BKMR_SCREEN_ITER="$BKMR_SCREEN"
export HASHIMOTO_BKMR_CONFIRM_ITER="$BKMR_CONFIRM"
export HASHIMOTO_BKMR_ITER="$BKMR_SCREEN"
export HASHIMOTO_BKMR_VARSEL=TRUE
export HASHIMOTO_KEEP_SUFFIX="$LANE"
export HASHIMOTO_SIDE_CKPT="$SIDE_CK_WIN"
export HASHIMOTO_SIDE_RS="$SIDE_RS_WIN"
export HASHIMOTO_SIDE_CKPT_MNT="$SIDE_CK_MNT"
export HASHIMOTO_SIDE_RS_MNT="$SIDE_RS_MNT"
export HASHIMOTO_SIDE_CKPT_FILE="$PTR"
export HASHIMOTO_SIDE_PTR="$PTR"
export HASHIMOTO_MIN_N="$MIN_N"
export HASHIMOTO_MAX_CORR="$MAX_CORR"

cd "$ROOT"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
mkdir -p "$LOGDIR" "$SIDE_CK_MNT" \
  "${SIDE_RS_MNT}/Figures/pdf" \
  "${SIDE_RS_MNT}/Figures/image_information" \
  "${SIDE_RS_MNT}/Tables" \
  /tmp/hashimoto_feiler_logs

DRIVER="${LOGDIR}/feiler_detect_n1000_mono_corr07_${LANE}_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER") 2>&1
echo "[${LANE} n1000+MONO+corr<=${MAX_CORR}] $(date -Is) BKMR_SCREEN=${BKMR_SCREEN} BKMR_CONFIRM=${BKMR_CONFIRM}"
echo "SIDE_CK=${SIDE_CK_WIN}"
echo "criteria: N>=${MIN_N}; max|r|<=${MAX_CORR}; qgcomp POS; BKMR mono"
echo "BKMR cascade: screen iter=${BKMR_SCREEN} → PASS 后再 confirm iter=${BKMR_CONFIRM}"

"$RS" --vanilla - <<RS
cfg <- "${CFG_WIN}"
# local=FALSE：与 Rscript --config 同源，lane* 内 source(main, local=TRUE) 后变量在本帧可见
ee <- new.env(parent = globalenv())
sys.source(cfg, envir = ee)
ck <- as.character(ee\$config\$environment_batch\$shared_ck_base)[[1L]]
kf <- ee\$config\$hashimoto_env_assemble\$test_only_keep_ids_file
stopifnot(grepl("_side_mono_${LANE}", ck, fixed = TRUE))
stopifnot(!grepl("checkpoints/_shared/main", ck, fixed = TRUE))
stopifnot(grepl("${LANE}", kf, fixed = TRUE))
stopifnot(isTRUE(abs(as.numeric(ee\$config\$environment_voc_clinical_gate\$voc_cor_threshold) - 0.70) < 1e-9))
cat("OK ${LANE} shared_ck_base=", ck, "\nkeep=", kf, "\n", sep = "")
RS

# 失败后自动进下一波候选，直到 SUCCESS 或 MAX_WAVES 耗尽
# shellcheck source=/dev/null
source "$ROOT/run/environment/_hashimoto_corr07_wave_cands.sh"
TRIED="${LOGDIR}/_tried_corr07_${LANE}.txt"
touch "$TRIED"
MAX_WAVES="${HASHIMOTO_MAX_WAVES:-24}"

# 若命令行仍传候选，只跑这一波（兼容旧用法）
if [[ "$#" -ge 1 ]]; then
  MAX_WAVES=1
  FORCE_CANDS=("$@")
fi

WAVE=1
while (( WAVE <= MAX_WAVES )); do
  if [[ ${FORCE_CANDS+x} && ${#FORCE_CANDS[@]} -gt 0 && "$WAVE" -eq 1 ]]; then
    mapfile -t CANDIDATES < <(printf '%s\n' "${FORCE_CANDS[@]}")
  else
    mapfile -t CANDIDATES < <(hashimoto_wave_cands "$LANE" "$WAVE" "$TRIED")
  fi
  if [[ ${#CANDIDATES[@]} -eq 0 ]]; then
    echo "[${LANE}] WAVE ${WAVE}: no new candidates — next wave"
    WAVE=$((WAVE + 1))
    continue
  fi
  echo "[${LANE}] ======== WAVE ${WAVE}/${MAX_WAVES} n=${#CANDIDATES[@]} ========"

  for item in "${CANDIDATES[@]}"; do
    wn="${item%% *}"; kf="${item##* }"
    echo "$item" >> "$TRIED"
    STAMP="n1000mono_${LANE}_${wn}_${kf}"; STAMP="${STAMP//./p}"
    echo "======== ${LANE} W${WAVE} TRY ${wn} ${kf} ${STAMP} ========"
    HASHIMOTO_KEEP_SUFFIX="$LANE" "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" "$LANE" \
      | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
    meta="${STUDY_MNT}/data/TEST_ONLY_control_subsample_bkmr_meta_${LANE}.csv"
    if [[ -f "$meta" ]]; then cat "$meta"; fi

    find "$SIDE_CK_MNT" -maxdepth 1 -type f -name '*.rds' -delete 2>/dev/null || true
    rm -f "${SIDE_CK_MNT}"/*.rds

    "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
      --config "$CFG_WIN" --shared-only --no-skip \
      > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1 || true

    if grep -q "共享层 checkpoint 已存在，跳过" "${LOGDIR}/feiler_${STAMP}_shared.log" 2>/dev/null; then
      if [[ ! -f "${SIDE_CK_MNT}/remove_outliers.rds" ]]; then
        echo "FAIL ${STAMP}: shared skipped but SIDE empty"
        continue
      fi
    fi

    if [[ ! -f "${SIDE_CK_MNT}/remove_outliers.rds" ]]; then
      if [[ -f "${SIDE_CK_MNT}/step14_remove_outliers.rds" ]]; then
        cp -f "${SIDE_CK_MNT}/step14_remove_outliers.rds" "${SIDE_CK_MNT}/remove_outliers.rds"
      else
        echo "FAIL no remove_outliers ${STAMP}"
        continue
      fi
    fi

    if [[ -f "${STUDY_MNT}/checkpoints/_shared/main/remove_outliers.rds" ]]; then
      ino_side=$(stat -c '%i' "${SIDE_CK_MNT}/remove_outliers.rds" 2>/dev/null || echo 0)
      ino_main=$(stat -c '%i' "${STUDY_MNT}/checkpoints/_shared/main/remove_outliers.rds" 2>/dev/null || echo 1)
      if [[ "$ino_side" == "$ino_main" ]]; then
        echo "FAIL ${STAMP}: SIDE same inode as main — abort"
        continue
      fi
    fi

    printf '%s\n%s\n' "$SIDE_CK_WIN" "$SIDE_RS_WIN" > "$PTR"
    GATE_ENV="${LOGDIR}/_gate_env_${LANE}.R"
    cat > "$GATE_ENV" <<GE
Sys.setenv(
  HASHIMOTO_MIN_N = "${MIN_N}",
  HASHIMOTO_MAX_CORR = "${MAX_CORR}",
  HASHIMOTO_SIDE_CKPT_FILE = "${PTR}"
)
source("E:/01block/01Block-new-Final/run/environment/_gate_hashimoto_side_n.R")
GE
    if ! "$RS" --vanilla "$GATE_ENV"
    then
      echo "SKIP ${STAMP}: N<${MIN_N} or voc<3 or max|r|>${MAX_CORR}"
      continue
    fi

    if bash run/environment/_resume_hashimoto_qgcomp_then_bkmr_side.sh "$STAMP" "$CFG_WIN"; then
      echo "SUCCESS_MONO_${LANE} ${STAMP} ${wn} ${kf}" | tee "${LOGDIR}/feiler_detect_n1000_mono_corr07_${LANE}_SUCCESS.txt"
      dest="${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/Results_Summary_n1000mono_${STAMP}"
      mkdir -p "$dest"
      rsync -a --delete "${SIDE_RS_MNT}/" "$dest/" || true
      mkdir -p "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary"
      rsync -a "${SIDE_RS_MNT}/" \
        "${STUDY_MNT}/by_unit/Hashimoto_Env_Feiler2026/KEEP_${STAMP}/Results_Summary/" || true
      echo "Results_Summary=$dest" | tee -a "${LOGDIR}/feiler_detect_n1000_mono_corr07_${LANE}_SUCCESS.txt"
      exit 0
    fi
    echo "FAIL ${STAMP} — continue next candidate"
  done

  echo "[${LANE}] WAVE ${WAVE} exhausted — start WAVE $((WAVE + 1))" | tee -a "${LOGDIR}/feiler_detect_n1000_mono_corr07_${LANE}_waves.log"
  WAVE=$((WAVE + 1))
done

echo "ALL ${LANE} corr07 WAVES FAILED (${MAX_WAVES})" | tee "${LOGDIR}/feiler_detect_n1000_mono_corr07_${LANE}_FAIL.txt"
exit 1
