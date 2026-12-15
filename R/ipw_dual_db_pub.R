###############################################################################
#  ipw_dual_db_pub — 双库 IPW 拼图 + summary_result 收口（全项目复用）
#
#  本轮（PE×alteplase）从 run/ipw_pe_alteplase/* 收进引擎。新 IPW 双库课题：
#    1) 配 role_spec（暴露名 / 图题）→ ipw_dual_panel_remirror()
#    2) ipw_finalize_summary_result() → summary_result/ + 600 dpi 四目录
#  禁止在 02block_result 或 /tmp 再堆 remirror/hotfix。
###############################################################################

#' Jin 风格 IPW 双库角色规格（默认对齐 Fig1–5 + S1–S3，跳过 Missing overview）
#' @param exposure_lab 暴露展示名（如 Alteplase / Diabetes_HbA1c）
#' @param cohort_lab Figure 1 队列短语
#' @param outcome_lab 结局短语（图题）
#' @param skip_missing_overview TRUE 时不把 Missing 图纳入拼图
ipw_jin_role_spec <- function(exposure_lab = "Alteplase",
                              cohort_lab = "IPW alteplase cohort",
                              outcome_lab = NULL,
                              followup_days = 28L,
                              skip_missing_overview = TRUE) {
  exposure_lab <- as.character(exposure_lab)[1L]
  cohort_lab <- as.character(cohort_lab)[1L]
  days <- as.integer(followup_days %||% 28L)[1L]
  if (!is.finite(days) || days <= 0L) days <- 28L
  if (is.null(outcome_lab) || !nzchar(as.character(outcome_lab)[1L])) {
    outcome_lab <- sprintf("%d-day all-cause mortality", days)
  }
  outcome_lab <- as.character(outcome_lab)[1L]
  dest <- list(
    fig1_flowchart = sprintf(
      "Figure 1. Flowchart of patient selection (%s).pdf", cohort_lab
    ),
    fig2_ipw_km = sprintf(
      "Figure 2. IPW-weighted Kaplan–Meier curves of %s by %s.pdf",
      outcome_lab, exposure_lab
    ),
    fig3_subgroup = sprintf(
      "Figure 3. Subgroup analysis of %s (IPTW-adjusted).pdf", exposure_lab
    ),
    fig4_age_km = sprintf(
      "Figure 4. Subgroup Kaplan–Meier curves of %d-day mortality by age.pdf",
      days
    ),
    fig5_stepp = sprintf(
      "Figure 5. STEPP of %d-day survival by %s across composite risk.pdf",
      days, exposure_lab
    ),
    supp_ps_smd = paste0(
      "Figure S1. The distribution of propensity score and standardized mean ",
      "difference before and after weighting.pdf"
    ),
    supp_unweighted = sprintf(
      "Figure S2. Unweighted Kaplan–Meier curves of %s by %s.pdf",
      outcome_lab, exposure_lab
    ),
    supp_calib = sprintf(
      paste0(
        "Figure S3. Calibration and receiver operating characteristic curves of ",
        "the prediction model at %d-day.pdf"
      ),
      days
    )
  )
  list(
    exposure_lab = exposure_lab,
    outcome_lab = outcome_lab,
    followup_days = days,
    skip_missing_overview = isTRUE(skip_missing_overview),
    pub_roles = names(dest),
    dest_name = dest,
    stack_roles = c("fig4_age_km", "fig5_stepp", "supp_calib"),
    role_of = function(bn) {
      bn <- as.character(bn)[1L]
      if (isTRUE(skip_missing_overview) && grepl("Missing", bn, ignore.case = TRUE)) {
        return(NA_character_)
      }
      # 按内容认角色（unit 图号可能因多一块 forest 而偏移；禁绑死 Figure 4/5）
      if (grepl("Flowchart", bn, ignore.case = TRUE)) return("fig1_flowchart")
      if (grepl("IPW-weighted", bn, ignore.case = TRUE)) return("fig2_ipw_km")
      if (grepl("STEPP", bn, ignore.case = TRUE)) return("fig5_stepp")
      if (grepl("Subgroup Kaplan", bn, ignore.case = TRUE) &&
          grepl("age", bn, ignore.case = TRUE)) {
        return("fig4_age_km")
      }
      if (grepl("Subgroup analysis", bn, ignore.case = TRUE) &&
          !grepl("Forest|Kaplan", bn, ignore.case = TRUE)) {
        return("fig3_subgroup")
      }
      if (grepl("Unweighted Kaplan", bn, ignore.case = TRUE)) return("supp_unweighted")
      if (grepl("Calibration and receiver|Calibration and ROC", bn, ignore.case = TRUE)) {
        return("supp_calib")
      }
      if (grepl("propensity score|standardized mean", bn, ignore.case = TRUE)) {
        return("supp_ps_smd")
      }
      NA_character_
    }
  )
}

.ipw_map_pdf_roles <- function(dir, role_of) {
  fs <- list.files(dir, pattern = "\\.pdf$", full.names = TRUE)
  out <- list()
  for (f in fs) {
    r <- role_of(basename(f))
    if (!is.na(r) && nzchar(r)) out[[r]] <- f
  }
  out
}

.ipw_write_raster_pdf <- function(img, dest, density, max_edge_in = 11) {
  info <- magick::image_info(img)
  dens <- as.numeric(density)
  w_in <- info$width / dens
  h_in <- info$height / dens
  max_edge_in <- suppressWarnings(as.numeric(max_edge_in)[1L])
  if (is.finite(max_edge_in) && max_edge_in > 0) {
    sc <- min(1, max_edge_in / max(w_in, h_in, na.rm = TRUE))
    if (is.finite(sc) && sc < 1) {
      w_in <- w_in * sc
      h_in <- h_in * sc
    }
  }
  tmp_png <- tempfile(fileext = ".png")
  on.exit(unlink(tmp_png), add = TRUE)
  magick::image_write(img, path = tmp_png, format = "png")
  ok <- FALSE
  if (isTRUE(capabilities("cairo"))) {
    ok <- tryCatch({
      grDevices::cairo_pdf(dest, width = w_in, height = h_in)
      TRUE
    }, error = function(e) FALSE)
  }
  if (!isTRUE(ok)) {
    grDevices::pdf(dest, width = w_in, height = h_in, useDingbats = FALSE)
  }
  grid::grid.newpage()
  if (!requireNamespace("png", quietly = TRUE)) {
    stop("need png package to write dual-panel PDF", call. = FALSE)
  }
  rast <- png::readPNG(tmp_png)
  grid::grid.raster(rast, width = grid::unit(1, "npc"), height = grid::unit(1, "npc"),
                    interpolate = TRUE)
  grDevices::dev.off()
  invisible(dest)
}

