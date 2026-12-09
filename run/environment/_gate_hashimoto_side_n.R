# SIDE 检查点 N/VOC/max|r| 门控
# HASHIMOTO_SIDE_CKPT 或 HASHIMOTO_SIDE_CKPT_FILE
# HASHIMOTO_MIN_N 默认 1000；HASHIMOTO_MAX_CORR 默认 0.7
`%||%` <- function(a, b) if (is.null(a)) b else a
ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
ptr <- Sys.getenv("HASHIMOTO_SIDE_CKPT_FILE", unset = "")
if (!nzchar(ck) && nzchar(ptr) && file.exists(ptr)) {
  ck <- trimws(readLines(ptr, n = 1L, warn = FALSE))
}
if (!nzchar(ck)) {
  for (p in c(
    Sys.getenv("HASHIMOTO_SIDE_PTR", unset = ""),
    "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/reports/_side_ckpt_ptr_laneB.txt",
    "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/reports/_side_ckpt_ptr_laneB.txt"
  )) {
    if (!nzchar(p) || !file.exists(p)) next
    ck <- trimws(readLines(p, n = 1L, warn = FALSE))
    if (nzchar(ck)) break
  }
}
if (!nzchar(ck)) stop("HASHIMOTO_SIDE_CKPT required")
min_n <- as.integer(Sys.getenv("HASHIMOTO_MIN_N", "1000"))
if (!is.finite(min_n) || min_n < 1L) min_n <- 1000L
thr <- as.numeric(Sys.getenv("HASHIMOTO_MAX_CORR", "0.7"))
if (!is.finite(thr)) thr <- 0.7

ro <- readRDS(file.path(ck, "remove_outliers.rds"))$ctx
d <- as.data.frame(ro$data$imputed %||% ro$data$cleaned)
voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
voc <- setdiff(voc, c("URXUAC", "URXUAS5"))
bad <- intersect(
  unique(as.character(ro$results$select_vocs %||% character(0))),
  c("URXUAC", "URXUAS5")
)
n <- nrow(d)
cat("n=", n, " events=", sum(trimws(as.character(d$DN)) %in% c("Hashimoto", "1")),
    " voc=", paste(voc, collapse = ","), "\n", sep = "")
if (length(bad)) stop("banned arsenic still in select: ", paste(bad, collapse = ","))
if (length(voc) < 3L) quit(status = 2)

X <- d[, intersect(voc, names(d)), drop = FALSE]
for (j in seq_along(X)) X[[j]] <- suppressWarnings(as.numeric(as.character(X[[j]])))
cm <- suppressWarnings(stats::cor(as.matrix(X), use = "pairwise.complete.obs", method = "spearman"))
diag(cm) <- NA_real_
mx <- max(abs(cm), na.rm = TRUE)
cat(sprintf("max_abs_spearman_r=%.4f thr=%.2f\n", mx, thr))
if (!is.finite(mx) || mx > thr) quit(status = 3)

ok <- is.finite(n) && n >= min_n && length(voc) >= 3L
quit(status = if (ok) 0 else 1)
