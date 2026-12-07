###############################################################################
#  sem_multigroup_path — 多组路径 SEM 间接效应（补充表）
#
#  register_block: "sem_multigroup_path"
#  方法目录: Blocks/62_sem_chain_mediation_full/
#  实现: helpers_sem_multigroup_path.R（lavaan group=）
#
#  config$sem_multigroup_path = list(
#    project_root = NULL,
#    exposure = "PHQ15",
#    mediators = c("SSD12", "Whiteley8"),
#    outcome = "WHODAS"
#  )
###############################################################################

block_sem_multigroup_path <- function(ctx, ...) {
  bl <- ctx$config$sem_multigroup_path %||% list()
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) eng <- getwd()
  helper <- file.path(eng, "Blocks/62_sem_chain_mediation_full/helpers_sem_multigroup_path.R")
  if (!file.exists(helper)) stop("missing helper: ", helper, call. = FALSE)

  proj <- as.character(bl$project_root %||% ctx$config$ssd_project_root %||% "")[1L]
  if (!nzchar(proj)) {
    proj <- ctx$output_dir %||% "."
    for (i in 1:3) {
      if (dir.exists(file.path(proj, "summary_results")) ||
          dir.exists(file.path(proj, "checkpoints"))) break
      proj <- dirname(proj)
    }
  }
  proj <- normalizePath(proj, winslash = "/", mustWork = FALSE)
  rscript <- file.path(R.home("bin"), "Rscript")
  status <- system2(rscript, c(helper, "--project", proj), stdout = TRUE, stderr = TRUE)
  if (!is.null(attr(status, "status")) && attr(status, "status") != 0) {
    stop("sem_multigroup_path failed:\n", paste(status, collapse = "\n"), call. = FALSE)
  }
  ctx$results$sem_multigroup_path <- list(project = proj, log = status)
  cli::cli_alert_success("sem_multigroup_path: wrote multigroup SEM table for {proj}")
  ctx
}

register_block(
  "sem_multigroup_path",
  block_sem_multigroup_path,
  "多组路径 SEM 间接效应（性别/诊断等）"
)
