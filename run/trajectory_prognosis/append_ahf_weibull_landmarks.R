#!/usr/bin/env Rscript
# AHF Sodium/eGFR：补跑 / 重跑 Weibull dynamic-compare landmarks，对齐 Fig S2 Days 1–14。
#   Rscript run/trajectory_prognosis/append_ahf_weibull_landmarks.R --index Sodium --db mimic --landmarks 1,2
#   Rscript run/trajectory_prognosis/append_ahf_weibull_landmarks.R --index Sodium --db eicu --landmarks 1:14 --full
#   Rscript run/trajectory_prognosis/append_ahf_weibull_landmarks.R --index eGFR --db both --landmarks 1,2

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

source("R/utils.R")
source("R/pipeline_runner.R")
source("configs/indices/composite_index_vars.R")
source("Blocks/53_trajectory_prognosis_full/02block_trajectory_weibull_compare.R")
if (file.exists("R/trajectory_survival_utils.R")) source("R/trajectory_survival_utils.R")
Sys.setenv(SMOKE_NO_FEISHU = "1", MEDICAL_BLOCKS_AUTO_PUB_QC = "0", AHF_TRAJ_COHORT = "intersect_ge3")
source("configs/config_trajectory_prognosis_ahf_jlcm_batch.R")
config$feishu$enable <- FALSE

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}
.parse_lms <- function(s) {
  s <- trimws(s)
  if (grepl(":", s, fixed = TRUE)) {
    ab <- as.integer(strsplit(s, ":", fixed = TRUE)[[1]])
    return(seq.int(ab[[1]], ab[[2]]))
  }
  as.integer(strsplit(s, "[,;\\s]+")[[1]])
}

ix <- .get("--index", "Sodium")
ng <- as.integer(.get("--ng", "2"))
boot_n <- as.integer(.get("--boot-n", "2000"))
perm_n <- as.integer(.get("--perm-n", "2000"))
new_lms <- .parse_lms(.get("--landmarks", "1,2"))
full_replace <- "--full" %in% .args
db_arg <- tolower(.get("--db", "both"))
dbs <- if (identical(db_arg, "both")) c("mimic", "eicu") else db_arg

proj <- .get("--proj", "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3")
if (!dir.exists(proj)) proj <- "G:/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"

out_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
ck_root <- file.path(proj, "checkpoints/by_index", ix)
disc_model_dir <- file.path(out_root, "mimic/step14_trajectory_jlcm/Data")
cov_lock <- as.character(config$trajectory_jlcm$covariate_vars)
# AHF 发表锁定集（与 rebuild 一致；Hemoglobin 外验常缺则用 config 集）
if (grepl("67_AHF|AHF", proj, ignore.case = TRUE))
  cov_lock <- c("APSIII", "CHARLSON", "Weight", "HR")