#' 等框双栏拼图（优先 PyMuPDF 矢量拼页；失败回退 magick）
#' 顶白带放 A/B，避免压源图标题
ipw_compose_equal_panels <- function(pdf_a, pdf_b, dest,
                                     label_a = "A. MIMIC", label_b = "B. eICU",
                                     band_h = 48L, density = 300,
                                     equal_box = TRUE, stack = FALSE,
                                     label_size = 14L,
                                     max_edge_in = 17) {
  pdf_a <- as.character(pdf_a)[1L]
  pdf_b <- as.character(pdf_b)[1L]
  dest <- as.character(dest)[1L]
  stopifnot(file.exists(pdf_a), file.exists(pdf_b))
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)

  py <- Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = "")
  if (!nzchar(py)) py <- Sys.which("python3")
  engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(engine)) {
    cands <- c("E:/01block/01Block-new-Final", "/mnt/e/01block/01Block-new-Final")
    hit <- cands[dir.exists(cands)]
    engine <- if (length(hit)) hit[[1L]] else ""
  }
  py_script <- file.path(engine, "python/ipw_compose_dual_panel_pdf.py")
  used_vector <- FALSE
  if (nzchar(py) && file.exists(py_script)) {
    # Paths often contain spaces / parentheses (Figure titles); quote for shell.
    argv <- c(
      py_script,
      "--a", pdf_a, "--b", pdf_b, "--out", dest,
      "--label-a", label_a, "--label-b", label_b,
      "--band", as.character(as.integer(band_h)[1L]),
      "--label-size", as.character(as.numeric(label_size)[1L])
    )
    if (isTRUE(stack)) argv <- c(argv, "--stack")
    cmd <- paste(c(shQuote(py), vapply(argv, shQuote, character(1L))), collapse = " ")
    st <- tryCatch(system(cmd, intern = TRUE), error = function(e) e)
    ok_exit <- is.null(attr(st, "status")) || identical(as.integer(attr(st, "status")), 0L)
    if (!inherits(st, "error") && isTRUE(ok_exit) &&
        file.exists(dest) && isTRUE(file.info(dest)$size > 100)) {
      used_vector <- TRUE
    } else if (inherits(st, "error") || !isTRUE(ok_exit)) {
      msg <- if (inherits(st, "error")) conditionMessage(st) else paste(st, collapse = "\n")
      warning("vector compose failed; falling back to magick: ", msg, call. = FALSE)
    }
  }

  if (!isTRUE(used_vector)) {
    if (!requireNamespace("magick", quietly = TRUE)) {
      stop("need magick (vector compose failed)", call. = FALSE)
    }
    ia <- magick::image_read_pdf(pdf_a, density = density)[1L]
    ib <- magick::image_read_pdf(pdf_b, density = density)[1L]
    wa <- magick::image_info(ia)$width
    ha <- magick::image_info(ia)$height
    wb <- magick::image_info(ib)$width
    hb <- magick::image_info(ib)$height
    if (isTRUE(stack)) {
      tw <- as.integer(max(wa, wb))
      ia <- magick::image_resize(ia, paste0(tw, "x"))
      ib <- magick::image_resize(ib, paste0(tw, "x"))
    } else {
      th <- as.integer(max(ha, hb))
      ia <- magick::image_resize(ia, paste0("x", th))
      ib <- magick::image_resize(ib, paste0("x", th))
      tw <- as.integer(max(magick::image_info(ia)$width, magick::image_info(ib)$width))
      grav <- if (isTRUE(equal_box)) "north" else "center"
      ia <- magick::image_extent(ia, geometry = paste0(tw, "x", th), gravity = grav, color = "white")
      ib <- magick::image_extent(ib, geometry = paste0(tw, "x", th), gravity = grav, color = "white")
    }
    add_band <- function(im) {
      info <- magick::image_info(im)
      geom_band <- paste0(info$width, "x", info$height + as.integer(band_h))
      magick::image_extent(im, geometry = geom_band, gravity = "south", color = "white")
    }
    ia <- add_band(ia); ib <- add_band(ib)
    # magick annotate uses location= (not position=) on some versions
    ia <- magick::image_annotate(ia, label_a, size = as.integer(label_size), gravity = "northwest",
                                 color = "black", weight = 700, location = "+18+12")
    ib <- magick::image_annotate(ib, label_b, size = as.integer(label_size), gravity = "northwest",
                                 color = "black", weight = 700, location = "+18+12")
    combo <- magick::image_append(c(ia, ib), stack = isTRUE(stack))
    me <- suppressWarnings(as.numeric(max_edge_in)[1L])
    if (!is.finite(me) || me <= 0) me <- 17
    .ipw_write_raster_pdf(combo, dest, density = density, max_edge_in = me)
  }
  invisible(dest)
}

