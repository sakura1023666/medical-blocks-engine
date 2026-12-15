###############################################################################
#  pub_qc_scan_table_shells — 空壳发表表门控（802 绮红教训，2026-12-15）
#
#  非空行数 < 2（通常只剩题名）→ STRUCT_FAIL / P0。
#  挂点：pub_qc_run_after_project Layer A5；CLI：run/pub/check_table_shells.R
###############################################################################

pub_qc_scan_table_shells <- function(project_root, min_nonempty_rows = 2L) {
  project_root <- as.character(project_root %||% "")[1L]
  min_nonempty_rows <- as.integer(min_nonempty_rows %||% 2L)[1L]
  empty <- list(
    ok = TRUE, n_bad = 0L, min_nonempty_rows = min_nonempty_rows,
    hits = data.frame(
      file = character(), path = character(), nonempty_rows = integer(),
      bytes = integer(), reason = character(), tables_dir = character(),
      stringsAsFactors = FALSE
    )
  )
  if (!nzchar(project_root) || !dir.exists(project_root)) {
    return(empty)
  }

  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(eng)) {
    for (cand in c("/mnt/e/01block/01Block-new-Final", "E:/01block/01Block-new-Final")) {
      if (dir.exists(cand)) {
        eng <- cand
        break
      }
    }
  }
  py_script <- file.path(eng, "python", "pub_qc_table_shell.py")
  if (!file.exists(py_script)) {
    return(list(
      ok = FALSE, n_bad = 1L, min_nonempty_rows = min_nonempty_rows,
      hits = data.frame(
        file = "scan_error", path = NA_character_, nonempty_rows = NA_integer_,
        bytes = NA_integer_, reason = "missing pub_qc_table_shell.py",
        tables_dir = NA_character_, stringsAsFactors = FALSE
      )
    ))
  }
  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  if (!nzchar(py)) {
    return(list(
      ok = FALSE, n_bad = 1L, min_nonempty_rows = min_nonempty_rows,
      hits = data.frame(
        file = "scan_error", path = NA_character_, nonempty_rows = NA_integer_,
        bytes = NA_integer_, reason = "python not found",
        tables_dir = NA_character_, stringsAsFactors = FALSE
      )
    ))
  }

  tmp <- tempfile(fileext = ".json")
  on.exit(unlink(tmp), add = TRUE)
  args <- c(
    py_script, "--project", project_root,
    "--min-rows", as.character(min_nonempty_rows),
    "--json-out", tmp
  )
  st <- tryCatch(
    system2(py, args, stdout = TRUE, stderr = TRUE),
    error = function(e) e$message
  )
  if (!file.exists(tmp) || !nzchar(readLines(tmp, n = 1L, warn = FALSE)[1L] %||% "")) {
    return(list(
      ok = FALSE, n_bad = 1L, min_nonempty_rows = min_nonempty_rows,
      hits = data.frame(
        file = "scan_error", path = NA_character_, nonempty_rows = NA_integer_,
        bytes = NA_integer_,
        reason = paste("shell scan failed:", paste(st, collapse = " ") %||% ""),
        tables_dir = NA_character_, stringsAsFactors = FALSE
      )
    ))
  }

  raw <- paste(readLines(tmp, warn = FALSE), collapse = "\n")
  js <- tryCatch(jsonlite::fromJSON(raw, simplifyDataFrame = TRUE), error = function(e) NULL)
  if (is.null(js)) {
    return(list(
      ok = FALSE, n_bad = 1L, min_nonempty_rows = min_nonempty_rows,
      hits = data.frame(
        file = "scan_error", path = NA_character_, nonempty_rows = NA_integer_,
        bytes = NA_integer_, reason = "invalid JSON from pub_qc_table_shell.py",
        tables_dir = NA_character_, stringsAsFactors = FALSE
      )
    ))
  }

  hits <- js$hits
  if (is.null(hits) || (!is.data.frame(hits) && !length(hits))) {
    hits <- empty$hits
  } else if (!is.data.frame(hits)) {
    hits <- as.data.frame(hits, stringsAsFactors = FALSE)
  }
  n_bad <- as.integer(js$n_bad %||% nrow(hits))[1L]
  list(
    ok = isTRUE(js$ok) || identical(n_bad, 0L),
    n_bad = n_bad,
    min_nonempty_rows = as.integer(js$min_nonempty_rows %||% min_nonempty_rows)[1L],
    hits = hits
  )
}
