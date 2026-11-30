#!/usr/bin/env Rscript
# Gate C 统一 tertile 后不得跳过尚未落盘的 cox_tertile（COX_UNIFIED_MISMATCH 回归）

args_cmd <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", args_cmd[grep("^--file=", args_cmd)][1])
root <- if (length(file_arg) && nzchar(file_arg) && !is.na(file_arg)) {
  normalizePath(file.path(dirname(file_arg), ".."), winslash = "/", mustWork = FALSE)
} else {
  getwd()
}
source(file.path(root, "R/cox_gate.R"), local = FALSE)
source(file.path(root, "R/logistic_gate.R"), local = FALSE)

pipe <- list(cox_gate = list(enable = TRUE))

# Gate C 对齐：统一 tertile，刚跑完 cox_quartile → degrade_tertile
ctx <- list(results = list(
  dual_db_cox_unified_locked = TRUE,
  dual_db_cox_unified_scheme = "tertile",
  cox_branch = "degrade_tertile",
  cox_grouping = list(method = "quartile", n_groups = 4L),
  cox_quartile_gate = list(model2_sig = TRUE)
))
stopifnot(!isTRUE(cox_gate_block_is_redundant("cox_tertile", ctx)))
stopifnot(!isTRUE(pipeline_cox_gate_should_skip("cox_tertile", ctx, pipe)))
stopifnot(isTRUE(pipeline_cox_gate_should_skip("cox_binary", ctx, pipe)))

ctx2 <- list(results = list(
  dual_db_cox_unified_locked = TRUE,
  dual_db_cox_unified_scheme = "tertile",
  cox_branch = "extend_tertile",
  cox_grouping = list(method = "tertile", n_groups = 3L)
))
stopifnot(isTRUE(pipeline_cox_gate_should_skip("cox_binary", ctx2, pipe)))

# 自然路径：四分位已 extend → 跳过三分位
ctx3 <- list(results = list(
  cox_branch = "extend_quartile",
  cox_grouping = list(method = "quartile", n_groups = 4L),
  cox_quartile_gate = list(model2_sig = TRUE)
))
stopifnot(isTRUE(cox_gate_block_is_redundant("cox_tertile", ctx3)))
stopifnot(isTRUE(pipeline_cox_gate_should_skip("cox_tertile", ctx3, pipe)))

cat("PASS: test_cox_gate_unified_realign_skip\n")
