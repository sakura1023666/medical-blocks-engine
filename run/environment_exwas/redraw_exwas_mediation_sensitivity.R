#!/usr/bin/env Rscript
# 薄入口 → Blocks/39_environment/mediation/01block_exwas_mediation_sensitivity.R
#   Rscript run/environment_exwas/redraw_exwas_mediation_sensitivity.R --help
args <- commandArgs(trailingOnly = TRUE)
if (length(args) && args[[1]] %in% c("-h", "--help")) {
  cat("组装 ctx 后调用 block_exwas_mediation_sensitivity；见 Blocks 头注释。\n")
  cat("旧 redraw_pancancer_fig_s4_*.R 已归档 _archive_oneoff/。\n")
  quit(save = "no", status = 0)
}
ROOT <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
source(file.path(ROOT, "Blocks/39_environment/mediation/01block_exwas_mediation_sensitivity.R"), local = FALSE)
message("请在 pipeline 中挂 exwas_mediation_sensitivity，或自行组装 ctx 后调用 block_exwas_mediation_sensitivity(ctx)。")
