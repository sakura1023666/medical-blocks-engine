###############################################################################
# dual_db_combine_figures.R — 汇总 Figures 成对分库 PDF → A/B 拼图
#
# 挂点：incidence_batch_finalize_index_outputs（mirror_dual_db_aggregate 之后）
# 规格：docs/superpowers/specs/2026-08-12-dual-db-combine-paired-figures-design.md
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

# 本文件所在目录（source 时记录），供定位 dual_db_compose_pair_vector.py
.DUAL_DB_COMBINE_DIR <- tryCatch({
  of <- sys.frame(1)$ofile
  if (!is.null(of) && nzchar(as.character(of)[1L])) {
    dirname(normalizePath(of, winslash = "/", mustWork = FALSE))
  } else {
    NA_character_
  }
}, error = function(e) NA_character_)

.dual_db_combine_cfg <- function(config) {
  dd <- config$dual_db %||% list()
  cfg <- dd$combine_figures %||% list()
  ## Jin Fig2 = 三时点×双库六页全宽；禁止左右并排压缩（刻度必叠）
  skip_roles <- as.character(cfg$skip_roles %||% character(0))
  .jin_scheme <- FALSE
  if (exists("jin_index_sofa_is_pub_scheme", mode = "function")) {
    .jin_scheme <- isTRUE(jin_index_sofa_is_pub_scheme(config))
  } else {
    .sch <- tolower(as.character(
      (config$survival_batch %||% config$incidence_batch %||%
         config$ml_batch %||% list())$pub_figure_scheme %||% ""
    )[1L])
    .jin_scheme <- identical(.sch, "jin_index_sofa")
  }
  if (isTRUE(.jin_scheme)) {
    skip_roles <- unique(c(skip_roles, "fig2_nomogram"))
  }
  list(
    enable = isTRUE(cfg$enable %||% TRUE),
    remove_singles = isTRUE(cfg$remove_singles %||% TRUE),
    drop_missing_overview = isTRUE(cfg$drop_missing_overview %||% TRUE),
    panel_order = as.character(cfg$panel_order %||% "primary_first")[1L],
    # 全项目默认：外标仅库名（CHARLS / NHANES），不加 A./B. 字母前缀
    label_format = as.character(cfg$label_format %||% "{db}")[1L],
    layout_by_role = cfg$layout_by_role %||% NULL,
    skip_roles = skip_roles,
    dpi = as.integer(cfg$dpi %||% 200L)[1L],
    label_cex = as.numeric(cfg$label_cex %||% 1.15)[1L],
    primary = as.character((dd$primary %||% list())$name %||% "primary")[1L],
    secondary = as.character((dd$secondary %||% list())$name %||% "secondary")[1L],
    tertiary = as.character((dd$tertiary %||% list())$name %||% "")[1L],
    databases = {
      d <- unique(c(
        as.character((dd$primary %||% list())$name %||% "")[1L],
        as.character((dd$secondary %||% list())$name %||% "")[1L],
        as.character((dd$tertiary %||% list())$name %||% "")[1L],
        as.character(dd$databases %||% character(0))
      ))
      d[nzchar(d)]
    }
  )
}

.dual_db_panel_label <- function(letter, db, fmt = "{db}") {
  db <- as.character(db %||% "")[1L]
  # 展示层禁下划线：MIMIC_IV → MIMIC IV（目录名可保留下划线）
  db_disp <- gsub("_", " ", db, fixed = TRUE)
  letter <- as.character(letter %||% "A")[1L]
  fmt <- as.character(fmt %||% "{db}")[1L]
  if (!nzchar(fmt) || identical(fmt, "{db}") || identical(tolower(fmt), "db")) {
    return(db_disp)
  }
  out <- gsub("{db}", db_disp, fmt, fixed = TRUE)
  out <- gsub("{letter}", letter, out, fixed = TRUE)
  # 仅当格式本身带字母前缀（如 "A. {db}"）时，把首字母换成当前面板字母
  if (grepl("^[A-Z]\\.", fmt)) {
    out <- sub("^[A-Z]\\.", paste0(letter, "."), out)
  }
  out
}

.dual_db_is_missing_overview <- function(bn) {
  grepl("Missing\\s*Value\\s*Overview", bn, ignore.case = TRUE)
}

#' 从文件名解析库标签与配对键
#' @return NULL 或 list(db=, key=, layout_hint=)
.dual_db_normalize_pair_key <- function(key) {
  key <- as.character(key %||% "")[1L]
  if (!nzchar(key)) return(key)
  # 发病双库：去掉 Weighted 前缀，统一 RCS / 亚组 / 中介路径标题，便于 NHANES↔CHARLS 成对
  key <- sub("Weighted\\s+RCS\\s+of\\s+", "RCS of ", key, ignore.case = TRUE, perl = TRUE)
  key <- sub("RCS\\s+plot\\s+between\\s+", "RCS of ", key, ignore.case = TRUE, perl = TRUE)
  # 统一为「Subgroup Forest analyses」（保留 Forest，供 ML Fig8 交付名；勿再收成无 Forest）
  key <- sub("Weighted\\s+Subgroup\\s+(Forest\\s+)?(analyses\\s+)?of\\s+",
             "Subgroup Forest analyses of ", key, ignore.case = TRUE, perl = TRUE)
  key <- sub("Subgroup\\s+analyses\\s+of\\s+",
             "Subgroup Forest analyses of ", key, ignore.case = TRUE, perl = TRUE)
  key <- sub("Subgroup\\s+of\\s+", "Subgroup Forest analyses of ", key, ignore.case = TRUE, perl = TRUE)
  key <- sub("Weighted\\s+mediation\\s+path\\s+diagram\\s+of\\s+",
             "Mediation path diagram of ", key, ignore.case = TRUE, perl = TRUE)
  key <- sub("Weighted\\s+[Mm]ediation\\s+", "Mediation ", key, ignore.case = TRUE, perl = TRUE)
  # "RCS of X and Diabetic Nephropathy" vs "RCS of X and DN"
  key <- gsub("Diabetic\\s+Nephropathy", "DN", key, ignore.case = TRUE, perl = TRUE)
  key
}

.dual_db_parse_paired_figure_bn <- function(bn, db_names) {
  bn <- as.character(bn %||% "")[1L]
  if (!nzchar(bn) || !grepl("\\.pdf$", bn, ignore.case = TRUE)) return(NULL)
  if (!grepl("^Figure", bn, ignore.case = TRUE)) return(NULL)
  if (.dual_db_is_missing_overview(bn)) return(NULL)

  db_names <- unique(as.character(db_names[nzchar(as.character(db_names))]))
  if (!length(db_names)) return(NULL)
  # 长名优先，避免短前缀误伤
  db_names <- db_names[order(-nchar(db_names))]
  stem <- sub("\\.pdf$", "", bn, ignore.case = TRUE)

  for (db in db_names) {
    # Figure N-DB. Caption  / Figure SN-DB. Caption
    re_dash <- paste0(
      "^(Figure\\s+[0-9S]+)-",
      .dual_db_regex_escape(db),
      "(\\..+)$"
    )
    if (grepl(re_dash, stem, ignore.case = TRUE, perl = TRUE)) {
      key <- paste0(
        sub(re_dash, "\\1\\2", stem, ignore.case = TRUE, perl = TRUE),
        ".pdf"
      )
      return(list(db = db, key = .dual_db_normalize_pair_key(key), mode = "dash"))
    }
    # Figure N. DB. Caption（ML curate）
    re_dot <- paste0(
      "^(Figure\\s+[0-9S]+)\\.\\s*",
      .dual_db_regex_escape(db),
      "\\.\\s*(.+)$"
    )
    if (grepl(re_dot, stem, ignore.case = TRUE, perl = TRUE)) {
      key <- paste0(
        sub(re_dot, "\\1. \\2", stem, ignore.case = TRUE, perl = TRUE),
        ".pdf"
      )
      return(list(db = db, key = .dual_db_normalize_pair_key(key), mode = "dot"))
    }
  }
  NULL
}

.dual_db_regex_escape <- function(x) {
  gsub("([][{}()+*^$|\\\\.?])", "\\\\\\1", as.character(x %||% "")[1L], perl = TRUE)
}

.dual_db_figure_role_fn <- function(config) {
  scheme <- tryCatch(
    if (exists("incidence_batch_pub_figure_scheme", mode = "function")) {
      incidence_batch_pub_figure_scheme(config)
    } else {
      as.character(
        (config$survival_batch %||% config$ml_batch %||%
           config$incidence_batch %||% list())$pub_figure_scheme %||% ""
      )[1L]
    },
    error = function(e) ""
  )
  if (identical(tolower(as.character(scheme)[1L]), "jin_index_sofa") &&
      exists("jin_index_sofa_figure_role", mode = "function")) {
    return(jin_index_sofa_figure_role)
  }
  if (scheme %in% c("ml_dual_standard", "ml_dual_dev_ext", "ml_with_correlation") &&
      exists("incidence_batch_ml_pub_figure_role", mode = "function")) {
    return(function(bn) incidence_batch_ml_pub_figure_role(bn, config))
  }
  st <- tolower(as.character((config$project %||% list())$study_type %||% "")[1L])
  if (identical(st, "incidence") &&
      exists("incidence_batch_incidence_figure_role", mode = "function")) {
    return(incidence_batch_incidence_figure_role)
  }
  if (exists("incidence_batch_prognosis_figure_role", mode = "function")) {
    return(incidence_batch_prognosis_figure_role)
  }
  function(bn) "other"
}

