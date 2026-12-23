###############################################################################
#  trajectory_fcimb_rubin_tables — fcimb Tables S7–S11（调整 Cox）MICE m=5 Rubin
#
#  从 complete#1 推断表升级为每套 imputed Cox + Rubin's rules。
#  潜类标签仍固定自 JLCM complete#1（或外验 assignment CSV）。
#
#  config$trajectory_fcimb_rubin_tables = list(
#    enable = FALSE,                 # 默认关；批跑后按需 CLI / enable=TRUE
#    index_vars = NULL,              # NULL → 当前 Index
#    covariate_vars = NULL,          # NULL → COPD 锁集 / AHF 锁集按课题推断
#    cut_days = 14L,
#    discovery_db = "mimic",
#    validation_db = "eicu",
#    update_methods = TRUE
#  )
#
#  API: trajectory_fcimb_rebuild_rubin_tables(proj, index, …)
#  CLI: run/trajectory_prognosis/rebuild_trajectory_fcimb_rubin_tables.R
#
#  register_block: "trajectory_fcimb_rubin_tables"
###############################################################################

.tfr32_event01 <- function(x) {
  if (is.numeric(x) || is.integer(x)) return(as.integer(as.numeric(x) == 1))
  xc <- tolower(trimws(as.character(x)))
  as.integer(xc %in% c("1", "yes", "true", "non-survivor", "dead", "death", "expired"))
}

.tfr32_default_covs <- function(proj, index) {
  if (grepl("67_AHF|AHF", proj, ignore.case = TRUE) || index %in% c("Sodium", "eGFR")) {
    c("APSIII", "CHARLSON", "Weight", "HR")
  } else {
    c("CHARLSON", "Age", "RDW", "NeutrophilCount")
  }
}

