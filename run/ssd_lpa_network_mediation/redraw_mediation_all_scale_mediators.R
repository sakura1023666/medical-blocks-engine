#!/usr/bin/env Rscript
# Thin redirect → R/ssd_lpa_network_mediation/redraw_mediation_all_scale_mediators.R
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
target <- file.path(root, "R/ssd_lpa_network_mediation", "redraw_mediation_all_scale_mediators.R")
status <- system2(file.path(R.home("bin"), "Rscript"), c(target, commandArgs(trailingOnly = TRUE)))
if (!identical(as.integer(status), 0L)) quit(status = ifelse(is.null(status), 1L, as.integer(status)))
