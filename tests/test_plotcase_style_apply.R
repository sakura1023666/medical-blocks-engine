###############################################################################
#  test_plotcase_style_apply.R — 锁定 JSON 写入 config，不覆盖用户 colors
###############################################################################

args <- commandArgs(trailingOnly = FALSE)
file_hits <- grep("^--file=", args, value = TRUE)
file_arg <- if (length(file_hits)) sub("^--file=", "", file_hits[[1L]]) else ""
test_dir <- if (nzchar(file_arg)) dirname(normalizePath(file_arg, winslash = "/")) else getwd()
root <- normalizePath(file.path(test_dir, ".."), winslash = "/", mustWork = TRUE)
source(file.path(root, "R", "plotcase_style.R"), local = FALSE)

td <- tempfile("plotcase_lock_")
dir.create(file.path(td, "reports"), recursive = TRUE)
lock <- list(
  enable = TRUE,
  plot_colors = c("#D97706", "#2563EB", "#9A007E"),
  master = list(
    colors = c("#D97706", "#2563EB", "#9A007E"),
    layout = list(
      theme = "bw",
      legend_position = "bottom",
      linetype = "dashed",
      point_shape = 21L,
      panel_grid = FALSE
    )
  ),
  families = list(
    forest = list(case_id = "亚组分析森林图", ci_col = "#2563EB", colors = c("#D97706", "#2563EB")),
    km = list(case_id = "Kaplan_Meier生存曲线", km_palette = c("#83B2D3", "#FBB463")),
    rcs = list(rcs_color1 = "#83B2D3", rcs_color2 = "#FBB463", rcs_color3 = "#9A007E"),
    roc = list(curve_col = "#9A007E", youden_col = "#2563EB")
  )
)
jsonlite::write_json(lock, file.path(td, "reports", "plotcase_style_lock.json"),
                     auto_unbox = TRUE, pretty = TRUE)

cfg <- plotcase_style_apply_config(list(), root = td)
stopifnot(identical(cfg$plot$colors, c("#D97706", "#2563EB", "#9A007E")))
stopifnot(identical(cfg$subgroup$forest_ci_col, "#D97706"))
stopifnot(identical(as.integer(cfg$subgroup$forest_ci_pch), 21L))
stopifnot(identical(cfg$plotcase_style$layout$legend_position, "bottom"))
lock_light <- lock
lock_light$families$forest$ci_col <- "#F3F4F6"
jsonlite::write_json(lock_light, file.path(td, "reports", "plotcase_style_lock.json"),
                     auto_unbox = TRUE, pretty = TRUE)
cfg_light <- plotcase_style_apply_config(list(), root = td)
stopifnot(!identical(cfg_light$subgroup$forest_ci_col, "#F3F4F6"))
jsonlite::write_json(lock, file.path(td, "reports", "plotcase_style_lock.json"),
                     auto_unbox = TRUE, pretty = TRUE)
stopifnot(identical(cfg$km_binary$palette, c("#D97706", "#2563EB")))
stopifnot(identical(cfg$rcs_incidence$pdf_color_config$color2, "#2563EB"))
stopifnot(identical(plotcase_roc_curve_col(cfg), "#D97706"))
stopifnot(identical(plotcase_roc_youden_col(cfg), "#2563EB"))

cfg_user <- plotcase_style_apply_config(
  list(plot = list(colors = c("#111111", "#222222"))),
  root = td
)
stopifnot(identical(cfg_user$plot$colors, c("#111111", "#222222")))

message("OK: test_plotcase_style_apply")
