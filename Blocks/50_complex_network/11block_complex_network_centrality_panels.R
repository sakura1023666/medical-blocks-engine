###############################################################################
#  complex_network_centrality_panels — 分层中心性 3×4 面板（发表 Fig3）
#
#  register_block: "complex_network_centrality_panels"
#  方法目录: Blocks/50_complex_network/
#  实现: helpers_network_centrality_panels.R
#
#  config$complex_network_centrality_panels = list(
#    project_root = NULL,
#    class_col = "LCA_class",
#    nodes = c("PHQ15", "SSS8", "SSD12", "Whiteley8", "WHODAS", "PHQ9", "GAD7")
#  )
###############################################################################

block_complex_network_centrality_panels <- function(ctx, ...) {
  bl <- ctx$config$complex_network_centrality_panels %||%
    ctx$config$complex_network_profile_batch %||% list()
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) eng <- getwd()
  helper <- file.path(eng, "Blocks/50_complex_network/helpers_network_centrality_panels.R")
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
    stop("complex_network_centrality_panels failed:\n", paste(status, collapse = "\n"), call. = FALSE)
  }
  ctx$results$complex_network_centrality_panels <- list(project = proj, log = status)
  cli::cli_alert_success("complex_network_centrality_panels: wrote Fig3 for {proj}")
  ctx
}

register_block(
  "complex_network_centrality_panels",
  block_complex_network_centrality_panels,
  "LCA 分层中心性多面板图"
)
