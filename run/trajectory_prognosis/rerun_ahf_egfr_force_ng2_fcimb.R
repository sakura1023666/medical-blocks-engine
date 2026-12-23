#!/usr/bin/env Rscript
# AHF eGFR：复用已有 m1–m6，强制 ng=2，重跑下游 + fcimb 收口
#
#   Rscript run/trajectory_prognosis/rerun_ahf_egfr_force_ng2_fcimb.R

suppressPackageStartupMessages({ options(warn = 1) })

.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)

`%||%` <- function(a, b) if (!is.null(a)) a else b

source("R/utils.R")
source("R/pipeline_runner.R")
source("R/study_batch_runner.R")
source("configs/indices/composite_index_vars.R")
if (file.exists("R/trajectory_survival_utils.R")) source("R/trajectory_survival_utils.R")
if (file.exists("R/trajectory_paper_tables.R")) source("R/trajectory_paper_tables.R")
source("Blocks/30_trajectory/02block_trajectory_jlcm.R")
source("Blocks/30_trajectory/13block_trajectory_lcmm_external_validate.R")
source("Blocks/30_trajectory/06block_trajectory_dynpred.R")
source("Blocks/30_trajectory/30block_trajectory_pamm.R")

Sys.setenv(
  SMOKE_NO_FEISHU = "1",
  MEDICAL_BLOCKS_AUTO_PUB_QC = "0",
  MEDICAL_BLOCKS_MIDTERM_CLIENT = "黄世杰",
  MEDICAL_BLOCKS_MIDTERM_WRITE_DATE = "0",
  MEDICAL_BLOCKS_FCIMB_NG = "2"
)
# AHF config（intersect_ge3 根由环境/配置决定）
Sys.setenv(AHF_TRAJ_COHORT = "intersect_ge3")
source("configs/config_trajectory_prognosis_ahf_jlcm_batch.R")
config$feishu$enable <- FALSE

ix <- "eGFR"
ng <- 2L
proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
if (!dir.exists(proj)) proj <- "G:/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
out_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
ck_root <- file.path(proj, "checkpoints/by_index", ix)
disc_model_dir <- file.path(out_root, "mimic/step14_trajectory_jlcm/Data")
stopifnot(dir.exists(out_root), dir.exists(disc_model_dir))

.unwrap <- function(m) {
  if (inherits(m, "Jointlcmm")) return(m)
  if (is.list(m) && inherits(m$best, "Jointlcmm")) return(m$best)
  m
}

.force_ng_config <- function(cfg) {
  cfg$trajectory_jlcm$auto_select_class_ng <- FALSE
  cfg$trajectory_jlcm$assign_class_ng <- ng
  cfg$trajectory_jlcm$prefer_final_ng <- ng
  cfg$trajectory_plot_jlcm$class_for_plot <- ng
  cfg$trajectory_plot_jlcm$use_optimal_class_ng <- FALSE
  cfg$trajectory_chisq$class_for_test <- ng
  cfg$trajectory_chisq$use_optimal_class_ng <- FALSE
  if (is.null(cfg$trajectory_dynpred$jlcm)) cfg$trajectory_dynpred$jlcm <- list()
  cfg$trajectory_dynpred$jlcm$prefer_ng <- ng
  cfg$trajectory_dynpred$jlcm$assessment_times <- c(3, 5, 7, 12)
  cfg$trajectory_dynpred$pred_scale <- "mortality"
  cfg$trajectory_dynpred_individual$jlcm_ng <- ng
  cfg$trajectory_weibull_compare$jlcm_ng <- ng
  if (is.null(cfg$trajectory_lcmm_external_validate)) cfg$trajectory_lcmm_external_validate <- list()
  cfg$trajectory_lcmm_external_validate$prefer_ng <- ng
  for (blk in c(
    "trajectory_baseline_by_class", "trajectory_plot_jlcm", "trajectory_km_class",
    "trajectory_dynpred", "trajectory_dynpred_individual", "trajectory_piecewise_cox",
    "trajectory_weibull_compare", "trajectory_subgroup_class", "trajectory_chisq",
    "trajectory_pamm", "trajectory_lcmm_external_validate"
  )) {
    if (!is.null(cfg[[blk]])) {
      cfg[[blk]]$pause_enable <- FALSE
      cfg[[blk]]$pause_on_no_output <- FALSE
      cfg[[blk]]$index_vars <- ix
    }
  }
  if (!is.null(cfg$trajectory)) {
    cfg$trajectory$index_vars <- ix
    cfg$trajectory$cycle <- 28L
    if (is.null(cfg$trajectory$jlcm)) cfg$trajectory$jlcm <- list()
    cfg$trajectory$jlcm$prefer_ng <- ng
    cfg$trajectory$jlcm$assessment_times <- c(3, 5, 7, 12)
  }
  cfg$project$output_dir <- proj
  cfg
}

