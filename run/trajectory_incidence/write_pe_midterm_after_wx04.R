#!/usr/bin/env Rscript
# wx04 复审 P0=0 之后出中期。默认不在 batch finalize 里自动开。
# Rscript run/trajectory_incidence/write_pe_midterm_after_wx04.R --unit anchor_NLR
# 可选：--client 姓名

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
  else normalizePath(getwd(), winslash = "/")
}
script_path <- .init_script_dir()
root <- if (basename(dirname(script_path)) == "run")
  normalizePath(file.path(script_path, "..", ".."), winslash = "/") else script_path
setwd(root)
Sys.setenv(BLOCK_REPO_ROOT = root, MEDICAL_BLOCKS_ROOT = root)

args <- commandArgs(trailingOnly = TRUE)
unit <- "anchor_NLR"
client <- ""
i <- 1L
while (i <= length(args)) {
  if (args[[i]] == "--unit" && i < length(args)) {
    unit <- args[[i + 1L]]; i <- i + 2L
  } else if (args[[i]] == "--client" && i < length(args)) {
    client <- args[[i + 1L]]; i <- i + 2L
  } else i <- i + 1L
}

batch <- "/mnt/g/02block_result/27_eclampsia/Trajectory_incidence_42402573/Output/Joint_Trajectory_PE_Batch"
d <- file.path(batch, "by_unit", paste0("【success】", unit))
sr <- file.path(d, "summary_results")
if (!dir.exists(sr)) stop("缺 summary_results: ", sr, call. = FALSE)

source(file.path(root, "R/utils.R"))
source(file.path(root, "R/pub_delivery_prune.R"))
source(file.path(root, "R/tj_joint_pe_delivery_finalize.R"))
source(file.path(root, "R/tj_joint_pe_midterm.R"))
if (!nzchar(client) && exists("tj_joint_pe_resolve_client", mode = "function"))
  client <- tj_joint_pe_resolve_client(sr, client)
res <- tj_joint_pe_write_midterm(sr, client = client, root = root)
cat("midterm:", res$pdf, "\n")
