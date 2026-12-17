#!/usr/bin/env Rscript
# 将 PE 三锚包 summary_results 重建为 Liu 2026 同号同角色
#   Rscript run/trajectory_incidence/rebuild_pe_liu2026_aligned_delivery.R
#   Rscript run/trajectory_incidence/rebuild_pe_liu2026_aligned_delivery.R --only-unit anchor_NLR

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
Sys.setenv(BLOCK_REPO_ROOT = root)

source(file.path(root, "R/tj_liu2026_delivery_align.R"))

args <- commandArgs(trailingOnly = TRUE)
only <- NULL
i <- 1L
while (i <= length(args)) {
  if (args[[i]] == "--only-unit" && i < length(args)) {
    only <- trimws(strsplit(args[[i + 1L]], ",", fixed = TRUE)[[1L]])
    i <- i + 2L
  } else i <- i + 1L
}

# WSL 上 dir.exists("G:/…") 可能为 TRUE，但 R 读不了 G:/ 下 by_unit；unix 一律 /mnt/g
batch <- if (.Platform$OS.type == "windows") {
  "G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/Output/Joint_Trajectory_PE_Batch"
} else {
  "/mnt/g/02block_result/27_eclampsia/Trajectory_incidence_42402573/Output/Joint_Trajectory_PE_Batch"
}
if (!dir.exists(file.path(batch, "by_unit")) && dir.exists("G:/02block_result")) {
  batch <- "G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/Output/Joint_Trajectory_PE_Batch"
}
by <- file.path(batch, "by_unit")
units <- c("anchor_SII", "anchor_NLR", "anchor_PLR")
if (length(only)) units <- intersect(units, only)
if (!length(units)) stop("无 unit", call. = FALSE)

for (u in units) {
  d <- file.path(by, paste0("【success】", u))
  if (!dir.exists(d)) {
    # 兼容未改名
    d2 <- file.path(by, u)
    if (dir.exists(d2)) d <- d2 else {
      cli::cli_alert_danger("跳过缺失: {u}")
      next
    }
  }
  cli::cli_h2("重建交付图和表: {basename(d)}")
  res <- tryCatch(
    tj_rebuild_liu2026_delivery(d, wipe_old = TRUE, make_timeline = TRUE),
    error = function(e) {
      cli::cli_alert_danger("{u}: {conditionMessage(e)}")
      NULL
    }
  )
  if (!is.null(res)) {
    cat("  Figures:", paste(res$figures, collapse = " | "), "\n")
    cat("  Tables:", paste(res$tables, collapse = " | "), "\n")
    if (length(res$missing_figures))
      cat("  MISS FIG:", paste(res$missing_figures, collapse = " | "), "\n")
    if (length(res$missing_tables))
      cat("  MISS TAB:", paste(res$missing_tables, collapse = " | "), "\n")
  }
}

cli::cli_alert_success("全部处理完毕")
