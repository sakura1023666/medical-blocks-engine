#!/usr/bin/env bash
set +e
PROJ=/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3
LOGDIR=/mnt/e/01block/01Block-new-Final/tmp/fcimb_ahf_align
ROOT=/mnt/e/01block/01Block-new-Final
cd "$ROOT"
export MEDICAL_BLOCKS_MIDTERM_CLIENT=黄世杰
export MEDICAL_BLOCKS_MIDTERM_WRITE_DATE=0
export SMOKE_NO_FEISHU=1
export MEDICAL_BLOCKS_AUTO_PUB_QC=0

for ix in Sodium eGFR; do
  echo "======== START $ix $(date) ========" | tee -a "$LOGDIR/master.log"
  NG=$(head -1 "$PROJ/by_index/【success】$ix/mimic/Tables/Summary/optimal_ng_${ix}.txt" | tr -d "[:space:]")
  export MEDICAL_BLOCKS_FCIMB_NG="$NG"
  echo "ng=$NG" | tee -a "$LOGDIR/master.log"

  Rscript --vanilla run/trajectory_prognosis/redraw_fcimb_fig1_trajectory.R --index "$ix" --proj "$PROJ" >"$LOGDIR/${ix}_fig1.log" 2>&1
  echo "fig1 exit=$?" | tee -a "$LOGDIR/master.log"
  Rscript --vanilla run/trajectory_prognosis/redraw_fcimb_fig2_landmark_km.R --index "$ix" --proj "$PROJ" >"$LOGDIR/${ix}_fig2.log" 2>&1
  echo "fig2 exit=$?" | tee -a "$LOGDIR/master.log"
  Rscript --vanilla run/trajectory_prognosis/rerun_index_dynpred_fcimb.R --index "$ix" --proj "$PROJ" --ng "$NG" >"$LOGDIR/${ix}_dynpred.log" 2>&1
  echo "dynpred exit=$?" | tee -a "$LOGDIR/master.log"

  MEDICAL_BLOCKS_SKIP_MIDTERM=1 Rscript --vanilla run/trajectory_prognosis/build_fcimb_summary_results.R --index "$ix" --proj "$PROJ" --skip-midterm >"$LOGDIR/${ix}_build1.log" 2>&1
  echo "build1 exit=$?" | tee -a "$LOGDIR/master.log"

  Rscript --vanilla run/trajectory_prognosis/rebuild_wpr_fcimb_tables.R --index "$ix" --proj "$PROJ" --covs "APSIII,CHARLSON,Weight,HR" >"$LOGDIR/${ix}_tables.log" 2>&1
  echo "tables exit=$?" | tee -a "$LOGDIR/master.log"
  Rscript --vanilla run/trajectory_prognosis/rebuild_wpr_s7s11_rubin.R --index "$ix" --proj "$PROJ" --covs "APSIII,CHARLSON,Weight,HR" >"$LOGDIR/${ix}_s7s11.log" 2>&1
  echo "s7s11 exit=$?" | tee -a "$LOGDIR/master.log"

  python3 run/trajectory_prognosis/redraw_wpr_fig_s2_fcimb_style.py --index "$ix" --proj "$PROJ" >"$LOGDIR/${ix}_s2.log" 2>&1
  echo "s2 exit=$?" | tee -a "$LOGDIR/master.log"
  python3 run/trajectory_prognosis/redraw_wpr_fig_s3_fcimb_contour.py --index "$ix" --proj "$PROJ" >"$LOGDIR/${ix}_s3.log" 2>&1
  echo "s3 exit=$?" | tee -a "$LOGDIR/master.log"

  PDF="$PROJ/by_index/【success】$ix/summary_results/Figures/pdf"
  rm -f "$PDF/Figure S2. Piecewise Cox cut point search.pdf" 2>/dev/null
  if [ -f "$PDF/Figure S3. PAMM time-varying Log HR surface.pdf" ] && [ -f "$PDF/Figure S3. Missing value overview.pdf" ]; then
    mv -f "$PDF/Figure S3. Missing value overview.pdf" "$PDF/Figure S12. Missing value overview.pdf" 2>/dev/null
  fi

  MEDICAL_BLOCKS_FCIMB_NG="$NG" MEDICAL_BLOCKS_MIDTERM_CLIENT=黄世杰 Rscript --vanilla run/trajectory_prognosis/build_fcimb_summary_results.R --index "$ix" --proj "$PROJ" --protect-tables >"$LOGDIR/${ix}_build_final.log" 2>&1
  echo "build_final exit=$?" | tee -a "$LOGDIR/master.log"

  echo "======== DONE $ix $(date) ========" | tee -a "$LOGDIR/master.log"
  ls "$PROJ/by_index/【success】$ix/summary_results" | tee -a "$LOGDIR/master.log"
  ls "$PROJ/by_index/【success】$ix/summary_results/Figures/pdf" | tee -a "$LOGDIR/master.log"
  ls "$PROJ/by_index/【success】$ix/summary_results/Tables" | tee -a "$LOGDIR/master.log"
done
echo ALL_DONE $(date) | tee -a "$LOGDIR/master.log"
