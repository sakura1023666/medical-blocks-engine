#!/usr/bin/env Rscript
# Thin CLI → Blocks/83 helpers_ordinal_lca_sensitivity.R
# Prefer main latent_profile_tidylpa with engine="poLCA" for pipeline reuse.
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
helper <- file.path(root, "Blocks/83_latent_profile/helpers_ordinal_lca_sensitivity.R")
status <- system2(file.path(R.home("bin"), "Rscript"), c(helper, commandArgs(trailingOnly = TRUE)))
if (!identical(as.integer(status), 0L)) quit(status = 1L)