#' 双库 unit PDF → 根 Figures/ 拼图 + 四目录 @ ≥600 dpi
#' @param project_root 课题根
#' @param unit_a,unit_b by_unit 下 【success】 后缀（如 main / eICU）
#' @param role_spec `ipw_jin_role_spec()` 返回值
#' @param out_figures 默认 `project_root/Figures`
ipw_dual_panel_remirror <- function(project_root,
                                    unit_a = "main",
                                    unit_b = "eICU",
                                    label_a = "A. MIMIC",
                                    label_b = "B. eICU",
                                    role_spec = ipw_jin_role_spec(),
                                    out_figures = NULL,
                                    purge = TRUE) {
  project_root <- as.character(project_root)[1L]
  stopifnot(dir.exists(project_root))
  if (!requireNamespace("cli", quietly = TRUE)) stop("need cli", call. = FALSE)

  tag_a <- paste0("\u3010success\u3011", unit_a)
  tag_b <- paste0("\u3010success\u3011", unit_b)
  pdf_a <- file.path(project_root, "by_unit", tag_a, "Figures", "pdf")
  pdf_b <- file.path(project_root, "by_unit", tag_b, "Figures", "pdf")
  if (!dir.exists(pdf_a) || !dir.exists(pdf_b)) {
    stop("missing unit Figures/pdf: ", pdf_a, " | ", pdf_b, call. = FALSE)
  }
  out_fig <- out_figures %||% file.path(project_root, "Figures")
  dir.create(file.path(out_fig, "pdf"), recursive = TRUE, showWarnings = FALSE)

  m_map <- .ipw_map_pdf_roles(pdf_a, role_spec$role_of)
  e_map <- .ipw_map_pdf_roles(pdf_b, role_spec$role_of)

  if (isTRUE(purge)) {
    for (sub in c("pdf", "png", "tiff", "image_information")) {
      d <- file.path(out_fig, sub)
      if (!dir.exists(d)) next
      unlink(list.files(d, pattern = "^Figure", full.names = TRUE))
    }
    unlink(list.files(out_fig, pattern = "^Figure.*\\.(pdf|png|tiff|md)$", full.names = TRUE))
  }

  # 与第一版 Jin 拼图长边对齐（默认 17in）；可用 MEDICAL_BLOCKS_IPW_MAX_EDGE_IN 覆盖
  .ipw_max_edge <- suppressWarnings(as.numeric(
    Sys.getenv("MEDICAL_BLOCKS_IPW_MAX_EDGE_IN", "17")
  )[1L])
  if (!is.finite(.ipw_max_edge) || .ipw_max_edge <= 0) .ipw_max_edge <- 17

  n_ok <- 0L
  missing <- character(0)
  for (r in role_spec$pub_roles) {
    dest_bn <- role_spec$dest_name[[r]]
    if (is.null(dest_bn) || !nzchar(dest_bn)) next
    pa <- m_map[[r]]
    pb <- e_map[[r]]
    if (is.null(pa) || is.null(pb) || !file.exists(pa) || !file.exists(pb)) {
      missing <- c(missing, r)
      cli::cli_alert_danger("pair missing for {r}")
      next
    }
    dest <- file.path(out_fig, "pdf", dest_bn)
    do_stack <- r %in% (role_spec$stack_roles %||% character(0))
    ipw_compose_equal_panels(pa, pb, dest, label_a = label_a, label_b = label_b,
                             stack = do_stack, max_edge_in = .ipw_max_edge)
    cli::cli_alert_success("{dest_bn}{if (do_stack) ' [stack]' else ''}")
    n_ok <- n_ok + 1L
  }

  # magick 双栏拼图天然为整页位图；白名单 + 边长与拼图一致
  .ipw_pub_cfg <- list(
    pub_figures = list(
      max_edge_in = .ipw_max_edge,
      export_png = FALSE,
      export_tiff = FALSE,
      allow_raster_pdf_patterns = c(
        "shiny", "screenshot", "web calculator", "ui capture", "screen capture",
        "Flowchart", "IPW-weighted", "Subgroup", "STEPP",
        "propensity score", "Unweighted Kaplan", "Calibration"
      )
    )
  )
  if (exists("pub_figure_ensure_formats", mode = "function")) {
    pub_figure_ensure_formats(out_fig, config = .ipw_pub_cfg)
  }
  st <- if (exists("pub_figure_formats_status", mode = "function")) {
    pub_figure_formats_status(out_fig, config = .ipw_pub_cfg)
  } else {
    list(ok = NA)
  }
  list(
    ok = isTRUE(st$ok) && !length(missing),
    n_ok = n_ok,
    missing_roles = missing,
    out_figures = out_fig,
    status = st
  )
}

#' Jin 发表表白名单（双库连续编号：主库 Table1/S1，外验 Table2/S3）
#' @param mode `"jin_main"`（默认）仅 sIPTW 基线 + Uno C-index；
#'   `"jin_extended"` 另收插补/UV/VIF/Sens（工程审计用，非 Jin 交稿面）
ipw_jin_table_basename_ok <- function(bn, mode = c("jin_main", "jin_extended")) {
  mode <- match.arg(mode)
  bn <- as.character(bn)[1L]
  if (!grepl("\\.(xlsx|csv)$", bn, ignore.case = TRUE)) return(FALSE)
  # sIPTW 基线（收口后规范为 Table1 主库 / Table2 外验）
  is_sipTW <- grepl(
    "^Table [12]-.*Baseline characteristics before and after sIPTW",
    bn, ignore.case = TRUE
  )
  # Uno（unit 可能仍标 S1/S2；收口后规范为 S1 主库 / S3 外验）
  is_uno <- grepl("^Table S[123]-", bn, ignore.case = TRUE) &&
    grepl("Uno.?s concordance|Uno concordance", bn, ignore.case = TRUE)
  if (identical(mode, "jin_main")) return(is_sipTW || is_uno)
  is_s2 <- grepl("^Table S2-.*(imputation|multiple imputation)", bn, ignore.case = TRUE) &&
    !grepl("Uno", bn, ignore.case = TRUE)
  is_s3_uv <- grepl("^Table S3-.*Univariate", bn, ignore.case = TRUE)
  is_s4 <- grepl("^Table S4-.*(VIF|Multicollinearity)", bn, ignore.case = TRUE)
  is_sens <- grepl("^Table Sens-.*(Multivariable Cox|Overlap Weights)", bn, ignore.case = TRUE)
  is_sipTW || is_uno || is_s2 || is_s3_uv || is_s4 || is_sens
}

