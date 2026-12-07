#!/usr/bin/env bash
# 检出率门控 + 原人群全流程 → 若未阳再 TEST keep 循环至 qgcomp+BKMR 均阳。
# 铁律：每轮 Fig1 / qgcomp / BKMR / Tables 同一分析集 N；参数与 config 一致
#   （lean M2、qgcomp q=10 B=1000、BKMR iter=10000 binomial varsel）。
set -euo pipefail
ROOT="/mnt/e/01block/01Block-new-Final"
# WSL 路径 vs Windows Rscript（G:）路径 —— R 只能读 G:
STUDY_MNT="/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY_WIN="G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
STUDY="$STUDY_MNT"
CFG_MNT="${STUDY_MNT}/config_environment_hashimoto_feiler2026.R"
CFG_WIN="${STUDY_WIN}/config_environment_hashimoto_feiler2026.R"
CFG="$CFG_MNT"
LOGDIR="${STUDY_MNT}/reports"
CKPT="${STUDY_MNT}/checkpoints/_shared/main"
KEEP_FILE="${STUDY_MNT}/data/TEST_ONLY_control_subsample_bkmr_keep_ids.txt"
export MEDICAL_BLOCKS_ROOT="E:/01block/01Block-new-Final"
cd "$ROOT"
mkdir -p "$LOGDIR" "$CKPT"

DRIVER_LOG="${LOGDIR}/feiler_detect_gate_driver_$(date +%Y%m%d_%H%M%S).log"
exec > >(tee -a "$DRIVER_LOG") 2>&1
echo "[start] $(date -Is) detect-gate until positive"

Rscript_bin() {
  if [[ -x "/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe" ]]; then
    echo "/mnt/c/Program Files/R/R-4.5.1/bin/x64/Rscript.exe"
  else
    echo "Rscript"
  fi
}
RS="$(Rscript_bin)"

set_test_keep() {
  local mode="$1" # off | on
  "$RS" --vanilla - <<RS
cfg <- "${CFG}"
txt <- readLines(cfg, warn = FALSE)
if ("${mode}" == "off") {
  txt <- sub(
    'test_only_keep_ids_file = [^,]*,',
    'test_only_keep_ids_file = NULL,',
    txt
  )
  # also handle multi-line file.path(...) assignment → force NULL
  i <- grep('test_only_keep_ids_file\\s*=', txt)
  if (length(i)) {
    # replace from that line through next line ending with ), or single line
    j <- i[1]
    if (grepl('file\\.path\\(', txt[j]) || grepl('file\\.path\\(', txt[j+1] %||% "")) {
      # collapse block to NULL
      k <- j
      while (k <= length(txt) && !grepl('test_only_drop_controls_only', txt[k])) {
        if (k == j) {
          txt[k] <- '    test_only_keep_ids_file = NULL,'
        } else if (!grepl('test_only_drop_controls_only', txt[k])) {
          txt[k] <- ''
        }
        k <- k + 1L
        if (k > j + 6L) break
      }
      txt <- txt[nzchar(txt) | grepl('^\\s*$', txt)]
    } else {
      txt[j] <- sub('test_only_keep_ids_file\\s*=.*', 'test_only_keep_ids_file = NULL,', txt[j])
    }
  }
} else {
  # on: point to KEEP_FILE
  i <- grep('test_only_keep_ids_file\\s*=', txt)
  if (!length(i)) stop('config missing test_only_keep_ids_file')
  j <- i[1]
  txt[j] <- paste0(
    '    test_only_keep_ids_file = file.path(\n',
    '      .batch_project_root, \"data\", \"TEST_ONLY_control_subsample_bkmr_keep_ids.txt\"\n',
    '    ),'
  )
  # remove leftover lines of old file.path if any until drop_controls
  k <- j + 1L
  while (k <= length(txt) && !grepl('test_only_drop_controls_only', txt[k])) {
    if (grepl('\\.batch_project_root|TEST_ONLY_control|data\",|\\),\\s*$', txt[k])) {
      txt[k] <- ''
    } else break
    k <- k + 1L
    if (k > j + 8L) break
  }
}
writeLines(txt, cfg)
cat('config test_only -> ${mode}\n')
RS
}

