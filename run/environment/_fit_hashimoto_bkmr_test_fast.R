#!/usr/bin/env Rscript
# TEST_ONLY: tiny subsample BKMR so Feiler Fig4/S11–S17 can finish
`%||%` <- function(a, b) if (is.null(a)) b else a
suppressPackageStartupMessages(library(bkmr))
study <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
ckpt <- file.path(study, "checkpoints/_shared/main")
obj <- readRDS(file.path(ckpt, "step14_remove_outliers.rds"))
ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
d <- ctx$data$imputed %||% ctx$data$mapped
voc <- intersect(as.character(ctx$results$select_vocs %||% character(0)), names(d))
if (!length(voc)) stop("no select_vocs")
ys <- trimws(as.character(d$DN))
d$.y <- as.integer(ys %in% c("Hashimoto", "1"))
set.seed(20261202)
# keep all cases + sample controls → ~400
cases <- which(d$.y == 1L)
ctrls <- which(d$.y == 0L)
keep <- c(cases, sample(ctrls, min(length(ctrls), max(50L, 400L - length(cases)))))
d <- d[keep, , drop = FALSE]
Z <- scale(as.matrix(d[, voc, drop = FALSE]))
g <- as.character(d$Gender)
X <- cbind(Age = as.numeric(scale(as.numeric(d$Age))),
           Female = as.numeric(g %in% c("Female", "F", "女")))
y <- d$.y
ok <- stats::complete.cases(Z) & is.finite(y) & stats::complete.cases(X)
Z <- Z[ok, , drop = FALSE]; y <- y[ok]; X <- X[ok, , drop = FALSE]
n_iter <- if (length(voc) >= 5L) 120L else 80L
message("TEST BKMR n=", length(y), " events=", sum(y), " voc=", paste(voc, collapse=","), " iter=", n_iter)
set.seed(1234)
fit <- bkmr::kmbayes(y = y, Z = Z, X = X, iter = n_iter, family = "gaussian",
                     verbose = TRUE, varsel = FALSE, est.h = TRUE)
ctx$results$fit_bkmr <- list(fit)
ctx$results$bkmr_y <- y
ctx$results$bkmr_Z <- Z
ctx$results$bkmr_X <- X
ctx$results$bkmr_select_vocs <- voc
ctx$results$bkmr_fit_skipped <- FALSE
ctx$results$bkmr_test_subsample_n <- length(y)
out <- list(ctx = ctx, config = ctx$config, pipeline = obj$pipeline %||% NULL,
            step = "bkmr_fit", block = "bkmr_fit", step_index = 15L, saved_at = Sys.time())
saveRDS(out, file.path(ckpt, "bkmr_fit.rds"))
saveRDS(out, file.path(ckpt, "step15_bkmr_fit.rds"))
message("wrote step15_bkmr_fit.rds")