#' 根 Tables/Figures → summary_result/ + 软件版本 + 可选 Methods md
#' @param methods_lines 字符向量；NULL 则不写 Methods_statistical_analysis.md
#' @param readme_lines 字符向量；NULL 用默认短 README
#' @param table_keep_mode 见 `ipw_jin_table_basename_ok`；默认 `jin_main`（仅 Table1+S1 Uno）
ipw_finalize_summary_result <- function(project_root,
                                        methods_lines = NULL,
                                        readme_lines = NULL,
                                        extra_pkgs = c(
                                          "WeightIt", "survey", "MatchIt", "cobalt",
                                          "forestploter", "survminer", "magick", "ipw"
                                        ),
                                        software_roles = NULL,
                                        table_keep_mode = c("jin_main", "jin_extended"),
                                        apply_jin_digits = TRUE,
                                        write_midterm = TRUE,
                                        midterm_client = "享受呼吸的快乐",
                                        midterm_no_date = TRUE,
                                        prune_delivery = TRUE,
                                        followup_days = 28L) {
  project_root <- as.character(project_root)[1L]
  stopifnot(dir.exists(project_root))
  if (!requireNamespace("cli", quietly = TRUE)) stop("need cli", call. = FALSE)
  table_keep_mode <- match.arg(table_keep_mode)
  followup_days <- as.integer(followup_days %||% 28L)[1L]
  if (!is.finite(followup_days) || followup_days <= 0L) followup_days <- 28L

  sum_root <- file.path(project_root, "summary_result")
  tab_dir <- file.path(sum_root, "Tables")
  fig_dir <- file.path(sum_root, "Figures")
  for (d in c(sum_root, tab_dir, fig_dir)) {
    dir.create(d, recursive = TRUE, showWarnings = FALSE)
  }

  src_tabs <- character(0)
  root_tabs <- file.path(project_root, "Tables")
  if (dir.exists(root_tabs)) {
    src_tabs <- list.files(root_tabs, pattern = "\\.(xlsx|csv)$", full.names = TRUE)
  }
  for (tag in list.files(file.path(project_root, "by_unit"), pattern = "^\u3010success\u3011")) {
    ut <- file.path(project_root, "by_unit", tag, "Tables")
    if (!dir.exists(ut)) next
    src_tabs <- c(src_tabs, list.files(
      ut, pattern = "^Table (1|S[1-4]|Sens)-.*\\.(xlsx|csv)$", full.names = TRUE
    ))
  }
  src_tabs <- unique(src_tabs)
  src_tabs <- src_tabs[vapply(
    basename(src_tabs), ipw_jin_table_basename_ok, logical(1), mode = table_keep_mode
  )]
  # 同角色去重：优先内容匹配后的标准文件名；同 basename 取最新
  unlink(list.files(tab_dir, full.names = TRUE))
  by_bn <- split(src_tabs, basename(src_tabs))
  for (bn in names(by_bn)) {
    paths <- by_bn[[bn]]
    paths <- paths[order(file.info(paths)$mtime, decreasing = TRUE)]
    file.copy(paths[[1L]], file.path(tab_dir, bn), overwrite = TRUE)
  }
  # 双库连续编号：外验 Table1→Table2，Uno S1→S3（文件名+后续 A1 同步）
  if (identical(table_keep_mode, "jin_main")) {
    .ipw_renumber_dual_jin_tables(tab_dir, followup_days = followup_days)
  }
  cli::cli_alert_success(
    "Tables -> {tab_dir} ({length(list.files(tab_dir))} files; mode={table_keep_mode})"
  )

  src_fig <- file.path(project_root, "Figures")
  if (!dir.exists(src_fig)) stop("missing root Figures: ", src_fig, call. = FALSE)
  for (sub in c("pdf", "png", "tiff", "image_information")) {
    d <- file.path(fig_dir, sub)
    if (dir.exists(d)) unlink(list.files(d, full.names = TRUE))
    dir.create(d, recursive = TRUE, showWarnings = FALSE)
    src_sub <- file.path(src_fig, sub)
    if (!dir.exists(src_sub)) next
    fs <- list.files(src_sub, full.names = TRUE)
    if (length(fs)) file.copy(fs, d, overwrite = TRUE)
  }
  .ipw_max_edge <- suppressWarnings(as.numeric(
    Sys.getenv("MEDICAL_BLOCKS_IPW_MAX_EDGE_IN", "17")
  )[1L])
  if (!is.finite(.ipw_max_edge) || .ipw_max_edge <= 0) .ipw_max_edge <- 17
  .ipw_pub_cfg <- list(
    pub_figures = list(
      max_edge_in = .ipw_max_edge,
      export_png = FALSE,
      export_tiff = FALSE,
      allow_raster_pdf_patterns = c(
        "shiny", "screenshot", "web calculator", "ui capture", "screen capture",
        "Flowchart", "IPW-weighted", "Subgroup", "STEPP",
        "propensity score", "Unweighted Kaplan", "Calibration"
      )
    )
  )
  if (exists("pub_figure_ensure_formats", mode = "function")) {
    pub_figure_ensure_formats(fig_dir, config = .ipw_pub_cfg)
  }
  st <- if (exists("pub_figure_formats_status", mode = "function")) {
    pub_figure_formats_status(fig_dir, config = .ipw_pub_cfg)
  } else list(ok = NA)
  cli::cli_alert_info(
    "Figures four-format ok={isTRUE(st$ok)}; n_pdf={length(list.files(file.path(fig_dir,'pdf')))}"
  )

  if (exists("pub_write_software_versions", mode = "function")) {
    pub_write_software_versions(
      index_root = sum_root,
      project_root = project_root,
      config = list(software_versions = list(extra_pkgs = extra_pkgs))
    )
  }
  if (exists("pub_write_methods_software_section", mode = "function")) {
    roles <- software_roles %||% c(
      survival = "Cox models / Surv objects",
      survminer = "Kaplan–Meier and risk tables",
      WeightIt = "Overlap weights (ATO)",
      survey = "IPTW-weighted designs / subgroup",
      tableone = "Baseline Table 1 + SMD",
      mice = "Multiple imputation",
      forestploter = "Subgroup forest (Fig 3)",
      ggplot2 = "STEPP / calibration panels",
      magick = "Dual-panel figure composition",
      openxlsx = "SCI three-line xlsx"
    )
    pub_write_methods_software_section(
      out_path = sum_root, roles = roles, extra_pkgs = extra_pkgs
    )
  }

  if (!is.null(methods_lines) && length(methods_lines)) {
    writeLines(methods_lines, file.path(sum_root, "Methods_statistical_analysis.md"),
               useBytes = TRUE)
  }

  # Jin 小数位 / 禁下划线 / Times / Data+项目信息 / 可选中期 / 白名单 prune
  if (isTRUE(apply_jin_digits)) {
    tryCatch(
      ipw_jin_scrub_delivery_tables(tab_dir),
      error = function(e) cli::cli_alert_warning("Jin digit scrub: {e$message}")
    )
  }
  if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    tryCatch(
      pub_sync_xlsx_a1_titles_to_filenames(tab_dir),
      error = function(e) NULL
    )
  }
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(
      pub_delivery_scrub_display(sum_root),
      error = function(e) cli::cli_alert_warning("display scrub: {e$message}")
    )
  }
  if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
    tryCatch(
      pub_delivery_ensure_project_assets(sum_root, project_root = project_root),
      error = function(e) cli::cli_alert_warning("project assets: {e$message}")
    )
  }
  mid_res <- NULL
  if (isTRUE(write_midterm)) {
    mid_res <- tryCatch(
      ipw_write_midterm_report(
        summary_root = sum_root,
        client = midterm_client,
        no_date = isTRUE(midterm_no_date),
        exposure_lab = "阿替普酶（处方∪输液）",
        outcome_lab = sprintf("%d天全因死亡", followup_days),
        datasets = "MIMIC-IV、eICU",
        methods_lab = "IPW（sIPTW）预后关联",
        followup_days = followup_days
      ),
      error = function(e) {
        cli::cli_alert_warning("midterm: {e$message}")
        NULL
      }
    )
  }
  if (isTRUE(prune_delivery) && exists("pub_prune_delivery_root", mode = "function")) {
    tryCatch(
      pub_prune_delivery_root(sum_root, keep_raster = FALSE),
      error = function(e) cli::cli_alert_warning("prune: {e$message}")
    )
  }

  list(
    ok = isTRUE(st$ok),
    summary_root = sum_root,
    status = st,
    midterm = mid_res
  )
}