.dual_db_role_combined_basename <- function(role, config, ix_hint = NULL) {
  role <- as.character(role %||% "")[1L]
  if (!nzchar(role) || role %in% c("other", "drop", "fig1")) return(NULL)
  ix <- as.character(
    config$project$exposure_var %||%
      config$project$index_var %||%
      (config$incidence %||% list())$index_var %||%
      ix_hint %||%
      "Index"
  )[1L]
  outcome <- as.character(
    config$data$outcome_column %||%
      (config$incidence %||% list())$outcome_var %||%
      config$project$outcome %||%
      "Outcome"
  )[1L]
  st <- tolower(as.character((config$project %||% list())$study_type %||% "")[1L])
  is_inc <- identical(st, "incidence")
  outcome_label <- as.character(
    if (is_inc) {
      config$project$disease %||%
        config$project$outcome_label %||%
        config$project$disease_label %||%
        outcome
    } else {
      config$project$outcome_label %||%
        config$project$disease_label %||%
        outcome
    }
  )[1L]
  if (is_inc) {
    switch(
      role,
      fig2_rcs = sprintf("Figure 2. RCS of %s and %s.pdf", ix, outcome_label),
      fig3_km = sprintf("Figure 3. Kaplan-Meier curves of %s.pdf", ix),
      fig3_subgroup = sprintf("Figure 3. Subgroup analyses of %s.pdf", ix),
      fig4_subgroup = sprintf("Figure 4. Subgroup Forest analyses of %s.pdf", ix),
      fig5_subgroup = sprintf("Figure 5. Subgroup analyses of %s.pdf", ix),
      fig8_subgroup = sprintf("Figure 8. Subgroup Forest analyses of %s.pdf", ix),
      s1_boxplot = sprintf("Figure S1. Boxplot %s by %s.pdf", ix, outcome_label),
      s2_mediation = sprintf("Figure S3. Mediation path diagram of %s and %s.pdf", ix, outcome_label),
      s3_roc = sprintf("Figure S2. ROC Multivariable %s.pdf", ix),
      NULL
    )
  } else {
    switch(
      role,
      fig2_rcs = sprintf("Figure 2. RCS of %s and %s.pdf", ix, outcome_label),
      fig3_km = sprintf("Figure 3. Kaplan-Meier curves of %s.pdf", ix),
      fig3_subgroup = sprintf("Figure 3. Subgroup analyses of %s.pdf", ix),
      fig4_subgroup = sprintf("Figure 4. Subgroup Forest analyses of %s.pdf", ix),
      s1_boxplot = sprintf("Figure S1. Boxplot %s by DN.pdf", ix),
      s2_mediation = sprintf("Figure S2. Mediation path diagram of %s and %s.pdf", ix, outcome_label),
      s3_roc = sprintf("Figure S3. ROC Multivariable %s.pdf", ix),
      NULL
    )
  }
}

.dual_db_layout_for_key <- function(key, layout_by_role = NULL) {
  key <- as.character(key %||% "")[1L]
  .ok_layout <- function(v) {
    v <- tolower(as.character(v %||% "")[1L])
    if (v %in% c("stack", "side", "grid", "vertical", "col")) v else NA_character_
  }
  if (is.list(layout_by_role) && length(layout_by_role)) {
    # 精确或关键词匹配
    if (!is.null(layout_by_role[[key]])) {
      v <- .ok_layout(layout_by_role[[key]])
      if (!is.na(v)) return(v)
    }
    for (nm in names(layout_by_role)) {
      if (nzchar(nm) && grepl(nm, key, ignore.case = TRUE, fixed = TRUE)) {
        v <- .ok_layout(layout_by_role[[nm]])
        if (!is.na(v)) return(v)
      }
    }
  }
  # 全局默认（全项目）：
  # - RCS / ML 表现 2×4 / SHAP：竖拼 stack
  # - 亚组森林：side（2 库左右；≥4 库在 compose 里自动 2×2 grid，上下各二）
  # - KM：左右 side
  if (grepl("\\bRCS\\b|Restricted\\s*Cubic", key, ignore.case = TRUE)) {
    return("stack")
  }
  if (grepl("ML\\s*performance|combined\\s*2x4", key, ignore.case = TRUE)) {
    return("stack")
  }
  if (grepl("\\bSHAP\\b", key, ignore.case = TRUE)) {
    return("stack")
  }
  # 轨迹课题 KM（by trajectory class）：竖拼；一般预后 KM / 亚组森林仍左右
  if (grepl(
    "Kaplan.?Meier.*trajectory|survival by trajectory|TrajectoryClass|\\bKM\\b.*[Tt]rajectory",
    key, ignore.case = TRUE
  )) {
    return("stack")
  }
  if (grepl("Subgroup(\\s*Forest)?|Subgroup\\s*analyses", key, ignore.case = TRUE)) {
    return("side")
  }
  if (grepl("Kaplan-?Meier|\\bKM\\b", key, ignore.case = TRUE)) {
    return("side")
  }
  # 轨迹 Fig2 / Fig3 / 个体动态预测：默认上下竖拼（与单库宽高比一致）
  if (grepl(
    "Trajectory|latent\\s*classes|Dynpred|Dynamic\\s*prediction|Individual\\s*dynamic",
    key, ignore.case = TRUE
  )) {
    return("stack")
  }
  "side"
}

.dual_db_is_per_db_fig1_flowchart <- function(bn) {
  # 发病：Figure 1-DB. Inclusion exclusion flowchart.pdf
  # 交叉滞后纵向：Figure 1-DB. Longitudinal inclusion exclusion flowchart.pdf
  grepl(
    "^Figure\\s+1-.+\\.\\s*(Longitudinal\\s+)?Inclusion\\s+exclusion\\s+flowchart\\.pdf$",
    bn,
    ignore.case = TRUE
  )
}

.dual_db_pdf_to_png <- function(pdf_path, dpi = 200L) {
  pdf_path <- normalizePath(pdf_path, winslash = "/", mustWork = TRUE)
  dpi <- max(72L, as.integer(dpi)[1L])
  tmp_dir <- tempfile("dual_fig_")
  dir.create(tmp_dir, recursive = TRUE, showWarnings = FALSE)
  # 注意：不在此 on.exit 删除；由调用方清理 unlink_dir

  # 1) magick
  if (requireNamespace("magick", quietly = TRUE)) {
    img <- tryCatch(
      magick::image_read_pdf(pdf_path, density = dpi),
      error = function(e) NULL
    )
    if (!is.null(img) && length(img) >= 1L) {
      png <- file.path(tmp_dir, "page.png")
      magick::image_write(img[1L], path = png, format = "png")
      return(list(path = png, unlink_dir = tmp_dir))
    }
  }

  # 2) pdftools
  if (requireNamespace("pdftools", quietly = TRUE) &&
      requireNamespace("png", quietly = TRUE)) {
    bm <- tryCatch(
      pdftools::pdf_render_page(pdf_path, page = 1L, dpi = dpi),
      error = function(e) NULL
    )
    if (!is.null(bm)) {
      png <- file.path(tmp_dir, "page.png")
      tryCatch(png::writePNG(bm, png), error = function(e) NULL)
      if (file.exists(png)) {
        return(list(path = png, unlink_dir = tmp_dir))
      }
    }
  }

  # 3) pdftoppm / ghostscript（路径含空格或 【】 时先拷到纯 ASCII 临时文件）
  pdf_safe <- file.path(tmp_dir, "input.pdf")
  if (!isTRUE(file.copy(pdf_path, pdf_safe, overwrite = TRUE))) {
    unlink(tmp_dir, recursive = TRUE, force = TRUE)
    stop("无法复制 PDF 到临时目录: ", pdf_path, call. = FALSE)
  }

  pdftoppm <- Sys.which("pdftoppm")
  if (nzchar(pdftoppm)) {
    prefix <- file.path(tmp_dir, "page")
    st <- system2(
      pdftoppm,
      c("-png", "-r", as.character(dpi), "-f", "1", "-l", "1", "-singlefile",
        pdf_safe, prefix),
      stdout = TRUE, stderr = TRUE
    )
    hits <- Sys.glob(paste0(prefix, "*.png"))
    if (length(hits) && file.exists(hits[[1L]])) {
      return(list(path = hits[[1L]], unlink_dir = tmp_dir))
    }
  }

  gs <- Sys.which("gs")
  if (nzchar(gs)) {
    out_png <- file.path(tmp_dir, "page.png")
    st <- system2(
      gs,
      c(
        "-dSAFER", "-dBATCH", "-dNOPAUSE",
        "-sDEVICE=png16m",
        paste0("-r", dpi),
        "-dFirstPage=1", "-dLastPage=1",
        paste0("-sOutputFile=", out_png),
        pdf_safe
      ),
      stdout = TRUE, stderr = TRUE
    )
    if (file.exists(out_png)) {
      return(list(path = out_png, unlink_dir = tmp_dir))
    }
    unlink(tmp_dir, recursive = TRUE, force = TRUE)
    stop(
      "ghostscript 渲染失败: ", pdf_path, " — ",
      paste(st, collapse = " "),
      call. = FALSE
    )
  }

  unlink(tmp_dir, recursive = TRUE, force = TRUE)
  stop("无法渲染 PDF：缺少 magick/pdftools/pdftoppm/gs", call. = FALSE)
}

