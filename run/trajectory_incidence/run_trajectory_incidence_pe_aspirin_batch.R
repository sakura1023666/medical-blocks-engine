#!/usr/bin/env Rscript
# 子痫前期联合轨迹发病 batch（三锚包并行，默认 2 workers）
# 每锚 = 1 主指标 + 2 伴随 → 2 套联合（对标 Liu 2026 TyG×BMI / TyG×WHtR）
#
#   Rscript run/trajectory_incidence/prepare_pe_aspirin_master.R
#   Rscript run/trajectory_incidence/resolve_pe_aspirin_covariates.R
#   Rscript run/trajectory_incidence/run_trajectory_incidence_pe_aspirin_batch.R --workers 2
#   Rscript run/trajectory_incidence/run_trajectory_incidence_pe_aspirin_batch.R --shared-only
#   Rscript run/trajectory_incidence/run_trajectory_incidence_pe_aspirin_batch.R --only-unit anchor_SII

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f  <- grep("^--file=", ca, value = TRUE)
  if (length(f)) dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
  else normalizePath(getwd(), winslash = "/")
}
.parse_batch_args <- function(args) {
  opts <- list(config = NULL, workers = NULL, shared_only = FALSE, only_unit = NULL, skip_existing = TRUE)
  i <- 1L
  while (i <= length(args)) {
    a <- args[[i]]
    if (a == "--config" && i < length(args)) { opts$config <- trimws(args[[i + 1L]]); i <- i + 2L
    } else if (a == "--workers" && i < length(args)) {
      opts$workers <- if (tolower(trimws(args[[i + 1L]])) == "auto") "auto" else as.integer(args[[i + 1L]])
      i <- i + 2L
    } else if (a == "--shared-only") { opts$shared_only <- TRUE; i <- i + 1L
    } else if (a == "--only-unit" && i < length(args)) {
      opts$only_unit <- trimws(strsplit(args[[i + 1L]], ",", fixed = TRUE)[[1L]]); i <- i + 2L
    } else if (a == "--no-skip") { opts$skip_existing <- FALSE; i <- i + 1L
    } else { i <- i + 1L }
  }
  opts
}

script_path <- .init_script_dir()
root <- if (basename(dirname(script_path)) == "run")
  normalizePath(file.path(script_path, "..", ".."), winslash = "/") else script_path
setwd(root)

args <- commandArgs(trailingOnly = TRUE)
run_opts <- .parse_batch_args(args)
config_path <- normalizePath(
  run_opts$config %||% file.path(root, "configs/config_trajectory_incidence_pe_aspirin_batch.R"),
  winslash = "/", mustWork = TRUE
)

source(file.path(root, "R/feishu_env.R")); feishu_load_dotenv(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/pipeline_runner.R"))
source(file.path(root, "R/study_batch_runner.R"))
source(file.path(root, "R/rscript_study.R"))
source(config_path)

# master 缺失则自动 prepare（用与 batch 同一 Rscript，避免 WSL/Win 混用）
.raw <- config$data$rawdata_path
.raw_ok <- !is.null(.raw) && nzchar(.raw) && file.exists(.raw)
if (!.raw_ok) {
  # 兼容盘符 / WSL 双路径：config 指向 /mnt/g 时试 G:
  .alts <- unique(c(
    .raw,
    sub("^/mnt/g/", "G:/", as.character(.raw %||% "")),
    sub("^/mnt/e/", "E:/", as.character(.raw %||% "")),
    file.path("G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/data",
              "master_wide.rds")
  ))
  .hit <- .alts[vapply(.alts, function(p) nzchar(p) && file.exists(p), logical(1))]
  if (length(.hit)) {
    config$data$rawdata_path <- .hit[[1L]]
    .raw_ok <- TRUE
    cli::cli_alert_info("master 路径纠正为 {.path {config$data$rawdata_path}}")
  }
}
if (!.raw_ok) {
  cli::cli_alert_warning("缺 master_wide.rds，自动 prepare…")
  .rs <- if (exists("study_rscript_bin", mode = "function")) {
    study_rscript_bin()
  } else {
    Sys.getenv("RSCRIPT", unset = Sys.getenv("Rscript", unset = "Rscript"))
  }
  system2(
    .rs,
    shQuote(file.path(root, "run/trajectory_incidence/prepare_pe_aspirin_master.R")),
    stdout = TRUE, stderr = TRUE
  )
  if (!file.exists(config$data$rawdata_path) &&
      file.exists("G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/data/master_wide.rds")) {
    config$data$rawdata_path <-
      "G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/data/master_wide.rds"
  }
  if (!file.exists(config$data$rawdata_path))
    stop("prepare 后仍无 master: ", config$data$rawdata_path)
}

if (identical(Sys.getenv("SMOKE_NO_FEISHU", ""), "1")) config$feishu$enable <- FALSE
run_opts$workers <- run_opts$workers %||% (config$study_batch$parallel_workers %||% 2L)
run_opts$skip_existing <- isTRUE(run_opts$skip_existing %||% config$study_batch$skip_existing %||% TRUE)
options(cli.hyperlink = FALSE, warn = 1)

cli::cli_alert_info(
  "PE 联合轨迹 batch | units={paste(config$study_batch$units, collapse=', ')} | workers={run_opts$workers}"
)
run_study_batch(root, config, pipeline_shared, pipeline_unit = pipeline_unit,
                run_opts = run_opts, config_path = config_path)
# 交付收口：Methods / 软件版本 / Data / 项目信息 / 白名单。中期须等 wx04 P0=0。
source(file.path(root, "R/tj_joint_pe_delivery_finalize.R"))
.batch_out <- if (exists(".batch_root")) .batch_root else config$project$output_dir
tj_joint_pe_finalize_batch(.batch_out, root = root)
