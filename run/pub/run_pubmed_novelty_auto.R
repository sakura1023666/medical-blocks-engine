#!/usr/bin/env Rscript
# 全流程步骤 2：结果齐后自动联网 PubMed 查新，并删除查重未过的 success/检查点。
# 用法:
#   Rscript run/pub/run_pubmed_novelty_auto.R --project /mnt/g/02block_result/<病>/<课题>
#   Rscript run/pub/run_pubmed_novelty_auto.R --project ... --dry-run
#   Rscript run/pub/run_pubmed_novelty_auto.R --project ... --search-only

args <- commandArgs(trailingOnly = TRUE)
proj <- NULL
dry <- FALSE
search_only <- FALSE
i <- 1L
while (i <= length(args)) {
  if (args[[i]] == "--project" && i < length(args)) {
    proj <- args[[i + 1L]]; i <- i + 2L
  } else if (args[[i]] == "--dry-run") {
    dry <- TRUE; i <- i + 1L
  } else if (args[[i]] == "--search-only") {
    search_only <- TRUE; i <- i + 1L
  } else if (!startsWith(args[[i]], "--") && is.null(proj)) {
    proj <- args[[i]]; i <- i + 1L
  } else {
    stop("未知参数: ", args[[i]], call. = FALSE)
  }
}
if (is.null(proj) || !nzchar(proj) || !dir.exists(proj)) {
  stop("需要已存在的 --project <课题根>", call. = FALSE)
}

root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(root)) {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    root <- normalizePath(file.path(dirname(sub("^--file=", "", f[[1L]])), "..", ".."))
  } else {
    root <- getwd()
  }
}
Sys.setenv(MEDICAL_BLOCKS_ROOT = root)
source(file.path(root, "R/batch_prune_failed.R"), local = FALSE)
source(file.path(root, "R/pubmed_novelty_prune.R"), local = FALSE)

cfg <- list(pubmed_novelty = list(enable = TRUE, auto_search = TRUE, keep_max = 0L))
csv_path <- pubmed_novelty_auto_search(proj, config = cfg)
if (is.na(csv_path) || !nzchar(csv_path) || !file.exists(csv_path)) {
  message("查新未完成：本轮不删除 success，全流程可继续。见 reports/pubmed_novelty_auto_error.txt")
  quit(save = "no", status = 0L)
}
cfg$pubmed_novelty$result_csv <- csv_path
cfg$pubmed_novelty$count_col <- "pubmed_4d"
if (isTRUE(search_only)) {
  message("search-only: ", csv_path)
  quit(save = "no", status = 0L)
}
out <- batch_prune_novelty_failed_outputs(proj, config = cfg, dry_run = dry)
message("novelty prune rows=", nrow(out), " dry_run=", dry)
quit(save = "no", status = 0L)
