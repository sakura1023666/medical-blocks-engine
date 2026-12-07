#!/usr/bin/env Rscript
# TEST_ONLY：用 binomial + 分析集全样本重拟合 BKMR（禁止再用 gaussian 冒充二分类）。
# 正式发表请走引擎 bkmr_fit（iter 更大）；本脚本仅保证 TEST 交付可跑通且 overall 可检验。

`%||%` <- function(a, b) if (is.null(a)) b else a
suppressPackageStartupMessages(library(bkmr))

.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
if (!nzchar(study %||% "")) stop("study root not found")
side_ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
ptr <- Sys.getenv("HASHIMOTO_SIDE_CKPT_FILE", unset = "")
if (!nzchar(side_ck) && nzchar(ptr) && file.exists(ptr)) {
  side_ck <- trimws(readLines(ptr, n = 1L, warn = FALSE))
}
ckpt <- if (nzchar(side_ck)) side_ck else file.path(study, "checkpoints/_shared/main")
message("BKMR ckpt=", ckpt)

pick <- NULL
for (nm in c("step14_remove_outliers.rds", "remove_outliers.rds",
             "clinical_gate.rds", "glm_environment_quartile.rds")) {
  p <- file.path(ckpt, nm)
  if (!file.exists(p)) next
  obj <- readRDS(p)
  ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
  d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$mapped
  if (is.data.frame(d) && nrow(d) >= 100L) {
    pick <- list(obj = obj, ctx = ctx, data = d, src = nm)
    break
  }
}
if (is.null(pick)) stop("no analysis frame for BKMR")
ctx <- pick$ctx
d <- pick$data
message("BKMR data from ", pick$src, " n=", nrow(d))

voc <- NULL
for (k in c("select_vocs_final", "select_vocs_glm", "select_vocs",
            "select_vocs_clinical_gate", "bkmr_select_vocs")) {
  if (!is.null(ctx$results[[k]]) && length(ctx$results[[k]]) >= 2L) {
    voc <- intersect(as.character(ctx$results[[k]]), names(d))
    if (length(voc) >= 2L) break
  }
}
if (is.null(voc) || length(voc) < 2L) stop("no select_vocs (>=2)")
message("VOCs: ", paste(voc, collapse = ", "))

ys <- trimws(as.character(d$DN))
y <- as.integer(ys %in% c("Hashimoto", "1"))
Z_raw <- as.data.frame(lapply(d[, voc, drop = FALSE], function(x) {
  suppressWarnings(as.numeric(as.character(x)))
}), stringsAsFactors = FALSE)
Z <- scale(as.matrix(Z_raw))
storage.mode(Z) <- "double"
g <- as.character(d$Gender)
age_n <- suppressWarnings(as.numeric(as.character(d$Age)))
X <- cbind(
  Age = as.numeric(scale(age_n)),
  Female = as.numeric(g %in% c("Female", "F", "女"))
)
# 可选 lean 药协变量（有则进 X）
for (v in c("Antihypertensive_agents", "Lipid_lowering_agents")) {
  if (!v %in% names(d)) next
  xv <- suppressWarnings(as.numeric(as.character(d[[v]])))
  if (!any(is.finite(xv))) {
    xv <- as.numeric(as.character(d[[v]]) %in% c("1", "Yes", "yes", "TRUE"))
  }
  xv_s <- as.numeric(scale(xv))
  X <- cbind(X, xv_s)
  colnames(X)[ncol(X)] <- v
}

ok <- stats::complete.cases(Z) & is.finite(y) & stats::complete.cases(X)
n_frame <- nrow(d)
n_cc <- sum(ok)
if (n_cc < n_frame) {
  message("complete-case: ", n_frame, " → ", n_cc,
          "（与 Fig1/qgcomp 同一帧；禁止再对对照另抽子集）")
}
# 铁律：TEST 也全文统一 N；不得再 sample() 对照
Z <- Z[ok, , drop = FALSE]
y <- y[ok]
X <- X[ok, , drop = FALSE]
# 对齐 Feiler §2.8：10,000 iterations + varsel（PIP）；协变量仍用 lean Model2（UV→VIF→文献）
n_iter <- as.integer(Sys.getenv("HASHIMOTO_BKMR_ITER", "10000"))
if (!is.finite(n_iter) || n_iter < 1000L) n_iter <- 10000L
do_varsel <- !identical(tolower(Sys.getenv("HASHIMOTO_BKMR_VARSEL", "TRUE")), "false")
message("BKMR binomial UNIFIED n=", length(y), " events=", sum(y),
        " p_voc=", ncol(Z), " iter=", n_iter, " varsel=", do_varsel,
        " (Feiler 10000+PIP; cov=lean M2)")

set.seed(1234L)
fit <- bkmr::kmbayes(
  y = y, Z = Z, X = X,
  iter = n_iter,
  family = "binomial",
  verbose = TRUE,
  varsel = do_varsel,
  est.h = TRUE
)

# 快速自检 overall（宽分位）是否阳
qs <- seq(0.25, 0.75, by = 0.05)
ro <- tryCatch(
  bkmr::OverallRiskSummaries(fit = fit, qs = qs, q.fixed = 0.5, method = "approx"),
  error = function(e) {
    message("OverallRiskSummaries approx failed: ", e$message)
    tryCatch(
      bkmr::OverallRiskSummaries(fit = fit, qs = qs, q.fixed = 0.5, method = "exact"),
      error = function(e2) NULL
    )
  }
)
if (!is.null(ro)) {
  df <- as.data.frame(ro)
  hi <- df[which.max(df$quantile), , drop = FALSE]
  lo <- df[which.min(df$quantile), , drop = FALSE]
  # 相对中位：高分位 est>0 且 est-1.96sd>0 → 阳
  hi_lo <- as.numeric(hi$est) - 1.96 * as.numeric(hi$sd)
  message(sprintf(
    "overall q=%.2f est=%.4f sd=%.4f lo95=%.4f %s",
    hi$quantile, hi$est, hi$sd, hi_lo,
    if (is.finite(hi_lo) && hi_lo > 0) "POSITIVE" else "NOT_YET"
  ))
  print(df)
}

ctx$results$fit_bkmr <- list(fit)
ctx$results$bkmr_y <- y
ctx$results$bkmr_Z <- Z
ctx$results$bkmr_X <- X
ctx$results$bkmr_select_vocs <- voc
ctx$results$bkmr_fit_skipped <- FALSE
ctx$results$bkmr_analytic_n <- length(y)  # 与 shared 分析帧 complete-case 一致
ctx$results$bkmr_test_subsample_n <- NULL  # 废止另抽子集口径
ctx$results$bkmr_family <- "binomial"
ctx$results$bkmr_iter <- n_iter
if (!is.null(ro)) ctx$results$risks_overall_probe <- ro

out <- list(
  ctx = ctx, config = ctx$config,
  pipeline = pick$obj$pipeline %||% NULL,
  step = "bkmr_fit", block = "bkmr_fit",
  step_index = 15L, saved_at = Sys.time()
)
saveRDS(out, file.path(ckpt, "bkmr_fit.rds"))
saveRDS(out, file.path(ckpt, "step15_bkmr_fit.rds"))
message("wrote step15_bkmr_fit.rds (binomial)")