.dual_db_png_info <- function(png_path) {
  if (requireNamespace("png", quietly = TRUE)) {
    img <- png::readPNG(png_path)
    list(w = dim(img)[2L], h = dim(img)[1L], raster = grDevices::as.raster(img))
  } else if (requireNamespace("magick", quietly = TRUE)) {
    img <- magick::image_read(png_path)
    info <- magick::image_info(img)
    list(
      w = as.integer(info$width[1L]),
      h = as.integer(info$height[1L]),
      raster = as.raster(img)
    )
  } else {
    # 无 png/magick：用 pdftoppm 已出图，尺寸用 file + 假定；grid 用 nativeRaster via jpeg? 
    # 强制需要 png 包读图——若无则装不了时用 readBitmap 不行。退回 stop。
    stop("拼图需要 R 包 png 或 magick 以读取渲染结果", call. = FALSE)
  }
}

.dual_db_find_python <- function() {
  cands <- character(0)
  # 优先 Anaconda / 真实解释器，避开 WindowsApps 占位 python3.exe
  if (.Platform$OS.type == "windows") {
    cands <- c(
      "C:/ProgramData/anaconda3/python.exe",
      "C:/ProgramData/Anaconda3/python.exe",
      "C:/ProgramData/Miniconda3/python.exe",
      "C:/Users/Administrator/anaconda3/python.exe",
      "C:/Users/Administrator/AppData/Local/Programs/Python/Python312/python.exe",
      "C:/Users/Administrator/AppData/Local/Programs/Python/Python311/python.exe"
    )
  }
  w <- Sys.which("python")
  w3 <- Sys.which("python3")
  if (nzchar(w)) cands <- c(cands, w)
  if (nzchar(w3)) cands <- c(cands, w3)
  cands <- unique(cands[nzchar(as.character(cands))])
  # 跳过 Windows Store 占位符
  cands <- cands[!grepl("WindowsApps", cands, ignore.case = TRUE)]
  for (py in cands) {
    if (!file.exists(py)) next
    chk_cmd <- if (.Platform$OS.type == "windows") {
      paste(shQuote(c(py, "-c", "import pypdf"), type = "cmd"), collapse = " ")
    } else {
      paste(shQuote(c(py, "-c", "import pypdf"), type = "sh"), collapse = " ")
    }
    st <- tryCatch(
      system(chk_cmd, intern = TRUE),
      error = function(e) e
    )
    code <- attr(st, "status")
    if (is.null(code) || identical(as.integer(code)[1L], 0L)) return(normalizePath(py, winslash = "/", mustWork = FALSE))
  }
  # 回退：仍返回首个存在的 python（让调用方报清缺失模块）
  for (py in cands) if (file.exists(py)) return(normalizePath(py, winslash = "/", mustWork = FALSE))
  ""
}

.dual_db_compose_pair_pdf_vector <- function(path_a, path_b, out_path, layout = "side",
                                             label_a = "A.", label_b = "B.",
                                             label_cex = 1.15) {
  py <- .dual_db_find_python()
  if (!nzchar(py)) stop("python3 不可用，无法矢量拼图", call. = FALSE)

  script <- NULL
  cand <- c(
    if (!is.na(.DUAL_DB_COMBINE_DIR) && nzchar(.DUAL_DB_COMBINE_DIR)) {
      file.path(.DUAL_DB_COMBINE_DIR, "dual_db_compose_pair_vector.py")
    } else {
      character(0)
    },
    file.path(getwd(), "R", "dual_db_compose_pair_vector.py")
  )
  eng <- Sys.getenv("BLOCK_ENGINE_ROOT", unset = "")
  if (!nzchar(eng)) eng <- Sys.getenv("ENGINE_ROOT", unset = "")
  if (nzchar(eng)) cand <- c(cand, file.path(eng, "R", "dual_db_compose_pair_vector.py"))
  cand <- c(cand, "/mnt/e/01block/01Block-new-Final/R/dual_db_compose_pair_vector.py")
  for (p in unique(cand[nzchar(as.character(cand))])) {
    if (file.exists(p)) {
      script <- p
      break
    }
  }
  if (is.null(script) || !file.exists(script)) {
    stop("找不到 dual_db_compose_pair_vector.py", call. = FALSE)
  }

  tmp_dir <- tempfile("dual_vec_")
  dir.create(tmp_dir, recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(tmp_dir, recursive = TRUE, force = TRUE), add = TRUE)
  # ASCII-safe copies (paths with 【】/spaces break some tools)
  a_safe <- file.path(tmp_dir, "a.pdf")
  b_safe <- file.path(tmp_dir, "b.pdf")
  out_safe <- file.path(tmp_dir, "out.pdf")
  if (!file.copy(path_a, a_safe, overwrite = TRUE) ||
      !file.copy(path_b, b_safe, overwrite = TRUE)) {
    stop("无法复制源 PDF 到临时目录", call. = FALSE)
  }

  font_size <- max(10, round(12 * as.numeric(label_cex %||% 1.15)[1L], 1))
  args <- c(
    script,
    "--a", a_safe,
    "--b", b_safe,
    "--out", out_safe,
    "--layout", as.character(layout %||% "side")[1L],
    "--label-a", as.character(label_a %||% "A.")[1L],
    "--label-b", as.character(label_b %||% "B.")[1L],
    "--font-size", as.character(font_size)
  )
  # Forest: 裁掉源页大留白后再拼；紧边距；勿 force_times（OAScore 2026-12）
  # 裁后长边常 ≤18in；勿再垫空白到 22in
  if (grepl("Subgroup(\\s*Forest)?|Subgroup\\s*analyses", basename(out_path), ignore.case = TRUE)) {
    args <- c(
      args,
      "--margin-pt", "6",
      "--gap-pt", "8",
      "--label-h-pt", "16",
      "--font-size", "11",
      "--no-center",
      "--crop-content",
      "--max-width-in", "18"
    )
  }

  # 本机 R 的 system2 在重定向 stdout/stderr 时会走 shell，且不给含空格参数加引号
  cmd <- paste(shQuote(c(py, args), type = "cmd"), collapse = " ")
  # Unix: shQuote type=cmd is wrong; use type=sh
  if (.Platform$OS.type != "windows") {
    cmd <- paste(shQuote(c(py, args), type = "sh"), collapse = " ")
  }
  st <- tryCatch(
    system(cmd, intern = TRUE),
    error = function(e) conditionMessage(e)
  )
  status <- attr(st, "status")
  if (!file.exists(out_safe) || isTRUE((file.info(out_safe)$size %||% 0) < 500)) {
    stop(
      "矢量拼图失败: ", paste(st, collapse = " "),
      if (!is.null(status)) paste0(" [status=", status, "]") else "",
      call. = FALSE
    )
  }
  dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(out_path)) unlink(out_path, force = TRUE)
  if (!file.copy(out_safe, out_path, overwrite = TRUE)) {
    stop("无法写出拼图: ", out_path, call. = FALSE)
  }
  # 森林拼图：不再二次 bbox 裁切（会切掉轴端 0.2 的「0」与右侧末列）
  invisible(out_path)
}

