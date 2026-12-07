#!/usr/bin/env Rscript
# Thin wrapper → python/mediation/draw_dual_path_diagram.py
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
py <- file.path(root, "python/mediation/draw_dual_path_diagram.py")
args <- commandArgs(trailingOnly = TRUE)
status <- system2("python3", c(py, args))
if (!identical(as.integer(status), 0L)) stop("fig4 mediation diagram failed")
