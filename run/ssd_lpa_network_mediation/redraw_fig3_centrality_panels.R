#!/usr/bin/env Rscript
# Thin CLI → Blocks/50 helpers_network_centrality_panels.R
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
helper <- file.path(root, "Blocks/50_complex_network/helpers_network_centrality_panels.R")
status <- system2(file.path(R.home("bin"), "Rscript"), c(helper, commandArgs(trailingOnly = TRUE)))
if (!identical(as.integer(status), 0L)) stop("fig3 centrality panels failed")
