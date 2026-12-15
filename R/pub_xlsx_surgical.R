###############################################################################
#  pub_xlsx_surgical.R — 发表 xlsx「外科式」修复（保留 SCI 三线表样式）
#
#  背景（SOSM 2026-09 两轮返工教训，全项目复用）：
#    ✗ 用 write.xlsx / 自建 workbook 整表重写已导出表 → 三线边框、合并、字体全丢
#    ✓ 只能：loadWorkbook + writeData 改单元格；删行走 openpyxl（保留 styles.xml）
#    ⚠ openpyxl 往返会写 inlineStr + xml:space → openxlsx 读出 'xml:space=...' 脏文本
#    ⚠ openxlsx 写的文件留悬空 drawing rel → openpyxl 打开报 KeyError: xl/drawings/drawing1.xml
#    → openpyxl 往返后必须 pub_xlsx_strip()，并用 openxlsx 复读校验 corrupt==0
#
#  配套 python（本文件同级 pub_xlsx_tools/，勿内嵌字符串以免转义地狱）：
#    R/pub_xlsx_tools/xlsx_strip.py          去 drawing 引用 + xml:space
#    R/pub_xlsx_tools/xlsx_delete_rows.py    openpyxl 删行（保样式）
#
#  入口：
#    pub_xlsx_edit_cells(path, edits, sheet = NULL)   # worksheet XML 单元格补丁
#    pub_xlsx_delete_rows(path, rows)                 # rows: 1-based 整数向量；自动 strip+校验
#    pub_xlsx_strip(path)                             # 手动 strip
#    pub_xlsx_verify(path) -> list(readable,corrupt_cells,styles,rows)
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

.pubxs_python <- function() {
  for (p in c("python3", "python")) if (nzchar(Sys.which(p))) return(Sys.which(p))
  stop("需要 python3（openpyxl/lxml）做 xlsx 外科删行", call = FALSE)
}

# 定位 pub_xlsx_tools/*.py：MEDICAL_BLOCKS_ROOT / project$root / getwd()/R 依次尝试
.pubxs_tool <- function(name, root = NULL) {
  cands <- character(0)
  for (base in unique(c(
    root %||% "",
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""),
    getwd(), file.path(getwd(), "..")
  ))) if (nzchar(base)) {
    cands <- c(cands,
      file.path(base, "R", "pub_xlsx_tools", name),
      file.path(base, "pub_xlsx_tools", name))
  }
  hit <- cands[file.exists(cands)]
  if (!length(hit)) {
    stop("找不到 ", name, "（应在 R/pub_xlsx_tools/；MEDICAL_BLOCKS_ROOT 或 project$root 需指向引擎根）",
         call. = FALSE)
  }
  hit[1]
}

.pubxs_run <- function(script, args, root = NULL) {
  s <- .pubxs_tool(script, root = root)
  r <- suppressWarnings(system2(.pubxs_python(), c(shQuote(s), args), stdout = TRUE, stderr = TRUE))
  st <- attr(r, "status") %||% 0L
  if (!identical(as.integer(st), 0L)) {
    stop("python xlsx 外科操作失败 (", script, "): ", paste(r, collapse = " | "), call. = FALSE)
  }
  invisible(r)
}

#' 单元格级修改（直接补丁 worksheet XML，绝不整表重写）
#' @param edits data.frame(row, col, value)；value=NA 的行跳过
pub_xlsx_edit_cells <- function(path, edits, sheet = NULL, root = NULL) {
  stopifnot(file.exists(path), is.data.frame(edits),
            all(c("row", "col", "value") %in% names(edits)))
  keep <- !vapply(edits$value, function(x) length(x) == 1L && is.na(x), logical(1L))
  edits <- edits[keep, , drop = FALSE]
  if (!nrow(edits)) return(invisible(pub_xlsx_verify(path)))
  suppressPackageStartupMessages(library(openxlsx))
  payload <- data.frame(
    cell = paste0(openxlsx::int2col(as.integer(edits$col)), as.integer(edits$row)),
    value = as.character(edits$value),
    stringsAsFactors = FALSE
  )
  tf <- tempfile(fileext = ".tsv")
  on.exit(unlink(tf), add = TRUE)
  utils::write.table(
    payload, tf, sep = "\t", row.names = FALSE, col.names = TRUE,
    quote = TRUE, qmethod = "double", fileEncoding = "UTF-8"
  )
  pub_xlsx_strip(path, root = root)              # 先清历史 drawing 悬空引用
  args <- c(shQuote(path), shQuote(tf))
  if (!is.null(sheet) && nzchar(as.character(sheet)[1L])) {
    args <- c(args, shQuote(as.character(sheet)[1L]))
  }
  .pubxs_run("xlsx_edit_cells.py", args, root = root)
  pub_xlsx_strip(path, root = root)
  v <- pub_xlsx_verify(path)
  stopifnot(v$readable, identical(as.integer(v$corrupt_cells), 0L))
  invisible(v)
}

