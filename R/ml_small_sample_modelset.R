###############################################################################
#  ml_small_sample_modelset.R — 发表模型集 / 主模型 / 概率表过滤
#
#  主模型 = 保留模型中 hold-out AUC 最高者（config$ml_small_sample$primary_model 可预指定）。
#  SHAP 必须解释该主模型。禁止课题目录再写 drop-RF 一类一次性脚本。
###############################################################################

ml_small_sample_published_models <- function(cfg = list()) {
  if (exists("ml_small_sample_model_order", mode = "function")) {
    return(ml_small_sample_model_order(cfg))
  }
  ms <- cfg$ml_small_sample %||% list()
  ord <- ms$model_order
  if (!is.null(ord) && length(ord)) as.character(ord) else {
    c("TabPFN", "CatBoost", "AdaBoost", "XGBoost", "LightGBM", "Logistic")
  }
}

ml_small_sample_primary_model <- function(cfg = list(), probs = NULL) {
  ms <- cfg$ml_small_sample %||% list()
  pinned <- ms$primary_model
  if (!is.null(pinned) && nzchar(as.character(pinned)[1L])) {
    return(as.character(pinned)[1L])
  }
  models <- ml_small_sample_published_models(cfg)
  if (is.null(probs) || !nrow(probs)) return(models[[1L]])
  va <- probs[probs$split == "val" & probs$model %in% models, , drop = FALSE]
  if (!nrow(va)) return(models[[1L]])
  aucs <- vapply(models, function(m) {
    s <- va[va$model == m, , drop = FALSE]
    if (nrow(s) < 4L || length(unique(s$y)) < 2L) return(NA_real_)
    as.numeric(pROC::auc(pROC::roc(s$y, s$p, quiet = TRUE, direction = "<")))
  }, numeric(1))
  models[[which.max(replace(aucs, !is.finite(aucs), -Inf))]]
}

#' 把 ml_python_results.csv 收到发表模型集；首次备份为 *_full.csv
ml_small_sample_filter_probs_csv <- function(out_dir, cfg = list()) {
  src <- file.path(out_dir, "ml_python_results.csv")
  if (!file.exists(src)) stop("missing ", src, call. = FALSE)
  bak <- file.path(out_dir, "ml_python_results_full.csv")
  if (!file.exists(bak)) {
    alt <- file.path(out_dir, "ml_python_results_all8_backup.csv")
    file.copy(if (file.exists(alt)) alt else src, bak)
  }
  df <- utils::read.csv(if (file.exists(bak)) bak else src, stringsAsFactors = FALSE)
  models <- ml_small_sample_published_models(cfg)
  keep <- df[df$model %in% models, , drop = FALSE]
  utils::write.csv(keep, src, row.names = FALSE)
  invisible(keep)
}
