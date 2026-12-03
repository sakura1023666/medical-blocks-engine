#!/usr/bin/env bash
# TEST_ONLY risk-mild round3: keep_frac=0.55, OR>1 gate, aim Model2 significant risk
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
STUDY="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
CFG="${STUDY}/config_environment_hashimoto_feiler2026.R"
LOGDIR="${STUDY}/reports"
STAMP="20261203_risk_mild"
CKPT="${STUDY}/checkpoints/_shared/main"
cd "$ROOT"
mkdir -p "$LOGDIR"

SKIP_SHARED="${1:-}"

if [[ "$SKIP_SHARED" != "--from-inject" ]]; then
  echo "[0] clear shared checkpoints" | tee "${LOGDIR}/feiler_${STAMP}_driver.log"
  rm -f "${CKPT}"/*.rds

  echo "[1] shared full" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
  Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${STAMP}_shared.log" 2>&1
else
  echo "[1] skip shared (resume)" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
fi

echo "[2] inject clinical_gate -> select_vocs_glm" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript --vanilla /tmp/inject_gate_glm.R | tee -a "${LOGDIR}/feiler_${STAMP}_shared.log"

echo "[3] workers+tail" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/run_environment_hashimoto_feiler2026_batch.R \
  --config "$CFG" --workers auto --no-skip \
  > "${LOGDIR}/feiler_${STAMP}_workers_tail.log" 2>&1

echo "[4] Fig1" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/rebuild_hashimoto_fig1_feiler.R \
  > "${LOGDIR}/feiler_${STAMP}_fig1.log" 2>&1 || true

echo "[5] export" | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
Rscript run/environment/export_hashimoto_feiler2026_full_checklist.R \
  > "${LOGDIR}/feiler_${STAMP}_export.log" 2>&1

echo DONE | tee -a "${LOGDIR}/feiler_${STAMP}_driver.log"
grep -A12 "Overall rows\|Exposure" "${LOGDIR}/feiler_${STAMP}_fig1.log" | head -30 || true