#' 双库 Jin 表连续编号：主库 Table1+S1；外验 Table2+S3（Uno 可能源号为 S1/S2）
.ipw_renumber_dual_jin_tables <- function(tab_dir,
                                          primary_lab = "MIMIC",
                                          ext_lab = "eICU",
                                          followup_days = 28L) {
  tab_dir <- as.character(tab_dir)[1L]
  if (!dir.exists(tab_dir)) return(invisible(FALSE))
  days <- as.integer(followup_days %||% 28L)[1L]
  if (!is.finite(days) || days <= 0L) days <- 28L
  fs <- list.files(tab_dir, pattern = "\\.xlsx$", full.names = TRUE)
  .pick <- function(lab, kind) {
    hits <- fs
    if (identical(kind, "sipTW")) {
      hits <- hits[grepl(lab, basename(hits), fixed = TRUE) &
                     grepl("sIPTW", basename(hits), ignore.case = TRUE)]
    } else {
      hits <- hits[grepl(lab, basename(hits), fixed = TRUE) &
                     grepl("Uno", basename(hits), ignore.case = TRUE)]
    }
    if (!length(hits)) return(NULL)
    hits[which.max(file.info(hits)$mtime)]
  }
  .move_to <- function(src, dest_bn) {
    if (is.null(src) || !file.exists(src)) return(FALSE)
    dest <- file.path(tab_dir, dest_bn)
    if (!identical(normalizePath(src, winslash = "/", mustWork = FALSE),
                   normalizePath(dest, winslash = "/", mustWork = FALSE))) {
      if (file.exists(dest)) unlink(dest)
      file.rename(src, dest)
    }
    TRUE
  }
  .move_to(
    .pick(primary_lab, "sipTW"),
    sprintf("Table 1-%s. Baseline characteristics before and after sIPTW.xlsx", primary_lab)
  )
  .move_to(
    .pick(ext_lab, "sipTW"),
    sprintf("Table 2-%s. Baseline characteristics before and after sIPTW.xlsx", ext_lab)
  )
  .move_to(
    .pick(primary_lab, "uno"),
    sprintf("Table S1-%s. The Uno's concordance index at %d-day.xlsx", primary_lab, days)
  )
  .move_to(
    .pick(ext_lab, "uno"),
    sprintf("Table S3-%s. The Uno's concordance index at %d-day.xlsx", ext_lab, days)
  )
  # drop any leftover non-canonical Jin tables
  left <- list.files(tab_dir, pattern = "\\.xlsx$", full.names = TRUE)
  # after rename, only canonical names should remain; remove stray Uno S2 etc. if duplicate
  canon <- c(
    sprintf("Table 1-%s. Baseline characteristics before and after sIPTW.xlsx", primary_lab),
    sprintf("Table 2-%s. Baseline characteristics before and after sIPTW.xlsx", ext_lab),
    sprintf("Table S1-%s. The Uno's concordance index at %d-day.xlsx", primary_lab, days),
    sprintf("Table S3-%s. The Uno's concordance index at %d-day.xlsx", ext_lab, days)
  )
  for (f in left) {
    if (!(basename(f) %in% canon)) unlink(f)
  }
  invisible(TRUE)
}

# ── Jin 小数位铁律（对照 Jin 2026 Table1 / Table S1）────────────────────────
# Table1: % 1 位；连续 mean(SD) 2 位；P=NEJM 可变位；未加权 SMD 2 位；加权 SMD 3 位；N 千分位
# Table S*: Uno C 与 95%CI 均为 2 位（如 0.68 / (0.64, 0.72)）
# 图面 HR/CI：2 位（与正文一致）

ipw_jin_format_p <- function(x) {
  # Jin / ICMJE：P>0.01 两位；否则三位；<0.001
  x <- suppressWarnings(as.numeric(gsub("[<>\\s]", "", as.character(x))))
  if (!is.finite(x)) return("")
  old <- tryCatch(getOption("medical_blocks.pub_digits.p_style"), error = function(e) NULL)
  on.exit(options(medical_blocks.pub_digits.p_style = old), add = TRUE)
  options(medical_blocks.pub_digits.p_style = "nejm")
  if (exists("pub_format_p", mode = "function")) return(pub_format_p(x))
  if (x < 0.001) return("<0.001")
  if (x <= 0.01) return(sprintf("%.3f", x))
  sprintf("%.2f", x)
}

ipw_jin_format_smd <- function(x, digits = 2L) {
  x <- suppressWarnings(as.numeric(gsub("<", "", as.character(x))))
  if (!is.finite(x)) return("")
  sprintf(paste0("%.", as.integer(digits)[1L], "f"), x)
}

ipw_jin_format_uno_ci <- function(lo, hi) {
  lo <- suppressWarnings(as.numeric(lo))
  hi <- suppressWarnings(as.numeric(hi))
  if (!is.finite(lo) || !is.finite(hi)) return("")
  sprintf("(%.2f, %.2f)", lo, hi)
}

