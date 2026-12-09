# =============================================================================
#  轨迹发表成功门控：Fig2 分段 Cox 前后两段均显著 + Fig5 PAMM s(expo) 显著
#  AP / fcimb 课题可在 config$trajectory_pub$success_gate$enable = TRUE 打开
# =============================================================================

#' 解析 "HR (lo, hi)" / "HR (lo–hi)"（可含 ‡）是否显著（CI 不含 1）
#' @keywords internal
trajectory_hr_ci_significant <- function(cell, alpha_ci = TRUE) {
  if (is.null(cell) || length(cell) < 1L) return(FALSE)
  s <- as.character(cell[[1L]])
  if (!nzchar(s) || grepl("^\\s*NE", s, ignore.case = TRUE)) return(FALSE)
  if (grepl("Reference|Ref\\b", s, ignore.case = TRUE)) return(FALSE)
  m <- regexec(
    "([0-9]+\\.?[0-9]*)\\s*\\(\\s*([0-9]+\\.?[0-9]*)\\s*[,–-]\\s*([0-9]+\\.?[0-9]*)",
    s
  )
  hit <- regmatches(s, m)[[1L]]
  if (length(hit) < 4L) return(FALSE)
  lo <- suppressWarnings(as.numeric(hit[[3L]]))
  hi <- suppressWarnings(as.numeric(hit[[4L]]))
  if (!is.finite(lo) || !is.finite(hi)) return(FALSE)
  isTRUE(lo > 1 || hi < 1)
}

#' 从 piecewise 结果表取非参照类两段是否都显著
#' @keywords internal
trajectory_gate_fig2_both_from_table <- function(tab) {
  if (is.null(tab) || !is.data.frame(tab) || !nrow(tab)) {
    return(list(pass = FALSE, early_sig = FALSE, late_sig = FALSE,
                reason = "无分段 Cox 表", early = NA_character_, late = NA_character_))
  }
  # 两段列：除 class/Index/dataset/cut/ref 外的 HR 列
  drop <- c("Index", "index", "class", "class_label", "dataset", "cut",
            "ref_class", "Database", "database")
  hr_cols <- setdiff(names(tab), drop)
  # 只留像区间列或含 HR 的列
  if (length(hr_cols) < 2L) {
    return(list(pass = FALSE, early_sig = FALSE, late_sig = FALSE,
                reason = "分段 Cox 表少于 2 个时段列", early = NA_character_, late = NA_character_))
  }
  # 优先匹配 (0,k] / (k,28]
  left <- hr_cols[grepl("^\\(0,", hr_cols)][1L]
  right <- hr_cols[grepl("^\\([0-9]", hr_cols) & !grepl("^\\(0,", hr_cols)][1L]
  if (is.na(left) || is.na(right)) {
    left <- hr_cols[[1L]]
    right <- hr_cols[[2L]]
  }
  # 取第一个非空对比行
  row <- NULL
  for (i in seq_len(nrow(tab))) {
    a <- tab[[left]][i]
    b <- tab[[right]][i]
    if (!is.null(a) && !is.na(a) && nzchar(as.character(a)) &&
        !grepl("Reference", as.character(a), ignore.case = TRUE)) {
      row <- i
      break
    }
  }
  if (is.null(row)) {
    return(list(pass = FALSE, early_sig = FALSE, late_sig = FALSE,
                reason = "分段 Cox 无对比行", early = NA_character_, late = NA_character_))
  }
  early <- as.character(tab[[left]][row])
  late <- as.character(tab[[right]][row])
  es <- trajectory_hr_ci_significant(early)
  ls <- trajectory_hr_ci_significant(late)
  list(
    pass = isTRUE(es) && isTRUE(ls),
    early_sig = es, late_sig = ls,
    early = early, late = late,
    reason = if (isTRUE(es) && isTRUE(ls)) {
      "Fig2 前后两段均显著"
    } else if (!es && !ls) {
      "Fig2 前后两段均不显著"
    } else if (!es) {
      "Fig2 前段不显著"
    } else {
      "Fig2 后段不显著"
    }
  )
}

