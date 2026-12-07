#!/usr/bin/env Rscript
# Thin redirect → R/ssd_lpa_network_mediation/extend_delivery_supplementary_doable.R
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
target <- file.path(root, "R/ssd_lpa_network_mediation", "extend_delivery_supplementary_doable.R")
status <- system2(file.path(R.home("bin"), "Rscript"), c(target, commandArgs(trailingOnly = TRUE)))
if (!identical(as.integer(status), 0L)) quit(status = ifelse(is.null(status), 1L, as.integer(status)))
