#!/usr/bin/env Rscript
# Thin CLI → Blocks/83 helpers_domain_profiles.R
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
helper <- file.path(root, "Blocks/83_latent_profile/helpers_domain_profiles.R")
status <- system2(file.path(R.home("bin"), "Rscript"), c(helper, commandArgs(trailingOnly = TRUE)))
if (!identical(as.integer(status), 0L)) stop("fig S1 domain profiles failed")