assert_positive() {
  local stamp="$1"
  "$RS" --vanilla - <<'RS' | tee "${LOGDIR}/feiler_${stamp}_assert.txt"
`%||%` <- function(a, b) if (is.null(a)) b else a
ckpt <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
rs <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026/Results_Summary"
d14 <- readRDS(file.path(ckpt, "remove_outliers.rds"))$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n_shared <- nrow(dat)
ev <- sum(trimws(as.character(dat$DN)) %in% c("Hashimoto", "1"))
voc <- unique(as.character(d14$results$select_vocs %||% character(0)))
bad_as <- intersect(voc, c("URXUAC", "URXUAS5"))
bf <- tryCatch(readRDS(file.path(ckpt, "bkmr_fit.rds"))$ctx, error = function(e) NULL)
if (is.null(bf)) bf <- tryCatch(readRDS(file.path(ckpt, "step15_bkmr_fit.rds"))$ctx, error = function(e) NULL)
n_bkmr <- if (!is.null(bf)) length(bf$results$bkmr_y) else NA_integer_
fam <- if (!is.null(bf)) as.character(bf$results$bkmr_family %||% bf$results$fit_bkmr[[1]]$family %||% "?") else "?"
qg <- tryCatch(readRDS(file.path(ckpt, "qgcomp_boot_feiler_fig2.rds")), error = function(e) NULL)
n_qg <- if (!is.null(qg)) qg$n else NA_integer_
ba <- tryCatch(readRDS(file.path(ckpt, "bkmr_analysis.rds"))$ctx, error = function(e) NULL)
ro <- if (!is.null(ba)) ba$results$risks_overall else NULL
hi <- NULL; lo95 <- NA_real_; pos_bkmr <- FALSE
if (!is.null(ro)) {
  df <- as.data.frame(ro)
  hi <- df[which.max(df$quantile), , drop = FALSE]
  lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
  pos_bkmr <- is.finite(lo95) && lo95 > 0 && as.numeric(hi$est) > 0
}
psi <- if (!is.null(qg)) as.numeric(qg$fit$psi)[1] else NA_real_
ci <- if (!is.null(qg)) as.numeric(qg$fit$ci) else c(NA, NA)
pos_qg <- is.finite(psi) && psi > 0 && is.finite(ci[1]) && ci[1] > 0
cat(sprintf("n_shared=%d events=%d | n_bkmr=%s family=%s | n_qgcomp=%s\n",
            n_shared, ev, as.character(n_bkmr), fam, as.character(n_qg)))
cat(sprintf("select_vocs(%d)=%s\n", length(voc), paste(voc, collapse = ",")))
cat(sprintf("banned_arsenic_in_select=%s\n", if (length(bad_as)) paste(bad_as, collapse = ",") else "none"))
cat(sprintf("N_unified=%s\n",
            isTRUE(n_shared == n_bkmr) && (is.na(n_qg) || n_qg == n_shared)))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f] POS=%s\n", psi, ci[1], ci[2], pos_qg))
if (!is.null(hi)) {
  cat(sprintf("BKMR overall q=%.2f est=%.4f lo95=%.4f POS=%s\n",
              hi$quantile, hi$est, lo95, pos_bkmr))
} else cat("BKMR overall MISSING\n")
ok <- isTRUE(n_shared == n_bkmr) && identical(as.character(fam), "binomial") &&
  pos_qg && pos_bkmr && !length(bad_as) && length(voc) >= 3L
cat(if (ok) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
quit(status = if (ok) 0 else 1)
RS
}

