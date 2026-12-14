#!/usr/bin/env Rscript
# Linux-native CRC 36m re-run with locked 60m split (bypass Windows Rscript forward)

study <- "/mnt/g/02block_result/31_crc/ml_40395549"
engine <- "/mnt/e/01block/01Block-new-Final"
Sys.setenv(
  MEDICAL_BLOCKS_ROOT = engine,
  CRC_HORIZON = "36",
  CRC_LOCK_SPLIT_FROM_H60 = "1",
  MEDICAL_BLOCKS_RERUN_OUT = file.path(study, "rerun_horizon36"),
  MEDICAL_BLOCKS_AUTO_PUB_QC = "0"
)
setwd(engine)

lock <- file.path(study, "Data", "_lock_split_ids_from_h60.rds")
stopifnot(file.exists(lock))

ck <- file.path(study, "rerun_horizon36", "checkpoints")
kill <- list.files(ck, pattern = "\\.rds$", full.names = TRUE)
kill <- kill[grepl(
  "train_validation|imputation|baseline|univariate|multicollinearity|feature_selection|cox_ml|rcs|km_|subgroup|ml_models|performance|supplementary|shap|attrition|step0[4-9]|step1[0-8]",
  basename(kill),
  ignore.case = TRUE
)]
if (length(kill)) {
  unlink(kill)
  message("removed checkpoints: ", length(kill))
}

## Fake argv for config_horizon.R (--config parsing)
## pipeline_runner entry:
source(file.path(engine, "R/pipeline_runner.R"), local = FALSE)

cfg <- file.path(study, "config_horizon.R")
## run_pipeline_cli style
args <- c("--config", cfg, "--from", "train_validation")
## Prefer public CLI if present
cli <- file.path(engine, "R/pipeline_runner.R")
if (exists("run_pipeline_main", mode = "function")) {
  # not standard
}
## Use scripts pattern: source run after setting commandArgs - not possible.
## Call system2 on a tiny wrapper without Windows forward:

wrapper <- file.path(tempdir(), "crc_run_ml_linux.R")
writeLines(c(
  "root <- Sys.getenv('MEDICAL_BLOCKS_ROOT')",
  "setwd(root)",
  "source(file.path(root, 'R/pipeline_runner.R'), local = FALSE)",
  "cfg <- commandArgs(trailingOnly = TRUE)",
  "# expect: --config PATH --from BLOCK",
  "get_opt <- function(flag, default=NULL) {",
  "  i <- which(cfg == flag); if (!length(i) || i>=length(cfg)) return(default); cfg[[i+1]]",
  "}",
  "config_path <- normalizePath(get_opt('--config'), winslash='/', mustWork=TRUE)",
  "from_block <- get_opt('--from', NULL)",
  "source(config_path, local = FALSE)",
  "if (!exists('config') || !exists('pipeline')) stop('config/pipeline missing after source')",
  "if (exists('run_pipeline', mode='function')) {",
  "  run_pipeline(config = config, pipeline = pipeline, from = from_block)",
  "} else {",
  "  stop('run_pipeline not found')",
  "}"
), wrapper)

st <- system2(
  "Rscript",
  c(wrapper, "--config", cfg, "--from", "train_validation"),
  env = c(
    sprintf("MEDICAL_BLOCKS_ROOT=%s", engine),
    "CRC_HORIZON=36",
    "CRC_LOCK_SPLIT_FROM_H60=1",
    sprintf("MEDICAL_BLOCKS_RERUN_OUT=%s", file.path(study, "rerun_horizon36")),
    "MEDICAL_BLOCKS_AUTO_PUB_QC=0"
  )
)
if (!identical(as.integer(st), 0L)) {
  stop("linux locked 36 rerun failed status=", st, call. = FALSE)
}
message("DONE")
