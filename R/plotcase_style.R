###############################################################################
#  plotcase_style.R — 项目出图后从 PlotCase 随机锁定同类图配色
#
#  图型与统计数字不变。锁定文件：<project>/reports/plotcase_style_lock.json
#  关闭：MEDICAL_BLOCKS_PLOTCASE_STYLE=0 或 config$plotcase_style$enable = FALSE
###############################################################################

if (!exists("%||%", mode = "function")) {
  `%||%` <- function(a, b) if (is.null(a)) b else a
}

plotcase_style_enabled <- function(config = list()) {
  if (identical(Sys.getenv("MEDICAL_BLOCKS_PLOTCASE_STYLE", "1"), "0")) return(FALSE)
  cfg <- if (is.list(config)) (config$plotcase_style %||% list()) else list()
  if (isFALSE(cfg$enable)) return(FALSE)
  TRUE
}

plotcase_style_engine_root <- function() {
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (nzchar(eng) && dir.exists(eng)) return(normalizePath(eng, winslash = "/", mustWork = FALSE))
  for (cand in c("/mnt/e/01block/01Block-new-Final", "E:/01block/01Block-new-Final")) {
    if (dir.exists(cand)) return(cand)
  }
  getwd()
}

plotcase_style_find_lock_path <- function(root) {
  cur <- normalizePath(as.character(root)[1L], winslash = "/", mustWork = FALSE)
  for (i in seq_len(8L)) {
    cand <- file.path(cur, "reports", "plotcase_style_lock.json")
    if (file.exists(cand)) return(cand)
    parent <- dirname(cur)
    if (!nzchar(parent) || identical(parent, cur)) break
    cur <- parent
  }
  NA_character_
}

