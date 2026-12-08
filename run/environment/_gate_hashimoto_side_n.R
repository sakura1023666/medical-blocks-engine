# SIDE 检查点 N/VOC 门控
# HASHIMOTO_SIDE_CKPT 或 HASHIMOTO_SIDE_CKPT_FILE（一行路径，避开撇号进 -e）
# HASHIMOTO_MIN_N 默认 1000
`%||%` <- function(a, b) if (is.null(a)) b else a
ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
ptr <- Sys.getenv("HASHIMOTO_SIDE_CKPT_FILE", unset = "")
if (!nzchar(ck) && nzchar(ptr) && file.exists(ptr)) {
  ck <- trimws(readLines(ptr, n = 1L, warn = FALSE))
}
# 兼容：课题 reports 下默认指针（Windows R 常吃不到 WSL export）
if (!nzchar(ck)) {
  for (p in c(
    "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/reports/_side_ckpt_ptr_laneB.txt",
    "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/reports/_side_ckpt_ptr_laneB.txt"
  )) {
    if (file.exists(p)) {
      ck <- trimws(readLines(p, n = 1L, warn = FALSE))
      if (nzchar(ck)) break
    }
  }
}
if (!nzchar(ck)) stop("HASHIMOTO_SIDE_CKPT required")
min_n <- as.integer(Sys.getenv("HASHIMOTO_MIN_N", "1000"))
if (!is.finite(min_n) || min_n < 1L) min_n <- 1000L
ro <- readRDS(file.path(ck, "remove_outliers.rds"))$ctx
d <- ro$data$imputed %||% ro$data$cleaned
voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
bad <- intersect(voc, c("URXUAC", "URXUAS5"))
n <- nrow(d)
cat("n=", n, " events=", sum(trimws(as.character(d$DN)) %in% c("Hashimoto", "1")),
    " voc=", paste(voc, collapse = ","), "\n", sep = "")
if (length(bad)) stop("banned arsenic still in select: ", paste(bad, collapse = ","))
if (length(voc) < 3L) quit(status = 2)
ok <- is.finite(n) && n >= min_n && length(voc) >= 3L
quit(status = if (ok) 0 else 1)