.write_optimal_ng <- function() {
  paths <- c(
    file.path(out_root, "mimic/step14_trajectory_jlcm/Tables/Summary", paste0("optimal_ng_", ix, ".txt")),
    file.path(out_root, "mimic/Tables/Summary", paste0("optimal_ng_", ix, ".txt")),
    file.path(out_root, "Tables/Summary", paste0("optimal_ng_", ix, ".txt"))
  )
  for (p in paths) {
    dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE)
    writeLines(as.character(ng), p)
  }
  cli::cli_alert_success("optimal_ng_{ix}.txt → {ng}")
}

.write_class_from_mng <- function(ctx, id_col = "subject_id") {
  pack <- ctx$results$trajectory_jlcm_models[[ix]]
  if (is.null(pack) || is.null(pack$models)) stop("无 JLCM 模型包")
  m <- .unwrap(pack$models[[paste0("m", ng)]])
  if (is.null(m) || is.null(m$pprob)) stop("无 m", ng)
  pprob_df <- as.data.frame(m$pprob)
  class_assign <- pprob_df[, c("subject_id_num", "class")]
  model_data_final <- pack$model_data_final
  subj_class <- unique(model_data_final[, c(id_col, "subject_id_num")])
  subj_class <- merge(subj_class, class_assign, by = "subject_id_num", all.x = TRUE)
  subj_class <- subj_class[, c(id_col, "class")]
  names(subj_class)[2] <- "trajectory_class"
  subj_class$trajectory_class <- as.integer(subj_class$trajectory_class)
  idx_col <- paste0("trajectory_class_", ix)
  subj_class[[idx_col]] <- subj_class$trajectory_class
  cli::cli_alert_info(
    "m{ng} 分类: {paste(names(table(subj_class$trajectory_class)), table(subj_class$trajectory_class), sep='=', collapse=', ')}"
  )

  for (slot in c("imputed", "cleaned", "mapped")) {
    if (is.null(ctx$data[[slot]]) || !id_col %in% names(ctx$data[[slot]])) next
    tgt <- ctx$data[[slot]]
    tgt[[id_col]] <- as.character(tgt[[id_col]])
    drop <- intersect(c("trajectory_class", idx_col), names(tgt))
    if (length(drop)) tgt <- tgt[, setdiff(names(tgt), drop), drop = FALSE]
    sc <- subj_class
    sc[[id_col]] <- as.character(sc[[id_col]])
    tgt <- merge(tgt, sc, by = id_col, all.x = TRUE)
    ctx$data[[slot]] <- tgt
  }
  ctx$results[[paste0("trajectory_optimal_ng_", ix)]] <- ng
  ctx$results$trajectory_optimal_ng <- ng
  ctx
}

.load_jlcm_into_ctx <- function(ctx) {
  mf <- file.path(disc_model_dir, paste0("D01_jlcm_", ix, "_models.RData"))
  e <- new.env(parent = emptyenv())
  load(mf, envir = e)
  ctx$results$trajectory_jlcm_models[[ix]] <- list(
    models = e$models_list_with_cov,
    model_data_final = e$model_data_final
  )
  if (is.null(ctx$config$trajectory)) ctx$config$trajectory <- list()
  ctx$config$trajectory$jlcm_model_dir <- disc_model_dir
  ctx
}

