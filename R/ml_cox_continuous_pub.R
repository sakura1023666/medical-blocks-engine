###############################################################################
#  ml_cox_continuous_pub.R — ML 连续特征 Cox 表交付选型（防新旧表混用）
#
#  踩坑（CRC OS ML 2026-12）：
#    remirror 用 pattern "Table [2346]. Cox regression for ML continuous…"
#    + file.mtime 最大 → 把同目录较新的「旧轮 Table 2」（Age/NLR 复活、切点回退）
#    当成 36 月 S11，而正确的是同 step 的 Table 3（终选特征段完整）。
#
#  规则：
#    1) 优先 ctx$results$cox_ml_continuous_batch_path（block 落盘戳）
#    2) 多候选时按「段标题 ∩ 终选连续特征」得分，禁止只比 mtime
#    3) 命中后可 assert 分位块完整（调 pub_xlsx_assert_cox_quartile_sections）
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

#' 从 xlsx 第一列抽取特征段标题（非 Q/脚注/表头）
ml_cox_continuous_table_section_headers <- function(path, sheet = 1L) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    return(character(0))
  }
  d <- tryCatch(
    openxlsx::read.xlsx(path, sheet = sheet, colNames = FALSE),
    error = function(e) NULL
  )
  if (is.null(d) || !nrow(d)) return(character(0))
  c1 <- as.character(d[[1L]])
  keep <- !is.na(c1) & nzchar(trimws(c1))
  c1 <- c1[keep]
  ## 段标题：下一行常为 "<name> continuous" 或 本行即特征名且后面有 groups
  out <- character(0)
  for (i in seq_along(c1)) {
    v <- trimws(c1[[i]])
    if (grepl(" continuous$", v)) {
      out <- c(out, sub(" continuous$", "", v))
      next
    }
    if (grepl(" groups$", v)) {
      out <- c(out, sub(" groups$", "", v))
    }
  }
  unique(out[nzchar(out)])
}

#' 终选连续特征展示名（去下划线 / cm 后缀兼容）
ml_cox_continuous_expected_features <- function(features) {
  features <- unique(as.character(features %||% character(0)))
  features <- features[nzchar(features)]
  ## Tumor_Size_cm → Tumor Size cm；M_Stage 等分期通常不进 continuous Cox 表
  lab <- gsub("_", " ", features, fixed = TRUE)
  unique(c(features, lab))
}

#' 在候选路径中选「与终选特征最对齐」的 Cox continuous 表
#'
#' @param candidates 完整路径向量
#' @param expected_features ML 终选连续特征（列名或展示名）
#' @param require_all 若 TRUE：必须覆盖全部 expected（忽略分期类）
#' @return 单一路径；无候选则 NA_character_
ml_pick_cox_continuous_table <- function(
    candidates,
    expected_features = character(0),
    require_all = FALSE,
    forbid_features = character(0)
) {
  candidates <- unique(as.character(candidates %||% character(0)))
  candidates <- candidates[nzchar(candidates) & file.exists(candidates)]
  candidates <- candidates[grepl("\\.xlsx$", candidates, ignore.case = TRUE)]
  if (!length(candidates)) return(NA_character_)
  if (length(candidates) == 1L) return(candidates[[1L]])

  exp <- ml_cox_continuous_expected_features(expected_features)
  ## 分期通常不在 continuous Cox 段里
  exp <- exp[!grepl("(?i)(_?stage$|^m stage$|^t stage$|^n stage$|^tnm)", exp)]
  forb <- ml_cox_continuous_expected_features(forbid_features)

  score_one <- function(path) {
    secs <- ml_cox_continuous_table_section_headers(path)
    secs_norm <- unique(c(secs, gsub(" ", "_", secs, fixed = TRUE)))
    if (!length(exp)) {
      ## 无期望特征时：段更多且文件名 Table 编号更大者优先（仍不用 mtime）
      bn <- basename(path)
      num <- suppressWarnings(as.integer(sub("(?i)^Table\\s*(\\d+).*", "\\1", bn, perl = TRUE)))
      return(length(secs) * 10L + if (is.finite(num)) num else 0L)
    }
    .has_feat <- function(secs_vec, f) {
      f <- tolower(as.character(f)[1L])
      sn <- tolower(as.character(secs_vec))
      f2 <- gsub("_", " ", f, fixed = TRUE)
      any(sn == f | sn == f2, na.rm = TRUE)
    }
    hit <- sum(vapply(exp, function(f) .has_feat(secs_norm, f), logical(1L)))
    bad <- if (length(forb)) {
      sum(vapply(forb, function(f) .has_feat(secs, f), logical(1L)))
    } else {
      0L
    }
    hit * 100L - bad * 50L + length(secs)
  }

  scores <- vapply(candidates, score_one, integer(1L))
  if (isTRUE(require_all) && length(exp)) {
    ## 过滤未覆盖全期望的
    ok <- vapply(candidates, function(path) {
      secs <- ml_cox_continuous_table_section_headers(path)
      secs_norm <- unique(c(secs, gsub(" ", "_", secs, fixed = TRUE)))
      all(vapply(exp, function(f) {
        f0 <- tolower(as.character(f)[1L])
        sn <- tolower(as.character(secs_norm))
        any(sn == f0 | sn == gsub("_", " ", f0, fixed = TRUE), na.rm = TRUE)
      }, logical(1L)))
    }, logical(1L))
    if (any(ok)) {
      candidates <- candidates[ok]
      scores <- scores[ok]
    }
  }
  ## 同分：优先文件名 Table 编号更大（Table 3 > Table 2），禁止 mtime
  bn_num <- vapply(candidates, function(p) {
    n <- suppressWarnings(as.integer(sub("(?i)^Table\\s*(\\d+).*", "\\1", basename(p), perl = TRUE)))
    if (is.finite(n)) n else -1L
  }, integer(1L))
  ord <- order(scores, bn_num, decreasing = TRUE)
  pick <- candidates[[ord[[1L]]]]
  if (requireNamespace("cli", quietly = TRUE)) {
    cli::cli_alert_info(
      "ml_pick_cox_continuous_table: pick {basename(pick)} (score={scores[[ord[[1L]]]]}; n_cand={length(candidates)})"
    )
  }
  pick
}

