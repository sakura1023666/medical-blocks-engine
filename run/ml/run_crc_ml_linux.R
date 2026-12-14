#!/usr/bin/env Rscript
# Linux entry for CRC ML (no Windows Rscript.exe forward)

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    fp <- sub("^--file=", "", f[1L])
    if (nzchar(fp)) return(normalizePath(dirname(fp), winslash = "/"))
  }
  normalizePath(getwd(), winslash = "/")
}
.extract_config_arg <- function(args, default) {
  config_val <- default
  out <- character(0)
  i <- 1L
  while (i <= length(args)) {
    if (identical(args[[i]], "--config") && i < length(args)) {
      config_val <- trimws(args[[i + 1L]])
      i <- i + 2L
    } else {
      out <- c(out, args[[i]])
      i <- i + 1L
    }
  }
  list(config_path = config_val, args = out)
}

args_raw <- commandArgs(trailingOnly = TRUE)
cfg_result <- .extract_config_arg(args_raw, NA_character_)
if (is.na(cfg_result$config_path) || !nzchar(cfg_result$config_path)) {
  stop("need --config PATH", call. = FALSE)
}
config_path <- normalizePath(cfg_result$config_path, winslash = "/", mustWork = TRUE)
script_dir <- normalizePath(dirname(config_path), winslash = "/")
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(root)) root <- "/mnt/e/01block/01Block-new-Final"
root <- normalizePath(root, winslash = "/", mustWork = TRUE)
Sys.setenv(MEDICAL_BLOCKS_ROOT = root)
setwd(root)

source(file.path(root, "R/utils.R"))
source(file.path(root, "R/pipeline_runner.R"))
options(crc.config_path = config_path, ems.config_path = config_path)
source(config_path)

run_opts <- pipeline_parse_cli(cfg_result$args)
options(cli.hyperlink = FALSE)
options(warn = 1)
run_pipeline(root, config = config, pipeline = pipeline, run_opts = run_opts)