#' 删行（strip → openpyxl 删 → strip → openxlsx 复读校验）
pub_xlsx_delete_rows <- function(path, rows, root = NULL) {
  rows <- as.integer(rows)
  stopifnot(length(rows) > 0L, all(rows >= 1L))
  pub_xlsx_strip(path, root = root)
  .pubxs_run("xlsx_delete_rows.py",
             c(shQuote(path), paste(rows, collapse = ",")), root = root)
  pub_xlsx_strip(path, root = root)
  v <- pub_xlsx_verify(path)
  stopifnot(v$readable, identical(as.integer(v$corrupt_cells), 0L))
  invisible(v)
}

#' strip drawing 引用与 xml:space（openpyxl/openxlsx 往返后必跑）
pub_xlsx_strip <- function(path, root = NULL) {
  .pubxs_run("xlsx_strip.py", shQuote(path), root = root)
  invisible(path)
}

#' 校验：可被 openxlsx 读、无 xml:space 脏格、样式数量、行数
pub_xlsx_verify <- function(path) {
  suppressPackageStartupMessages(library(openxlsx))
  d <- tryCatch(read.xlsx(path, colNames = FALSE), error = function(e) NULL)
  if (is.null(d)) return(list(readable = FALSE, corrupt_cells = NA_integer_,
                              styles = NA_integer_, rows = NA_integer_))
  bad <- sum(grepl("xml:space", as.character(unlist(d)), fixed = TRUE))
  nst <- tryCatch(length(loadWorkbook(path)$styleObjects), error = function(e) NA_integer_)
  list(readable = identical(as.integer(bad), 0L), corrupt_cells = bad,
       styles = nst, rows = nrow(d))
}

#' 以文件名为准，把 xlsx A1 / sharedStrings 表内标题同步到 stem（数值零改动）
#'
#' 修复「文件名 Table S2、内题 Table S5」类错位（ML 补充表常见）。
#' 优先走 python/pub_sync_xlsx_a1_to_filename.py（sharedStrings 外科替换）。
pub_sync_xlsx_a1_titles_to_filenames <- function(tab_dir, recursive = FALSE) {
  tab_dir <- as.character(tab_dir %||% "")[1L]
  if (!nzchar(tab_dir) || !dir.exists(tab_dir)) {
    return(invisible(list(n = 0L, files = character(0))))
  }
  files <- list.files(
    tab_dir, pattern = "\\.xlsx$", full.names = TRUE,
    ignore.case = TRUE, recursive = isTRUE(recursive)
  )
  files <- files[!grepl("/~\\$", basename(files))]
  if (!length(files)) {
    return(invisible(list(n = 0L, files = character(0))))
  }
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) eng <- getwd()
  py_script <- file.path(eng, "python", "pub_sync_xlsx_a1_to_filename.py")
  py <- if (nzchar(Sys.which("python3"))) {
    Sys.which("python3")
  } else if (nzchar(Sys.which("python"))) {
    Sys.which("python")
  } else {
    ""
  }
  done <- character(0)
  if (nzchar(py) && file.exists(py_script)) {
    ## 文件名含括号/空格：逐文件调用，避免 system2 在 sh 下拆坏 argv
    st <- character(0)
    for (f in files) {
      one <- tryCatch(
        system2(
          py,
          args = c(shQuote(py_script), shQuote(normalizePath(f, winslash = "/", mustWork = TRUE))),
          stdout = TRUE,
          stderr = TRUE
        ),
        error = function(e) paste0(basename(f), ": error")
      )
      st <- c(st, one)
    }
    done <- character(0)
    for (line in st %||% character(0)) {
      if (grepl(": (set ->|already)", line)) {
        bn <- sub(":.*$", "", line)
        fp <- files[basename(files) == bn]
        if (length(fp)) done <- c(done, fp[[1L]])
      }
    }
    done <- unique(done)
  }
  ## 回退：openxlsx 写 A1。SMB/坏 sharedStrings 上 getCellInfo 可硬崩进程，
  ## 默认跳过 openxlsx（可用 MEDICAL_BLOCKS_ALLOW_OPENXLSX_TITLE_SYNC=1 打开）。
  left <- setdiff(files, done)
  allow_ox <- identical(Sys.getenv("MEDICAL_BLOCKS_ALLOW_OPENXLSX_TITLE_SYNC", ""), "1")
  if (isTRUE(allow_ox) && length(left)) {
    for (f in left) {
      new_title <- tools::file_path_sans_ext(basename(f))
      ok <- tryCatch({
        if (!requireNamespace("openxlsx", quietly = TRUE)) return(FALSE)
        withCallingHandlers({
          cur <- as.character(
            openxlsx::read.xlsx(f, colNames = FALSE, rows = 1L, cols = 1L)[1, 1]
          )
          if (identical(trimws(cur %||% ""), new_title)) return(TRUE)
          if (exists("pub_xlsx_edit_cells", mode = "function")) {
            pub_xlsx_edit_cells(f, data.frame(row = 1L, col = 1L, value = new_title))
            TRUE
          } else {
            wb <- openxlsx::loadWorkbook(f)
            sh <- openxlsx::sheets(wb)[1L]
            openxlsx::writeData(wb, sh, new_title, startCol = 1L, startRow = 1L, colNames = FALSE)
            openxlsx::saveWorkbook(wb, f, overwrite = TRUE)
            TRUE
          }
        }, warning = function(w) invokeRestart("muffleWarning"))
      }, error = function(e) FALSE)
      if (isTRUE(ok)) done <- c(done, f)
    }
  } else if (length(left) && requireNamespace("cli", quietly = TRUE)) {
    cli::cli_alert_info(
      "跳过 openxlsx 表题回退 {length(left)} 个（防 SMB getCellInfo 崩进程）"
    )
  }
  if (requireNamespace("cli", quietly = TRUE) && length(done)) {
    cli::cli_alert_success(
      "表内标题已与文件名对齐: {length(done)}/{length(files)} @ {tab_dir}"
    )
  }
  invisible(list(n = length(done), files = done))
}

