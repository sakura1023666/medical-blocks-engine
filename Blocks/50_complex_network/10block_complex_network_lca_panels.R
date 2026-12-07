###############################################################################
#  complex_network_lca_panels — LCA 分层网络三栏图（发表 Fig2）
#
#  register_block: "complex_network_lca_panels"
#  方法目录: Blocks/50_complex_network/
#  实现: helpers_network_lca_panels.R（EBICglasso × class）
#
#  config$complex_network_lca_panels = list(
#    project_root = NULL,  # 默认 dirname(output_dir) 的指标根
#    class_col = "LCA_class",
#    nodes = c("PHQ15", "SSS8", "SSD12", "Whiteley8", "WHODAS", "PHQ9", "GAD7"),
#    gamma = 0.5
#  )
###############################################################################

block_complex_network_lca_panels <- function(ctx, ...) {
  bl <- ctx$config$complex_network_lca_panels %||%
    ctx$config$complex_network_profile_batch %||% list()
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) {
    eng <- tryCatch(
      normalizePath(file.path(dirname(sys.frame(1)$ofile), "../.."), winslash = "/"),
      error = function(e) getwd()
    )
  }
  helper <- file.path(eng, "Blocks/50_complex_network/helpers_network_lca_panels.R")
  if (!file.exists(helper)) stop("missing helper: ", helper, call. = FALSE)

  proj <- as.character(bl$project_root %||% ctx$config$ssd_project_root %||% "")[1L]
  if (!nzchar(proj)) {
    od <- ctx$output_dir %||% "."
    # output_dir often .../main_full_sample or .../main_full_sample/step*
    proj <- od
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
    stop("complex_network_lca_panels failed:\n", paste(status, collapse = "\n"), call. = FALSE)
  }
  ctx$results$complex_network_lca_panels <- list(project = proj, log = status)
  cli::cli_alert_success("complex_network_lca_panels: wrote Fig2 for {proj}")
  ctx
}

register_block(
  "complex_network_lca_panels",
  block_complex_network_lca_panels,
  "LCA 分层心理网络三栏图（EBICglasso）"
)