.dual_db_compose_pair_pdf_raster <- function(path_a, path_b, out_path, layout = "side",
                                             label_a = "A.", label_b = "B.",
                                             dpi = 200L, label_cex = 1.15) {
  ra <- .dual_db_pdf_to_png(path_a, dpi = dpi)
  rb <- .dual_db_pdf_to_png(path_b, dpi = dpi)
  on.exit({
    unlink(ra$unlink_dir, recursive = TRUE, force = TRUE)
    unlink(rb$unlink_dir, recursive = TRUE, force = TRUE)
  }, add = TRUE)

  ia <- .dual_db_png_info(ra$path)
  ib <- .dual_db_png_info(rb$path)

  label_h_in <- 0.45
  margin_in <- 0.35
  a_w_in <- ia$w / dpi
  a_h_in <- ia$h / dpi
  b_w_in <- ib$w / dpi
  b_h_in <- ib$h / dpi

  layout <- tolower(as.character(layout %||% "side")[1L])
  open_pdf <- function(w, h) {
    ok <- FALSE
    if (isTRUE(capabilities("cairo"))) {
      ok <- tryCatch({
        grDevices::cairo_pdf(out_path, width = w, height = h, family = "Times New Roman")
        TRUE
      }, error = function(e) FALSE)
    }
    if (!ok) {
      grDevices::pdf(out_path, width = w, height = h, useDingbats = FALSE, family = "Times")
    }
  }

  label_gp <- grid::gpar(
    fontsize = 12 * label_cex, fontface = "bold",
    fontfamily = "Times New Roman"
  )

  if (identical(layout, "stack")) {
    panel_w <- max(a_w_in, b_w_in)
    a_h_s <- a_h_in * (panel_w / a_w_in)
    b_h_s <- b_h_in * (panel_w / b_w_in)
    total_w <- max(panel_w + 2 * margin_in, 4)
    total_h <- label_h_in + a_h_s + label_h_in + b_h_s + 3 * margin_in
    open_pdf(total_w, total_h)
    grid::grid.newpage()
    grid::grid.text(
      label_a,
      x = grid::unit(margin_in / total_w, "npc"),
      y = grid::unit(1 - margin_in / total_h, "npc"),
      just = c("left", "top"),
      gp = label_gp
    )
    y_a_top <- 1 - (margin_in + label_h_in) / total_h
    grid::grid.raster(
      ia$raster,
      x = grid::unit(0.5, "npc"),
      y = grid::unit(y_a_top, "npc"),
      width = grid::unit(panel_w / total_w, "npc"),
      height = grid::unit(a_h_s / total_h, "npc"),
      just = c("centre", "top")
    )
    y_b_lab <- y_a_top - a_h_s / total_h - margin_in / total_h
    grid::grid.text(
      label_b,
      x = grid::unit(margin_in / total_w, "npc"),
      y = grid::unit(y_b_lab, "npc"),
      just = c("left", "top"),
      gp = label_gp
    )
    y_b_top <- y_b_lab - label_h_in / total_h
    grid::grid.raster(
      ib$raster,
      x = grid::unit(0.5, "npc"),
      y = grid::unit(y_b_top, "npc"),
      width = grid::unit(panel_w / total_w, "npc"),
      height = grid::unit(b_h_s / total_h, "npc"),
      just = c("centre", "top")
    )
    grDevices::dev.off()
  } else {
    panel_h <- max(a_h_in, b_h_in)
    a_w_s <- a_w_in * (panel_h / a_h_in)
    b_w_s <- b_w_in * (panel_h / b_h_in)
    gap <- 0.25
    side_extra <- 0.1
    total_w <- a_w_s + b_w_s + gap + 2 * (margin_in + side_extra)
    total_h <- label_h_in + panel_h + 2 * margin_in
    max_w_in <- 22
    if (total_w > max_w_in) {
      sc <- max_w_in / total_w
      a_w_s <- a_w_s * sc
      b_w_s <- b_w_s * sc
      gap <- gap * sc
      panel_h <- panel_h * sc
      total_w <- max_w_in
      total_h <- label_h_in + panel_h + 2 * margin_in
    }
    open_pdf(total_w, total_h)
    grid::grid.newpage()
    x_a <- (margin_in + side_extra + a_w_s / 2) / total_w
    x_b <- (margin_in + side_extra + a_w_s + gap + b_w_s / 2) / total_w
    grid::grid.text(
      label_a,
      x = grid::unit(x_a, "npc"),
      y = grid::unit(1 - margin_in / total_h, "npc"),
      just = c("centre", "top"),
      gp = label_gp
    )
    grid::grid.text(
      label_b,
      x = grid::unit(x_b, "npc"),
      y = grid::unit(1 - margin_in / total_h, "npc"),
      just = c("centre", "top"),
      gp = label_gp
    )
    y_img <- 1 - (margin_in + label_h_in) / total_h
    grid::grid.raster(
      ia$raster,
      x = grid::unit(x_a, "npc"),
      y = grid::unit(y_img, "npc"),
      width = grid::unit(a_w_s / total_w, "npc"),
      height = grid::unit(panel_h / total_h, "npc"),
      just = c("centre", "top")
    )
    grid::grid.raster(
      ib$raster,
      x = grid::unit(x_b, "npc"),
      y = grid::unit(y_img, "npc"),
      width = grid::unit(b_w_s / total_w, "npc"),
      height = grid::unit(panel_h / total_h, "npc"),
      just = c("centre", "top")
    )
    grDevices::dev.off()
  }
  invisible(out_path)
}

.dual_db_compose_pair_pdf <- function(path_a, path_b, out_path, layout = "side",
                                      label_a = "A.", label_b = "B.",
                                      dpi = 200L, label_cex = 1.15) {
  # 优先矢量拼图（可编辑文字）；失败再栅格回退
  ok_vec <- tryCatch({
    .dual_db_compose_pair_pdf_vector(
      path_a, path_b, out_path,
      layout = layout, label_a = label_a, label_b = label_b,
      label_cex = label_cex
    )
    TRUE
  }, error = function(e) {
    cli::cli_alert_warning("矢量拼图不可用，回退栅格: {conditionMessage(e)}")
    FALSE
  })
  if (isTRUE(ok_vec) && file.exists(out_path) &&
      isTRUE((file.info(out_path)$size %||% 0) > 500)) {
    return(invisible(out_path))
  }
  .dual_db_compose_pair_pdf_raster(
    path_a, path_b, out_path,
    layout = layout, label_a = label_a, label_b = label_b,
    dpi = dpi, label_cex = label_cex
  )
}

.dual_db_find_compose_script <- function(script_name) {
  cand <- c(
    if (!is.na(.DUAL_DB_COMBINE_DIR) && nzchar(.DUAL_DB_COMBINE_DIR)) {
      file.path(.DUAL_DB_COMBINE_DIR, script_name)
    } else {
      character(0)
    },
    file.path(getwd(), "R", script_name)
  )
  eng <- Sys.getenv("BLOCK_ENGINE_ROOT", unset = "")
  if (!nzchar(eng)) eng <- Sys.getenv("ENGINE_ROOT", unset = "")
  if (nzchar(eng)) cand <- c(cand, file.path(eng, "R", script_name))
  cand <- c(cand, file.path("/mnt/e/01block/01Block-new-Final/R", script_name))
  for (p in unique(cand[nzchar(as.character(cand))])) {
    if (file.exists(p)) return(p)
  }
  NULL
}

.dual_db_per_db_tag_pattern <- function(db_names) {
  tags <- unique(as.character(db_names))
  tags <- tags[nzchar(tags)]
  if (!length(tags)) return("(?!)")
  alt <- paste(vapply(tags, .dual_db_regex_escape, character(1L)), collapse = "|")
  paste0("-(", alt, ")\\.")
}

#' PDF 页宽/高（pts）；失败返回 NULL
.dual_db_pdf_page_size <- function(path) {
  path <- as.character(path %||% "")[1L]
  if (!nzchar(path) || !file.exists(path)) return(NULL)
  info <- tryCatch(
    system2("pdfinfo", shQuote(path), stdout = TRUE, stderr = FALSE),
    error = function(e) character(0)
  )
  hit <- info[grepl("^Page size:", info)]
  if (!length(hit)) return(NULL)
  m <- regmatches(hit[[1L]], regexec("Page size:\\s*([0-9.]+)\\s*x\\s*([0-9.]+)", hit[[1L]]))[[1L]]
  if (length(m) < 3L) return(NULL)
  list(width = as.numeric(m[[2L]]), height = as.numeric(m[[3L]]))
}

#' 判断无库标签 PDF 是否真像双库拼图（防把单库拷贝当「已拼图」）
#'
#' 相对分库底稿：宽或高 ≥1.25×；同尺寸 → 否。无底稿时：宽≥1000 或 宽高比≥2.0 且宽≥700。
.dual_db_pdf_looks_like_dual_panel <- function(path, ref_singles = NULL) {
  sz <- .dual_db_pdf_page_size(path)
  if (is.null(sz) || !is.finite(sz$width) || !is.finite(sz$height)) return(FALSE)
  refs <- as.character(ref_singles %||% character(0))
  refs <- refs[nzchar(refs) & file.exists(refs)]
  if (length(refs)) {
    for (rp in refs) {
      rs <- .dual_db_pdf_page_size(rp)
      if (is.null(rs)) next
      if (abs(sz$width - rs$width) < 8 && abs(sz$height - rs$height) < 8) {
        return(FALSE)
      }
      if (sz$width >= 1.25 * rs$width || sz$height >= 1.25 * rs$height) {
        return(TRUE)
      }
    }
  }
  aspect <- sz$width / max(sz$height, 1e-6)
  if (isTRUE(sz$width >= 1000)) return(TRUE)
  if (isTRUE(aspect >= 2.0 && sz$width >= 700)) return(TRUE)
  FALSE
}