#' 外科式：把已导出 xlsx 展示层 `_` 换成空格（保样式；不整表重写）
#'
#' 用于 Layer A3 命中后的返工，以及 finalize 收口兜底。
#' 仅改 sharedStrings / 单元格字符串；数值不动。
pub_xlsx_scrub_underscores <- function(path, root = NULL) {
  path <- as.character(path %||% "")[1L]
  if (!nzchar(path) || !file.exists(path)) {
    stop("pub_xlsx_scrub_underscores: 文件不存在: ", path, call. = FALSE)
  }
  pub_xlsx_strip(path, root = root)
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("需要 openxlsx", call. = FALSE)
  }
  wb <- openxlsx::loadWorkbook(path)
  n_edit <- 0L
  for (sh in openxlsx::sheets(wb)) {
    d <- tryCatch(
      openxlsx::read.xlsx(path, sheet = sh, colNames = FALSE),
      error = function(e) NULL
    )
    if (is.null(d) || !nrow(d) || !ncol(d)) next
    for (i in seq_len(nrow(d))) {
      for (j in seq_len(ncol(d))) {
        v <- d[i, j]
        if (is.na(v)) next
        if (!is.character(v) && !is.factor(v)) next
        s0 <- as.character(v)
        if (!grepl("_", s0, fixed = TRUE)) next
        s1 <- gsub("_", " ", s0, fixed = TRUE)
        if (identical(s0, s1)) next
        openxlsx::writeData(
          wb, sh, s1,
          startCol = j, startRow = i, colNames = FALSE
        )
        n_edit <- n_edit + 1L
      }
    }
  }
  if (n_edit > 0L) {
    openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
    pub_xlsx_strip(path, root = root)
  }
  v <- pub_xlsx_verify(path)
  if (!isTRUE(v$readable) || !identical(as.integer(v$corrupt_cells), 0L)) {
    stop(
      "pub_xlsx_scrub_underscores: 校验失败 ", path,
      " corrupt=", v$corrupt_cells %||% NA, call. = FALSE
    )
  }
  invisible(list(path = path, n_edit = n_edit, verify = v))
}

#' 批量 scrub 目录内全部 xlsx 展示下划线
pub_xlsx_scrub_underscores_dir <- function(tab_dir, root = NULL) {
  tab_dir <- as.character(tab_dir %||% "")[1L]
  if (!nzchar(tab_dir) || !dir.exists(tab_dir)) {
    return(invisible(list(n = 0L, files = character(0))))
  }
  files <- list.files(
    tab_dir, pattern = "\\.xlsx$", full.names = TRUE, ignore.case = TRUE
  )
  files <- files[!grepl("/~\\$", basename(files))]
  out <- list()
  for (f in files) {
    out[[basename(f)]] <- tryCatch(
      pub_xlsx_scrub_underscores(f, root = root),
      error = function(e) list(path = f, error = e$message)
    )
  }
  invisible(list(n = length(files), results = out))
}

