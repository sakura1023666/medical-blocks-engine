###############################################################################
#  latent_profile_domain_profiles — WHO-DAS 六域剖面折线（补充 Fig S1）
#
#  register_block: "latent_profile_domain_profiles"
#  方法目录: Blocks/83_latent_profile/
#  实现: helpers_domain_profiles.R（DAS 标准配对 1-2…11-12）
#
#  config$latent_profile_domain_profiles = list(
#    project_root = NULL,
#    class_col = "LCA_class"
#  )
###############################################################################

block_latent_profile_domain_profiles <- function(ctx, ...) {
  bl <- ctx$config$latent_profile_domain_profiles %||% list()
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) eng <- getwd()
  helper <- file.path(eng, "Blocks/83_latent_profile/helpers_domain_profiles.R")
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
    stop("latent_profile_domain_profiles failed:\n", paste(status, collapse = "\n"), call. = FALSE)
  }
  ctx$results$latent_profile_domain_profiles <- list(project = proj, log = status)
  cli::cli_alert_success("latent_profile_domain_profiles: wrote domain Fig for {proj}")
  ctx
}

register_block(
  "latent_profile_domain_profiles",
  block_latent_profile_domain_profiles,
  "WHO-DAS 六域均分按潜剖面折线图"
)
