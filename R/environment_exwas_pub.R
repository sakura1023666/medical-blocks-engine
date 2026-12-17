# 环境暴露 ExWAS 发表图/亚组公共函数（引擎级）
# 供 Blocks/35_environment/{glm,mediation,pub} 与薄 run/ 入口调用。
# 禁止课题在 run/ 再堆 hotfix；可复用逻辑只改本文件或对应 Block。

# ---- 教育二分（铁律：禁止 grepl("Higher") 误匹配 Non-higher）----
exwas_factor_education_binary <- function(x) {
  ed <- as.character(x)
  ed[is.na(ed) | !nzchar(ed)] <- NA_character_
  out <- rep(NA_character_, length(ed))
  non_hi <- grepl("^Non[- ]?higher", ed, ignore.case = TRUE)
  hi <- grepl("^Higher education$", ed, ignore.case = TRUE) |
    grepl("^College|Some college", ed, ignore.case = TRUE) |
    (grepl("higher", ed, ignore.case = TRUE) & !grepl("non", ed, ignore.case = TRUE))
  out[non_hi] <- "Non-higher education"
  out[hi & !non_hi] <- "Higher education"
  out
}

# ---- Fig4B α 标注（ASCII；竖线左侧贴近，避免豆腐框/出界）----
exwas_alpha_hat_label <- function(alpha, digits = 2L) {
  sprintf("alpha-hat=%.*f", as.integer(digits), as.numeric(alpha))
}

exwas_alpha_hat_annotate_aes <- function(alpha, y, x_offset = 0.055) {
  list(
    x = max(0.02, as.numeric(alpha) - as.numeric(x_offset)),
    y = as.numeric(y),
    label = exwas_alpha_hat_label(alpha),
    hjust = 1, vjust = 0.5
  )
}

# ---- 2×3 面板拼图（Figure 4 A–F）----
exwas_compose_panel_grid_pdf <- function(panel_files, out_path,
                                         labels = "ABCDEF",
                                         page_w_in = 11, page_h_in = 7.4,
                                         cols = 3L, rows = 2L, margin_pt = 12) {
  if (!requireNamespace("reticulate", quietly = TRUE) &&
      identical(Sys.which("python3"), "")) {
    stop("需要 python3 + pymupdf (fitz)", call. = FALSE)
  }
  panel_files <- as.character(panel_files)
  if (length(panel_files) != cols * rows) {
    stop("面板数须等于 cols*rows", call. = FALSE)
  }
  for (f in panel_files) {
    if (!file.exists(f)) stop("缺面板: ", f, call. = FALSE)
  }
  base_dir <- dirname(panel_files[[1]])
  bn <- basename(panel_files)
  py <- tempfile(fileext = ".py")
  writeLines(c(
    "import fitz, os",
    sprintf("base = r'%s'", normalizePath(base_dir, winslash = "/", mustWork = TRUE)),
    sprintf("out_path = r'%s'", normalizePath(dirname(out_path), winslash = "/", mustWork = TRUE)),
    sprintf("out_name = r'%s'", basename(out_path)),
    sprintf("files = %s", paste0("['", paste(bn, collapse = "', '"), "']")),
    sprintf("W, H, margin, title_h = %s*72, %s*72, %s, 0", page_w_in, page_h_in, margin_pt),
    sprintf("cols, rows = %s, %s", cols, rows),
    "cw = (W - margin*(cols+1)) / cols",
    "ch = (H - title_h - margin*(rows+1)) / rows",
    "out = fitz.open()",
    "page = out.new_page(width=W, height=H)",
    sprintf("labels = %s", paste0("'", paste(strsplit(labels, "")[[1]], collapse = ""), "'")),
    "fontfile = '/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf'",
    "if not os.path.exists(fontfile):",
    "    fontfile = '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'",
    "for i, fn in enumerate(files):",
    "    r, c = divmod(i, cols)",
    "    x0 = margin + c * (cw + margin)",
    "    y0 = title_h + margin + r * (ch + margin)",
    "    rect = fitz.Rect(x0, y0 + 16, x0 + cw, y0 + ch)",
    "    src = fitz.open(os.path.join(base, fn))",
    "    page.show_pdf_page(rect, src, 0, keep_proportion=True)",
    "    page.insert_text((x0 + 4, y0 + 12), labels[i], fontsize=14, fontfile=fontfile, fontname='liberationserif-bold')",
    "    src.close()",
    "out.save(os.path.join(out_path, out_name)); out.close()",
    "print('wrote', os.path.join(out_path, out_name))"
  ), py)
  st <- system2("python3", py)
  if (!identical(as.integer(st), 0L)) stop("拼图失败", call. = FALSE)
  normalizePath(out_path, winslash = "/", mustWork = FALSE)
}

# ---- Methods 人群桥接句（防 71461 混池 / 1/3 误写成全 63 列）----
exwas_methods_population_bridge <- function(n_pool_drop = 114644L,
                                            n_start = 30200L,
                                            n_cases_start = 2732L,
                                            n_analytic = 11098L,
                                            n_cases = 1070L,
                                            n_drop_ucr = 9294L,
                                            n_drop_wt = 8422L,
                                            n_drop_miss = 1386L) {
  paste0(
    "The extraction pool after dropping the 2017–2018 outcome file to avoid parallel ",
    "cycle-file overlap was ", format(as.integer(n_pool_drop), big.mark = ","),
    ". Determinable cancer history on that retained pool must not remix the dropped file ",
    "(do not report mixed intermediates such as 71,461). The analysis start set was the ",
    "inner join of Age≥20 participants with MCQ220=1 or 2 to the toxicant file (n=",
    format(as.integer(n_start), big.mark = ","), "; cases=",
    format(as.integer(n_cases_start), big.mark = ","),
    "). From this start set we excluded missing/non-positive urinary creatinine (excluded ",
    format(as.integer(n_drop_ucr), big.mark = ","),
    "), then missing/non-positive WTSA2YR (excluded ",
    format(as.integer(n_drop_wt), big.mark = ","),
    "), then person-level missingness >1/3 of toxicants measurable in that participant's ",
    "own survey cycle after analyte LOD screening (excluded ",
    format(as.integer(n_drop_miss), big.mark = ","),
    "; analytic n=", format(as.integer(n_analytic), big.mark = ","),
    "; cases=", format(as.integer(n_cases), big.mark = ","),
    "). The one-third rule is cycle-panel–specific, not missingness over the full toxicant catalogue."
  )
}