.run_downstream <- function(db) {
  cli::cli_h1("{toupper(db)} · 强制 ng={ng}")
  db_out <- file.path(out_root, db)
  ck_db <- file.path(ck_root, db)
  dir.create(db_out, recursive = TRUE, showWarnings = FALSE)

  prev <- file.path(ck_db, "trajectory_jlcm.rds")
  if (!file.exists(prev)) prev <- file.path(ck_db, "step09_trajectory_jlcm.rds")
  if (identical(db, "eicu")) {
    # 外验从 multicollinearity_final / imputation 后续均可；优先 jlcm 前最后可用 ck
    prev2 <- file.path(ck_db, "multicollinearity_final.rds")
    if (file.exists(prev2)) prev <- prev2
    else if (!file.exists(prev))
      prev <- file.path(ck_db, "trajectory_km_class.rds")
  }
  if (!file.exists(prev)) stop("无 checkpoint: ", prev)
  packed <- readRDS(prev)
  ctx <- packed$ctx %||% packed
  ctx <- .load_jlcm_into_ctx(ctx)

  cfg <- .force_ng_config(config)
  cfg$project$database <- if (identical(db, "mimic")) "MIMIC" else "eICU"
  cfg$project$output_dir <- db_out
  cfg$project$mirror_pub_outputs_to_root <- TRUE
  ctx$config <- cfg
  ctx$root_output_dir <- db_out
  ctx$output_dir <- db_out
  ctx$output_dir_tables <- file.path(db_out, "Tables")
  ctx$output_dir_figures <- file.path(db_out, "Figures")
  dir.create(ctx$output_dir_tables, recursive = TRUE, showWarnings = FALSE)
  dir.create(ctx$output_dir_figures, recursive = TRUE, showWarnings = FALSE)

  id_col <- cfg$data$id_column %||% "subject_id"

  if (identical(db, "mimic")) {
    ctx <- .write_class_from_mng(ctx, id_col = id_col)
    if (exists("trajectory_export_posterior_classification_sci", mode = "function")) {
      m_g <- .unwrap(ctx$results$trajectory_jlcm_models[[ix]]$models[[paste0("m", ng)]])
      fp <- file.path(db_out, "Tables", "Table S8-MIMIC. Posterior classification table.xlsx")
      tryCatch(
        trajectory_export_posterior_classification_sci(
          ctx, m_g, fp,
          paste0("Table S8. Posterior classification table (", ix, ", MIMIC, ng=", ng, ")")
        ),
        error = function(e) cli::cli_alert_warning("后验表: {conditionMessage(e)}")
      )
    }
    blocks <- c(
      "trajectory_baseline_by_class", "trajectory_plot_jlcm", "trajectory_km_class",
      "trajectory_dynpred",
      "trajectory_piecewise_cox",
      "trajectory_subgroup_class", "trajectory_chisq", "trajectory_pamm"
    )
  } else {
    blocks <- c(
      "trajectory_lcmm_external_validate",
      "trajectory_baseline_by_class", "trajectory_plot_jlcm", "trajectory_km_class",
      "trajectory_dynpred",
      "trajectory_piecewise_cox",
      "trajectory_subgroup_class", "trajectory_chisq", "trajectory_pamm"
    )
  }

  pl <- list(
    name = paste0("ahf_egfr_ng2_", db),
    blocks = blocks,
    checkpoint = list(enable = TRUE, dir = ck_db)
  )
  ctx <- run_pipeline(
    .root,
    config = cfg,
    pipeline = pl,
    run_opts = list(initial_ctx = ctx, only = blocks)
  )
  saveRDS(
    list(ctx = ctx, saved_at = Sys.time(), block = "ahf_egfr_force_ng2", ng = ng),
    file.path(ck_db, "ahf_egfr_force_ng2.rds")
  )
  invisible(ctx)
}

# ── main ──────────────────────────────────────────────────────────────────────
.args_main <- commandArgs(trailingOnly = TRUE)
.eicu_only <- "--eicu-only" %in% .args_main
.write_optimal_ng()
if (!isTRUE(.eicu_only)) .run_downstream("mimic")
.run_downstream("eicu")

rbin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
# Fig1/2 + dynpred flush 命名 + PAMM + build
scripts <- c(
  "redraw_fcimb_fig1_trajectory.R",
  "redraw_fcimb_fig2_landmark_km.R",
  "rerun_index_dynpred_fcimb.R",
  "build_fcimb_summary_results.R"
)
for (s in scripts) {
  sp <- file.path(.root, "run/trajectory_prognosis", s)
  cli::cli_h2("fcimb: {s}")
  args <- c("--vanilla", sp, "--index", ix, "--proj", proj)
  if (identical(s, "rerun_index_dynpred_fcimb.R"))
    args <- c(args, "--ng", as.character(ng))
  if (identical(s, "build_fcimb_summary_results.R"))
    args <- c(args, "--skip-midterm")
  st <- system2(rbin, args = args, stdout = TRUE, stderr = TRUE)
  if (length(st)) cat(paste(utils::tail(st, 20), collapse = "\n"), "\n")
}

