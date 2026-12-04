#!/usr/bin/env Rscript
# 薄 CLI：从 PAMM gam pack 重导 Fig5/6（不重拟合）
# 方法在 Blocks/26_trajectory/30block_trajectory_pamm.R → trajectory_pamm_redraw_fcimb_panels()
#
#   Rscript run/trajectory_prognosis/redraw_trajectory_pamm_fcimb_panels.R \
#     --proj /mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177 \
#     --index WPR

suppressPackageStartupMessages({ options(warn = 1) })
.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)
source("R/utils.R")
source("Blocks/26_trajectory/30block_trajectory_pamm.R")

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}

ix <- .get("--index", "WPR")
proj <- .get("--proj", "")
if (!nzchar(proj)) stop("请传 --proj <课题根>", call. = FALSE)
if (!dir.exists(proj) && grepl("^[Gg]:/", proj)) {
  alt <- sub("^[Gg]:", "/mnt/g", proj)
  if (dir.exists(alt)) proj <- alt
}
ylab <- .get("--ylab", "HR for 28-day mortality")
lm_raw <- .get("--landmarks", "2,5,12")
landmarks <- as.numeric(strsplit(lm_raw, "[,;\\s]+")[[1]])

ix_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
if (!dir.exists(ix_root)) {
  alt <- file.path(proj, "by_index", ix)
  if (dir.exists(alt)) ix_root <- alt else stop("缺指标根: ", ix_root, call. = FALSE)
}

outs <- trajectory_pamm_redraw_fcimb_panels(
  ix_root = ix_root,
  index = ix,
  hr_ylab = ylab,
  landmarks = landmarks,
  sync_summary = TRUE
)

for (p in outs) {
  txt <- tryCatch(
    system2("pdftotext", c("-layout", p, "-"), stdout = TRUE, stderr = FALSE),
    error = function(e) character(0)
  )
  bad <- any(grepl("in-hospital", txt, ignore.case = TRUE))
  good <- any(grepl("28-day mortality", txt, ignore.case = TRUE))
  if (bad || !good) stop("轴标校验失败: ", p, call. = FALSE)
  cli::cli_alert_success("校验 OK: {basename(p)}")
}
