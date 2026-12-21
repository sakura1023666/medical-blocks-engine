###############################################################################
#  ml_small_sample_python_cv — 小样本 Python 多模型 5×10 CV + hold-out
#
#  register_block: "ml_small_sample_python_cv"
#  典型位置: train_validation(_locked_split) 之后、performance_ml / supplementary_ml 之前
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$train / ctx$data$test
#
#  ml_small_sample_python_cv = list(
#    enable = TRUE,
#    outcome_col = "y",
#    features = NULL,               # NULL → 除 y/split/ID 外全部数值列
#    models = "TabPFN,TabPFNv2,CatBoost,AdaBoost,XGBoost,LightGBM,RF,Logistic",
#    seed = 42L,
#    cv_folds = 5L,
#    cv_repeats = 10L,
#    python_exe = NULL,             # NULL → MEDICAL_BLOCKS_PYTHON 或 python3
#    tabpfn_ckpt = NULL,
#    tabpfnv2_ckpt = NULL
#  )
#
#  实现: python/ml_small_sample_train.py（禁止课题目录再复制训练脚本）
###############################################################################

block_ml_small_sample_python_cv <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$ml_small_sample_python_cv %||% cfg$ml_small_sample %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)

  tr <- ctx$data$train
  te <- ctx$data$test
  if (is.null(tr) || is.null(te)) {
    stop("ml_small_sample_python_cv: 需要 ctx$data$train 与 test", call. = FALSE)
  }

  ycol <- as.character(bl$outcome_col %||% cfg$data$outcome_column %||% "y")[1L]
  if (!ycol %in% names(tr) && "Group" %in% names(tr)) ycol <- "Group"
  if (!ycol %in% names(tr)) stop("ml_small_sample_python_cv: 缺结局列 ", ycol, call. = FALSE)

  feats <- as.character(bl$features %||% character(0))
  if (!length(feats)) {
    skip <- unique(c(ycol, "split", "ID", "id", cfg$data$id_column %||% character(0)))
    feats <- setdiff(names(tr), skip)
    feats <- feats[vapply(tr[feats], function(z) is.numeric(z) || is.integer(z), logical(1))]
  }
  feats <- feats[feats %in% names(tr) & feats %in% names(te)]
  if (!length(feats)) stop("ml_small_sample_python_cv: 无特征列", call. = FALSE)

  .mat <- function(df, split_lab) {
    out <- df[, feats, drop = FALSE]
    out$y <- as.integer(df[[ycol]])
    out$split <- split_lab
    if ("ID" %in% names(df)) out$ID <- df$ID
    out
  }
  mx <- rbind(.mat(tr, "train"), .mat(te, "val"))

  root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (!nzchar(root)) root <- getwd()
  py <- as.character(bl$python_exe %||% Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = "python3"))[1L]
  script <- file.path(root, "python", "ml_small_sample_train.py")
  if (!file.exists(script)) stop("missing ", script, call. = FALSE)

  out_dir <- ctx$output_dir %||% "."
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  mx_path <- file.path(out_dir, "ml_matrix.csv")
  res_path <- file.path(out_dir, "ml_python_results.csv")
  utils::write.csv(mx, mx_path, row.names = FALSE)

  args <- c(
    script,
    "--matrix", mx_path,
    "--out", res_path,
    "--seed", as.character(as.integer(bl$seed %||% 42L)),
    "--cv-folds", as.character(as.integer(bl$cv_folds %||% 5L)),
    "--cv-repeats", as.character(as.integer(bl$cv_repeats %||% 10L)),
    "--models", as.character(bl$models %||%
      "TabPFN,TabPFNv2,CatBoost,AdaBoost,XGBoost,LightGBM,RF,Logistic")[1L]
  )
  if (!is.null(bl$tabpfn_ckpt) && nzchar(as.character(bl$tabpfn_ckpt)[1L])) {
    args <- c(args, "--tabpfn-ckpt", as.character(bl$tabpfn_ckpt)[1L])
  }
  if (!is.null(bl$tabpfnv2_ckpt) && nzchar(as.character(bl$tabpfnv2_ckpt)[1L])) {
    args <- c(args, "--tabpfnv2-ckpt", as.character(bl$tabpfnv2_ckpt)[1L])
  }
  status <- system2(py, args)
  if (!identical(as.integer(status), 0L)) {
    stop("ml_small_sample_python_cv: python train failed", call. = FALSE)
  }
  ctx$results$ml_small_sample_python_cv <- list(
    matrix = mx_path, results = res_path, features = feats, outcome_col = ycol
  )
  cli::cli_alert_success("ml_small_sample_python_cv: wrote {res_path}")
  ctx
}

register_block(
  "ml_small_sample_python_cv",
  block_ml_small_sample_python_cv,
  "小样本 Python 多模型重复分层 CV + hold-out"
)
