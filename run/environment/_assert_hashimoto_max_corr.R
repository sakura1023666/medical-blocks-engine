# Hashimoto TEST：select_vocs 两两 |Spearman r| 必须 ≤ MAX_CORR（默认 0.7）
# 用法：Rscript _assert_hashimoto_max_corr.R [ckpt_dir] [max_corr]
# 退出：0=通过；1=超限或 VOC<3；打印 max_abs_r / 违规对
`%||%` <- function(a, b) if (is.null(a)) b else a
args <- commandArgs(trailingOnly = TRUE)
ckpt <- if (length(args) >= 1L) args[[1]] else
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
max_corr <- as.numeric(if (length(args) >= 2L) args[[2]] else Sys.getenv("HASHIMOTO_MAX_CORR", "0.7"))[1L]
if (!is.finite(max_corr)) max_corr <- 0.7

ro_path <- file.path(ckpt, "remove_outliers.rds")
if (!file.exists(ro_path)) {
  alt <- file.path(ckpt, "step14_remove_outliers.rds")
  if (file.exists(alt)) ro_path <- alt else stop("no remove_outliers in ", ckpt)
}
ro <- readRDS(ro_path)$ctx
d <- as.data.frame(ro$data$imputed %||% ro$data$cleaned)
voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
voc <- setdiff(voc, c("URXUAC", "URXUAS5"))
voc <- intersect(voc, names(d))
cat(sprintf("n=%d voc_n=%d voc=%s\n", nrow(d), length(voc), paste(voc, collapse = ",")))
if (length(voc) < 3L) {
  cat("ASSERT_FAIL max_corr: select_vocs<3\n")
  quit(status = 1)
}
X <- d[, voc, drop = FALSE]
for (j in seq_along(X)) {
  X[[j]] <- suppressWarnings(as.numeric(as.character(X[[j]])))
}
cm <- suppressWarnings(stats::cor(as.matrix(X), use = "pairwise.complete.obs", method = "spearman"))
diag(cm) <- NA_real_
mx <- max(abs(cm), na.rm = TRUE)
cat(sprintf("max_abs_spearman_r=%.4f thr=%.2f\n", mx, max_corr))
if (is.finite(mx) && mx > max_corr) {
  idx <- which(abs(cm) == mx, arr.ind = TRUE)[1, ]
  cat(sprintf(
    "ASSERT_FAIL max_corr: |r|=%.4f pair=%s|%s\n",
    mx, voc[idx[1]], voc[idx[2]]
  ))
  quit(status = 1)
}
cat("ASSERT_PASS max_corr\n")
quit(status = 0)
