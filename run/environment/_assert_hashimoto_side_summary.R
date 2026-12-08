#!/usr/bin/env Rscript
`%||%` <- function(a, b) if (is.null(a)) b else a
ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
if (!nzchar(ck) || !nzchar(rs)) stop("HASHIMOTO_SIDE_CKPT and HASHIMOTO_SIDE_RS required")
d <- readRDS(file.path(ck, "remove_outliers.rds"))$ctx
dat <- d$data$imputed %||% d$data$cleaned
n <- nrow(dat)
qg <- readRDS(file.path(ck, "qgcomp_boot_feiler_fig2.rds"))
psi <- as.numeric(qg$fit$psi)[1]
ci <- as.numeric(qg$fit$ci)
ba <- readRDS(file.path(ck, "bkmr_analysis.rds"))$ctx
hi <- as.data.frame(ba$results$risks_overall)
hi <- hi[which.max(hi$quantile), , drop = FALSE]
lo95 <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
pdfs <- list.files(file.path(rs, "Figures/pdf"), pattern = "\\.pdf$")
tabs <- list.files(file.path(rs, "Tables"), pattern = "\\.xlsx$")
n_bkmr <- length(ba$results$bkmr_y %||% integer())
cat(sprintf("n=%d n_qg=%s n_bkmr=%d\n", n, as.character(qg$n), n_bkmr))
cat(sprintf("qgcomp psi=%.4f CI=[%.4f,%.4f]\n", psi, ci[1], ci[2]))
cat(sprintf("BKMR est=%.4f lo95=%.4f\n", hi$est, lo95))
cat(sprintf("pdf=%d xlsx=%d\n", length(pdfs), length(tabs)))
cat("Results_Summary=", rs, "\n")
ok <- isTRUE(n == qg$n) && isTRUE(n == n_bkmr) &&
  is.finite(psi) && psi > 0 && is.finite(ci[1]) && ci[1] > 0 &&
  is.finite(lo95) && lo95 > 0 && length(pdfs) >= 3L && length(tabs) >= 3L
cat(if (isTRUE(ok)) "ASSERT_PASS\n" else "ASSERT_FAIL\n")
quit(status = if (isTRUE(ok)) 0L else 1L)
