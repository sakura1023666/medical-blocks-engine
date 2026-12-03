#!/usr/bin/env Rscript
# WPR Tables S7–S11：锁集协变量 + MICE m=5 Rubin 重导（替换 complete #1）
#   Rscript run/trajectory_prognosis/rebuild_wpr_s7s11_rubin.R

suppressPackageStartupMessages({
  options(warn = 1)
  library(survival)
  library(data.table)
})

.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)
source("R/utils.R")
source("R/mi_rubin_pool.R")
source("R/trajectory_survival_utils.R")
source("R/trajectory_fcimb_delivery_finalize.R")

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

.shared_covs <- c("CHARLSON", "Age", "RDW", "NeutrophilCount")
.cov_note <- paste0(
  "Adjusted covariates (dual-database lock): CHARLSON, Age, RDW, Neutrophil count ",
  "(Lymphocyte percent excluded; unavailable in eICU). ",
  "Hazard ratios pooled across MICE m = 5 by Rubin's rules."
)

ix <- "WPR"
proj <- "/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177"
if (!dir.exists(proj)) proj <- "G:/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177"
ix_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
tab_out <- file.path(ix_root, "summary_results/Tables")
ck_base <- file.path(proj, "checkpoints/by_index", ix)
dir.create(tab_out, recursive = TRUE, showWarnings = FALSE)

