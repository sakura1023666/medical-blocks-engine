#!/usr/bin/env Rscript
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
helper <- file.path(root, "Blocks/62_sem_chain_mediation_full/helpers_sem_multigroup_path.R")
status <- system2(file.path(R.home("bin"), "Rscript"), c(helper, commandArgs(trailingOnly = TRUE)))
if (!identical(as.integer(status), 0L)) quit(status = 1L)