#' Rebuild fcimb Tables S7–S11 with Rubin pooling
trajectory_fcimb_rebuild_rubin_tables <- function(
    proj,
    index = "WPR",
    covariate_vars = NULL,
    cut_days = 14L,
    discovery_db = "mimic",
    validation_db = "eicu",
    update_methods = TRUE,
    cont_scale = NULL) {
  suppressPackageStartupMessages({
    options(warn = 1)
    if (!requireNamespace("survival", quietly = TRUE)) stop("需要 survival", call. = FALSE)
  })
  `%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a
  if (!exists("mi_coxph", mode = "function")) {
    root <- getwd()
    if (file.exists(file.path(root, "R/mi_rubin_pool.R"))) source(file.path(root, "R/mi_rubin_pool.R"), local = FALSE)
  }
  if (!exists("trajectory_unwrap_jointlcmm", mode = "function")) {
    p <- file.path(getwd(), "R/trajectory_survival_utils.R")
    if (file.exists(p)) source(p, local = FALSE)
  }
  if (!exists("trajectory_fcimb_write_methods_software", mode = "function")) {
    p <- file.path(getwd(), "R/trajectory_fcimb_delivery_finalize.R")
    if (file.exists(p)) source(p, local = FALSE)
  }
  if (!exists(".sci_xlsx_double_header_booktabs", mode = "function") &&
      !exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    p <- file.path(getwd(), "R/utils.R")
    if (file.exists(p)) source(p, local = FALSE)
  }

  proj <- as.character(proj)[1L]
  if (!dir.exists(proj) && grepl("^[Gg]:/", proj)) {
    alt <- sub("^[Gg]:", "/mnt/g", proj)
    if (dir.exists(alt)) proj <- alt
  }
  stopifnot(dir.exists(proj))
  ix <- as.character(index)[1L]
  .shared_covs <- if (!is.null(covariate_vars) && length(covariate_vars)) {
    as.character(covariate_vars)
  } else {
    .tfr32_default_covs(proj, ix)
  }
  .cov_note <- paste0(
    "Adjusted covariates (dual-database lock): ",
    paste(.shared_covs, collapse = ", "),
    ". Hazard ratios pooled across MICE m = 5 by Rubin's rules."
  )
  .cont_scale <- if (!is.null(cont_scale)) as.numeric(cont_scale)[1L] else if (identical(ix, "WPR") || identical(ix, "ABSI")) 100 else 1
  .cont_lab <- if (.cont_scale == 100) "Per 0.01 increase" else "Per 1-unit increase"
  cut_v <- as.integer(cut_days)[1L]
  ix_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
  if (!dir.exists(ix_root)) {
    alt <- file.path(proj, "by_index", ix)
    if (dir.exists(alt)) ix_root <- alt else stop("缺指标根: ", ix_root, call. = FALSE)
  }
  tab_out <- file.path(ix_root, "summary_results/Tables")
  ck_base <- file.path(proj, "checkpoints/by_index", ix)
  dir.create(tab_out, recursive = TRUE, showWarnings = FALSE)
  .event01 <- .tfr32_event01

.fmt_hr <- function(hr, lo, hi, digits = 2) {
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return("NE")
  if (hr < 0.01 || hr > 100 || (hi / pmax(lo, 1e-12)) > 1e4 || hi > 1e4) return("NE")
  sprintf(paste0("%.", digits, "f (%.", digits, "f, %.", digits, "f)"), hr, lo, hi)
}
.load_imp_ctx <- function(db) {
  ck <- file.path(ck_base, db, "imputation.rds")
  if (!file.exists(ck)) stop("缺 imputation.rds: ", ck, call. = FALSE)
  obj <- readRDS(ck)
  ctx <- obj$ctx
  if (is.null(ctx$results$mice_model) || !inherits(ctx$results$mice_model, "mids"))
    stop(db, ": mice_model 不是 mids", call. = FALSE)
  ctx$config$imputation$rubin_pool <- TRUE
  ctx$config$data$id_column <- "subject_id"
  ctx
}

.hr_from_fit <- function(fit, term) {
  if (is.null(fit)) return("NE")
  cf <- tryCatch(stats::coef(fit), error = function(e) NULL)
  V <- tryCatch(as.matrix(stats::vcov(fit)), error = function(e) NULL)
  if (is.null(cf) || is.null(V) || !term %in% names(cf)) return("NE")
  b <- unname(cf[[term]])
  se <- sqrt(unname(V[term, term]))
  if (!is.finite(b) || !is.finite(se) || se <= 0) return("NE")
  .fmt_hr(exp(b), exp(b - 1.96 * se), exp(b + 1.96 * se))
}

# 在 m 套 complete 上拟合同一 Cox，Rubin 合并（保留模板上的 class/time/event/暴露列）
.rubin_cox <- function(ctx, template, fml, keep_extra = character(0)) {
  keep <- unique(c(
    all.vars(fml), "subject_id", .shared_covs, keep_extra
  ))
  fit <- mi_coxph(ctx, fml, data = template, keep_vars = keep, ties = "efron")
  pool <- if (!is.null(fit$mi_pool)) fit$mi_pool else if (inherits(fit, "mi_pooled_cox")) "rubin" else "single"
  list(
    fit = fit,
    mi_pool = as.character(pool)[1L],
    m = as.integer(fit$mi_m %||% ctx$results$mice_model$m %||% NA_integer_)
  )
}

.ensure_cov_numeric <- function(d) {
  for (cv in .shared_covs) {
    if (!cv %in% names(d)) stop("缺协变量列: ", cv, call. = FALSE)
    if (!is.numeric(d[[cv]]))
      d[[cv]] <- suppressWarnings(as.numeric(as.character(d[[cv]])))
  }
  d
}

# ── 类别来源 ────────────────────────────────────────────────────────────────
.mim_jlcm <- local({
  p <- file.path(ix_root, "mimic/step14_trajectory_jlcm/Data", paste0("D01_jlcm_", ix, "_models.RData"))
  if (!file.exists(p)) stop("缺 JLCM models: ", p)
  e <- new.env(parent = emptyenv())
  load(p, envir = e)
  e
})
.opt_ng_file <- c(
  file.path(ix_root, "mimic/step14_trajectory_jlcm/Tables/Summary", paste0("optimal_ng_", ix, ".txt")),
  file.path(ix_root, "mimic/Tables/Summary", paste0("optimal_ng_", ix, ".txt"))
)
.opt_ng_file <- .opt_ng_file[file.exists(.opt_ng_file)][1]
.opt_ng <- if (!is.na(.opt_ng_file) && nzchar(.opt_ng_file)) {
  suppressWarnings(as.integer(trimws(readLines(.opt_ng_file, warn = FALSE)[1L])))
} else 4L
if (!is.finite(.opt_ng) || .opt_ng < 2L) .opt_ng <- 4L
.m_pri <- .mim_jlcm$models_list_with_cov[[paste0("m", .opt_ng)]]
if (is.null(.m_pri)) stop("缺 primary JLCM m", .opt_ng, "（optimal_ng=", .opt_ng, "）")
cli::cli_alert_info("JLCM primary ng={(.opt_ng)}")
.md <- .mim_jlcm$model_data_final
.pp <- as.data.frame(trajectory_unwrap_jointlcmm(.m_pri)$pprob)
.id_map <- unique(.md[, c("subject_id", "subject_id_num")])
.id_map$subject_id <- as.character(.id_map$subject_id)
.class_m <- merge(
  data.frame(subject_id_num = .pp$subject_id_num, trajectory_class = .pp$class),
  .id_map, by = "subject_id_num"
)
.class_m$subject_id <- as.character(.class_m$subject_id)
.class_m <- .class_m[is.finite(.class_m$trajectory_class), , drop = FALSE]

.asg_cands <- c(
  file.path(ix_root, "eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM", paste0("Table_LCMM_Assignment_External_", ix, ".csv")),
  file.path(ix_root, "eicu/step15_trajectory_lcmm_external_validate/Tables/LCMM", paste0("Table_LCMM_Assignment_External_", ix, ".csv")),
  file.path(ix_root, "eicu/step14_trajectory_lcmm_external_validate/Tables/LCMM", paste0("Table_LCMM_Assignment_External_", ix, ".csv"))
)
.asg_cands <- .asg_cands[file.exists(.asg_cands)]
if (!length(.asg_cands)) stop("缺 eICU assignment CSV")
.sc <- vapply(.asg_cands, function(f) {
  a <- tryCatch(utils::read.csv(f, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(a) || !"trajectory_class" %in% names(a)) return(-Inf)
  mx <- suppressWarnings(max(as.integer(a$trajectory_class), na.rm = TRUE))
  base <- as.numeric(file.mtime(f))
  if (is.finite(mx) && identical(as.integer(mx), .opt_ng)) base + 1e12 else base
}, numeric(1))
.class_e <- utils::read.csv(.asg_cands[[which.max(.sc)]], stringsAsFactors = FALSE)
.class_e$subject_id <- as.character(.class_e$subject_id)
.class_e <- .class_e[is.finite(.class_e$trajectory_class), , drop = FALSE]

cut_v <- 14L
# 参照类：取发现集最常见类；若外验没有该类则改用外验存在的最低编号类
.ref_from <- function(cls) {
  cls <- as.integer(cls[is.finite(as.integer(cls))])
  if (!length(cls)) return(1L)
  tab <- sort(table(cls), decreasing = TRUE)
  as.integer(names(tab)[1L])
}
ref_v <- .ref_from(.class_m$trajectory_class)
lab_early <- sprintf("(0,%s]", cut_v)
lab_late <- sprintf("(%s,28]", cut_v)
.h1 <- c("Trajectory class", "HR (95% CI)", "HR (95% CI)")
.h2 <- c("", lab_early, lab_late)

.ctx_m <- .load_imp_ctx("mimic")
.ctx_e <- .load_imp_ctx("eicu")
cli::cli_alert_info(paste0(
  "MICE m=", .ctx_m$results$mice_model$m, " (mimic); m=",
  .ctx_e$results$mice_model$m, " (eicu)"
))

.make_piece_tpl <- function(base_imp, class_df, piece = c("early", "late"), ref = ref_v) {
  piece <- match.arg(piece)
  d <- as.data.frame(base_imp, stringsAsFactors = FALSE)
  d$subject_id <- as.character(d$subject_id)
  if ("trajectory_class" %in% names(d)) d$trajectory_class <- NULL
  d <- merge(d, class_df[, c("subject_id", "trajectory_class")], by = "subject_id")
  d$event <- .event01(d$survival_28d)
  d$time <- pmin(as.numeric(d$survival_time_28d), 28)
  d <- d[is.finite(d$time) & d$time > 0 & is.finite(d$trajectory_class), , drop = FALSE]
  d$class <- factor(as.integer(d$trajectory_class))
  ref_use <- as.character(ref)
  if (!ref_use %in% levels(d$class)) {
    # 外验可能缺发现集参照类（如 eGFR eICU 仅 Class 2/3）
    ref_use <- as.character(.ref_from(as.integer(as.character(d$class))))
  }
  d$class <- stats::relevel(d$class, ref = ref_use)
  attr(d, "ref_used") <- ref_use
  d <- .ensure_cov_numeric(d)
  if (identical(piece, "early")) {
    d$t_piece <- pmin(d$time, cut_v)
    d$e_piece <- as.integer(d$event == 1L & d$time <= cut_v)
  } else {
    d <- d[d$time > cut_v, , drop = FALSE]
    d$t_piece <- d$time - cut_v
    d$e_piece <- d$event
  }
  d
}

.piece_table <- function(ctx, base_imp, class_df, title, dest, n_note) {
  d1 <- .make_piece_tpl(base_imp, class_df, "early")
  d2 <- .make_piece_tpl(base_imp, class_df, "late")
  ref_use <- attr(d1, "ref_used") %||% as.character(ref_v)
  fml <- stats::as.formula(
    paste("survival::Surv(t_piece, e_piece) ~ class +", paste(.shared_covs, collapse = " + "))
  )
  r1 <- .rubin_cox(ctx, d1, fml, keep_extra = c("t_piece", "e_piece", "class"))
  r2 <- .rubin_cox(ctx, d2, fml, keep_extra = c("t_piece", "e_piece", "class"))
  lev <- setdiff(levels(d1$class), as.character(ref_use))
  body <- do.call(rbind, lapply(lev, function(cl) {
    term <- paste0("class", cl)
    data.frame(
      `Trajectory class` = paste0("Class ", cl, " (ref = Class ", ref_use, ")"),
      a = .hr_from_fit(r1$fit, term),
      b = .hr_from_fit(r2$fit, term),
      check.names = FALSE, stringsAsFactors = FALSE
    )
  }))
  names(body) <- c("Trajectory class", lab_early, lab_late)
  ref <- data.frame(
    `Trajectory class` = paste0("Class ", ref_use, " (Reference)"),
    check.names = FALSE, stringsAsFactors = FALSE
  )
  ref[[lab_early]] <- "1 (Reference)"
  ref[[lab_late]] <- "1 (Reference)"
  body <- rbind(ref, body)
  .sci_xlsx_double_header_booktabs(
    filepath = dest,
    title = title,
    df_body = body,
    h1 = .h1, h2 = .h2,
    footnotes = c(
      sprintf(
        "Adjusted piecewise Cox; cut locked at %s days; reference = Class %s; outcome = admission-anchored 28-day mortality.",
        cut_v, ref_use
      ),
      .cov_note,
      sprintf("Rubin pool status: early=%s (m=%s); late=%s (m=%s).",
              r1$mi_pool %||% "?", r1$m %||% "?", r2$mi_pool %||% "?", r2$m %||% "?"),
      n_note
    )
  )
  invisible(list(early = r1, late = r2, n = nrow(d1)))
}

# ── S7 / S8 ─────────────────────────────────────────────────────────────────
cli::cli_h1("S7/S8 Rubin adjusted piecewise")
.base_m <- .ctx_m$data$imputed
.base_e <- .ctx_e$data$imputed
.s7 <- .piece_table(
  .ctx_m, .base_m, .class_m,
  "Table S7. Time-dependent HR for trajectory classes in the derivation cohort",
  file.path(tab_out, "Table S7. Time-dependent HR for trajectory classes in the derivation cohort.xlsx"),
  sprintf("Derivation n = %s (complete#1 row count; covariates vary across m = 5).",
          format(nrow(.base_m), big.mark = ","))
)
cli::cli_alert_success(paste0("S7 Rubin early=", .s7$early$mi_pool, " late=", .s7$late$mi_pool))

.s8 <- .piece_table(
  .ctx_e, .base_e, .class_e,
  "Table S8. Time-dependent HR for trajectory classes in the validation cohort",
  file.path(tab_out, "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx"),
  sprintf("Validation assigned-class n uses assignment CSV; covariates Rubin-pooled (m = 5).")
)
cli::cli_alert_success(paste0("S8 Rubin early=", .s8$early$mi_pool, " late=", .s8$late$mi_pool))

# ── S9 / S10 ────────────────────────────────────────────────────────────────
cli::cli_h1("S9/S10 Rubin PAMM burden Cox")
.pamm_long_from_wide <- function(index_df, id_col, index_name, time_end = 28L) {
  day_cols <- paste0(index_name, "_", seq.int(1L, time_end))
  day_cols <- day_cols[day_cols %in% names(index_df)]
  if (!length(day_cols)) stop("缺 day 列")
  rows <- lapply(day_cols, function(dc) {
    day <- as.integer(sub(paste0("^", index_name, "_"), "", dc))
    data.frame(
      id = as.character(index_df[[id_col]]),
      expo = suppressWarnings(as.numeric(index_df[[dc]])),
      stringsAsFactors = FALSE
    )
  })
  long <- do.call(rbind, rows)
  long <- long[is.finite(long$expo), , drop = FALSE]
  names(long)[1L] <- id_col
  long
}
.pamm_build_rubin <- function(ctx, db, thr_path, title, dest, role) {
  thr <- readRDS(thr_path)
  lo <- as.numeric(thr$lo); hi <- as.numeric(thr$hi)
  wide_path <- file.path(proj, "data", db, paste0("12_", ix, ".RData"))
  if (!file.exists(wide_path)) wide_path <- file.path(proj, "Data", db, paste0("12_", ix, ".RData"))
  e <- new.env(parent = emptyenv()); load(wide_path, envir = e)
  long <- .pamm_long_from_wide(e$index_df, "subject_id", ix, 28L)
  agg <- stats::aggregate(
    expo ~ subject_id, data = long,
    FUN = function(z) c(
      mean_expo = mean(z),
      ever_lo = as.integer(any(z <= lo)),
      ever_hi = as.integer(any(z >= hi)),
      prop_lo = mean(z <= lo),
      prop_hi = mean(z >= hi),
      cum_lo = sum(pmax(0, lo - z)),
      cum_hi = sum(pmax(0, z - hi))
    )
  )
  mat <- as.matrix(agg[[2L]])
  bur <- data.frame(
    subject_id = as.character(agg[[1L]]),
    mean_expo = as.numeric(mat[, "mean_expo"]),
    ever_lo = as.numeric(mat[, "ever_lo"]),
    ever_hi = as.numeric(mat[, "ever_hi"]),
    prop_lo = as.numeric(mat[, "prop_lo"]),
    prop_hi = as.numeric(mat[, "prop_hi"]),
    cum_lo = as.numeric(mat[, "cum_lo"]),
    cum_hi = as.numeric(mat[, "cum_hi"]),
    stringsAsFactors = FALSE
  )
  base <- as.data.frame(ctx$data$imputed, stringsAsFactors = FALSE)
  base$subject_id <- as.character(base$subject_id)
  tpl0 <- merge(base, bur, by = "subject_id", all.x = FALSE)
  tpl0$time <- pmin(as.numeric(tpl0$survival_time_28d), 28)
  tpl0$event <- .event01(tpl0$survival_28d)
  tpl0 <- tpl0[is.finite(tpl0$time) & tpl0$time > 0, , drop = FALSE]
  tpl0 <- .ensure_cov_numeric(tpl0)
  lo_lab <- signif(lo, 3); hi_lab <- signif(hi, 3)
  specs <- list(
    list("Continuous effect", ix, .cont_lab, tpl0$mean_expo * .cont_scale),
    list("Threshold effect", paste0("Low ", ix), sprintf("%s \u2264 %s", ix, lo_lab), tpl0$ever_lo),
    list("Threshold effect", paste0("High ", ix), sprintf("%s \u2265 %s", ix, hi_lab), tpl0$ever_hi),
    list("Exposure proportion", paste0("Low-", ix, " proportion"),
         sprintf("Per 5%% increase in time spent with %s \u2264 %s", ix, lo_lab), tpl0$prop_lo * 20),
    list("Exposure proportion", paste0("High-", ix, " proportion"),
         sprintf("Per 5%% increase in time spent with %s \u2265 %s", ix, hi_lab), tpl0$prop_hi * 20),
    list("Cumulative burden", paste0("Low-", ix, " burden"),
         sprintf("Cumulative exposure \u2264 %s", lo_lab), tpl0$cum_lo),
    list("Cumulative burden", paste0("High-", ix, " burden"),
         sprintf("Cumulative exposure \u2265 %s", hi_lab), tpl0$cum_hi)
  )
  fml <- stats::as.formula(
    paste("survival::Surv(time, event) ~ x +", paste(.shared_covs, collapse = " + "))
  )
  out <- do.call(rbind, lapply(specs, function(sp) {
    dd <- tpl0
    dd$x <- as.numeric(sp[[4]])
    ok <- is.finite(dd$x)
    dd <- dd[ok, , drop = FALSE]
    r <- .rubin_cox(ctx, dd, fml, keep_extra = c("time", "event", "x"))
    data.frame(
      Item = sp[[1]],
      `Exposure metric` = sp[[2]],
      Definition = sp[[3]],
      `HR (95% CI)` = .hr_from_fit(r$fit, "x"),
      check.names = FALSE, stringsAsFactors = FALSE
    )
  }))
  sci_xlsx_single_header_booktabs(
    filepath = dest, title = title, df_body = out,
    footnotes = c(
      sprintf("Aligned with data sheet Table S9/S10 layout (%s cohort).", role),
      sprintf("P5/P95 thresholds locked on derivation (%s \u2264 %s / \u2265 %s).", ix, lo_lab, hi_lab),
      .cov_note,
      paste0("Continuous = person-mean ", ix, " (", if (.cont_scale==100) "per 0.01" else "per 1 unit", "); threshold = ever beyond cut; proportion = per 5% of observed days; cumulative = sum of absolute deviations beyond cut."),
      if (any(grepl("^NE", as.character(out[["HR (95% CI)"]])))) paste0("NE = not estimable (quasi-complete separation or unstable scale for sparse low-", ix, " burden).") else NULL,
      sprintf("n = %s.", format(nrow(tpl0), big.mark = ","))
    )
  )
  invisible(NULL)
}
.thr_m <- file.path(ix_root, "mimic/step25_trajectory_pamm/Tables/PAMM", paste0("PAMM_thresholds_", ix, ".rds"))
.thr_e <- file.path(ix_root, "eicu/step25_trajectory_pamm/Tables/PAMM", paste0("PAMM_thresholds_", ix, ".rds"))
if (!file.exists(.thr_e))
  .thr_e <- file.path(ix_root, "mimic/step25_trajectory_pamm/Tables/PAMM", paste0("PAMM_thresholds_", ix, "_locked.rds"))
if (!file.exists(.thr_e)) .thr_e <- .thr_m
.pamm_build_rubin(
  .ctx_m, "mimic", .thr_m,
  paste0("Table S9. Associations between ", ix, " exposure metrics and 28-day mortality in the derivation cohort"),
  file.path(tab_out, paste0("Table S9. Associations between ", ix, " exposure metrics and 28-day mortality in the derivation cohort.xlsx")),
  "derivation"
)
.pamm_build_rubin(
  .ctx_e, "eicu", .thr_e,
  paste0("Table S10. Associations between ", ix, " exposure metrics and 28-day mortality in the validation cohort"),
  file.path(tab_out, paste0("Table S10. Associations between ", ix, " exposure metrics and 28-day mortality in the validation cohort.xlsx")),
  "validation"
)
cli::cli_alert_success("S9/S10 Rubin done")

# ── S11 ─────────────────────────────────────────────────────────────────────
cli::cli_h1("S11 Rubin cause-specific")
.s11 <- merge(.class_m[, c("subject_id", "trajectory_class")], .base_m, by = "subject_id")
.s11$ftime <- pmin(as.numeric(.s11$survival_time_28d), 28)
.s11$event_cs <- .event01(.s11$survival_28d)
.s11 <- .s11[is.finite(.s11$ftime) & .s11$ftime > 0 & is.finite(.s11$trajectory_class), ]
.s11$class <- factor(as.integer(.s11$trajectory_class))
.s11_ref <- as.character(ref_v)
if (!.s11_ref %in% levels(.s11$class))
  .s11_ref <- as.character(.ref_from(as.integer(as.character(.s11$class))))
.s11$class <- stats::relevel(.s11$class, ref = .s11_ref)
.s11 <- .ensure_cov_numeric(.s11)
.fml_cs <- stats::as.formula(
  paste("survival::Surv(ftime, event_cs) ~ class +", paste(.shared_covs, collapse = " + "))
)
.r11 <- .rubin_cox(.ctx_m, .s11, .fml_cs, keep_extra = c("ftime", "event_cs", "class"))
lev <- as.character(sort(as.integer(setdiff(levels(.s11$class), .s11_ref))))
s11 <- do.call(rbind, lapply(lev, function(cl) {
  data.frame(
    Item = paste("Class", cl),
    `HR (95% CI)` = .hr_from_fit(.r11$fit, paste0("class", cl)),
    check.names = FALSE, stringsAsFactors = FALSE
  )
}))
.sci_xlsx_double_header_booktabs(
  filepath = file.path(tab_out, paste0("Table S11. Association between ", ix, " trajectory classes and 28-day mortality.xlsx")),
  title = paste0("Table S11. Association between ", ix, " trajectory classes and 28-day mortality"),
  df_body = s11,
  h1 = c("Item", "Cause-specific hazard models"),
  h2 = c("", "HR (95% CI)"),
  footnotes = c(
    "HR indicates cause-specific hazard ratio. The primary event is admission-anchored 28-day in-hospital mortality. Deaths after hospital discharge within 28 days are not counted in the primary event. Live discharge before day 28 is treated as censoring. A Fine-Gray sensitivity that treats live discharge as a competing event is reported separately.",
    sprintf("Reference = Class %s. Cause-specific Cox only.", .s11_ref),
    .cov_note,
    sprintf(
      "Rubin pool status = %s (m = %s). n = %s; events = %s.",
      .r11$mi_pool %||% "?", .r11$m %||% "?",
      format(nrow(.s11), big.mark = ","),
      format(sum(.s11$event_cs == 1L), big.mark = ",")
    )
  )
)
cli::cli_alert_success(paste0("S11 Rubin=", .r11$mi_pool))

# ── Methods ─────────────────────────────────────────────────────────────────
if (isTRUE(update_methods)) {
md_path <- file.path(ix_root, "summary_results/Methods_statistical_analysis.md")
trajectory_fcimb_write_methods_software(
  summary_root = file.path(ix_root, "summary_results"),
  index_lab = ix,
  ng = .opt_ng,
  formula_line = if (identical(ix, "WPR")) "WPR = WBC / Platelet count (unitless; components excluded from adjustment models)." else paste0(ix, " trajectory exposure (components excluded from adjustment models where applicable)."),
  covars = .shared_covs
)
md <- readLines(md_path, warn = FALSE, encoding = "UTF-8")
md <- gsub(
  "Tables S7–S11[^\\.]*complete dataset #1[^\\.]*\\.",
  paste0(
    "Tables S7–S11 (adjusted piecewise Cox, PAMM exposure-metric Cox, and class–mortality Cox) ",
    "were fit on each of the m = 5 completed datasets and combined by Rubin's rules; ",
    "latent class labels were fixed from the JLCM solution on complete dataset #1."
  ),
  md
)
# also catch English variant without en-dash
md <- gsub(
  "Tables S7-S11[^\\.]*complete dataset #1[^\\.]*\\.",
  paste0(
    "Tables S7-S11 (adjusted piecewise Cox, PAMM exposure-metric Cox, and class-mortality Cox) ",
    "were fit on each of the m = 5 completed datasets and combined by Rubin's rules; ",
    "latent class labels were fixed from the JLCM solution on complete dataset #1."
  ),
  md
)
# Imputation paragraph: operational vs inferential split
md <- gsub(
  "Complete dataset #1 was used for operational layers \\(Table 1, Figures, Tables S7–S11\\)\\.",
  paste0(
    "Complete dataset #1 was used for operational layers (Table 1, Figures, JLCM class assignment). ",
    "Inferential Cox tables S7–S11 used Rubin's rules across m = 5."
  ),
  md
)
writeLines(md, md_path, useBytes = TRUE)
cli::cli_alert_success("Methods updated → Rubin for S7–S11")
}

# strip dangling drawings
if (exists("pub_xlsx_strip", mode = "function")) {
  for (bn in c(
    "Table S7. Time-dependent HR for trajectory classes in the derivation cohort.xlsx",
    "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx",
    paste0("Table S9. Associations between ", ix, " exposure metrics and 28-day mortality in the derivation cohort.xlsx"),
    paste0("Table S10. Associations between ", ix, " exposure metrics and 28-day mortality in the validation cohort.xlsx"),
    paste0("Table S11. Association between ", ix, " trajectory classes and 28-day mortality.xlsx")
  )) {
    p <- file.path(tab_out, bn)
    tryCatch(pub_xlsx_strip(p), error = function(e) NULL)
  }
}

cli::cli_alert_success("S7–S11 Rubin rebuild complete")
print(list.files(tab_out, pattern = "^Table S(7|8|9|10|11)"))


  invisible(list(index = ix, tables_dir = tab_out, covs = .shared_covs, cut_days = cut_v))
}

block_trajectory_fcimb_rubin_tables <- function(ctx, ...) {
  bl <- ctx$config$trajectory_fcimb_rubin_tables %||% list()
  if (!isTRUE(bl$enable %||% FALSE)) {
    if (exists("cli_alert_info", mode = "function")) {
      cli::cli_alert_info("trajectory_fcimb_rubin_tables: enable=FALSE，跳过")
    }
    return(ctx)
  }
  proj <- ctx$config$project$root %||% ctx$config$project$project_root %||% getwd()
  ix <- as.character(bl$index_vars %||% ctx$config$trajectory_jlcm$index_vars %||% "WPR")[1L]
  trajectory_fcimb_rebuild_rubin_tables(
    proj = proj,
    index = ix,
    covariate_vars = bl$covariate_vars,
    cut_days = as.integer(bl$cut_days %||% 14L),
    discovery_db = as.character(bl$discovery_db %||% "mimic")[1L],
    validation_db = as.character(bl$validation_db %||% "eicu")[1L],
    update_methods = isTRUE(bl$update_methods %||% TRUE),
    cont_scale = bl$cont_scale
  )
  ctx
}

register_block(
  "trajectory_fcimb_rubin_tables",
  block_trajectory_fcimb_rubin_tables,
  "fcimb Tables S7–S11 调整 Cox：MICE m=5 Rubin 合并"
)