.fmt_hr <- function(hr, lo, hi, digits = 2) {
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return("NE")
  if (hr < 0.01 || hr > 100 || (hi / pmax(lo, 1e-12)) > 1e4 || hi > 1e4) return("NE")
  sprintf(paste0("%.", digits, "f (%.", digits, "f, %.", digits, "f)"), hr, lo, hi)
}
.event01 <- function(x) {
  if (is.numeric(x) || is.integer(x)) return(as.integer(as.numeric(x) == 1))
  xc <- tolower(trimws(as.character(x)))
  as.integer(xc %in% c("1", "yes", "true", "non-survivor", "dead", "death", "expired"))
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
.opt_ng <- 4L
.m_pri <- .mim_jlcm$models_list_with_cov[[paste0("m", .opt_ng)]]
if (is.null(.m_pri)) stop("缺 primary JLCM m", .opt_ng)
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
  file.path(ix_root, "eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_WPR.csv"),
  file.path(ix_root, "eicu/step15_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_WPR.csv"),
  file.path(ix_root, "eicu/step14_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_WPR.csv")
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
ref_v <- 1L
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

.make_piece_tpl <- function(base_imp, class_df, piece = c("early", "late")) {
  piece <- match.arg(piece)
  d <- as.data.frame(base_imp, stringsAsFactors = FALSE)
  d$subject_id <- as.character(d$subject_id)
  if ("trajectory_class" %in% names(d)) d$trajectory_class <- NULL
  d <- merge(d, class_df[, c("subject_id", "trajectory_class")], by = "subject_id")
  d$event <- .event01(d$survival_28d)
  d$time <- pmin(as.numeric(d$survival_time_28d), 28)
  d <- d[is.finite(d$time) & d$time > 0 & is.finite(d$trajectory_class), , drop = FALSE]
  d$class <- factor(as.integer(d$trajectory_class))
  d$class <- stats::relevel(d$class, ref = as.character(ref_v))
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
  fml <- stats::as.formula(
    paste("survival::Surv(t_piece, e_piece) ~ class +", paste(.shared_covs, collapse = " + "))
  )
  r1 <- .rubin_cox(ctx, d1, fml, keep_extra = c("t_piece", "e_piece", "class"))
  r2 <- .rubin_cox(ctx, d2, fml, keep_extra = c("t_piece", "e_piece", "class"))
  lev <- setdiff(levels(d1$class), as.character(ref_v))
  body <- do.call(rbind, lapply(lev, function(cl) {
    term <- paste0("class", cl)
    data.frame(
      `Trajectory class` = paste0("Class ", cl, " (ref = Class ", ref_v, ")"),
      a = .hr_from_fit(r1$fit, term),
      b = .hr_from_fit(r2$fit, term),
      check.names = FALSE, stringsAsFactors = FALSE
    )
  }))
  names(body) <- c("Trajectory class", lab_early, lab_late)
  ref <- data.frame(
    `Trajectory class` = paste0("Class ", ref_v, " (Reference)"),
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
        cut_v, ref_v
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
  wide_path <- file.path(proj, "data", db, "12_WPR.RData")
  e <- new.env(parent = emptyenv()); load(wide_path, envir = e)
  long <- .pamm_long_from_wide(e$index_df, "subject_id", "WPR", 28L)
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
    list("Continuous effect", "WPR", "Per 0.01 increase", tpl0$mean_expo * 100),
    list("Threshold effect", "Low WPR", sprintf("WPR \u2264 %s", lo_lab), tpl0$ever_lo),
    list("Threshold effect", "High WPR", sprintf("WPR \u2265 %s", hi_lab), tpl0$ever_hi),
    list("Exposure proportion", "Low-WPR proportion",
         sprintf("Per 5%% increase in time spent with WPR \u2264 %s", lo_lab), tpl0$prop_lo * 20),
    list("Exposure proportion", "High-WPR proportion",
         sprintf("Per 5%% increase in time spent with WPR \u2265 %s", hi_lab), tpl0$prop_hi * 20),
    list("Cumulative burden", "Low-WPR burden",
         sprintf("Cumulative exposure \u2264 %s", lo_lab), tpl0$cum_lo),
    list("Cumulative burden", "High-WPR burden",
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
      sprintf("P5/P95 thresholds locked on derivation (WPR \u2264 %s / \u2265 %s).", lo_lab, hi_lab),
      .cov_note,
      "Continuous = person-mean WPR (per 0.01); threshold = ever beyond cut; proportion = per 5% of observed days; cumulative = sum of absolute deviations beyond cut.",
      "NE = not estimable (quasi-complete separation or unstable scale for sparse low-WPR burden).",
      sprintf("n = %s.", format(nrow(tpl0), big.mark = ","))
    )
  )
  invisible(NULL)
}
.thr_m <- file.path(ix_root, "mimic/step25_trajectory_pamm/Tables/PAMM/PAMM_thresholds_WPR.rds")
.thr_e <- file.path(ix_root, "eicu/step25_trajectory_pamm/Tables/PAMM/PAMM_thresholds_WPR.rds")
if (!file.exists(.thr_e))
  .thr_e <- file.path(ix_root, "mimic/step25_trajectory_pamm/Tables/PAMM/PAMM_thresholds_WPR_locked.rds")
if (!file.exists(.thr_e)) .thr_e <- .thr_m
.pamm_build_rubin(
  .ctx_m, "mimic", .thr_m,
  "Table S9. Associations between WPR exposure metrics and 28-day mortality in the derivation cohort",
  file.path(tab_out, "Table S9. Associations between WPR exposure metrics and 28-day mortality in the derivation cohort.xlsx"),
  "derivation"
)
.pamm_build_rubin(
  .ctx_e, "eicu", .thr_e,
  "Table S10. Associations between WPR exposure metrics and 28-day mortality in the validation cohort",
  file.path(tab_out, "Table S10. Associations between WPR exposure metrics and 28-day mortality in the validation cohort.xlsx"),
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
.s11$class <- stats::relevel(.s11$class, ref = as.character(ref_v))
.s11 <- .ensure_cov_numeric(.s11)
.fml_cs <- stats::as.formula(
  paste("survival::Surv(ftime, event_cs) ~ class +", paste(.shared_covs, collapse = " + "))
)
.r11 <- .rubin_cox(.ctx_m, .s11, .fml_cs, keep_extra = c("ftime", "event_cs", "class"))
lev <- as.character(sort(as.integer(setdiff(levels(.s11$class), as.character(ref_v)))))
s11 <- do.call(rbind, lapply(lev, function(cl) {
  data.frame(
    Item = paste("Class", cl),
    `HR (95% CI)` = .hr_from_fit(.r11$fit, paste0("class", cl)),
    check.names = FALSE, stringsAsFactors = FALSE
  )
}))
.sci_xlsx_double_header_booktabs(
  filepath = file.path(tab_out, "Table S11. Association between WPR trajectory classes and 28-day mortality.xlsx"),
  title = "Table S11. Association between WPR trajectory classes and 28-day mortality",
  df_body = s11,
  h1 = c("Item", "Cause-specific hazard models"),
  h2 = c("", "HR (95% CI)"),
  footnotes = c(
    "HR indicates cause-specific hazard ratio. Fine-Gray competing-risk models were not reported: the primary event is admission-anchored 28-day mortality (includes post-discharge deaths within 28 days).",
    sprintf("Reference = Class %s. Cause-specific Cox only.", ref_v),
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
# 覆盖 finalize 文案中 S7–S11 complete#1 句 → Rubin
md_path <- file.path(ix_root, "summary_results/Methods_statistical_analysis.md")
trajectory_fcimb_write_methods_software(
  summary_root = file.path(ix_root, "summary_results"),
  index_lab = ix,
  ng = .opt_ng,
  formula_line = "WPR = WBC / Platelet count (unitless; components excluded from adjustment models).",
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

# strip dangling drawings
if (exists("pub_xlsx_strip", mode = "function")) {
  for (bn in c(
    "Table S7. Time-dependent HR for trajectory classes in the derivation cohort.xlsx",
    "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx",
    "Table S9. Associations between WPR exposure metrics and 28-day mortality in the derivation cohort.xlsx",
    "Table S10. Associations between WPR exposure metrics and 28-day mortality in the validation cohort.xlsx",
    "Table S11. Association between WPR trajectory classes and 28-day mortality.xlsx"
  )) {
    p <- file.path(tab_out, bn)
    tryCatch(pub_xlsx_strip(p), error = function(e) NULL)
  }
}

cli::cli_alert_success("S7–S11 Rubin rebuild complete")
print(list.files(tab_out, pattern = "^Table S(7|8|9|10|11)"))
