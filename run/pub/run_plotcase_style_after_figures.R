#!/usr/bin/env Rscript
# 项目出图后：PlotCase 随机锁定同类图配色，并按锁定重跑图块。
#   Rscript run/pub/run_plotcase_style_after_figures.R --project <课题根>
#   --force  重新随机
#   --pick-only  只锁定，不重跑图块

args <- commandArgs(trailingOnly = TRUE)
opt <- list(project = NULL, force = FALSE, redraw = TRUE)
i <- 1L
while (i <= length(args)) {
  a <- args[[i]]
  if (a == "--project" && i < length(args)) {
    opt$project <- args[[i + 1L]]; i <- i + 2L
  } else if (a == "--force") {
    opt$force <- TRUE; i <- i + 1L
  } else if (a == "--pick-only") {
    opt$redraw <- FALSE; i <- i + 1L
  } else {
    stop("未知参数: ", a, call. = FALSE)
  }
}
if (is.null(opt$project) || !nzchar(opt$project)) {
  stop("--project 必填", call. = FALSE)
}

eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(eng)) {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    eng <- normalizePath(file.path(dirname(sub("^--file=", "", f[[1L]])), "..", ".."), winslash = "/")
  } else {
    eng <- getwd()
  }
}
source(file.path(eng, "R", "plotcase_style.R"), local = FALSE)
res <- plotcase_style_after_figures(opt$project, force = opt$force, redraw = opt$redraw)
if (isTRUE(res$ok)) {
  message("PlotCase style lock: ", file.path(opt$project, "reports", "plotcase_style_lock.json"))
  if (length(res$redrew)) message("Redrew indices: ", paste(res$redrew, collapse = ", "))
} else {
  message("PlotCase style skipped: ", res$reason %||% "unknown")
}
