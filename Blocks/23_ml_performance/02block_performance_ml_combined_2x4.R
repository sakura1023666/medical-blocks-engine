###############################################################################
#  performance_ml_combined_2x4 — ML 表现 2×4 总览图（ROC / 校准 / 指标CI / DCA）
#
#  register_block: "performance_ml_combined_2x4"
#  典型位置: ml_small_sample_python_cv 或 ml_aggregate 之后
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_files = <output_dir>/ml_python_results.csv（split=oof|val）
#
#  performance_ml_combined_2x4 = list(
#    enable = TRUE,
#    bootstrap = 1000L,
#    figure_name = "Figure 4. ML performance combined 2x4.pdf",
#    python_exe = NULL,
#    root = NULL                    # NULL → ctx$output_dir
#  )
#
#  实现: python/ml_figure_combined_2x4.py（Times 回退 Liberation Serif）
###############################################################################

block_performance_ml_combined_2x4 <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$performance_ml_combined_2x4 %||% cfg$ml_small_sample %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)

  root <- as.character(bl$root %||% ctx$output_dir %||% ".")[1L]
  csv <- file.path(root, "ml_python_results.csv")
  if (!file.exists(csv)) {
    stop("performance_ml_combined_2x4: 缺 ", csv, call. = FALSE)
  }
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) eng <- getwd()
  py <- as.character(bl$python_exe %||% Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = "python3"))[1L]
  script <- file.path(eng, "python", "ml_figure_combined_2x4.py")
  fig_dir <- file.path(root, "Figures")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  out <- file.path(fig_dir, as.character(bl$figure_name %||%
    "Figure 4. ML performance combined 2x4.pdf")[1L])
  boot <- as.integer(bl$bootstrap %||% bl$bootstrap_B %||% 1000L)
  status <- system2(py, c(script, "--root", root, "--out", out, "--bootstrap", as.character(boot)))
  if (!identical(as.integer(status), 0L)) {
    stop("performance_ml_combined_2x4: python figure failed", call. = FALSE)
  }
  ctx$results$performance_ml_combined_2x4 <- list(figure = out)
  cli::cli_alert_success("performance_ml_combined_2x4: {out}")
  ctx
}

register_block(
  "performance_ml_combined_2x4",
  block_performance_ml_combined_2x4,
  "ML 表现 2×4 总览图"
)
