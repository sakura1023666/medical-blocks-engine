#!/usr/bin/env Rscript
# 重跑 PAMM（修 offset/PED）并输出 fcimb Fig5/6 四面板
#   Rscript run/trajectory_prognosis/rerun_index_pamm_fcimb.R --index GPR

suppressPackageStartupMessages({ options(warn = 1) })

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}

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
source("Blocks/26_trajectory/30block_trajectory_pamm.R")

Sys.setenv(SMOKE_NO_FEISHU = "1", MEDICAL_BLOCKS_AUTO_PUB_QC = "0")

ix <- .get("--index", "GPR")
proj <- .get("--proj", "G:/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177")
if (!dir.exists(proj) && grepl("^[Gg]:/", proj)) {
  alt <- sub("^[Gg]:", "/mnt/g", proj)
  if (dir.exists(alt)) proj <- alt
}
.cfg_cli <- .get("--config", "")
.cfg_use <- if (nzchar(.cfg_cli) && file.exists(.cfg_cli)) {
  .cfg_cli
} else if (grepl("41_AP|/AP/|ap_mimic", proj, ignore.case = TRUE)) {
  "configs/config_trajectory_prognosis_ap_mimic_jlcm_batch.R"
} else if (grepl("67_AHF|AHF", proj, ignore.case = TRUE)) {
  "configs/config_trajectory_prognosis_ahf_jlcm_batch.R"
} else {
  "configs/config_trajectory_prognosis_copd_jlcm_batch.R"
}
source(.cfg_use)
config$feishu$enable <- FALSE
if (is.null(config$project)) config$project <- list()
config$project$output_dir <- proj

ck_root <- file.path(proj, "checkpoints/by_index", ix)
out_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
if (!dir.exists(out_root)) stop("缺少指标根: ", out_root)

config$trajectory_pamm$index_vars <- ix
config$trajectory_pamm$export_figures <- TRUE
config$trajectory_pamm$plot_landmarks <- c(2, 5, 12)
config$trajectory_jlcm$index_vars <- ix

.run_one <- function(db) {
  cli::cli_h1("PAMM {toupper(db)}")
  prev <- file.path(ck_root, db, "trajectory_pamm.rds")
  if (!file.exists(prev)) prev <- file.path(ck_root, db, "trajectory_km_class.rds")
  if (!file.exists(prev)) stop("无 checkpoint: ", db)
  packed <- readRDS(prev)
  ctx <- packed$ctx %||% packed
  ctx$config <- config
  ctx$config$project$database <- if (identical(db, "mimic")) "MIMIC" else "eICU"
  db_out <- file.path(out_root, db)
  step_out <- file.path(db_out, "step25_trajectory_pamm")
  dir.create(file.path(step_out, "Figures"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(step_out, "Tables", "PAMM"), recursive = TRUE, showWarnings = FALSE)
  ctx$root_output_dir <- db_out
  ctx$output_dir <- step_out
  ctx$output_dir_tables <- file.path(step_out, "Tables")
  ctx$output_dir_figures <- file.path(step_out, "Figures")
  ctx$config$project$output_dir <- db_out

  # 确保 imputed 在
  if (is.null(ctx$data$imputed) || !nrow(ctx$data$imputed)) {
    mi <- file.path(db_out, "step06_imputation/D01_AfterMI_Data.RData")
    if (file.exists(mi)) {
      e <- new.env(parent = emptyenv()); load(mi, envir = e)
      ctx$data$imputed <- e$imputed %||% e$data %||% e[[ls(e)[1]]]
    }
  }

  ctx <- block_trajectory_pamm(ctx)
  saveRDS(list(ctx = ctx, saved_at = Sys.time(), block = "trajectory_pamm"),
          file.path(ck_root, db, "trajectory_pamm.rds"))

  src <- list.files(file.path(step_out, "Figures"), pattern = "PAMM.*\\.pdf$", full.names = TRUE)
  if (!length(src)) {
    cli::cli_alert_danger("{toupper(db)}: 无 PAMM PDF")
    return(invisible(FALSE))
  }
  src <- src[which.max(file.info(src)$mtime)]
  dest_name <- if (identical(db, "mimic"))
    "Figure 5-MIMIC. PAMM time-varying association.pdf"
  else
    "Figure 6-eICU. PAMM time-varying association.pdf"
  dest <- file.path(db_out, "Figures", dest_name)
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  file.copy(src, dest, overwrite = TRUE)
  file.copy(src, file.path(db_out, "Figures", sprintf("Figure PAMM %s fcimb panels.pdf", ix)), overwrite = TRUE)
  cli::cli_alert_success("{toupper(db)} → {.file {dest}}")
  invisible(TRUE)
}

.run_one("mimic")
.has_eicu <- dir.exists(file.path(out_root, "eicu")) && (
  file.exists(file.path(ck_root, "eicu", "trajectory_pamm.rds")) ||
    file.exists(file.path(ck_root, "eicu", "trajectory_km_class.rds")) ||
    file.exists(file.path(ck_root, "eicu", "imputation.rds"))
)
if (isTRUE(.has_eicu)) {
  tryCatch(.run_one("eicu"), error = function(e) {
    cli::cli_alert_warning("eICU PAMM 跳过: {conditionMessage(e)}")
  })
} else {
  cli::cli_alert_warning("无 eICU → 仅重跑 MIMIC PAMM（Fig5）")
}
cli::cli_alert_success("PAMM 重跑完成（{ix}）")