.dual_db_compose_n_pdf_vector <- function(paths, labels, out_path, layout = "side",
                                          label_cex = 1.15) {
  paths <- as.character(paths)
  labels <- as.character(labels)
  if (length(paths) < 2L) stop("n-panel 拼图至少需要 2 个 PDF", call. = FALSE)
  if (length(labels) != length(paths)) {
    stop("labels 数量须与 paths 一致", call. = FALSE)
  }
  py <- .dual_db_find_python()
  if (!nzchar(py)) stop("python3 不可用，无法矢量拼图", call. = FALSE)

  script <- .dual_db_find_compose_script("dual_db_compose_n_panel.py")
  if (is.null(script)) stop("找不到 dual_db_compose_n_panel.py", call. = FALSE)

  tmp_dir <- tempfile("dual_nvec_")
  dir.create(tmp_dir, recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(tmp_dir, recursive = TRUE, force = TRUE), add = TRUE)
  safe_paths <- vapply(seq_along(paths), function(i) {
    dst <- file.path(tmp_dir, sprintf("in_%03d.pdf", i))
    if (!file.copy(paths[[i]], dst, overwrite = TRUE)) {
      stop("无法复制源 PDF 到临时目录", call. = FALSE)
    }
    dst
  }, character(1))
  out_safe <- file.path(tmp_dir, "out.pdf")

  font_size <- max(10, round(12 * as.numeric(label_cex %||% 1.15)[1L], 1))
  # 尊重调用方 layout：RCS 等竖拼须传 stack；仅未指定时 4 面板默认 2×2
  want_layout <- tolower(as.character(layout %||% "side")[1L])
  if (!nzchar(want_layout) || !want_layout %in% c("side", "stack", "grid", "vertical", "col")) {
    want_layout <- "side"
  }
  if (identical(want_layout, "side") && length(paths) == 4L) {
    want_layout <- "grid"
  }
  if (want_layout %in% c("vertical", "col")) want_layout <- "stack"
  args <- c(
    script,
    "--out", out_safe,
    "--inputs", safe_paths,
    "--labels", labels,
    "--layout", want_layout,
    "--font-size", as.character(font_size)
  )
  if (grepl("Subgroup\\s*Forest", basename(out_path), ignore.case = TRUE)) {
    args <- c(args, "--margin-pt", "28", "--gap-pt", "16", "--label-h-pt", "32", "--font-size", "13")
  }
  cmd <- if (.Platform$OS.type == "windows") {
    paste(shQuote(c(py, args), type = "cmd"), collapse = " ")
  } else {
    paste(shQuote(c(py, args), type = "sh"), collapse = " ")
  }
  st <- tryCatch(system(cmd, intern = TRUE), error = function(e) conditionMessage(e))
  status <- attr(st, "status")
  if (!file.exists(out_safe) || isTRUE((file.info(out_safe)$size %||% 0) < 500)) {
    stop(
      "n-panel 矢量拼图失败: ", paste(st, collapse = " "),
      if (!is.null(status)) paste0(" [status=", status, "]") else "",
      call. = FALSE
    )
  }
  dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
  if (file.exists(out_path)) unlink(out_path, force = TRUE)
  if (!file.copy(out_safe, out_path, overwrite = TRUE)) {
    stop("无法写出拼图: ", out_path, call. = FALSE)
  }
  invisible(out_path)
}

.dual_db_compose_n_pdf_raster <- function(paths, labels, out_path, layout = "side",
                                          dpi = 200L, label_cex = 1.15) {
  paths <- as.character(paths)
  labels <- as.character(labels)
  n <- length(paths)
  if (n < 2L) stop("n-panel 栅格拼图至少需要 2 个 PDF", call. = FALSE)
  imgs <- lapply(paths, function(p) .dual_db_pdf_to_png(p, dpi = dpi))
  on.exit({
    for (im in imgs) unlink(im$unlink_dir, recursive = TRUE, force = TRUE)
  }, add = TRUE)
  infos <- lapply(imgs, function(im) .dual_db_png_info(im$path))

  dpi <- max(72L, as.integer(dpi)[1L])
  label_h_in <- 0.45
  margin_in <- 0.35
  gap_in <- 0.25

  want_layout <- tolower(as.character(layout %||% "side")[1L])
  if (want_layout %in% c("vertical", "col")) want_layout <- "stack"
  if (identical(want_layout, "stack")) {
    cols <- 1L
    rows <- as.integer(n)
  } else if (identical(want_layout, "grid") || (identical(want_layout, "side") && n == 4L)) {
    cols <- 2L
    rows <- 2L
  } else {
    cols <- as.integer(n)
    rows <- 1L
  }
  grid <- vector("list", n)
  idx <- 1L
  for (r in seq_len(rows)) {
    row_idx <- idx:min(idx + cols - 1L, n)
    panel_h <- max(vapply(infos[row_idx], function(x) x$h / dpi, numeric(1)))
    # 竖拼：各行按统一内容宽缩放，避免一列宽窄不一
    if (identical(want_layout, "stack")) {
      target_w <- max(vapply(infos[row_idx], function(x) x$w / dpi, numeric(1)))
      row_w <- target_w
      for (i in row_idx) {
        w_in <- infos[[i]]$w / dpi
        h_in <- infos[[i]]$h / dpi
        sc <- target_w / w_in
        grid[[i]] <- list(w = target_w, h = h_in * sc, raster = infos[[i]]$raster, row_w = row_w)
      }
    } else {
      row_w <- 0
      for (i in row_idx) {
        w_in <- infos[[i]]$w / dpi
        h_in <- infos[[i]]$h / dpi
        sc <- panel_h / h_in
        grid[[i]] <- list(w = w_in * sc, h = panel_h, raster = infos[[i]]$raster)
        row_w <- row_w + w_in * sc
      }
      row_w <- row_w + gap_in * max(0L, length(row_idx) - 1L)
      for (i in row_idx) grid[[i]]$row_w <- row_w
    }
    idx <- idx + cols
  }

  content_w <- max(vapply(grid, function(g) g$row_w %||% g$w, numeric(1)))
  if (identical(want_layout, "stack")) {
    content_h <- sum(vapply(grid, function(g) label_h_in + g$h, numeric(1))) +
      gap_in * max(0L, n - 1L)
  } else {
    content_h <- rows * (label_h_in + max(vapply(grid, function(g) g$h, numeric(1)))) +
      gap_in * max(0L, rows - 1L)
  }
  total_w <- max(content_w + 2 * margin_in, 4)
  total_h <- content_h + 2 * margin_in

  open_pdf <- function(w, h) {
    ok <- FALSE
    if (isTRUE(capabilities("cairo"))) {
      ok <- tryCatch({
        grDevices::cairo_pdf(out_path, width = w, height = h, family = "Times New Roman")
        TRUE
      }, error = function(e) FALSE)
    }
    if (!ok) {
      grDevices::pdf(out_path, width = w, height = h, useDingbats = FALSE, family = "Times")
    }
  }
  label_gp <- grid::gpar(
    fontsize = 12 * label_cex, fontface = "bold",
    fontfamily = "Times New Roman"
  )
  open_pdf(total_w, total_h)
  grid::grid.newpage()
  y_top <- 1 - margin_in / total_h
  idx <- 1L
  for (r in seq_len(rows)) {
    row_idx <- idx:min(idx + cols - 1L, n)
    panel_h <- max(vapply(grid[row_idx], function(g) g$h, numeric(1)))
    row_w <- grid[[row_idx[[1L]]]]$row_w
    x_row <- (total_w - row_w) / 2 / total_w
    x_cur <- x_row
    for (i in row_idx) {
      g <- grid[[i]]
      grid::grid.text(
        labels[[i]],
        x = grid::unit(x_cur + (g$w / 2) / total_w, "npc"),
        y = grid::unit(y_top, "npc"),
        just = c("centre", "top"),
        gp = label_gp
      )
      y_img <- y_top - label_h_in / total_h
      grid::grid.raster(
        g$raster,
        x = grid::unit(x_cur + (g$w / 2) / total_w, "npc"),
        y = grid::unit(y_img, "npc"),
        width = grid::unit(g$w / total_w, "npc"),
        height = grid::unit(panel_h / total_h, "npc"),
        just = c("centre", "top")
      )
      x_cur <- x_cur + (g$w + gap_in) / total_w
    }
    y_top <- y_top - (label_h_in + panel_h + gap_in) / total_h
    idx <- idx + cols
  }
  grDevices::dev.off()
  invisible(out_path)
}

.dual_db_compose_n_pdf <- function(paths, labels, out_path, layout = "side",
                                     dpi = 200L, label_cex = 1.15) {
  ok_vec <- tryCatch({
    .dual_db_compose_n_pdf_vector(
      paths, labels, out_path,
      layout = layout, label_cex = label_cex
    )
    TRUE
  }, error = function(e) {
    cli::cli_alert_warning("n-panel 矢量拼图不可用，回退栅格: {conditionMessage(e)}")
    FALSE
  })
  if (isTRUE(ok_vec) && file.exists(out_path) &&
      isTRUE((file.info(out_path)$size %||% 0) > 500)) {
    return(invisible(out_path))
  }
  .dual_db_compose_n_pdf_raster(
    paths, labels, out_path,
    layout = layout, dpi = dpi, label_cex = label_cex
  )
}

