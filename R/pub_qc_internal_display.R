###############################################################################
# pub_qc_internal_display.R — 交付禁内部结局码 / 分层模板句（P0）
#
# 与 pub_no_underscore_display 同级：Tables xlsx + Figures/pdf + image_information
# 挂点：pub_qc_run_after_project（Layer A3b）
###############################################################################

.pub_qc_internal_display_patterns <- function() {
  c(
    "(?i)\\(\\s*DN\\s*\\)",
    "(?i)\\(\\s*fustatus\\s*\\)",
    "(?i)\\(\\s*Disease[_ ]Group\\s*\\)",
    "(?i)\\(\\s*analysis[_ ]group\\s*\\)",
    "(?i)stratum\\s+variable\\s+omitted\\s+when\\s+stratified",
    "(?i)stratify(?:ing)?\\s+variable\\s+omitted\\s+within",
    "(?i)stratification\\s+variable\\s+omitted\\s+within\\s+each\\s+stratum",
    "(?i)\\bFeiler\\b",
    "(?i)参考\\s*Feiler",
    "(?i)对齐\\s*Feiler"
  )
}

.pub_qc_internal_display_hits_in_text <- function(text) {
  text <- as.character(text %||% "")
  if (!length(text)) return(character(0))
  blob <- paste(text, collapse = "\n")
  if (!nzchar(blob) || is.na(blob)) return(character(0))
  pats <- .pub_qc_internal_display_patterns()
  hit <- character(0)
  for (p in pats) {
    if (grepl(p, blob, perl = TRUE)) hit <- c(hit, p)
  }
  unique(hit)
}

#' 扫描交付根：禁止内部结局码括号与分层模板句
#' @return list(ok, n_bad, hits)
pub_qc_scan_internal_display <- function(project_root) {
  if (!exists(".pub_qc_find_delivery_roots", mode = "function") &&
      exists("pub_qc_scan_underscores", mode = "function")) {
    # ensure underscore helpers loaded
  }
  roots <- if (exists(".pub_qc_find_delivery_roots", mode = "function")) {
    .pub_qc_find_delivery_roots(project_root)
  } else {
    unique(c(
      file.path(project_root, "summary_results"),
      file.path(project_root, "summary_result"),
      file.path(project_root, "summary_all"),
      project_root
    )[dir.exists(c(
      file.path(project_root, "summary_results"),
      file.path(project_root, "summary_result"),
      file.path(project_root, "summary_all"),
      project_root
    ))])
  }
  hits <- list()
  push <- function(path, file, token, source) {
    hits[[length(hits) + 1L]] <<- data.frame(
      path = path, file = file, token = token, source = source,
      stringsAsFactors = FALSE
    )
  }
  for (root in roots) {
    # xlsx
    tab <- file.path(root, "Tables")
    if (dir.exists(tab) && exists(".pub_qc_read_xlsx_text", mode = "function")) {
      for (f in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)) {
        tx <- .pub_qc_read_xlsx_text(f)
        for (tok in .pub_qc_internal_display_hits_in_text(tx)) {
          push(root, basename(f), tok, "xlsx")
        }
      }
    }
    # pdf
    pdf_dir <- file.path(root, "Figures", "pdf")
    if (!dir.exists(pdf_dir)) pdf_dir <- file.path(root, "Figures")
    if (dir.exists(pdf_dir) && exists(".pub_qc_pdftotext", mode = "function")) {
      for (f in list.files(pdf_dir, pattern = "\\.pdf$", full.names = TRUE)) {
        tx <- .pub_qc_pdftotext(f)
        if (is.na(tx)) next
        for (tok in .pub_qc_internal_display_hits_in_text(tx)) {
          push(root, basename(f), tok, "pdf")
        }
      }
    }
    # image_information
    imd <- file.path(root, "Figures", "image_information")
    if (dir.exists(imd)) {
      for (f in list.files(imd, pattern = "\\.md$", full.names = TRUE)) {
        tx <- tryCatch(readLines(f, warn = FALSE, encoding = "UTF-8"), error = function(e) character(0))
        for (tok in .pub_qc_internal_display_hits_in_text(tx)) {
          push(root, basename(f), tok, "image_information")
        }
      }
    }
  }
  hit_df <- if (length(hits)) do.call(rbind, hits) else data.frame(
    path = character(0), file = character(0), token = character(0), source = character(0),
    stringsAsFactors = FALSE
  )
  list(ok = nrow(hit_df) == 0L, n_bad = nrow(hit_df), hits = hit_df)
}
