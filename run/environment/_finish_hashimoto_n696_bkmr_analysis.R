#!/usr/bin/env Rscript
# n=696 side-path：对已写入的 bkmr_fit 跑 analysis，不碰主检查点。
`%||%` <- function(a, b) if (is.null(a)) b else a
ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
if (!nzchar(ck)) stop("HASHIMOTO_SIDE_CKPT required")
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "E:/01block/01Block-new-Final")
source(file.path(root, "R/utils.R"))
source(file.path(root, "Blocks/35_environment/bkmr/02block_bkmr_analysis.R"))
obj <- readRDS(file.path(ck, "bkmr_fit.rds"))
ctx <- obj$ctx
side_out <- file.path(dirname(ck), "bkmr_work")
ctx$output_dir <- side_out
ctx$output_dir_tables <- file.path(side_out, "Tables")
dir.create(ctx$output_dir_tables, recursive = TRUE, showWarnings = FALSE)
ctx <- block_bkmr_analysis(ctx)
out <- obj
out$ctx <- ctx
out$step <- "bkmr_analysis"
out$block <- "bkmr_analysis"
saveRDS(out, file.path(ck, "bkmr_analysis.rds"))
saveRDS(out, file.path(ck, "step16_bkmr_analysis.rds"))
ro <- ctx$results$risks_overall
if (is.null(ro)) quit(status = 2L)
df <- as.data.frame(ro)
hi <- df[which.max(df$quantile), , drop = FALSE]
lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
pos <- is.finite(lo95) && lo95 > 0 && as.numeric(hi$est) > 0
cat(sprintf("BKMR q=%.2f est=%.4f lo95=%.4f POS=%s\n", hi$quantile, hi$est, lo95, pos))
quit(status = if (isTRUE(pos)) 0L else 1L)
