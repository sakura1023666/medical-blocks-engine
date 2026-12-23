###############################################################################
# REDIRECT (2026-12-15) — 勿在此编辑。
# 正式源已按「方法夹」归位: Blocks/47_competing_risk/21block_competing_trajectory_class_fg.R
# 套路入口仍是 Decisiontree/config/run/trajectory_incidence；本目录仅兼容旧路径。
###############################################################################
local({
  .tj_redir_root <- function() {
    env <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "")
    if (nzchar(env) && dir.exists(file.path(env, "Blocks"))) return(normalizePath(env))
    this <- NULL
    for (i in seq_len(sys.nframe())) {
      f <- sys.frame(i)$ofile
      if (!is.null(f) && nzchar(f)) { this <- normalizePath(f); break }
    }
    if (!is.null(this)) {
      root <- normalizePath(file.path(dirname(this), "..", ".."))
      if (dir.exists(file.path(root, "Blocks"))) return(root)
    }
    for (cand in c(
      "/mnt/e/01block/01Block-new-Final",
      "E:/01block/01Block-new-Final"
    )) {
      if (dir.exists(file.path(cand, "Blocks"))) return(normalizePath(cand))
    }
    normalizePath(getwd())
  }
  source(file.path(.tj_redir_root(), "Blocks/47_competing_risk/21block_competing_trajectory_class_fg.R"), local = FALSE)
})