# AHF summary_all 锁定口径与 Sodium 一致：分段 Cox 为未调整 complete#1，不在此用 Rubin 覆盖 S7–S11
.ahf_locked <- grepl("67_AHF|AHF", proj, ignore.case = TRUE)
.table_scripts <- if (.ahf_locked) {
  "rebuild_wpr_fcimb_tables.R"
} else {
  c("rebuild_wpr_fcimb_tables.R", "rebuild_wpr_s7s11_rubin.R")
}
for (s in .table_scripts) {
  sp <- file.path(.root, "run/trajectory_prognosis", s)
  cli::cli_h2("tables: {s}")
  st <- system2(
    rbin,
    args = c(
      "--vanilla", sp, "--index", ix, "--proj", proj,
      "--covs", "APSIII,CHARLSON,Weight,HR"
    ),
    stdout = TRUE, stderr = TRUE
  )
  if (length(st)) cat(paste(utils::tail(st, 25), collapse = "\n"), "\n")
}

# S2/S3 + 清理非 WPR 附图 + finalize
sys_py <- Sys.which("python3")
if (nzchar(sys_py)) {
  for (py in c(
    "redraw_wpr_fig_s2_fcimb_style.py",
    "redraw_wpr_fig_s3_fcimb_contour.py"
  )) {
    cli::cli_h2("fig: {py}")
    system2(sys_py, c(
      file.path(.root, "run/trajectory_prognosis", py),
      "--index", ix, "--proj", proj
    ))
  }
}

.pdf <- file.path(out_root, "summary_results/Figures/pdf")
# 拷 PAMM 面板
.pamm_m <- file.path(out_root, "mimic/step25_trajectory_pamm/Figures",
                     sprintf("Figure PAMM %s fcimb panels.pdf", ix))
.pamm_e <- file.path(out_root, "eicu/step25_trajectory_pamm/Figures",
                     sprintf("Figure PAMM %s fcimb panels.pdf", ix))
if (file.exists(.pamm_m))
  file.copy(.pamm_m, file.path(.pdf, "Figure 5. PAMM time-varying association.pdf"), overwrite = TRUE)
if (file.exists(.pamm_e))
  file.copy(.pamm_e, file.path(.pdf, "Figure 6. PAMM time-varying association.pdf"), overwrite = TRUE)
unlink(file.path(.pdf, "Figure S2. Piecewise Cox cut point search.pdf"))
unlink(file.path(.pdf, "Figure S3. Missing value overview.pdf"))
unlink(file.path(.pdf, "Figure S12. Missing value overview.pdf"))
# in-hospital → 28-day 表名
.tab <- file.path(out_root, "summary_results/Tables")
for (role in c("derivation", "validation")) {
  num <- if (identical(role, "derivation")) "S9" else "S10"
  hosp <- file.path(
    .tab,
    sprintf("Table %s. Associations between %s exposure metrics and in-hospital mortality in the %s cohort.xlsx",
            num, ix, role)
  )
  d28 <- file.path(
    .tab,
    sprintf("Table %s. Associations between %s exposure metrics and 28-day mortality in the %s cohort.xlsx",
            num, ix, role)
  )
  if (file.exists(hosp) && !file.exists(d28)) file.rename(hosp, d28) else if (file.exists(hosp)) unlink(hosp)
}

st <- system2(
  rbin,
  args = c(
    "--vanilla",
    file.path(.root, "run/trajectory_prognosis/finalize_fcimb_summary_delivery.R"),
    "--dir", file.path(out_root, "summary_results"),
    "--index", ix, "--client", "黄世杰", "--no-date", "--ng", as.character(ng)
  ),
  stdout = TRUE, stderr = TRUE
)
if (length(st)) cat(paste(utils::tail(st, 15), collapse = "\n"), "\n")

cli::cli_alert_success("eGFR 已改为 ng=2 并完成 fcimb 收口 → {.file {out_root}}")