.plotcase_is_light <- function(hex) {
  hex <- toupper(as.character(hex)[1L])
  if (!grepl("^#[0-9A-F]{6}$", hex)) return(FALSE)
  r <- strtoi(substr(hex, 2, 3), 16L)
  g <- strtoi(substr(hex, 4, 5), 16L)
  b <- strtoi(substr(hex, 6, 7), 16L)
  lum <- (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
  isTRUE(lum >= 0.82)
}

.plotcase_visible <- function(cols, default = "#2A73BA") {
  cols <- .plotcase_chr(cols)
  cols <- cols[!.plotcase_is_light(cols)]
  if (length(cols)) cols[[1L]] else default
}

plotcase_style_read_lock <- function(root) {
  path <- plotcase_style_find_lock_path(root)
  if (is.na(path) || !nzchar(path)) return(NULL)
  if (!requireNamespace("jsonlite", quietly = TRUE)) return(NULL)
  tryCatch(
    jsonlite::fromJSON(path, simplifyVector = FALSE),
    error = function(e) NULL
  )
}

.plotcase_chr <- function(x) {
  if (is.null(x)) return(character(0))
  x <- as.character(unlist(x, use.names = FALSE))
  x[nzchar(x) & !is.na(x)]
}

.plotcase_family <- function(lock, name) {
  if (is.null(lock) || is.null(lock$families)) return(NULL)
  fam <- lock$families[[name]]
  if (is.null(fam)) return(NULL)
  fam
}

.plotcase_master_colors <- function(lock) {
  cols <- .plotcase_chr((lock$master %||% list())$colors)
  if (length(cols) < 2L) cols <- .plotcase_chr(lock$plot_colors)
  cols[!.plotcase_is_light(cols)]
}

.plotcase_layout <- function(lock) {
  lay <- (lock$master %||% list())$layout
  if (!is.list(lay)) lay <- list()
  list(
    theme = as.character(lay$theme %||% "classic")[1L],
    legend_position = as.character(lay$legend_position %||% "right")[1L],
    linetype = as.character(lay$linetype %||% "solid")[1L],
    point_shape = suppressWarnings(as.integer(lay$point_shape %||% 16L)[1L]),
    panel_grid = isTRUE(lay$panel_grid)
  )
}

#' 把锁定 token 写入 config$plot / subgroup / rcs_*（不改已有用户显式 colors）
plotcase_style_apply_config <- function(config, root = NULL) {
  if (!is.list(config)) return(config)
  if (!plotcase_style_enabled(config)) return(config)
  if (is.null(root) || !nzchar(as.character(root)[1L])) {
    root <- config$project$output_dir %||% config$project$root %||% getwd()
  }
  lock <- plotcase_style_read_lock(root)
  if (is.null(lock) || isFALSE(lock$enable)) return(config)

  cols <- .plotcase_master_colors(lock)
  if (length(cols) >= 2L) {
    if (is.null(config$plot)) config$plot <- list()
    # 用户当场写死的 colors 优先
    if (is.null(config$plot$colors) || !length(config$plot$colors)) {
      config$plot$colors <- cols
    }
    config$plot$plotcase_locked <- TRUE
  }

  lay <- .plotcase_layout(lock)
  if (is.null(config$plotcase_style)) config$plotcase_style <- list()
  config$plotcase_style$layout <- lay
  config$plotcase_style$master_colors <- cols

  ci <- if (length(cols)) cols[[1L]] else .plotcase_visible(.plotcase_family(lock, "forest")$ci_col)
  if (nzchar(ci)) {
    if (is.null(config$subgroup)) config$subgroup <- list()
    if (is.null(config$subgroup$forest_ci_col) || !nzchar(as.character(config$subgroup$forest_ci_col)[1L]) ||
        identical(as.character(config$subgroup$forest_ci_col)[1L], "black")) {
      config$subgroup$forest_ci_col <- ci
    }
    if (is.null(config$subgroup$forest_ci_pch)) {
      config$subgroup$forest_ci_pch <- lay$point_shape
    }
    if (is.null(config$subgroup$forest_ci_lty)) {
      config$subgroup$forest_ci_lty <- if (identical(lay$linetype, "dashed")) 2L else 1L
    }
  }

  if (length(cols) >= 2L) {
    trip <- list(
      color1 = cols[[1L]],
      color2 = cols[[min(2L, length(cols))]],
      color3 = cols[[min(3L, length(cols))]]
    )
    if (is.null(config$rcs_incidence)) config$rcs_incidence <- list()
    if (is.null(config$rcs_incidence$pdf_color_config)) {
      config$rcs_incidence$pdf_color_config <- trip
    }
    if (is.null(config$rcs_nhanes)) config$rcs_nhanes <- list()
    if (is.null(config$rcs_nhanes$pdf_color_config)) {
      config$rcs_nhanes$pdf_color_config <- trip
    }
    pair <- list(list(color1 = trip$color1, color2 = trip$color2))
    if (is.null(config$rcs_prognosis)) config$rcs_prognosis <- list()
    if (is.null(config$rcs_prognosis$pdf_color_config)) {
      config$rcs_prognosis$pdf_color_config <- pair
    }

    if (is.null(config$km_binary)) config$km_binary <- list()
    if (is.null(config$km_binary$palette)) config$km_binary$palette <- cols[seq_len(min(2L, length(cols)))]
    if (is.null(config$km)) config$km <- list()
    if (is.null(config$km$palette)) config$km$palette <- cols
    if (is.null(config$km_strata)) config$km_strata <- list()
    if (is.null(config$km_strata$palette)) config$km_strata$palette <- cols

    config$plotcase_style$roc_curve_col <- cols[[1L]]
    config$plotcase_style$roc_youden_col <- cols[[min(2L, length(cols))]]
  }
  config
}

plotcase_style_apply_ggplot <- function(plot, config = NULL) {
  if (is.null(plot) || !is.list(config)) return(plot)
  lay <- tryCatch(config$plotcase_style$layout, error = function(e) NULL)
  if (!is.list(lay)) return(plot)
  if (!requireNamespace("ggplot2", quietly = TRUE)) return(plot)
  if (!inherits(plot, c("ggplot", "gg", "patchwork"))) return(plot)
  ff <- "Times New Roman"
  if (exists("plot_font_from_config", mode = "function")) {
    ff <- tryCatch(plot_font_from_config(config), error = function(e) ff)
  }
  theme_name <- as.character(lay$theme %||% "classic")[1L]
  base_theme <- if (identical(theme_name, "bw")) {
    ggplot2::theme_bw(base_family = ff)
  } else {
    ggplot2::theme_classic(base_family = ff)
  }
  grid_el <- if (isTRUE(lay$panel_grid)) ggplot2::element_line(colour = "grey85") else ggplot2::element_blank()
  plot +
    base_theme +
    ggplot2::theme(
      text = ggplot2::element_text(family = ff),
      legend.position = as.character(lay$legend_position %||% "right")[1L],
      panel.grid.major = grid_el,
      panel.grid.minor = ggplot2::element_blank()
    )
}

plotcase_style_apply_plot <- function(plot, config = NULL) {
  if (is.null(plot)) return(plot)
  if (inherits(plot, "ggsurvplot") && !is.null(plot$plot)) {
    plot$plot <- plotcase_style_apply_ggplot(plot$plot, config)
    return(plot)
  }
  plotcase_style_apply_ggplot(plot, config)
}

plotcase_roc_curve_col <- function(config, default = "#C6524A") {
  v <- tryCatch(config$plotcase_style$roc_curve_col, error = function(e) NULL)
  v <- .plotcase_chr(v)
  if (length(v)) v[[1L]] else default
}

plotcase_roc_youden_col <- function(config, default = "#2874C5") {
  v <- tryCatch(config$plotcase_style$roc_youden_col, error = function(e) NULL)
  v <- .plotcase_chr(v)
  if (length(v)) v[[1L]] else default
}

plotcase_style_pick_python <- function(root, force = FALSE) {
  eng <- plotcase_style_engine_root()
  py <- file.path(eng, "python", "plotcase_style_pick.py")
  if (!file.exists(py)) {
    return(list(ok = FALSE, reason = "missing_picker"))
  }
  args <- c(py, "--project", root)
  if (isTRUE(force)) args <- c(args, "--force")
  out <- tryCatch(
    system2("python3", args, stdout = TRUE, stderr = TRUE),
    error = function(e) e$message
  )
  status <- attr(out, "status")
  list(ok = is.null(status) || identical(as.integer(status), 0L) || identical(as.integer(status), 2L),
       output = out, status = status)
}

.plotcase_find_config <- function(root, config = NULL) {
  env_cfg <- Sys.getenv("INCIDENCE_BATCH_CONFIG", unset = "")
  hinted <- character(0)
  if (is.list(config)) {
    hinted <- c(
      as.character(config$incidence_batch$config_path %||% ""),
      as.character(config$survival_batch$config_path %||% ""),
      as.character(config$ml_batch$config_path %||% ""),
      as.character(config$project$config_path %||% ""),
      as.character(config$study_batch$config_path %||% "")
    )
  }
  cands <- c(
    env_cfg,
    hinted,
    Sys.glob(file.path(root, "Data", "config_*.R")),
    Sys.glob(file.path(root, "Data", "*.R")),
    Sys.glob(file.path(root, "config_*.R")),
    file.path(root, "config.R"),
    Sys.glob(file.path(root, "configs", "config_*.R")),
    Sys.glob(file.path(root, "configs", "*", "config_*.R"))
  )
  cands <- unique(cands[nzchar(cands)])
  cands <- cands[file.exists(cands)]
  if (length(cands)) cands[[1L]] else NA_character_
}

.plotcase_success_indices <- function(root) {
  bi <- file.path(root, "by_index")
  if (!dir.exists(bi)) return(character(0))
  hits <- list.files(bi, pattern = "^\u3010success\u3011", full.names = FALSE)
  sub("^\u3010success\u3011", "", hits)
}

.plotcase_worker_script <- function(root, config_path) {
  eng <- plotcase_style_engine_root()
  cfg_txt <- if (!is.na(config_path) && file.exists(config_path)) {
    paste(readLines(config_path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  } else {
    ""
  }
  if (grepl("survival|prognosis|cox_", cfg_txt, ignore.case = TRUE) &&
      file.exists(file.path(eng, "run/survival/run_survival_dual_batch_worker.R"))) {
    return(file.path(eng, "run/survival/run_survival_dual_batch_worker.R"))
  }
  if (grepl("ml_batch|ml_dual", cfg_txt, ignore.case = TRUE) &&
      file.exists(file.path(eng, "run/ml/run_ml_dual_batch_worker.R"))) {
    return(file.path(eng, "run/ml/run_ml_dual_batch_worker.R"))
  }
  inc <- file.path(eng, "run/incidence/run_incidence_dual_batch_worker.R")
  if (file.exists(inc)) return(inc)
  NA_character_
}

.plotcase_figure_blocks_for <- function(config_path) {
  cfg_txt <- if (!is.na(config_path) && file.exists(config_path)) {
    paste(readLines(config_path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  } else {
    ""
  }
  blocks <- c(
    "boxplot", "simple_ROC", "ROC",
    "rcs_incidence", "rcs_nhanes", "rcs_prognosis",
    "km_binary", "km_strata",
    "subgroup_incidence", "subgroup_prognosis", "subgroup_nhanes_weighted",
    "subgroup_incidence_continuous", "subgroup_prognosis_continuous",
    "mediation_incidence", "mediation_prognosis", "mediation_nhanes_weighted"
  )
  hit <- blocks[vapply(blocks, function(b) grepl(b, cfg_txt, fixed = TRUE), logical(1))]
  if (!length(hit)) {
    # 模板未把块名写进注释时，按常见发病/预后图块重跑
    if (grepl("survival|prognosis", cfg_txt, ignore.case = TRUE)) {
      return(c("boxplot", "km_binary", "rcs_prognosis", "subgroup_prognosis", "simple_ROC"))
    }
    return(c("boxplot", "simple_ROC", "rcs_incidence", "rcs_nhanes",
             "subgroup_incidence", "subgroup_nhanes_weighted"))
  }
  hit
}

.plotcase_stamp_path <- function(root) {
  file.path(root, "reports", "plotcase_style_redrawn.txt")
}

.plotcase_already_redrawn <- function(root, lock) {
  stamp <- .plotcase_stamp_path(root)
  lock_path <- plotcase_style_find_lock_path(root)
  if (!file.exists(stamp) || is.na(lock_path) || !file.exists(lock_path)) return(FALSE)
  isTRUE(file.info(stamp)$mtime >= file.info(lock_path)$mtime)
}

.plotcase_write_stamp <- function(root, note) {
  dir.create(file.path(root, "reports"), recursive = TRUE, showWarnings = FALSE)
  writeLines(c(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), as.character(note)[1L]),
             .plotcase_stamp_path(root))
}

.plotcase_redraw_single <- function(root, cfg_path) {
  if (is.na(cfg_path) || !file.exists(cfg_path)) return(FALSE)
  env <- new.env(parent = globalenv())
  ok <- tryCatch({
    sys.source(cfg_path, envir = env)
    TRUE
  }, error = function(e) FALSE)
  if (!ok) return(FALSE)
  cfg <- env$config %||% NULL
  pl <- env$pipeline %||% NULL
  if (is.null(cfg) || is.null(pl)) return(FALSE)
  cfg <- plotcase_style_apply_config(cfg, root = root)
  blocks <- intersect(.plotcase_figure_blocks_for(cfg_path), as.character(pl$blocks %||% character(0)))
  if (!length(blocks)) return(FALSE)
  if (!exists("run_pipeline", mode = "function")) {
    pr <- file.path(plotcase_style_engine_root(), "R", "pipeline_runner.R")
    if (file.exists(pr)) source(pr, local = FALSE)
  }
  if (!exists("run_pipeline", mode = "function")) return(FALSE)
  Sys.setenv(MEDICAL_BLOCKS_PLOTCASE_REDRAWING = "1")
  on.exit(Sys.unsetenv("MEDICAL_BLOCKS_PLOTCASE_REDRAWING"), add = TRUE)
  run_pipeline(root, config = cfg, pipeline = pl, run_opts = list(only = blocks))
  TRUE
}

#' 出图后：抽样锁定 → 按锁定配色重跑图块
plotcase_style_after_figures <- function(root, config = NULL, force = FALSE, redraw = TRUE,
                                         index = NULL) {
  root <- normalizePath(as.character(root)[1L], winslash = "/", mustWork = FALSE)
  if (!dir.exists(root)) return(invisible(list(ok = FALSE, reason = "missing_root")))
  if (!plotcase_style_enabled(config %||% list())) {
    return(invisible(list(ok = NA, reason = "disabled")))
  }
  if (identical(Sys.getenv("MEDICAL_BLOCKS_PLOTCASE_REDRAWING", ""), "1")) {
    return(invisible(list(ok = NA, reason = "redrawing")))
  }
  pick <- plotcase_style_pick_python(root, force = force)
  lock <- plotcase_style_read_lock(root)
  if (is.null(lock) || isFALSE(lock$enable)) {
    return(invisible(list(ok = FALSE, reason = "no_lock", pick = pick)))
  }
  if (!isTRUE(redraw)) {
    return(invisible(list(ok = TRUE, lock = lock, redrew = FALSE)))
  }
  if (!isTRUE(force) && .plotcase_already_redrawn(root, lock) && is.null(index)) {
    return(invisible(list(ok = TRUE, lock = lock, redrew = "already")))
  }
  cfg_path <- .plotcase_find_config(root, config = config)
  worker <- .plotcase_worker_script(root, cfg_path)
  indices <- .plotcase_success_indices(root)
  if (!is.null(index) && nzchar(as.character(index)[1L])) {
    indices <- as.character(index)[1L]
  }
  redrew <- character(0)
  failed <- character(0)
  Sys.setenv(MEDICAL_BLOCKS_PLOTCASE_REDRAWING = "1")
  on.exit(Sys.unsetenv("MEDICAL_BLOCKS_PLOTCASE_REDRAWING"), add = TRUE)
  if (!is.na(worker) && !is.na(cfg_path) && length(indices)) {
    blocks <- paste(.plotcase_figure_blocks_for(cfg_path), collapse = ",")
    for (ix in indices) {
      args <- c(
        worker,
        "--index", ix,
        "--config", cfg_path,
        "--blocks", blocks,
        root
      )
      out <- tryCatch(
        system2("Rscript", args, stdout = TRUE, stderr = TRUE),
        error = function(e) e$message
      )
      status <- attr(out, "status")
      if (is.null(status) || identical(as.integer(status), 0L)) {
        redrew <- c(redrew, ix)
      } else {
        failed <- c(failed, ix)
      }
    }
  } else {
    if (isTRUE(.plotcase_redraw_single(root, cfg_path))) redrew <- "single"
  }
  if (length(failed)) {
    dir.create(file.path(root, "reports"), recursive = TRUE, showWarnings = FALSE)
    writeLines(
      c(format(Sys.time(), "%Y-%m-%d %H:%M:%S"), paste("redraw_failed", paste(failed, collapse = ","))),
      file.path(root, "reports", "plotcase_style_redraw_error.txt")
    )
  }
  if (length(redrew) && !length(failed)) {
    .plotcase_write_stamp(root, paste(redrew, collapse = ","))
  }
  invisible(list(ok = TRUE, lock = lock, redrew = redrew, failed = failed, pick = pick))
}