#' PAMM s(expo) 是否显著
#' @keywords internal
trajectory_gate_fig5_sexp_from_gam <- function(fit, alpha = 0.05) {
  if (is.null(fit) || !inherits(fit, "gam")) {
    return(list(pass = FALSE, sexp_p = NA_real_, term = NA_character_,
                reason = "无 PAMM gam / s(expo)"))
  }
  # 落盘 gam 缺 qr 时，须走 mgcv::summary.gam，勿落到 stats::summary.lm
  if (requireNamespace("mgcv", quietly = TRUE)) {
    sm <- tryCatch(mgcv::summary.gam(fit), error = function(e) NULL)
  } else {
    sm <- tryCatch(summary(fit), error = function(e) NULL)
  }
  if (is.null(sm) || is.null(sm$s.table) || !nrow(sm$s.table)) {
    return(list(pass = FALSE, sexp_p = NA_real_, term = NA_character_,
                reason = "PAMM gam 无 smooth 表"))
  }
  rn <- rownames(sm$s.table)
  hit <- grep("expo|Index", rn, ignore.case = TRUE)
  # 优先纯 s(expo)，其次含 expo 的 ti/te
  hit_s <- grep("^s\\(expo\\)$", rn, ignore.case = TRUE)
  use <- if (length(hit_s)) hit_s[[1L]] else if (length(hit)) hit[[1L]] else NA_integer_
  if (is.na(use)) {
    return(list(pass = FALSE, sexp_p = NA_real_, term = NA_character_,
                reason = "PAMM 未找到 s(expo) 项"))
  }
  p <- unname(sm$s.table[use, "p-value"])
  list(
    pass = is.finite(p) && p < alpha,
    sexp_p = p,
    term = rn[[use]],
    reason = if (is.finite(p) && p < alpha) {
      sprintf("Fig5 %s P=%.3g < %.2f", rn[[use]], p, alpha)
    } else {
      sprintf("Fig5 %s P=%s 未达 %.2f", rn[[use]],
              if (is.finite(p)) format(p, digits = 3) else "NA", alpha)
    }
  )
}

#' 从单库 ctx 抽取 piecewise 表与 PAMM gam
#' @keywords internal
.trajectory_gate_extract_from_ctx <- function(ctx, index) {
  tab <- NULL
  pw <- ctx$results$trajectory_piecewise_cox
  if (is.list(pw)) {
    # tables named by index or "_"
    tabs <- pw$tables %||% NULL
    if (is.null(tabs) && !is.null(pw[[index]]$table)) tab <- pw[[index]]$table
    if (is.null(tab) && is.list(tabs)) {
      tab <- tabs[[index]] %||% tabs[["_"]] %||% tabs[[1L]]
    }
    if (is.null(tab) && is.data.frame(pw$table)) tab <- pw$table
    if (is.null(tab) && is.list(pw[[index]]) && is.data.frame(pw[[index]]$table))
      tab <- pw[[index]]$table
  }
  gam_fit <- NULL
  pam <- ctx$results$trajectory_pamm
  if (is.list(pam)) {
    node <- pam[[index]] %||% pam[["_"]] %||% NULL
    if (is.list(node)) {
      gam_fit <- node$gam %||% node$fit %||% NULL
    }
  }
  list(table = tab, gam = gam_fit)
}

#' 轨迹成功门控（Fig2 两段 + Fig5 s(expo)）
#'
#' @param result_ctx named list of db -> ctx（worker 的 result_ctx）
#' @param index 指标名
#' @param config 课题 config
#' @return list(pass, reason, fig2, fig5, db)
trajectory_success_gate_check <- function(result_ctx, index, config = NULL) {
  gate <- list()
  if (is.list(config)) {
    gate <- (config$trajectory_pub %||% list())$success_gate %||% list()
  }
  if (!isTRUE(gate$enable %||% FALSE)) {
    return(list(pass = TRUE, reason = "success_gate 未启用", skipped = TRUE))
  }
  alpha <- as.numeric(gate$alpha %||% 0.05)[1L]
  need_fig2 <- isTRUE(gate$fig2_both_segments_sig %||% TRUE)
  need_fig5 <- isTRUE(gate$fig5_sexp_sig %||% TRUE)

  # 优先发现集 / MIMIC
  db_order <- unique(c(
    as.character(gate$discovery_db %||%
                   (config$trajectory_pamm %||% list())$discovery_db %||% "mimic"),
    names(result_ctx)
  ))
  db_order <- db_order[db_order %in% names(result_ctx)]
  if (!length(db_order)) {
    return(list(pass = FALSE, reason = "无可用库 ctx", skipped = FALSE))
  }

  last_reason <- character(0)
  for (db in db_order) {
    ctx <- result_ctx[[db]]
    if (is.null(ctx)) next
    ex <- .trajectory_gate_extract_from_ctx(ctx, index)
    fig2 <- if (need_fig2) {
      trajectory_gate_fig2_both_from_table(ex$table)
    } else {
      list(pass = TRUE, reason = "跳过 Fig2 门控")
    }
    fig5 <- if (need_fig5) {
      trajectory_gate_fig5_sexp_from_gam(ex$gam, alpha = alpha)
    } else {
      list(pass = TRUE, reason = "跳过 Fig5 门控")
    }
    ok <- isTRUE(fig2$pass) && isTRUE(fig5$pass)
    reason <- paste(c(fig2$reason, fig5$reason), collapse = "; ")
    if (ok) {
      return(list(
        pass = TRUE, reason = reason, skipped = FALSE,
        fig2 = fig2, fig5 = fig5, db = db
      ))
    }
    last_reason <- reason
    # 发现集已有完整对象但仍未过 → 直接失败，不再看外验
    if (!is.null(ex$table) || !is.null(ex$gam)) {
      return(list(
        pass = FALSE, reason = reason, skipped = FALSE,
        fig2 = fig2, fig5 = fig5, db = db
      ))
    }
  }
  list(
    pass = FALSE,
    reason = if (length(last_reason)) last_reason else "门控所需 piecewise/PAMM 结果缺失",
    skipped = FALSE
  )
}