#' 外科改已导出 Jin Table1 / Uno xlsx 小数位（零改样式边框）
ipw_jin_scrub_delivery_tables <- function(tab_dir) {
  tab_dir <- as.character(tab_dir)[1L]
  stopifnot(dir.exists(tab_dir))
  if (!exists("pub_xlsx_edit_cells", mode = "function")) {
    source_candidates <- c(
      file.path(Sys.getenv("MEDICAL_BLOCKS_ROOT", ""), "R/pub_xlsx_surgical.R"),
      "R/pub_xlsx_surgical.R"
    )
    for (s in source_candidates) if (nzchar(s) && file.exists(s)) {
      source(s, local = FALSE)
      break
    }
  }
  fs <- list.files(tab_dir, pattern = "\\.xlsx$", full.names = TRUE)
  n_ok <- 0L
  for (f in fs) {
    bn <- basename(f)
    if (grepl("sIPTW|Baseline characteristics before and after sIPTW", bn, ignore.case = TRUE)) {
      if (isTRUE(.ipw_jin_scrub_table1_file(f))) n_ok <- n_ok + 1L
    } else if (grepl("Uno", bn, ignore.case = TRUE)) {
      if (isTRUE(.ipw_jin_scrub_uno_file(f))) n_ok <- n_ok + 1L
    }
  }
  if (requireNamespace("cli", quietly = TRUE)) {
    cli::cli_alert_success("Jin digit scrub: {n_ok}/{length(fs)} tables @ {tab_dir}")
  }
  invisible(n_ok)
}

.ipw_jin_scrub_table1_file <- function(path) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) return(FALSE)
  wb <- tryCatch(openxlsx::loadWorkbook(path), error = function(e) NULL)
  if (is.null(wb)) return(FALSE)
  df <- tryCatch(openxlsx::read.xlsx(wb, sheet = 1L, colNames = FALSE), error = function(e) NULL)
  if (is.null(df) || nrow(df) < 3L) return(FALSE)
  # row1 title; row2 headers; find P / SMD cols from header rows
  hdr2 <- as.character(unlist(df[2, , drop = TRUE]))
  hdr3 <- if (nrow(df) >= 3L) as.character(unlist(df[3, , drop = TRUE])) else character(0)
  find_col <- function(pats, rows) {
    for (r in rows) {
      for (j in seq_along(r)) {
        if (any(vapply(pats, function(p) grepl(p, r[[j]], ignore.case = TRUE), logical(1)))) {
          return(j)
        }
      }
    }
    NA_integer_
  }
  # openxlsx read may collapse merged headers; scan first 3 rows as matrix
  mat <- as.matrix(df)
  p_col <- NA_integer_
  smd_uw <- NA_integer_
  smd_wt <- NA_integer_
  for (j in seq_len(ncol(mat))) {
    cell <- paste(mat[seq_len(min(3L, nrow(mat))), j], collapse = " ")
    if (grepl("^P\\b|P¹|P1", cell) && !grepl("SMD|Difference", cell, ignore.case = TRUE)) {
      p_col <- j
    }
    if (grepl("Unweighted", cell, ignore.case = TRUE)) smd_uw <- j
    if (grepl("Weighted", cell, ignore.case = TRUE) && !grepl("Unweighted", cell, ignore.case = TRUE)) {
      smd_wt <- j
    }
  }
  # header N commas in row 2
  edits <- list()
  for (j in seq_len(ncol(mat))) {
    v <- as.character(mat[2L, j])
    if (!nzchar(v) || is.na(v)) next
    if (grepl("N\\s*=\\s*[0-9]{4,}", v)) {
      m <- regexec("N\\s*=\\s*([0-9]+)", v, perl = TRUE)
      r <- regmatches(v, m)[[1]]
      if (length(r) >= 2L) {
        n <- as.integer(r[[2L]])
        nlab <- format(n, big.mark = ",", scientific = FALSE, trim = TRUE)
        nv <- sub("N\\s*=\\s*[0-9]+", paste0("N=", nlab), v, perl = TRUE)
        if (!identical(nv, v)) edits[[length(edits) + 1L]] <- data.frame(row = 2L, col = j, value = nv)
      }
    }
  }
  for (i in seq.int(4L, nrow(mat))) {
    if (!is.na(p_col) && p_col <= ncol(mat)) {
      raw <- as.character(mat[i, p_col])
      raw <- gsub("&lt;", "<", raw, fixed = TRUE)
      raw <- gsub("&gt;", ">", raw, fixed = TRUE)
      if (nzchar(trimws(raw)) && !grepl("P values|threshold|footnote|¹|²", raw, ignore.case = TRUE)) {
        if (grepl("<\\s*0\\.001", raw)) {
          nv <- "<0.001"
        } else {
          nv <- ipw_jin_format_p(raw)
        }
        # 始终回写，清掉 HTML 实体残留
        if (nzchar(nv) && !identical(nv, as.character(mat[i, p_col]))) {
          edits[[length(edits) + 1L]] <- data.frame(row = i, col = p_col, value = nv)
        }
      }
    }
    if (!is.na(smd_uw) && smd_uw <= ncol(mat)) {
      raw <- as.character(mat[i, smd_uw])
      if (nzchar(trimws(raw)) && grepl("^[0-9.]+$", trimws(raw))) {
        nv <- ipw_jin_format_smd(raw, 2L)
        if (nzchar(nv) && !identical(nv, raw)) {
          edits[[length(edits) + 1L]] <- data.frame(row = i, col = smd_uw, value = nv)
        }
      }
    }
    if (!is.na(smd_wt) && smd_wt <= ncol(mat)) {
      raw <- as.character(mat[i, smd_wt])
      if (nzchar(trimws(raw)) && grepl("^[0-9.]+$", trimws(raw))) {
        nv <- ipw_jin_format_smd(raw, 3L)
        if (nzchar(nv) && !identical(nv, raw)) {
          edits[[length(edits) + 1L]] <- data.frame(row = i, col = smd_wt, value = nv)
        }
      }
    }
  }
  if (!length(edits)) return(TRUE)
  ed <- do.call(rbind, edits)
  if (exists("pub_xlsx_edit_cells", mode = "function")) {
    pub_xlsx_edit_cells(path, ed)
  } else {
    for (k in seq_len(nrow(ed))) {
      openxlsx::writeData(wb, 1L, ed$value[[k]], startCol = ed$col[[k]], startRow = ed$row[[k]])
    }
    openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  }
  TRUE
}