#' 汇总目录双库成对发表图拼图
#'
#' @param index_root by_index/<ix> 根目录
#' @param config 完整 config（读 dual_db$combine_figures / primary/secondary$name）
#' @param figures_dir 可选；默认 `file.path(index_root, "Figures")`，交叉滞后可传 `summary_result/figure`
#' @return invisible list(combined=, deleted=, skipped=)
dual_db_combine_paired_figures <- function(index_root, config, figures_dir = NULL) {
  cfg <- .dual_db_combine_cfg(config)
  if (!isTRUE(cfg$enable)) return(invisible(list(combined = character(), deleted = character(), skipped = character())))

  figs <- if (!is.null(figures_dir) && nzchar(as.character(figures_dir)[1L])) {
    as.character(figures_dir)[1L]
  } else {
    file.path(index_root, "Figures")
  }
  if (!dir.exists(figs)) {
    return(invisible(list(combined = character(), deleted = character(), skipped = character())))
  }

  pdfs <- list.files(figs, pattern = "\\.pdf$", full.names = TRUE, ignore.case = TRUE)
  deleted <- character(0)
  if (isTRUE(cfg$drop_missing_overview)) {
    miss <- pdfs[.dual_db_is_missing_overview(basename(pdfs))]
    if (length(miss)) {
      unlink(miss)
      deleted <- c(deleted, basename(miss))
      cli::cli_alert_info("已删除缺失概览图 {length(miss)} 个")
      pdfs <- list.files(figs, pattern = "\\.pdf$", full.names = TRUE, ignore.case = TRUE)
    }
  }
  # 若汇总目录已有无库标签的 Figure 1（发病 dual-panel / 已拼好），才删分库 Fig1 底稿；
  # 否则保留分库底稿供下方 bucket 拼成 Figure 1. …flowchart.pdf（交叉滞后纵向）
  fig1_singles <- pdfs[.dual_db_is_per_db_fig1_flowchart(basename(pdfs))]
  if (length(fig1_singles)) {
    has_combined_fig1 <- any(vapply(basename(pdfs), function(bn) {
      grepl("^Figure\\s+1\\.", bn, ignore.case = TRUE) &&
        !grepl(.dual_db_per_db_tag_pattern(c(
          "CHARLS", "ELSA", "HRS", "NHANES", "MIMIC", "eICU", "Pooled", "CLHLS", "SHARE"
        )), bn, ignore.case = TRUE, perl = TRUE)
    }, logical(1L)))
    if (isTRUE(has_combined_fig1)) {
      unlink(fig1_singles)
      deleted <- c(deleted, basename(fig1_singles))
      cli::cli_alert_info("已删除汇总目录分库 Figure 1 纳排图 {length(fig1_singles)} 个（已有拼图）")
      pdfs <- list.files(figs, pattern = "\\.pdf$", full.names = TRUE, ignore.case = TRUE)
    }
  }

  db_names <- if (length(cfg$databases)) cfg$databases else unique(c(cfg$primary, cfg$secondary, cfg$tertiary))
  db_names <- db_names[nzchar(db_names)]
  ## MIMIC_IV ↔ MIMIC IV：文件名空格与配置下划线必须都能配对
  db_names <- unique(c(db_names, gsub("_", " ", db_names, fixed = TRUE), gsub(" ", "_", db_names, fixed = TRUE)))
  # 也收集文件名中出现的库标签（防配置名与文件不完全一致）
  per_db_pat <- .dual_db_per_db_tag_pattern(db_names)
  for (bn in basename(pdfs)) {
    m <- regmatches(bn, regexpr(per_db_pat, bn, ignore.case = TRUE, perl = TRUE))
    if (length(m) && nzchar(m)) {
      db_names <- unique(c(db_names, sub("^-", "", sub("\\.$", "", m))))
    }
  }

  buckets <- list()
  role_buckets <- list()
  role_fn <- .dual_db_figure_role_fn(config)
  ix_hint <- sub("^【[^】]+】", "", basename(index_root))
  for (fp in pdfs) {
    parsed <- .dual_db_parse_paired_figure_bn(basename(fp), db_names)
    if (is.null(parsed)) next
    key <- parsed$key
    if (is.null(buckets[[key]])) buckets[[key]] <- list()
    buckets[[key]][[parsed$db]] <- fp
    role <- role_fn(basename(fp))
    if (!is.na(role) && nzchar(role) && !role %in% c("other", "drop", "fig1")) {
      if (is.null(role_buckets[[role]])) role_buckets[[role]] <- list()
      role_buckets[[role]][[parsed$db]] <- fp
    }
  }

  order_dbs <- cfg$databases
  if (!length(order_dbs)) order_dbs <- unique(c(cfg$primary, cfg$secondary, cfg$tertiary))
  order_dbs <- order_dbs[nzchar(order_dbs)]
  if (identical(cfg$panel_order, "secondary_first") && length(order_dbs) >= 2L) {
    order_dbs <- c(order_dbs[2L], order_dbs[1L], order_dbs[-c(1L, 2L)])
  }

  # 汇总 Figures 缺一侧时，从 index_root/<db>/Figures 回填同角色底稿（误 purge 后仍能拼亚组）
  if (dir.exists(index_root)) {
    db_dir_names <- unique(c(
      db_names,
      gsub(" ", "_", db_names, fixed = TRUE),
      gsub("_", " ", db_names, fixed = TRUE)
    ))
    for (dd in list.dirs(index_root, recursive = FALSE, full.names = TRUE)) {
      if (!basename(dd) %in% db_dir_names) next
      fdir <- file.path(dd, "Figures")
      if (!dir.exists(fdir)) next
      for (fp in list.files(fdir, pattern = "\\.pdf$", full.names = TRUE, ignore.case = TRUE)) {
        parsed <- .dual_db_parse_paired_figure_bn(basename(fp), db_names)
        if (is.null(parsed)) next
        role <- role_fn(basename(fp))
        if (is.na(role) || !nzchar(role) || role %in% c("other", "drop", "fig1")) next
        if (is.null(role_buckets[[role]])) role_buckets[[role]] <- list()
        if (is.null(role_buckets[[role]][[parsed$db]])) {
          dest <- file.path(figs, basename(fp))
          if (!file.exists(dest)) {
            okc <- isTRUE(tryCatch(file.copy(fp, dest, overwrite = FALSE), error = function(e) FALSE))
            if (!okc) dest <- fp
          }
          role_buckets[[role]][[parsed$db]] <- dest
          key <- parsed$key
          if (is.null(buckets[[key]])) buckets[[key]] <- list()
          if (is.null(buckets[[key]][[parsed$db]])) {
            buckets[[key]][[parsed$db]] <- dest
          }
        }
      }
    }
  }

  combined <- character(0)
  skipped <- character(0)
  combined_sources <- character(0)

  .combine_pair_bucket <- function(pair, key, layout_key = key) {
    dbs_have <- names(pair)
    role_early <- tryCatch(role_fn(key), error = function(e) NA_character_)
    if (!is.na(role_early) && nzchar(role_early) &&
        role_early %in% as.character(cfg$skip_roles %||% character(0))) {
      ## Jin Fig2：双库各三时点 → 六页全宽交错（禁止左右并排）
      prim <- cfg$primary
      sec <- cfg$secondary
      src_p <- NULL
      src_s <- NULL
      if (!is.null(pair[[prim]])) src_p <- pair[[prim]]
      if (!is.null(pair[[sec]])) src_s <- pair[[sec]]
      if (is.null(src_p)) {
        hit <- dbs_have[tolower(dbs_have) == tolower(prim)]
        if (length(hit)) src_p <- pair[[hit[[1L]]]]
      }
      if (is.null(src_s)) {
        hit <- dbs_have[tolower(dbs_have) == tolower(sec)]
        if (length(hit)) src_s <- pair[[hit[[1L]]]]
      }
      if (is.null(src_p) && length(dbs_have)) src_p <- pair[[dbs_have[[1L]]]]
      if (is.null(src_s) && length(dbs_have) >= 2L) {
        rest <- setdiff(dbs_have, names(which(vapply(dbs_have, function(d) identical(pair[[d]], src_p), logical(1L)))))
        if (!length(rest)) rest <- setdiff(dbs_have, character(0))
        ## 取非主库的第一份
        for (d in dbs_have) {
          if (!is.null(src_p) && identical(
            normalizePath(pair[[d]], winslash = "/", mustWork = FALSE),
            normalizePath(src_p, winslash = "/", mustWork = FALSE)
          )) next
          src_s <- pair[[d]]
          if (is.null(sec) || !nzchar(sec)) sec <- d
          break
        }
      }
      out_bn <- "Figure 2. Nomogram for in-hospital, 30-day and 365-day mortality.pdf"
      if (!identical(role_early, "fig2_nomogram")) {
        out_bn <- if (exists(".dual_db_role_combined_basename", mode = "function")) {
          .dual_db_role_combined_basename(role_early, config, ix_hint = ix_hint) %||% out_bn
        } else out_bn
      }
      out_path <- file.path(figs, out_bn)
      wrote <- FALSE
      if (identical(role_early, "fig2_nomogram") &&
          !is.null(src_p) && !is.null(src_s) &&
          file.exists(src_p) && file.exists(src_s)) {
        py <- NULL
        for (r in unique(c(
          Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""),
          if (!is.na(.DUAL_DB_COMBINE_DIR)) dirname(.DUAL_DB_COMBINE_DIR) else "",
          getwd()
        ))) {
          if (!nzchar(r)) next
          cand <- file.path(r, "R", "dual_db_compose_nomogram_horizons.py")
          if (file.exists(cand)) { py <- cand; break }
        }
        ## combine_panels=TRUE 时各库 Nomogram 已是单页 A|B|C；
        ## 专用 2×3 必须用 step_logistic_nomogram 三面板，勿把单页当三页喂入。
        .nomogram_panel_triplet <- function(db_label) {
          db_label <- as.character(db_label)[1L]
          if (!nzchar(db_label)) return(NULL)
          ## 只在该库目录下找，避免 MIMIC/eICU 面板串库
          cands <- c(
            file.path(index_root, db_label),
            file.path(index_root, gsub(" ", "_", db_label, fixed = TRUE)),
            file.path(index_root, gsub("_", " ", db_label, fixed = TRUE))
          )
          cands <- unique(cands[dir.exists(cands)])
          for (db_root in cands) {
            hits <- list.files(
              db_root,
              pattern = "^nomogram_panel_A_hosp\\.pdf$",
              recursive = TRUE, full.names = TRUE
            )
            if (!length(hits)) next
            step_dir <- dirname(hits[[1L]])
            pa <- file.path(step_dir, "nomogram_panel_A_hosp.pdf")
            pb <- file.path(step_dir, "nomogram_panel_B_d30.pdf")
            pc <- file.path(step_dir, "nomogram_panel_C_d365.pdf")
            if (file.exists(pa) && file.exists(pb) && file.exists(pc)) {
              return(c(pa, pb, pc))
            }
          }
          NULL
        }
        panels_p <- .nomogram_panel_triplet(prim)
        panels_s <- .nomogram_panel_triplet(sec)
        if (is.null(panels_p) || is.null(panels_s)) {
          for (dlab in dbs_have) {
            trip <- .nomogram_panel_triplet(dlab)
            if (is.null(trip)) next
            if (is.null(panels_p)) panels_p <- trip
            else if (is.null(panels_s) && !identical(trip[[1L]], panels_p[[1L]])) {
              panels_s <- trip
            }
          }
        }
        if (!is.null(py)) {
          wrote <- isTRUE(tryCatch({
            ## 默认左三右三（Word 一页可放）；禁止把两库单页 ABC 竖叠成超长塔
            edge <- as.character(
              suppressWarnings(as.numeric(
                (config$pub_figures %||% list())$max_edge_in %||% 11
              )[1L] %||% 11)
            )
            args <- c(py, "--layout", "grid", "--max-edge-in", edge)
            if (!is.null(panels_p) && !is.null(panels_s)) {
              args <- c(
                args,
                "--primary-a", normalizePath(panels_p[[1L]], winslash = "/", mustWork = TRUE),
                "--primary-b", normalizePath(panels_p[[2L]], winslash = "/", mustWork = TRUE),
                "--primary-c", normalizePath(panels_p[[3L]], winslash = "/", mustWork = TRUE),
                "--secondary-a", normalizePath(panels_s[[1L]], winslash = "/", mustWork = TRUE),
                "--secondary-b", normalizePath(panels_s[[2L]], winslash = "/", mustWork = TRUE),
                "--secondary-c", normalizePath(panels_s[[3L]], winslash = "/", mustWork = TRUE)
              )
            } else {
              cli::cli_alert_warning(
                "fig2_nomogram: 缺三时点分面板 PDF，拒绝竖叠两库 ABC 单页（Word 放不下）"
              )
              args <- NULL
            }
            if (is.null(args)) {
              FALSE
            } else {
              args <- c(
                args,
                "--primary-label", as.character(prim %||% "primary")[1L],
                "--secondary-label", as.character(sec %||% "secondary")[1L],
                "--out", normalizePath(out_path, winslash = "/", mustWork = FALSE)
              )
              st <- system2("python3", args, stdout = TRUE, stderr = TRUE)
              ok <- file.exists(out_path) && isTRUE((file.info(out_path)$size %||% 0) > 1000)
              if (isTRUE(ok)) {
                ## 拒收超长塔（h/w>2.2 或长边>max_edge）
                geo <- tryCatch(
                  {
                    info <- system2(
                      "pdfinfo", out_path, stdout = TRUE, stderr = FALSE
                    )
                    ps <- info[grepl("^Page size:", info)][1L]
                    nums <- as.numeric(unlist(regmatches(
                      ps, gregexpr("[0-9]+(?:\\.[0-9]+)?", ps)
                    )))
                    list(w = nums[1L], h = nums[2L])
                  },
                  error = function(e) NULL
                )
                if (!is.null(geo) && is.finite(geo$w) && is.finite(geo$h) && geo$w > 0) {
                  if ((geo$h / geo$w) > 2.2 || max(geo$w, geo$h) / 72 > as.numeric(edge) + 0.5) {
                    unlink(out_path)
                    ok <- FALSE
                    cli::cli_alert_danger(
                      "fig2_nomogram: 拼版过高 {round(geo$w)}x{round(geo$h)}，已删除"
                    )
                  }
                }
              }
              ok
            }
          }, error = function(e) FALSE))
        }
      }
      if (!isTRUE(wrote) && !is.null(src_p) && file.exists(src_p)) {
        ## 禁止回退成「仅主库竖条」当交付 Fig2；留下缺口强制修面板
        cli::cli_alert_danger(
          "skip_roles={role_early}: 双库左三右三拼版失败，不回退超长竖排/单库塔 → {out_bn}"
        )
      } else if (isTRUE(wrote)) {
        cli::cli_alert_info(
          "skip_roles={role_early}: 双库一页左三右三（左{prim} ABC / 右{sec} DEF）→ {out_bn}"
        )
      }
      if (file.exists(out_path)) combined <<- c(combined, out_bn)
      skipped <<- c(skipped, key)
      return(invisible(FALSE))
    }
    if (length(dbs_have) < 2L) {
      skipped <<- c(skipped, key)
      cli::cli_alert_warning(
        "多库拼图缺配对，保留单图: {key}（仅有 {paste(dbs_have, collapse = ', ')}）"
      )
      return(invisible(FALSE))
    }
    role <- role_fn(key)
    if (!is.na(role) && nzchar(role) && !role %in% c("other", "drop")) {
      agg_pdfs <- list.files(figs, pattern = "\\.pdf$", full.names = TRUE, ignore.case = TRUE)
      agg_pdfs <- agg_pdfs[!grepl(.dual_db_per_db_tag_pattern(db_names), basename(agg_pdfs),
                                  ignore.case = TRUE, perl = TRUE)]
      same_role <- agg_pdfs[vapply(basename(agg_pdfs), function(bn) {
        identical(role_fn(bn), role)
      }, logical(1L))]
      same_role <- same_role[basename(same_role) != key]
      split_same_role <- agg_pdfs[grepl(.dual_db_per_db_tag_pattern(db_names), basename(agg_pdfs),
                                        ignore.case = TRUE, perl = TRUE)]
      split_same_role <- split_same_role[vapply(basename(split_same_role), function(bn) {
        identical(role_fn(bn), role)
      }, logical(1L))]
      if (length(same_role) && !length(split_same_role)) {
        cand <- same_role[[1L]]
        # 无分库底稿时：仅当无标签 PDF 真像拼图才跳过（防 MIMIC 单库拷贝冒充）
        if (.dual_db_pdf_looks_like_dual_panel(cand, ref_singles = unlist(pair, use.names = FALSE))) {
          cli::cli_alert_info("已有多库合成图 {basename(cand)}，跳过再拼 {key}")
          skipped <<- c(skipped, key)
          return(invisible(FALSE))
        }
        unlink(same_role)
        deleted <<- unique(c(deleted, basename(same_role)))
        cli::cli_alert_warning(
          "无标签图非双库拼图（疑似单库拷贝），删除后重拼: {basename(cand)}"
        )
      }
      if (length(same_role) && length(split_same_role)) {
        # 分库仍在：清掉同角色无标签旧稿（含假拼图），再拼
        unlink(same_role)
        deleted <<- unique(c(deleted, basename(same_role)))
        cli::cli_alert_info(
          "分库底稿仍在，删除旧合成图并重拼: {basename(same_role[[1L]])}"
        )
      }
    }
    resolve <- function(want) {
      if (!is.null(pair[[want]])) return(list(db = want, path = pair[[want]]))
      hit <- dbs_have[tolower(dbs_have) == tolower(want)]
      if (length(hit)) return(list(db = hit[[1L]], path = pair[[hit[[1L]]]]))
      NULL
    }
    paths <- lapply(order_dbs, resolve)
    paths <- Filter(Negate(is.null), paths)
    if (length(paths) < 2L) {
      paths <- lapply(dbs_have, function(db) list(db = db, path = pair[[db]]))
    }
    if (length(paths) < 2L) {
      skipped <<- c(skipped, key)
      return(invisible(FALSE))
    }
    # 源文件必须仍在（防上一轮 remove_singles 后角色循环空拼）
    pdf_check <- vapply(paths, function(x) x$path, character(1))
    if (sum(file.exists(pdf_check)) < 2L) {
      skipped <<- c(skipped, key)
      cli::cli_alert_warning("拼图源 PDF 不足 2 个，跳过: {key}")
      return(invisible(FALSE))
    }
    layout <- .dual_db_layout_for_key(layout_key, cfg$layout_by_role)
    # 交付名：分库去标签后再走 normalize（Weighted RCS→RCS；亚组统一 Subgroup Forest）
    out_bn_write <- {
      src_bn <- basename(pdf_check[[1L]])
      stripped <- sub(.dual_db_per_db_tag_pattern(db_names), ".", src_bn,
                      ignore.case = TRUE, perl = TRUE)
      if (nzchar(stripped) &&
          !grepl(.dual_db_per_db_tag_pattern(db_names), stripped,
                 ignore.case = TRUE, perl = TRUE)) {
        .dual_db_normalize_pair_key(stripped)
      } else {
        .dual_db_normalize_pair_key(key)
      }
    }
    out_path <- file.path(figs, out_bn_write)
    labels <- vapply(seq_along(paths), function(i) {
      .dual_db_panel_label(LETTERS[[i]], paths[[i]]$db, cfg$label_format)
    }, character(1))
    pdf_paths <- vapply(paths, function(x) x$path, character(1))
    ok <- tryCatch({
      if (length(pdf_paths) == 2L) {
        .dual_db_compose_pair_pdf(
          pdf_paths[[1L]], pdf_paths[[2L]], out_path,
          layout = layout,
          label_a = labels[[1L]], label_b = labels[[2L]],
          dpi = cfg$dpi, label_cex = cfg$label_cex
        )
      } else {
        .dual_db_compose_n_pdf(
          pdf_paths, labels, out_path,
          layout = layout, dpi = cfg$dpi, label_cex = cfg$label_cex
        )
      }
      TRUE
    }, error = function(e) {
      cli::cli_alert_warning("拼图失败 [{key}]: {e$message}")
      FALSE
    })
    if (!isTRUE(ok) || !file.exists(out_path)) {
      skipped <<- c(skipped, key)
      return(invisible(FALSE))
    }
    combined <<- unique(c(combined, key, basename(out_path)))
    combined_sources <<- unique(c(combined_sources, pdf_paths))
    if (isTRUE(cfg$remove_singles)) {
      victims <- unique(pdf_paths)
      victims <- victims[normalizePath(victims, winslash = "/", mustWork = FALSE) !=
        normalizePath(out_path, winslash = "/", mustWork = FALSE)]
      if (length(victims)) {
        unlink(victims)
        deleted <<- unique(c(deleted, basename(victims)))
      }
    }
    invisible(TRUE)
  }

  for (key in names(buckets)) {
    .combine_pair_bucket(buckets[[key]], key)
  }

  # 标题不一致时分库 RCS/亚组等按角色再拼（如 NHANES「Weighted RCS」vs MIMIC「RCS plot」）
  for (role in names(role_buckets)) {
    pair <- role_buckets[[role]]
    if (length(pair) < 2L) next
    # 优先用分库文件名去标签，保证 ML Fig8「Subgroup Forest」与模板一致
    src0 <- as.character(pair[[1L]])[1L]
    out_bn_src <- if (nzchar(src0) && file.exists(src0)) {
      sub(.dual_db_per_db_tag_pattern(db_names), ".", basename(src0),
          ignore.case = TRUE, perl = TRUE)
    } else {
      NA_character_
    }
    out_bn <- if (!is.na(out_bn_src) && nzchar(out_bn_src) &&
                 !grepl(.dual_db_per_db_tag_pattern(db_names), out_bn_src,
                        ignore.case = TRUE, perl = TRUE)) {
      out_bn_src
    } else {
      .dual_db_role_combined_basename(role, config, ix_hint = ix_hint)
    }
    if (is.null(out_bn) || !nzchar(out_bn)) next
    if (out_bn %in% combined) next
    if (.dual_db_normalize_pair_key(out_bn) %in% vapply(combined, .dual_db_normalize_pair_key, character(1))) {
      next
    }
    out_path <- file.path(figs, out_bn)
    src_alive <- sum(vapply(pair, function(p) isTRUE(file.exists(p)), logical(1L)))
    if (file.exists(out_path)) {
      if (.dual_db_pdf_looks_like_dual_panel(
        out_path, ref_singles = unlist(pair, use.names = FALSE)
      )) {
        combined <- c(combined, out_bn)
        next
      }
      if (src_alive < 2L) {
        cli::cli_alert_warning(
          "角色 {role} 无标签疑似假拼图但分库底稿已缺失，跳过: {out_bn}"
        )
        next
      }
      unlink(out_path)
      deleted <- unique(c(deleted, basename(out_path)))
      cli::cli_alert_warning(
        "角色 {role} 无标签图非双库拼图，删除后重拼: {out_bn}"
      )
    }
    if (src_alive < 2L) next
    .combine_pair_bucket(pair, out_bn, layout_key = out_bn)
  }

  if (length(combined)) {
    db_msg <- paste(order_dbs, collapse = ", ")
    cli::cli_alert_success(
      "多库拼图完成: {length(combined)} 张（layout=auto; order={db_msg}）"
    )
  }
  # 只删已成功拼进合成图的底稿；未配对的 RCS/森林等保留在汇总目录
  if (isTRUE(cfg$remove_singles) && length(combined_sources) > 0L) {
    purged <- dual_db_purge_single_db_figures(figs, tags = db_names, only_files = combined_sources)
    if (length(purged)) deleted <- unique(c(deleted, purged))
  } else if (isTRUE(cfg$remove_singles) && !length(combined)) {
    cli::cli_alert_info("未拼成多库图，汇总 Figures 保留分库单图")
  }
  invisible(list(combined = combined, deleted = deleted, skipped = skipped))
}