.merge_write <- function(old_csv, new_df, outs, replace_all = FALSE) {
  if (isTRUE(replace_all)) {
    out <- new_df[order(new_df$landmark), , drop = FALSE]
  } else {
    old <- if (file.exists(old_csv)) utils::read.csv(old_csv, stringsAsFactors = FALSE) else NULL
    keep_old <- if (!is.null(old)) old[!old$landmark %in% new_df$landmark, , drop = FALSE] else NULL
    out <- if (is.null(keep_old) || !nrow(keep_old)) new_df else rbind(keep_old, new_df)
    out <- out[order(out$landmark), , drop = FALSE]
  }
  rownames(out) <- NULL
  for (p in outs) {
    dir.create(dirname(p), recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(out, p, row.names = FALSE)
    cli::cli_alert_info("写 {p} (n={nrow(out)})")
  }
  out
}

.run_db <- function(db) {
  cli::cli_h1("{toupper(db)} · {ix} · landmarks {paste(new_lms, collapse=',')} · boot={boot_n}")
  db_out <- file.path(out_root, db)
  step_out <- file.path(db_out, "step21_trajectory_weibull_compare")
  dir.create(file.path(step_out, "Tables"), recursive = TRUE, showWarnings = FALSE)

  # 优先带 dynpred_newdata 的 ck（eICU 外验长表），再回退 weibull/jlcm
  ck_cands <- c(
    file.path(ck_root, db, "trajectory_dynpred.rds"),
    file.path(ck_root, db, "step13_trajectory_dynpred.rds"),
    file.path(ck_root, db, "step05_trajectory_dynpred.rds"),
    file.path(ck_root, db, "ahf_egfr_force_ng2.rds"),
    file.path(ck_root, db, "trajectory_weibull_compare.rds"),
    file.path(ck_root, db, "step16_trajectory_weibull_compare.rds")
  )
  ck_w <- ck_cands[file.exists(ck_cands)][1]
  if (!length(ck_w) || is.na(ck_w)) stop(db, ": 缺可用 checkpoint")
  cli::cli_alert_info("load ctx ← {basename(ck_w)}")
  packed <- readRDS(ck_w)
  ctx <- packed$ctx %||% packed

  e <- new.env(parent = emptyenv())
  jlcm_rdata <- file.path(disc_model_dir, paste0("D01_jlcm_", ix, "_models.RData"))
  if (!file.exists(jlcm_rdata)) stop("缺发现集 JLCM RData: ", jlcm_rdata)
  load(jlcm_rdata, envir = e)

  pack <- ctx$results$trajectory_jlcm_models[[ix]]
  md <- pack$model_data_final
  # eICU：jlcm_models 常残留发现集 model_data；优先用 dynpred_newdata（外验长表）
  if (identical(db, "eicu")) {
    nd <- ctx$results$trajectory_dynpred_newdata[[ix]]
    if (is.list(nd) && is.data.frame(nd$model_data_final) && nrow(nd$model_data_final)) {
      md <- nd$model_data_final
      cli::cli_alert_info("eICU 使用 trajectory_dynpred_newdata model_data (n_id={length(unique(md$subject_id))})")
    }
  }
  if (is.null(md) || !nrow(md)) {
    if (!is.null(e$model_data_final) && identical(db, "mimic")) {
      md <- e$model_data_final
    } else {
      stop(db, ": 无 model_data_final（请先跑 JLCM/外验赋值与 dynpred）")
    }
  }
  # 防御：eICU 人数不应≈发现集
  if (identical(db, "eicu")) {
    n_id <- length(unique(md$subject_id))
    if (is.finite(n_id) && n_id > 3000L)
      cli::cli_alert_warning("eICU model_data n_id={n_id} 像发现集残留，请核 dynpred_newdata")
  }
  for (cv in cov_lock) {
    if (!cv %in% names(md) || all(!is.finite(suppressWarnings(as.numeric(md[[cv]]))))) {
      med <- stats::median(suppressWarnings(as.numeric(e$model_data_final[[cv]])), na.rm = TRUE)
      md[[cv]] <- med
    }
  }
  ctx$results$trajectory_jlcm_models[[ix]] <- list(
    models = e$models_list_with_cov,
    model_data_final = md,
    covariate_vars_used = cov_lock
  )

  cfg <- config
  cfg$trajectory_jlcm$covariate_vars <- cov_lock
  cfg$trajectory_jlcm$covariate_vars_from_vif <- FALSE
  cfg$trajectory_weibull_compare$index_vars <- ix
  cfg$trajectory_weibull_compare$jlcm_ng <- ng
  cfg$trajectory_weibull_compare$landmarks <- new_lms
  cfg$trajectory_weibull_compare$min_unique_time_for_dynpred <- 1L
  cfg$trajectory_weibull_compare$min_unique_time_pad_to <- 3L
  cfg$trajectory_weibull_compare$pad_early_landmark_history <- TRUE
  cfg$trajectory_weibull_compare$boot_n <- boot_n
  cfg$trajectory_weibull_compare$perm_n <- perm_n
  cfg$trajectory_weibull_compare$covariate_vars <- cov_lock
  cfg$trajectory_weibull_compare$pause_enable <- FALSE
  cfg$trajectory_weibull_compare$pause_on_no_output <- FALSE
  cfg$project$database <- if (identical(db, "mimic")) "MIMIC" else "eICU"
  cfg$project$output_dir <- db_out
  cfg$trajectory$jlcm_model_dir <- disc_model_dir
  ctx$config <- cfg
  ctx$root_output_dir <- db_out
  ctx$output_dir <- step_out
  ctx$output_dir_tables <- file.path(step_out, "Tables")
  ctx$output_dir_figures <- file.path(step_out, "Figures")
  dir.create(ctx$output_dir_figures, recursive = TRUE, showWarnings = FALSE)

  ctx <- block_trajectory_weibull_compare(ctx)
  new_df <- ctx$results$trajectory_weibull_compare[[ix]]
  if (is.null(new_df) || !nrow(new_df)) stop(db, ": 无新结果")

  csv_name <- paste0("Table_Weibull_Dynamic_Compare_", ix, ".csv")
  old_cands <- c(
    file.path(db_out, "Tables", csv_name),
    file.path(db_out, "Tables/_archive", csv_name),
    file.path(step_out, "Tables", csv_name),
    if (identical(db, "eicu"))
      file.path(out_root, "summary_results/Tables", paste0("Table_Weibull_Dynamic_Compare_", ix, "_eICU.csv"))
    else
      file.path(out_root, "summary_results/Tables", paste0("Table_Weibull_Dynamic_Compare_", ix, "_MIMIC.csv"))
  )
  old_cands <- old_cands[file.exists(old_cands)]
  old_csv <- if (!length(old_cands)) {
    file.path(db_out, "Tables", csv_name)
  } else {
    sc <- vapply(old_cands, function(f) {
      d <- tryCatch(utils::read.csv(f, stringsAsFactors = FALSE), error = function(e) NULL)
      if (is.null(d) || !"landmark" %in% names(d)) return(-Inf)
      sum(is.finite(d$auc_dyn))
    }, numeric(1))
    old_cands[[which.max(sc)]]
  }

  outs <- unique(c(
    file.path(step_out, "Tables", csv_name),
    file.path(db_out, "Tables", csv_name),
    file.path(db_out, "Tables/_archive", csv_name),
    if (identical(db, "eicu"))
      file.path(out_root, "summary_results/Tables", paste0("Table_Weibull_Dynamic_Compare_", ix, "_eICU.csv"))
    else
      file.path(out_root, "summary_results/Tables", paste0("Table_Weibull_Dynamic_Compare_", ix, "_MIMIC.csv"))
  ))

  # eICU 原先空表：用 --full 整表替换
  do_full <- isTRUE(full_replace) ||
    (!file.exists(old_csv)) ||
    {
      od <- tryCatch(utils::read.csv(old_csv, stringsAsFactors = FALSE), error = function(e) NULL)
      is.null(od) || !nrow(od) || !any(is.finite(od$auc_dyn))
    }
  merged <- .merge_write(old_csv, new_df, outs, replace_all = do_full)
  print(merged[, intersect(c("landmark", "n_landmark", "auc_dyn", "auc_weib", "p_auc"), names(merged))])

  ctx$results$trajectory_weibull_compare[[ix]] <- merged
  saveRDS(
    list(ctx = ctx, saved_at = Sys.time(), block = "trajectory_weibull_compare"),
    file.path(ck_root, db, "trajectory_weibull_compare.rds")
  )
  invisible(merged)
}

for (db in dbs) .run_db(db)
cli::cli_alert_success("AHF {ix} Weibull landmarks 完成；请重画 Figure S2")
