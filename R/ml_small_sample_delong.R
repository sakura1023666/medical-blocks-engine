###############################################################################
#  ml_small_sample_delong.R — 小样本 ML DeLong 表（pROC::roc.test）
#
#  禁止用 bootstrap ΔAUC 的经验 P 冒充 DeLong。
###############################################################################

ml_small_sample_fmt_p <- function(p) {
  if (exists("pub_format_p", mode = "function")) return(pub_format_p(p))
  if (!is.finite(p)) return("\u2014")
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  sprintf("%.3f", p)
}

ml_small_sample_delong_grid <- function(y, preds_named) {
  models <- names(preds_named)
  k <- length(models)
  y <- as.integer(y)
  aucs <- vapply(models, function(m) {
    as.numeric(pROC::auc(pROC::roc(y, preds_named[[m]], quiet = TRUE, direction = "<")))
  }, numeric(1))
  mat <- matrix("", nrow = k, ncol = k, dimnames = list(models, models))
  for (i in seq_len(k)) mat[i, i] <- sprintf("%.3f", aucs[[i]])
  if (k >= 2L) {
    for (i in seq_len(k - 1L)) {
      for (j in (i + 1L):k) {
        r1 <- pROC::roc(y, preds_named[[models[[i]]]], quiet = TRUE, direction = "<")
        r2 <- pROC::roc(y, preds_named[[models[[j]]]], quiet = TRUE, direction = "<")
        rt <- tryCatch(pROC::roc.test(r1, r2, method = "delong"), error = function(e) NULL)
        cell <- if (is.null(rt)) "\u2014" else ml_small_sample_fmt_p(rt$p.value)
        mat[i, j] <- cell
        mat[j, i] <- cell
      }
    }
  }
  df <- as.data.frame(mat, stringsAsFactors = FALSE, check.names = FALSE)
  df <- cbind(Model = models, df, stringsAsFactors = FALSE)
  rownames(df) <- NULL
  df
}

ml_small_sample_preds_from_csv <- function(csv, models, split) {
  df <- utils::read.csv(csv, stringsAsFactors = FALSE)
  df <- df[df$model %in% models & df$split == split, , drop = FALSE]
  y <- NULL
  preds <- list()
  for (m in models) {
    s <- df[df$model == m, , drop = FALSE]
    s <- s[order(s$idx), , drop = FALSE]
    if (is.null(y)) y <- as.integer(s$y)
    preds[[m]] <- as.numeric(s$p)
  }
  list(y = y, preds = preds)
}

ml_small_sample_write_delong_xlsx <- function(csv, models, split, filepath, title, note) {
  got <- ml_small_sample_preds_from_csv(csv, models, split)
  tab <- ml_small_sample_delong_grid(got$y, got$preds)
  fn <- c(
    paste0("Diagonal: AUC. Off-diagonal: DeLong P (pROC::roc.test, method = delong). ", note),
    "Published model set only."
  )
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = filepath, title = title, df_body = tab, footnotes = fn
    )
  } else {
    openxlsx::write.xlsx(tab, filepath, overwrite = TRUE)
  }
  invisible(tab)
}
