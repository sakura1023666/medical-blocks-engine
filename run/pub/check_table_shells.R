#!/usr/bin/env Rscript
## CLI: empty-shell Tables gate (P0). Usage:
##   Rscript run/pub/check_table_shells.R --project /path/to/project
args <- commandArgs(trailingOnly = TRUE)
project <- ""
i <- match("--project", args)
if (!is.na(i) && i < length(args)) project <- args[[i + 1L]]
if (!nzchar(project)) {
  message("Usage: Rscript run/pub/check_table_shells.R --project <root>")
  quit(status = 2L)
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
source(file.path(eng, "R/pub_qc_table_shell.R"), local = FALSE)
res <- pub_qc_scan_table_shells(project)
cat(sprintf(
  "table_shell_gate: ok=%s n_bad=%s min_rows=%s\n",
  res$ok, res$n_bad, res$min_nonempty_rows
))
if (is.data.frame(res$hits) && nrow(res$hits)) {
  for (j in seq_len(nrow(res$hits))) {
    cat(sprintf(
      "  - %s (nonempty_rows=%s; %s)\n",
      res$hits$file[j], res$hits$nonempty_rows[j], res$hits$reason[j]
    ))
  }
}
quit(status = if (isTRUE(res$ok)) 0L else 1L)
