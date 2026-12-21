#!/usr/bin/env Rscript
###############################################################################
#  run_ml_small_sample_pub.R — 薄 redirect
#  正式入口: run/ml_small_sample/rebuild_pub_from_probs.R
###############################################################################

args <- commandArgs(trailingOnly = TRUE)
repo <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
target <- file.path(repo, "run/ml_small_sample/rebuild_pub_from_probs.R")
cmd <- paste(c("Rscript", shQuote(target), args), collapse = " ")
status <- system(cmd)
quit(save = "no", status = as.integer(status))