.ipw_jin_scrub_uno_file <- function(path) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) return(FALSE)
  wb <- tryCatch(openxlsx::loadWorkbook(path), error = function(e) NULL)
  if (is.null(wb)) return(FALSE)
  df <- tryCatch(openxlsx::read.xlsx(wb, sheet = 1L, colNames = FALSE), error = function(e) NULL)
  if (is.null(df) || nrow(df) < 3L) return(FALSE)
  mat <- as.matrix(df)
  # find data row with C-index numeric + CI
  edits <- list()
  for (i in seq_len(nrow(mat))) {
    for (j in seq_len(ncol(mat))) {
      v <- as.character(mat[i, j])
      if (!nzchar(v) || is.na(v)) next
      # point estimate alone e.g. 0.760 → 0.76
      if (grepl("^0\\.[0-9]{3,}$", trimws(v))) {
        nv <- sprintf("%.2f", as.numeric(v))
        if (!identical(nv, trimws(v))) {
          edits[[length(edits) + 1L]] <- data.frame(row = i, col = j, value = nv)
        }
      }
      # CI (0.740, 0.790) or (0.740-0.790)
      if (grepl("^\\(\\s*0\\.[0-9]+\\s*[,，]\\s*0\\.[0-9]+\\s*\\)$", trimws(v))) {
        nums <- as.numeric(unlist(regmatches(v, gregexpr("0\\.[0-9]+", v))))
        if (length(nums) >= 2L) {
          nv <- ipw_jin_format_uno_ci(nums[[1]], nums[[2]])
          if (!identical(nv, trimws(v))) {
            edits[[length(edits) + 1L]] <- data.frame(row = i, col = j, value = nv)
          }
        }
      }
    }
  }
  if (!length(edits)) return(TRUE)
  ed <- do.call(rbind, edits)
  if (exists("pub_xlsx_edit_cells", mode = "function")) {
    pub_xlsx_edit_cells(path, ed)
  } else {
    for (k in seq_len(nrow(ed))) {
      openxlsx::writeData(wb, 1L, ed$value[[k]], startCol = ed$col[[k]], startRow = ed$row[[k]])
    }
    openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  }
  TRUE
}