#' 在 root 下按 pattern 找 Cox continuous 表，再按终选特征选型
#'
#' 替代「list.files + order(mtime)」——mtime 会把旧轮重导的坏表抬上来。
ml_find_cox_continuous_table <- function(
    root,
    pattern = "Cox regression for ML continuous features\\.xlsx$",
    expected_features = character(0),
    forbid_features = character(0),
    step_only = TRUE
) {
  root <- as.character(root %||% "")[1L]
  if (!nzchar(root) || !dir.exists(root)) return(NA_character_)
  hits <- list.files(root, pattern = pattern, recursive = TRUE, full.names = TRUE)
  hits <- hits[grepl("\\.xlsx$", hits, ignore.case = TRUE)]
  if (isTRUE(step_only)) {
    step_hits <- hits[grepl("/step[0-9]+_", hits)]
    if (length(step_hits)) hits <- step_hits
  }
  ## 若存在 block 戳记 sidecar
  sidecar <- hits[grepl("cox_ml_continuous_batch_meta\\.rds$", hits)]
  if (length(sidecar)) {
    meta <- tryCatch(readRDS(sidecar[[1L]]), error = function(e) NULL)
    if (is.list(meta) && nzchar(meta$path %||% "") && file.exists(meta$path)) {
      return(meta$path)
    }
  }
  ml_pick_cox_continuous_table(
    hits,
    expected_features = expected_features,
    forbid_features = forbid_features,
    require_all = length(expected_features) > 0L
  )
}

#' remirror / finalize：复制权威 Cox continuous 表到交付名，并断言分位块
ml_remirror_cox_continuous_table <- function(
    from_root,
    to_path,
    expected_features = character(0),
    forbid_features = character(0),
    title = NULL,
    pattern = "Cox regression for ML continuous features\\.xlsx$"
) {
  if (!exists("pub_xlsx_edit_cells", mode = "function")) {
    root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
    if (nzchar(root)) source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)
  }
  src <- ml_find_cox_continuous_table(
    from_root,
    pattern = pattern,
    expected_features = expected_features,
    forbid_features = forbid_features
  )
  if (is.na(src) || !nzchar(src)) {
    stop("ml_remirror_cox_continuous_table: 未找到源表 @ ", from_root, call. = FALSE)
  }
  dir.create(dirname(to_path), recursive = TRUE, showWarnings = FALSE)
  ok <- file.copy(src, to_path, overwrite = TRUE)
  if (!isTRUE(ok)) stop("copy failed: ", src, " -> ", to_path, call. = FALSE)
  if (exists("pub_xlsx_strip", mode = "function")) {
    try(pub_xlsx_strip(to_path), silent = TRUE)
  }
  if (!is.null(title) && nzchar(title) && exists("pub_xlsx_edit_cells", mode = "function")) {
    pub_xlsx_edit_cells(
      to_path,
      edits = data.frame(row = 1L, col = 1L, value = title, stringsAsFactors = FALSE)
    )
  }
  if (exists("pub_xlsx_assert_cox_quartile_sections", mode = "function")) {
    ## 只用非分期特征做段断言
    feat_assert <- expected_features
    feat_assert <- feat_assert[!grepl("(?i)stage", feat_assert)]
    feat_assert <- gsub("_", " ", feat_assert, fixed = TRUE)
    if (length(feat_assert)) {
      tryCatch(
        pub_xlsx_assert_cox_quartile_sections(to_path, features = feat_assert),
        error = function(e) {
          ## 回退：只断言现有 groups 块完整
          pub_xlsx_assert_cox_quartile_sections(to_path, features = NULL)
          if (requireNamespace("cli", quietly = TRUE)) {
            cli::cli_alert_warning("特征名断言放宽: {e$message}")
          }
        }
      )
    } else {
      pub_xlsx_assert_cox_quartile_sections(to_path, features = NULL)
    }
  }
  invisible(list(from = src, to = to_path))
}
