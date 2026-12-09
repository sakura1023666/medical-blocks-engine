#!/usr/bin/env Rscript
# =============================================================================
#  AP MIMIC 单库轨迹预后 batch（对齐 COPD v2 / JLCM+PAMM / summary_results）
#  排除 WPR；默认两路并行
#  成功门控默认开（config$trajectory_pub$success_gate）：
#    Fig2 分段 Cox 前后两段均显著 + Fig5 PAMM s(expo) P<0.05
#    未过 → status=failed（见 R/trajectory_success_gate.R）
#
#  首次准备数据链接（在仓库根）:
#    bash -c '
#      SRC=/mnt/g/02block_result/41_AP/Prognosis_Trajectory_38882552
#      DST=/mnt/g/02block_result/41_AP/Prognosis_Trajectory_v2_38882552
#      mkdir -p "$DST/Data" "$DST/data"
#      ln -sfn "$SRC/data/mimic" "$DST/data/mimic"
#      cp -n "$SRC/Data/trajectory_index_coverage.csv" "$DST/Data/" 2>/dev/null || true
#      cp -n "$SRC/Data/_column_review.md" "$DST/Data/" 2>/dev/null || true
#    '
#
#  跑:
#    Rscript run/trajectory_prognosis/run_trajectory_prognosis_ap_jlcm_batch.R --shared-only
#    Rscript run/trajectory_prognosis/run_trajectory_prognosis_ap_jlcm_batch.R --workers 2
# =============================================================================

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f  <- grep("^--file=", ca, value = TRUE)
  if (length(f)) dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
  else normalizePath(getwd(), winslash = "/")
}

script_path <- .init_script_dir()
if (basename(script_path) == "trajectory_prognosis" && basename(dirname(script_path)) == "run") {
  root <- normalizePath(file.path(script_path, "..", ".."), winslash = "/")
} else root <- script_path
setwd(root)

args <- commandArgs(trailingOnly = TRUE)
cfg <- "configs/config_trajectory_prognosis_ap_mimic_jlcm_batch.R"
if (!"--config" %in% args) {
  args <- c("--config", cfg, args)
}
if (!"--workers" %in% args && !"--shared-only" %in% args) {
  args <- c(args, "--workers", "2")
}

Sys.setenv(SMOKE_NO_FEISHU = Sys.getenv("SMOKE_NO_FEISHU", "1"))

status <- system2(
  "Rscript",
  c(file.path(root, "run/trajectory_prognosis/run_trajectory_prognosis_copd_jlcm_batch.R"), args)
)
quit(save = "no", status = if (is.null(status)) 0L else as.integer(status))