###############################################################################
#  脚注安全替换（CRC ML 2026-12：删脚注时误删 LYM Q1–Q4 教训）
###############################################################################

#' 判断某行文本是否像「数据行」（禁止当脚注清掉）
.pubxs_looks_like_data_row <- function(x) {
  x <- as.character(x %||% "")[1L]
  if (!nzchar(x)) return(FALSE)
  grepl(
    paste0(
      "^(Q[1-5](\\s|\\(|$)|T[1-5](\\s|\\(|$)|",
      "p for trend|P for trend|",
      ".+ continuous$|.+ groups$|",
      "Characteristic)"
    ),
    x,
    ignore.case = TRUE,
    perl = TRUE
  )
}

#' 定位脚注起始行（1-based；找不到则 nrow+1）
pub_xlsx_detect_footnote_start <- function(path, sheet = 1L) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("需要 openxlsx", call. = FALSE)
  }
  d <- openxlsx::read.xlsx(path, sheet = sheet, colNames = FALSE)
  if (!nrow(d)) return(1L)
  c1 <- as.character(d[[1L]])
  hit <- which(grepl(
    paste0(
      "Survival outcome|Crude Model|Model 1 adjusted|Model 2 used|",
      "Predictor quartiles|Multiple imputation|Regression estimates \\(Cox|",
      "Operational steps|Associations are descriptive|Continuous ML features entered|",
      "SHAP waterfall|Training and validation continuous cells|Continuous medians \\(IQR\\)"
    ),
    c1,
    ignore.case = TRUE
  ))
  if (!length(hit)) return(nrow(d) + 1L)
  ## 脚注不得落在仍含 Q/p-for-trend 的数据段内：取最后一个「数据样行」之后的首个脚注命中
  dataish <- which(vapply(c1, .pubxs_looks_like_data_row, logical(1L)))
  last_data <- if (length(dataish)) max(dataish) else 0L
  hit2 <- hit[hit > last_data]
  if (length(hit2)) min(hit2) else min(hit)
}

#' 断言 Cox 连续特征表每个 feature 的 groups 后仍有完整 Q1–Q4 + p for trend
#'
#' @param features 期望的特征段标题（如 c("Age","CA199","LYM")）；NULL=只检已有 * groups 行
#' @return invisible(TRUE)；失败 stop
pub_xlsx_assert_cox_quartile_sections <- function(path, features = NULL, sheet = 1L) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("需要 openxlsx", call. = FALSE)
  }
  d <- openxlsx::read.xlsx(path, sheet = sheet, colNames = FALSE)
  c1 <- as.character(d[[1L]])
  need <- c("Q1 (Ref)", "Q2", "Q3", "Q4", "p for trend")
  g_rows <- which(grepl(" groups$", c1))
  if (!length(g_rows)) {
    stop("pub_xlsx_assert_cox_quartile_sections: 无 '* groups' 行: ", basename(path), call. = FALSE)
  }
  if (!is.null(features) && length(features)) {
    for (ft in features) {
      ft <- as.character(ft)[1L]
      if (!any(c1 == ft, na.rm = TRUE)) {
        stop("pub_xlsx_assert_cox_quartile_sections: 缺特征段 '", ft, "' @ ", basename(path), call. = FALSE)
      }
    }
  }
  for (g in g_rows) {
    got <- trimws(c1[g + seq_len(5L)])
    if (!identical(got, need)) {
      stop(
        "pub_xlsx_assert_cox_quartile_sections: '", c1[g], "' 后应为 Q1–Q4+p for trend，实为: ",
        paste(got, collapse = " | "), " @ ", basename(path),
        call. = FALSE
      )
    }
  }
  invisible(TRUE)
}

