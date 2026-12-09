`%||%` <- function(a, b) if (is.null(a)) b else a
study <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
ck <- file.path(study, "checkpoints/_shared/main")
ba_path <- file.path(ck, "bkmr_analysis.rds")
ro_path <- file.path(ck, "remove_outliers.rds")
cat("bkmr_analysis exists=", file.exists(ba_path), "\n")
cat("remove_outliers exists=", file.exists(ro_path), "\n")
if (file.exists(ro_path)) {
  ro0 <- readRDS(ro_path)$ctx
  n <- nrow(as.data.frame(ro0$data$imputed %||% ro0$data$cleaned))
  voc <- unique(as.character(ro0$results$select_vocs %||% character(0)))
  cat("current shared n=", n, " voc=", paste(voc, collapse = ","), "\n")
}
if (!file.exists(ba_path)) stop("no bkmr_analysis")
ctx <- readRDS(ba_path)$ctx
ro <- ctx$results$risks_overall
df <- as.data.frame(ro)
df <- df[order(df$quantile), , drop = FALSE]
df$lo95 <- as.numeric(df$est) - 1.96 * as.numeric(df$sd)
df$hi95 <- as.numeric(df$est) + 1.96 * as.numeric(df$sd)
n_bkmr <- length(ctx$results$bkmr_y %||% integer())
voc <- ctx$results$bkmr_select_vocs %||% ctx$results$select_vocs
cat("n_bkmr=", n_bkmr, "\n")
cat("voc=", paste(voc, collapse = ","), "\n")
print(df[, c("quantile", "est", "sd", "lo95", "hi95")], digits = 4)
rho <- suppressWarnings(stats::cor(df$quantile, df$est, method = "spearman"))
hi <- df[which.max(df$quantile), , drop = FALSE]
lo <- df[which.min(df$quantile), , drop = FALSE]
cat(sprintf(
  "\nspearman(q,est)=%.3f | q_lo est=%.4f | q_hi est=%.4f lo95=%.4f | hiPOS=%s\n",
  rho, lo$est, hi$est, hi$lo95, isTRUE(hi$lo95 > 0)
))

# PIP
pip <- ctx$results$bkmr_pip
if (is.null(pip)) pip <- ctx$results$PIP
if (!is.null(pip)) {
  cat("\nPIP:\n")
  if (is.data.frame(pip)) print(pip) else print(pip)
}

outdir <- "/tmp/hashimoto_a_bkmr_preview"
dir.create(outdir, showWarnings = FALSE, recursive = TRUE)
png(file.path(outdir, "bkmr_overall_laneA.png"), width = 1000, height = 650, res = 130)
par(mar = c(5, 5, 4.5, 2))
ylim <- range(c(df$lo95, df$hi95, 0), na.rm = TRUE)
plot(
  df$quantile, df$est, type = "n", ylim = ylim,
  xlab = "Quantile", ylab = "Overall risk estimate",
  main = paste0(
    "Lane A BKMR overall (current shared fit)\n",
    "n=", n_bkmr, "; VOC=", paste(voc, collapse = ", ")
  )
)
abline(h = 0, lty = 2, col = "gray50")
arrows(df$quantile, df$lo95, df$quantile, df$hi95,
       length = 0.06, angle = 90, code = 3, lwd = 2, col = "#2171b5")
lines(df$quantile, df$est, lwd = 2.2, col = "#2171b5")
points(df$quantile, df$est, pch = 19, cex = 1.4, col = "#2171b5")
dev.off()
cat("PNG=", file.path(outdir, "bkmr_overall_laneA.png"), "\n")

# also dump csv
utils::write.csv(df, file.path(outdir, "risks_overall.csv"), row.names = FALSE)