#' IPW 引擎中期（客户可配；默认无分析日期）
ipw_write_midterm_report <- function(summary_root,
                                     client = "享受呼吸的快乐",
                                     no_date = TRUE,
                                     exposure_lab = "阿替普酶（处方∪输液）",
                                     outcome_lab = NULL,
                                     datasets = "MIMIC-IV、eICU",
                                     methods_lab = "IPW（sIPTW）预后关联",
                                     report_title = NULL,
                                     followup_days = 28L) {
  sr <- as.character(summary_root)[1L]
  stopifnot(dir.exists(sr))
  days <- as.integer(followup_days %||% 28L)[1L]
  if (!is.finite(days) || days <= 0L) days <- 28L
  if (is.null(outcome_lab) || !nzchar(as.character(outcome_lab)[1L])) {
    outcome_lab <- sprintf("%d天全因死亡", days)
  }
  outcome_lab <- as.character(outcome_lab)[1L]
  client <- as.character(client %||% "享受呼吸的快乐")[1L]
  if (!nzchar(client)) client <- "享受呼吸的快乐"
  if (is.null(report_title) || !nzchar(as.character(report_title)[1L])) {
    report_title <- sprintf(
      "指南D/E组肺栓塞患者%s与%s的IPW关联分析", exposure_lab, outcome_lab
    )
  }
  outcome_en <- sprintf("%d-day all-cause mortality", days)
  # 展示层公式：禁止 Alteplase_rx / 下划线代码腔
  formula_display <- paste0(
    "阿替普酶暴露：处方记录或静脉输注记录任一阳性计为暴露（是），",
    "否则为未暴露（否）"
  )
  info <- file.path(sr, "项目信息-中期.md")
  .info_lines <- c(
    sprintf("客户: %s", client),
    sprintf("暴露指标: %s", exposure_lab),
    sprintf("结局: %s", outcome_lab),
    sprintf("报告标题: %s", report_title),
    "标题副题: 无",
    "研究人群: 急性肺栓塞指南风险分组 D/E ICU 患者",
    sprintf("分析方法: %s", methods_lab),
    sprintf("数据集: %s", datasets),
    "类型: 中期分析结果",
    sprintf("指标计算公式: %s", formula_display),
    if (isTRUE(no_date)) "分析日期: 无" else NULL,
    if (isTRUE(no_date)) "日期: 无" else NULL,
    ""
  )
  .txt_body <- paste(enc2utf8(as.character(.info_lines)), collapse = "\n")
  if (!grepl("\n$", .txt_body)) .txt_body <- paste0(.txt_body, "\n")
  writeBin(charToRaw(.txt_body), info)

  # structured 项目信息.md（交付白名单）
  info_pub <- file.path(sr, "项目信息.md")
  writeBin(charToRaw(.txt_body), info_pub)

  skill <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "."),
    ".cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py"
  )
  if (!file.exists(skill)) {
    skill <- "/mnt/e/01block/01Block-new-Final/.cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py"
  }
  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  # inspect
  system2(py, c(skill, "--inspect", "--project", sr), stdout = TRUE, stderr = TRUE)

  # 中文叙述 content.json（禁止英文文件名当小节标题、禁止下划线公式）
  .fig <- function(stem) file.path("Figures/pdf", stem)
  .tab <- function(stem) file.path("Tables", stem)
  content <- list(
    meta = list(
      report_title = as.character(report_title)[1L],
      client = client,
      population = "急性肺栓塞指南风险分组 D/E ICU 患者",
      datasets = datasets,
      methods = methods_lab,
      exposure = exposure_lab,
      outcome = outcome_lab
    ),
    abbreviations = list(
      list(缩写词 = "IPW", 对应英文 = "Inverse probability weighting", 对应中文 = "逆概率加权", 单位 = "—"),
      list(缩写词 = "sIPTW", 对应英文 = "Stabilized IPTW", 对应中文 = "稳定化治疗逆概率加权", 单位 = "—"),
      list(缩写词 = "PE", 对应英文 = "Pulmonary embolism", 对应中文 = "肺栓塞", 单位 = "—"),
      list(缩写词 = "HR", 对应英文 = "Hazard ratio", 对应中文 = "风险比", 单位 = "—"),
      list(缩写词 = "SMD", 对应英文 = "Standardized mean difference", 对应中文 = "标准化均数差", 单位 = "—"),
      list(缩写词 = "KM", 对应英文 = "Kaplan–Meier", 对应中文 = "Kaplan–Meier 生存曲线", 单位 = "—"),
      list(缩写词 = "STEPP", 对应英文 = "Subpopulation treatment effect pattern plot", 对应中文 = "亚组治疗效应模式图", 单位 = "—")
    ),
    chapters = list(
      list(
        title = "研究设计与纳排",
        intro = paste0(
          "本分析在 MIMIC（开发）与 eICU（外验）中，于指南风险分组 D/E 的肺栓塞 ICU 患者里，",
          sprintf("估计阿替普酶（处方或输液）与 %d 天全因死亡的关联。缺生存时间/状态者在进入加权前剔除，", days),
          "使纳排图、基线表与生存曲线共用同一分析分母。"
        ),
        formula = formula_display,
        sections = list(
          list(
            title = "纳排流程",
            intro = paste0(
              "图1 为双库纳排。MIMIC 分析集 1,144 例（阿替普酶 317）；",
              "eICU 分析集 1,605 例（阿替普酶 103）。底部分叉与基线表暴露列一致。"
            ),
            figure = .fig("Figure 1. Flowchart of patient selection (IPW alteplase cohort).pdf"),
            caption = "研究对象纳排流程（左 MIMIC，右 eICU）"
          )
        )
      ),
      list(
        title = "基线特征与加权平衡",
        intro = "表1、表2 分别报告 MIMIC 与 eICU 在稳定化 IPTW 前后的基线与标准化均数差。",
        sections = list(
          list(
            title = "MIMIC 基线（表1）",
            intro = "总体 N=1,144。加权后多数协变量绝对 SMD 下降。",
            table = .tab("Table 1-MIMIC. Baseline characteristics before and after sIPTW.xlsx"),
            caption = "MIMIC：加权前后基线特征"
          ),
          list(
            title = "eICU 基线（表2）",
            intro = "总体 N=1,605。阿替普酶组占比较低。",
            table = .tab("Table 2-eICU. Baseline characteristics before and after sIPTW.xlsx"),
            caption = "eICU：加权前后基线特征"
          ),
          list(
            title = "倾向评分与 SMD",
            intro = "附图 S1 展示加权前后倾向评分分布与 Love plot。",
            figure = .fig("Figure S1. The distribution of propensity score and standardized mean difference before and after weighting.pdf"),
            caption = "倾向评分分布与加权前后标准化均数差"
          )
        )
      ),
      list(
        title = "主要关联结果",
        intro = paste0(
          sprintf("图2 为 IPW 加权 Kaplan–Meier（%d 天全因死亡）。", days),
          "具体 HR 与置信区间见图面标注。图 S2 为未加权敏感性展示。"
        ),
        sections = list(
          list(
            title = "加权生存曲线",
            figure = .fig(sprintf(
              "Figure 2. IPW-weighted Kaplan–Meier curves of %s by Alteplase.pdf",
              outcome_en
            )),
            caption = sprintf("IPW 加权 Kaplan–Meier 曲线（%d 天全因死亡）", days)
          ),
          list(
            title = "未加权生存曲线",
            figure = .fig(sprintf(
              "Figure S2. Unweighted Kaplan–Meier curves of %s by Alteplase.pdf",
              outcome_en
            )),
            caption = "未加权 Kaplan–Meier 曲线"
          )
        )
      ),
      list(
        title = "亚组、年龄分层与 STEPP",
        intro = "图3–5 与附图 S3 给出亚组森林、年龄分层 KM、STEPP 及校准/ROC。",
        sections = list(
          list(
            title = "亚组分析",
            figure = .fig("Figure 3. Subgroup analysis of Alteplase (IPTW-adjusted).pdf"),
            caption = "阿替普酶 IPTW 调整亚组分析"
          ),
          list(
            title = "年龄分层生存曲线",
            figure = .fig(sprintf(
              "Figure 4. Subgroup Kaplan–Meier curves of %d-day mortality by age.pdf",
              days
            )),
            caption = "按年龄分层的加权 KM"
          ),
          list(
            title = "STEPP",
            figure = .fig(sprintf(
              "Figure 5. STEPP of %d-day survival by Alteplase across composite risk.pdf",
              days
            )),
            caption = sprintf("复合风险轴上的 STEPP（%d 天生存）", days)
          ),
          list(
            title = "校准与 ROC",
            figure = .fig(sprintf(
              "Figure S3. Calibration and receiver operating characteristic curves of the prediction model at %d-day.pdf",
              days
            )),
            caption = sprintf("%d 天预测模型校准与 ROC", days)
          )
        )
      ),
      list(
        title = "补充：Uno 一致性指数",
        intro = sprintf(
          "表 S1、表 S3 对齐 Jin 补充表：%d 天 Uno 一致性指数及扰动置信区间。",
          days
        ),
        sections = list(
          list(
            title = "MIMIC Uno 指数（表 S1）",
            intro = sprintf("%d 天 Uno 指数见下表。", days),
            table = .tab(sprintf(
              "Table S1-MIMIC. The Uno's concordance index at %d-day.xlsx", days
            )),
            caption = sprintf("MIMIC：%d 天 Uno 一致性指数", days)
          ),
          list(
            title = "eICU Uno 指数（表 S3）",
            intro = sprintf("%d 天 Uno 指数见下表。", days),
            table = .tab(sprintf(
              "Table S3-eICU. The Uno's concordance index at %d-day.xlsx", days
            )),
            caption = sprintf("eICU：%d 天 Uno 一致性指数", days)
          )
        )
      )
    )
  )
  cj <- file.path(sr, "content.json")
  jsonlite::write_json(content, cj, auto_unbox = TRUE, pretty = TRUE)

  out_pdf <- file.path(sr, paste0(client, "中期分析结果.pdf"))
  # drop old midterm pdfs
  old_mids <- list.files(sr, pattern = "中期.*\\.pdf$", full.names = TRUE)
  old_mids <- old_mids[!grepl(paste0("^", gsub("([\\^$.|?*+(){}\\[\\]\\\\])", "\\\\\\1", client)), basename(old_mids))]
  if (length(old_mids)) unlink(old_mids)

  st <- system2(
    py,
    c(skill, "--build", "--project", sr, "--content", cj, "--out", out_pdf),
    stdout = TRUE, stderr = TRUE
  )
  ok <- file.exists(out_pdf)
  if (requireNamespace("cli", quietly = TRUE)) {
    if (ok) cli::cli_alert_success("中期 PDF -> {out_pdf}")
    else cli::cli_alert_danger("中期失败: {paste(utils::tail(st, 8), collapse = ' | ')}")
  }
  invisible(list(ok = ok, pdf = out_pdf, log = st))
}
