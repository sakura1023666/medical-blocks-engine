#!/usr/bin/env bash
# 续跑 n=696：bkmr_fit 已 POSITIVE；补 analysis → 仅阳才整理 KEEP Results_Summary。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
SIDE_WIN="${STUDY_WIN}/checkpoints/_side_n696/main"
KEEP_WIN="${STUDY_WIN}/by_unit/Hashimoto_Env_Feiler2026/KEEP_n696_detect25_toxin35_20261207_1404/Results_Summary"
LOGDIR="${STUDY_MNT}/reports"
RS="/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
cd "$ROOT"

run_side () {
  local src="$1" log="$2"
  "$RS" --vanilla -e "Sys.setenv(HASHIMOTO_SIDE_CKPT=\"${SIDE_WIN}\", HASHIMOTO_SIDE_RS=\"${KEEP_WIN}\", MEDICAL_BLOCKS_ROOT='E:/01block/01Block-new-Final'); source('${src}')" \
    > "$log" 2>&1
}

echo "[n696] bkmr_analysis resume $(date -Is)" | tee -a "${LOGDIR}/feiler_n696_finish.log"
run_side "E:/01block/01Block-new-Final/run/environment/_finish_hashimoto_n696_bkmr_analysis.R" \
  "${LOGDIR}/feiler_n696_analysis.log"
tail -5 "${LOGDIR}/feiler_n696_analysis.log" | tee -a "${LOGDIR}/feiler_n696_finish.log"

echo "[n696] curate Results_Summary $(date -Is)" | tee -a "${LOGDIR}/feiler_n696_finish.log"
run_side "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig1_feiler.R" "${LOGDIR}/feiler_n696_fig1.log"
run_side "E:/01block/01Block-new-Final/run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R" "${LOGDIR}/feiler_n696_fig2.log"
run_side "E:/01block/01Block-new-Final/run/environment/export_hashimoto_feiler2026_full_checklist.R" "${LOGDIR}/feiler_n696_export.log"
run_side "E:/01block/01Block-new-Final/run/environment/curate_hashimoto_feiler2026_delivery.R" "${LOGDIR}/feiler_n696_curate.log"
run_side "E:/01block/01Block-new-Final/run/environment/redraw_hashimoto_fig_s1_feiler_style.R" "${LOGDIR}/feiler_n696_s1.log" || true

"$RS" --vanilla -e "Sys.setenv(HASHIMOTO_SIDE_CKPT=\"${SIDE_WIN}\", HASHIMOTO_SIDE_RS=\"${KEEP_WIN}\"); source('E:/01block/01Block-new-Final/run/environment/_assert_hashimoto_side_summary.R')" \
  | tee "${LOGDIR}/feiler_n696_assert.txt"
echo "SUCCESS n696 summary" | tee -a "${LOGDIR}/feiler_n696_finish.log"
