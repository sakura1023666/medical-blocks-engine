#!/usr/bin/env Rscript
# 兼容别名（已废弃独立实现）→ 薄转调通用 CLI
# 方法：Blocks/26_trajectory/30block_trajectory_pamm.R
message(
  "[deprecated] redraw_wpr_fig56_ylab_28d.R → ",
  "run/trajectory_prognosis/redraw_trajectory_pamm_fcimb_panels.R"
)
.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
args <- commandArgs(trailingOnly = TRUE)
if (!any(args == "--proj")) {
  args <- c(
    "--proj", "/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177",
    "--index", "WPR", args
  )
}
if (!any(args == "--index")) args <- c(args, "--index", "WPR")
status <- system2(
  "Rscript",
  c(file.path(.root, "run/trajectory_prognosis/redraw_trajectory_pamm_fcimb_panels.R"), args)
)
quit(status)
