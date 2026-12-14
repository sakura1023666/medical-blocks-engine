#!/usr/bin/env Rscript
# CRC OS ML：36 月敏感性锁 60 月 train/val ID 后重跑（引擎 force_train_ids）
# Rscript run/ml/rerun_crc_horizon36_locked_split.R

study <- "/mnt/g/02block_result/31_crc/ml_40395549"
if (!dir.exists(study)) study <- "G:/02block_result/31_crc/ml_40395549"
engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(engine) || !dir.exists(file.path(engine, "R"))) {
  engine <- "/mnt/e/01block/01Block-new-Final"
}
Sys.setenv(
  MEDICAL_BLOCKS_ROOT = engine,
  CRC_HORIZON = "36",
  CRC_LOCK_SPLIT_FROM_H60 = "1",
  MEDICAL_BLOCKS_RERUN_OUT = file.path(study, "rerun_horizon36")
)
setwd(engine)

lock <- file.path(study, "Data", "_lock_split_ids_from_h60.rds")
if (!file.exists(lock)) lock <- file.path(study, "DATA", "_lock_split_ids_from_h60.rds")
if (!file.exists(lock)) stop("missing lock file: ", lock, call. = FALSE)

out <- file.path(study, "rerun_horizon36")
ck <- file.path(out, "checkpoints")
kill <- list.files(ck, pattern = "\\.rds$", full.names = TRUE)
kill <- kill[grepl(
  "train_validation|imputation|baseline|univariate|multicollinearity|feature_selection|cox_ml|rcs|km_|subgroup|ml_models|performance|supplementary|shap|attrition",
  basename(kill),
  ignore.case = TRUE
)]
if (length(kill)) {
  unlink(kill)
  message("removed checkpoints: ", length(kill))
}

st <- system2(
  "Rscript",
  c(
    file.path(study, "run_ml.R"),
    "--config", file.path(study, "config_horizon.R"),
    "--from", "train_validation"
  )
)
if (!identical(as.integer(st), 0L)) {
  stop("rerun horizon36 locked split failed, status=", st, call. = FALSE)
}
message("DONE locked 36-month rerun -> ", out)