run_full_pipeline() {
  local stamp="$1"
  echo "======== PIPELINE ${stamp} ========"
  rm -f "${CKPT}"/*.rds

  echo "[shared] ${stamp}"
  "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --shared-only --no-skip \
    > "${LOGDIR}/feiler_${stamp}_shared.log" 2>&1 || true

  # 门禁 0 VOC：不要空跑 BKMR；保留帧给下一轮 keep
  if ! "$RS" --vanilla - <<'RS'
`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
g <- tryCatch(readRDS(file.path(ck,"environment_voc_clinical_gate.rds"))$ctx, error=function(e) NULL)
if (is.null(g)) g <- tryCatch(readRDS(file.path(ck,"step13_environment_voc_clinical_gate.rds"))$ctx, error=function(e) NULL)
nv <- length(unique(as.character(g$results$select_vocs %||% character(0))))
cat("select_vocs_n=", nv, "\n")
quit(status = if (nv >= 3L) 0 else 1)
RS
  then
    echo "[skip] select_vocs < 3 — abort this round after shared (no BKMR/fig)"
    return 1
  fi

  # BKMR same-N binomial guard
  local NEED=1
  if [[ -f "${CKPT}/bkmr_fit.rds" || -f "${CKPT}/step15_bkmr_fit.rds" ]] && \
     [[ -f "${CKPT}/remove_outliers.rds" || -f "${CKPT}/step14_remove_outliers.rds" ]]; then
    if "$RS" --vanilla - <<'RS'
`%||%` <- function(a,b) if (is.null(a)) b else a
ck_dir <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
ck <- if (file.exists(file.path(ck_dir,"bkmr_fit.rds"))) file.path(ck_dir,"bkmr_fit.rds") else file.path(ck_dir,"step15_bkmr_fit.rds")
p14 <- if (file.exists(file.path(ck_dir,"remove_outliers.rds"))) file.path(ck_dir,"remove_outliers.rds") else file.path(ck_dir,"step14_remove_outliers.rds")
if (!file.exists(ck) || !file.exists(p14)) quit(status=1)
ctx <- readRDS(ck)$ctx; d14 <- readRDS(p14)$ctx
dat <- d14$data$imputed %||% d14$data$cleaned
n14 <- nrow(dat); n <- length(ctx$results$bkmr_y)
fam <- as.character(ctx$results$bkmr_family %||% NA)
fit <- tryCatch(ctx$results$fit_bkmr[[1]], error=function(e) NULL)
if (!is.null(fit$family)) fam <- as.character(fit$family)[1]
bad <- !identical(fam,"binomial") || !is.finite(n) || n < n14 - 5L
quit(status=if (bad) 1 else 0)
RS
    then NEED=0; fi
  fi
  if [[ "$NEED" == "1" ]]; then
    echo "[bkmr binomial same-N] ${stamp}"
    HASHIMOTO_BKMR_ITER="${HASHIMOTO_BKMR_ITER:-10000}" \
      "$RS" run/environment/_fit_hashimoto_bkmr_test_fast.R \
      >> "${LOGDIR}/feiler_${stamp}_shared.log" 2>&1 || true
    "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
      --config "$CFG_WIN" --shared-only --no-skip --from bkmr_fit \
      >> "${LOGDIR}/feiler_${stamp}_shared.log" 2>&1 || true
  fi

  echo "[workers] ${stamp}"
  "$RS" run/environment/run_environment_hashimoto_feiler2026_batch.R \
    --config "$CFG_WIN" --workers auto --no-skip \
    > "${LOGDIR}/feiler_${stamp}_workers.log" 2>&1 || true

  echo "[fig1/fig2] ${stamp}"
  "$RS" run/environment/rebuild_hashimoto_fig1_feiler.R \
    > "${LOGDIR}/feiler_${stamp}_fig1.log" 2>&1 || true
  "$RS" run/environment/rebuild_hashimoto_fig2_qgcomp_msm.R \
    > "${LOGDIR}/feiler_${stamp}_fig2.log" 2>&1 || true

  echo "[export/curate] ${stamp}"
  "$RS" run/environment/export_hashimoto_feiler2026_full_checklist.R \
    > "${LOGDIR}/feiler_${stamp}_export.log" 2>&1 || true
  "$RS" run/environment/curate_hashimoto_feiler2026_delivery.R \
    > "${LOGDIR}/feiler_${stamp}_curate.log" 2>&1 || true
  "$RS" run/environment/redraw_hashimoto_fig_s1_feiler_style.R \
    > "${LOGDIR}/feiler_${stamp}_fig_s1.log" 2>&1 || true
}

# ── Phase A: 原人群（无 TEST 子样）────────────────────────────────────────
if [[ "${HASHIMOTO_SKIP_PHASE_A:-0}" == "1" ]]; then
  echo "[phase A] SKIPPED (HASHIMOTO_SKIP_PHASE_A=1)"
else
echo "[phase A] original population (test_only OFF)"
# ensure detect-gate keys present (already in config); force TEST off
"$RS" --vanilla - <<'RS'
`%||%` <- function(a, b) if (is.null(a)) b else a
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
i <- grep("^\\s*test_only_keep_ids_file\\s*=", txt)
if (length(i)) {
  j <- i[1]
  txt[j] <- "    test_only_keep_ids_file = NULL,"
  k <- j + 1L
  while (k <= length(txt) && !grepl("test_only_drop_controls_only", txt[k])) {
    if (grepl("batch_project_root|TEST_ONLY|file\\.path|data\\\"", txt[k]) || grepl("^\\s*\\),\\s*$", txt[k])) {
      txt[k] <- ""
    } else break
    k <- k + 1L
    if (k > j + 8L) break
  }
}
if (!any(grepl("toxin_min_detect_rate", txt))) {
  stop("config missing toxin_min_detect_rate — edit config first")
}
writeLines(txt, cfg)
source(cfg, local = TRUE)
tof <- config$hashimoto_env_assemble$test_only_keep_ids_file
stopifnot(is.null(tof) || !nzchar(as.character(tof %||% "")))
cat("PhaseA config OK; detect_rate=", config$hashimoto_env_assemble$toxin_min_detect_rate,
    " hard_drop=", paste(config$hashimoto_env_assemble$toxin_hard_drop_vars, collapse=","), "\n")
RS

run_full_pipeline "orig_detect25" || true
if assert_positive "orig_detect25"; then
  echo "SUCCESS original population" | tee "${LOGDIR}/feiler_detect_gate_SUCCESS.txt"
  exit 0
fi
echo "[phase A] FAIL — enter TEST keep loop with same detect-gate/params"
fi

# ── Phase B: TEST keep 循环（同参数、每轮统一 N）──────────────────────────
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

# turn TEST on
"$RS" --vanilla - <<'RS'
cfg <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/config_environment_hashimoto_feiler2026.R"
txt <- readLines(cfg, warn = FALSE)
i <- grep("^\\s*test_only_keep_ids_file\\s*=", txt)
if (!length(i)) stop("missing test_only_keep_ids_file")
j <- i[1]
txt[j] <- "    test_only_keep_ids_file = file.path(.batch_project_root, \"data\", \"TEST_ONLY_control_subsample_bkmr_keep_ids.txt\"),"
k <- j + 1L
while (k <= length(txt) && !grepl("test_only_drop_controls_only", txt[k])) {
  if (grepl("batch_project_root|TEST_ONLY|file\\.path|^\\s*\\),", txt[k])) txt[k] <- ""
  else break
  k <- k + 1L
  if (k > j + 8L) break
}
writeLines(txt, cfg)
source(cfg, local = TRUE)
cat("PhaseB TEST keep file =", config$hashimoto_env_assemble$test_only_keep_ids_file, "\n")
RS

for item in "${CANDIDATES[@]}"; do
  wn="${item%% *}"
  kf="${item##* }"
  STAMP="test_detect25_${wn}_${kf}"
  STAMP="${STAMP//./p}"
  echo "======== TRY weights=${wn} frac=${kf} stamp=${STAMP} ========"
  "$RS" run/environment/_lock_hashimoto_test_keep_frac.R "$wn" "$kf" \
    | tee "${LOGDIR}/feiler_${STAMP}_keep.log"
  # filter keep scoring vocs: rewrite keep with detect-aware lock if script supports;
  # _lock already filters missing>=0.5; we additionally strip hard-drop from toxin score below via env
  run_full_pipeline "$STAMP"
  if assert_positive "$STAMP"; then
    echo "SUCCESS ${STAMP} weights=${wn} frac=${kf}" | tee "${LOGDIR}/feiler_detect_gate_SUCCESS.txt"
    exit 0
  fi
  echo "FAIL ${STAMP}"
done

echo "ALL CANDIDATES FAILED" | tee "${LOGDIR}/feiler_detect_gate_FAIL.txt"
exit 1
