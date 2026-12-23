###############################################################################
#  train_validation_locked_split — 按锁定 ID 表划分 train/test（禁止重新抽样）
#
#  register_block: "train_validation_locked_split"
#  典型位置: imputation 之后、ml_* 之前；复现已发表 7:3 成员时用本块，勿再跑随机 train_validation
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_data = ctx$data$imputed %||% ctx$data$cleaned
#
#  train_validation_locked_split = list(
#    enable = TRUE,
#    id_column = "ID",
#    split_csv = NULL,              # 含 id_column + split 列；NULL → force_*_ids
#    split_col = "split",
#    train_labels = c("training", "train"),
#    test_labels  = c("validation", "val", "test"),
#    force_train_ids = NULL,
#    force_test_ids  = NULL
#  )
###############################################################################

block_train_validation_locked_split <- function(ctx, ...) {
  cfg <- ctx$config
  bl <- cfg$train_validation_locked_split %||% list()
  if (isFALSE(bl$enable %||% TRUE)) return(ctx)

  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data) || !is.data.frame(data)) {
    stop("train_validation_locked_split: 无 imputed/cleaned", call. = FALSE)
  }
  id_col <- as.character(bl$id_column %||% cfg$data$id_column %||% "ID")[1L]
  if (!id_col %in% names(data)) {
    stop("train_validation_locked_split: 缺 ID 列 ", id_col, call. = FALSE)
  }

  train_ids <- bl$force_train_ids
  test_ids <- bl$force_test_ids
  csv <- as.character(bl$split_csv %||% "")[1L]
  if (nzchar(csv)) {
    if (!file.exists(csv)) stop("train_validation_locked_split: 找不到 ", csv, call. = FALSE)
    sp <- utils::read.csv(csv, stringsAsFactors = FALSE, check.names = FALSE)
    scol <- as.character(bl$split_col %||% "split")[1L]
    if (!id_col %in% names(sp) || !scol %in% names(sp)) {
      stop("train_validation_locked_split: CSV 需含 ", id_col, " 与 ", scol, call. = FALSE)
    }
    tr_lab <- tolower(as.character(bl$train_labels %||% c("training", "train")))
    te_lab <- tolower(as.character(bl$test_labels %||% c("validation", "val", "test")))
    lab <- tolower(as.character(sp[[scol]]))
    train_ids <- sp[[id_col]][lab %in% tr_lab]
    test_ids <- sp[[id_col]][lab %in% te_lab]
  }
  if (is.null(train_ids) || is.null(test_ids) || !length(train_ids) || !length(test_ids)) {
    stop("train_validation_locked_split: 需要 split_csv 或 force_train_ids + force_test_ids", call. = FALSE)
  }

  idv <- data[[id_col]]
  in_tr <- idv %in% train_ids
  in_te <- idv %in% test_ids
  if (any(in_tr & in_te)) {
    stop("train_validation_locked_split: train/test ID 有交集", call. = FALSE)
  }
  miss <- !(in_tr | in_te)
  if (any(miss)) {
    stop("train_validation_locked_split: ", sum(miss), " 行 ID 不在锁定划分中", call. = FALSE)
  }

  ctx$data$train <- data[in_tr, , drop = FALSE]
  ctx$data$test <- data[in_te, , drop = FALSE]
  data$split <- ifelse(in_tr, "training", "validation")
  if (!is.null(ctx$data$imputed)) ctx$data$imputed <- data
  if (!is.null(ctx$data$cleaned) && nrow(ctx$data$cleaned) == nrow(data)) {
    ctx$data$cleaned$split <- data$split
  }
  ctx$results$train_validation_locked_split <- list(
    n_train = sum(in_tr), n_test = sum(in_te), id_column = id_col
  )
  cli::cli_alert_success(
    "train_validation_locked_split: train={sum(in_tr)} test={sum(in_te)}"
  )
  ctx
}

register_block(
  "train_validation_locked_split",
  block_train_validation_locked_split,
  "按锁定 ID 表划分训练/验证集"
)