#' 仅替换脚注区（禁止清空/覆盖数据行）
#'
#' CRC 2026-12：曾用「从某行清空到底再写脚注」把 LYM Q1–Q4 一并抹掉。
#' 本函数：定位脚注起点 → 只改该行及之后的 col1 → 可选断言分位段完整。
#'
#' @param drop_patterns 脚注中匹配则丢弃的正则（如 SHAP waterfall|plogis|recurrence）
#' @param add_lines 追加脚注（在保留旧脚注之后）
#' @param replace_lines 若非空：整段脚注替换为这些行（仍只写脚注区）
#' @param assert_features 传给 pub_xlsx_assert_cox_quartile_sections
pub_xlsx_replace_footnotes <- function(
    path,
    drop_patterns = character(0),
    add_lines = character(0),
    replace_lines = NULL,
    assert_features = NULL,
    scrub_html_entities = TRUE,
    sheet = 1L,
    root = NULL
) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("需要 openxlsx", call. = FALSE)
  }
  path <- normalizePath(path, winslash = "/", mustWork = TRUE)
  d <- openxlsx::read.xlsx(path, sheet = sheet, colNames = FALSE)
  c1 <- as.character(d[[1L]])
  fn0 <- pub_xlsx_detect_footnote_start(path, sheet = sheet)
  ## 硬门：脚注起点不得落在 Q/p-for-trend 行上
  if (fn0 <= nrow(d) && isTRUE(.pubxs_looks_like_data_row(c1[fn0]))) {
    stop(
      "pub_xlsx_replace_footnotes: 脚注起点行仍像数据行 (row=", fn0, ", text=", c1[fn0],
      ") — 拒绝写入以防抹掉分位块 @ ", basename(path),
      call. = FALSE
    )
  }
  old_fn <- if (fn0 <= nrow(d)) c1[fn0:nrow(d)] else character(0)
  old_fn <- old_fn[!is.na(old_fn) & nzchar(trimws(old_fn))]
  for (pat in drop_patterns) {
    old_fn <- old_fn[!grepl(pat, old_fn, ignore.case = TRUE)]
  }
  new_fn <- if (!is.null(replace_lines)) {
    as.character(replace_lines)
  } else {
    unique(c(old_fn, as.character(add_lines)))
  }
  new_fn <- new_fn[!is.na(new_fn) & nzchar(trimws(new_fn))]
  if (isTRUE(scrub_html_entities)) {
    new_fn <- .pubxs_scrub_html_entities(new_fn)
  }
  ## 只清脚注区 col1，绝不碰 fn0 之前
  n_clear <- max(length(old_fn), length(new_fn), 1L)
  edits <- list()
  for (i in seq_len(n_clear)) {
    edits[[length(edits) + 1L]] <- data.frame(
      row = fn0 + i - 1L, col = 1L, value = "", stringsAsFactors = FALSE
    )
  }
  for (i in seq_along(new_fn)) {
    edits[[length(edits) + 1L]] <- data.frame(
      row = fn0 + i - 1L, col = 1L, value = new_fn[[i]], stringsAsFactors = FALSE
    )
  }
  pub_xlsx_edit_cells(path, edits = do.call(rbind, edits), sheet = sheet, root = root)
  if (!is.null(assert_features) || grepl("Cox regression for ML continuous", basename(path), ignore.case = TRUE)) {
    pub_xlsx_assert_cox_quartile_sections(path, features = assert_features, sheet = sheet)
  }
  invisible(list(path = path, footnote_start = fn0, n_footnotes = length(new_fn)))
}

.pubxs_scrub_html_entities <- function(x) {
  x <- as.character(x)
  for (k in seq_len(3L)) {
    x <- gsub("&amp;lt;", "<", x, fixed = TRUE)
    x <- gsub("&amp;gt;", ">", x, fixed = TRUE)
    x <- gsub("&amp;amp;", "&", x, fixed = TRUE)
    x <- gsub("&lt;", "<", x, fixed = TRUE)
    x <- gsub("&gt;", ">", x, fixed = TRUE)
    x <- gsub("&#8211;", "\u2013", x, fixed = TRUE)
    x <- gsub("&#8805;", "\u2265", x, fixed = TRUE)
    x <- gsub("&amp;", "&", x, fixed = TRUE)
  }
  x
}

#' 仅 scrub 脚注区 HTML 实体（禁止全表扫数据列，防切点错位）
pub_xlsx_scrub_footnote_html_entities <- function(path, sheet = 1L, root = NULL) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("需要 openxlsx", call. = FALSE)
  }
  d <- openxlsx::read.xlsx(path, sheet = sheet, colNames = FALSE)
  fn0 <- pub_xlsx_detect_footnote_start(path, sheet = sheet)
  edits <- list()
  if (fn0 <= nrow(d)) {
    for (ri in fn0:nrow(d)) {
      v <- as.character(d[ri, 1L] %||% "")
      if (!nzchar(v)) next
      v2 <- .pubxs_scrub_html_entities(v)
      if (!identical(v, v2)) {
        edits[[length(edits) + 1L]] <- data.frame(
          row = ri, col = 1L, value = v2, stringsAsFactors = FALSE
        )
      }
    }
  }
  if (length(edits)) {
    pub_xlsx_edit_cells(path, edits = do.call(rbind, edits), sheet = sheet, root = root)
  }
  invisible(length(edits))
}