#' 汇总 Figures 目录：删除带库标签的单库 PDF（保留无标签拼图）
#' @param figs_dir by_index/<ix>/Figures
#' @param tags 库标签；默认常见双库名
#' @param only_files 可选；仅删除这些路径（已成功拼图的分库底稿）
#' @return 已删文件 basename 向量
dual_db_purge_single_db_figures <- function(figs_dir,
                                            tags = c("eICU", "MIMIC", "NHANES", "eicu", "mimic", "nhanes"),
                                            only_files = NULL) {
  if (!dir.exists(figs_dir)) return(character(0))
  tags <- unique(as.character(tags))
  tags <- tags[nzchar(tags)]
  if (!length(tags)) return(character(0))
  if (!is.null(only_files)) {
    victims <- normalizePath(as.character(only_files), winslash = "/", mustWork = FALSE)
    victims <- victims[file.exists(victims)]
    if (!length(victims)) return(character(0))
    unlink(victims)
    cli::cli_alert_info("汇总 Figures 已清除已拼图分库底稿 {length(victims)} 个")
    return(basename(victims))
  }
  alt <- paste(vapply(tags, .dual_db_regex_escape, character(1L)), collapse = "|")
  # Figure 4-eICU. ... / Figure S3-MIMIC. ...
  pat <- paste0("^Figure .+-(", alt, ")\\.")
  victims <- list.files(figs_dir, pattern = pat, full.names = TRUE, ignore.case = TRUE)
  if (!length(victims)) return(character(0))
  # 附表图（如 Figure S1 韦恩）未拼成对时仍须保留进汇总 export
  victims <- victims[!grepl("^Figure\\s+S", basename(victims), ignore.case = TRUE, perl = TRUE)]
  if (!length(victims)) return(character(0))
  unlink(victims)
  cli::cli_alert_info("汇总 Figures 已清除分库单图 {length(victims)} 个")
  basename(victims)
}

#' 汇总 Figures 四目录：删除「已有对应汇总拼图」的分库图（pdf/png/tiff/md 全删）
#'
#' 仅当某张分库图（-NHANES./-CHARLS. 等）存在对应的无标签汇总图时才删除该分库图，
#' 避免误删尚未拼成汇总图的分库单图（如标题不一致未配对的 RCS/亚组）。
#' 挂在 finalize 末尾、export_pub_figures 之后调用，兜底 combine 的 remove_singles。
#' @param figs_dir by_index/<ix>/Figures
#' @param db_names 库标签向量
#' @return 已删文件 basename 向量
dual_db_purge_redundant_split_figures <- function(figs_dir,
                                                   db_names = c("NHANES", "CHARLS", "MIMIC", "eICU")) {
  if (!dir.exists(figs_dir)) return(character(0))
  db_names <- unique(as.character(db_names))
  db_names <- db_names[nzchar(db_names)]
  if (!length(db_names)) return(character(0))
  tag_alt <- paste(vapply(db_names, .dual_db_regex_escape, character(1L)), collapse = "|")
  split_pat <- paste0("-(", tag_alt, ")\\.")

  subs <- list(pdf = "pdf", png = "png", tiff = "tiff", md = "image_information")
  exts <- list(pdf = ".pdf", png = ".png", tiff = ".tiff", md = ".md")
  purged <- character(0)
  for (kind in names(subs)) {
    d <- file.path(figs_dir, subs[[kind]])
    if (!dir.exists(d)) next
    ext <- exts[[kind]]
    files <- list.files(d, pattern = paste0("\\", ext, "$"), full.names = TRUE, ignore.case = TRUE)
    for (f in files) {
      bn <- basename(f)
      if (!grepl(split_pat, bn, ignore.case = TRUE, perl = TRUE)) next
      agg_bn <- sub(split_pat, ".", bn, ignore.case = TRUE, perl = TRUE)
      # 对应无标签汇总图是否存在于任一四目录
      agg_stem <- sub(paste0("\\", ext, "$"), "", agg_bn, ignore.case = TRUE)
      agg_pdf <- file.path(figs_dir, "pdf", paste0(agg_stem, ".pdf"))
      if (!file.exists(agg_pdf)) {
        agg_pdf <- file.path(figs_dir, paste0(agg_stem, ".pdf"))
      }
      # 无标签汇总图必须真像拼图，才允许删分库底稿（防单库拷贝冒充 → 误删对侧）
      if (!file.exists(agg_pdf)) next
      if (identical(ext, ".pdf") || identical(kind, "pdf") || identical(kind, "md") ||
          identical(kind, "png") || identical(kind, "tiff")) {
        ref <- if (identical(ext, ".pdf")) f else {
          cand <- file.path(dirname(f), sub(paste0("\\", ext, "$"), ".pdf", bn, ignore.case = TRUE))
          if (!file.exists(cand)) cand <- file.path(figs_dir, "pdf", sub(paste0("\\", ext, "$"), ".pdf", bn, ignore.case = TRUE))
          if (!file.exists(cand)) cand <- NULL
          cand
        }
        if (!isTRUE(.dual_db_pdf_looks_like_dual_panel(agg_pdf, ref_singles = ref))) next
      }
      unlink(f)
      purged <- c(purged, bn)
    }
  }
  if (length(purged)) {
    cli::cli_alert_info(
      "汇总 Figures 已清除冗余分库图（已有汇总拼图）{length(purged)} 个: {paste(utils::head(unique(purged), 8), collapse=', ')}{if (length(purged) > 8) ' …' else ''}"
    )
  }
  invisible(purged)
}
