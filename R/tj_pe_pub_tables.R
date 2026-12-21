###############################################################################
# tj_pe_pub_tables.R
# 从联合轨迹检查点按主文 Table 1–3 / 补充 Table S1–S6 角色重算并写出发表表。
# 本队列交付文件已是分析集（排除 0、缺失 0），不交付纳入排除对照表与缺失比例表。
# 不改图。写出后 strip 悬空 drawing，保证 WPS/Excel/openpyxl 可打开。
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

.tj_pe_int <- function(n) {
  n <- as.integer(n)[1L]
  if (!is.finite(n)) return("")
  if (exists("pub_format_int", mode = "function")) pub_format_int(n)
  else format(n, big.mark = ",", trim = TRUE, scientific = FALSE)
}

.tj_pe_p <- function(p) {
  if (exists("tj_joint_fmt_p", mode = "function")) return(tj_joint_fmt_p(p))
  p <- suppressWarnings(as.numeric(p)[1L])
  if (!is.finite(p)) return("-")
  if (exists("fmt_pval", mode = "function")) return(fmt_pval(p))
  if (p < 0.001) "<0.001" else if (p > 0.999) ">0.999" else sprintf("%.3f", p)
}

.tj_pe_hr <- function(hr, lo, hi) {
  if (exists("tj_joint_fmt_hr", mode = "function")) return(tj_joint_fmt_hr(hr, lo, hi))
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi) || lo <= 0)
    return("Not estimable")
  sprintf("%.2f (%.2f, %.2f)", hr, lo, hi)
}

# 事后功效：Schoenfeld，总事件数、双侧 alpha=0.05、分配概率 1/K
# 用原文补充表已发表 HR 与事件数回代，可复现其 Statistical Power（四舍五入到 0.1 个百分点）
.tj_pe_posthoc_power <- function(hr, n_event, n_class, alpha = 0.05) {
  hr <- suppressWarnings(as.numeric(hr)[1L])
  n_event <- suppressWarnings(as.numeric(n_event)[1L])
  n_class <- as.integer(n_class)[1L]
  if (!is.finite(hr) || hr <= 0 || !is.finite(n_event) || n_event <= 0 ||
      length(n_class) != 1L || is.na(n_class) || n_class < 2L)
    return(NA_real_)
  p <- 1 / n_class
  za <- stats::qnorm(1 - alpha / 2)
  zb <- sqrt(n_event * p * (1 - p)) * abs(log(hr)) - za
  stats::pnorm(zb)
}

.tj_pe_power_txt <- function(pw) {
  pw <- suppressWarnings(as.numeric(pw)[1L])
  if (!is.finite(pw)) return("")
  if (pw >= 0.9995) return("100%")
  sprintf("%.1f%%", 100 * pw)
}

.tj_pe_disp <- function(s) {
  s <- as.character(s)
  if (exists("pipeline_display_label", mode = "function")) {
    out <- tryCatch(pipeline_display_label(s), error = function(e) NULL)
    if (!is.null(out)) return(out)
  }
  gsub("_", " ", s)
}

.tj_pe_vlab <- function(v, labels) {
  if (!is.null(labels) && v %in% names(labels)) return(unname(labels[[v]]))
  .tj_pe_disp(v)
}

# 发表表头对齐补充材料列名；只改展示列，不改计算结果
.tj_pe_align_headers <- function(df, map, order = NULL) {
  if (is.null(df)) return(df)
  nm <- names(df)
  for (old in names(map)) {
    hit <- which(nm == old)
    if (length(hit)) nm[hit] <- unname(map[[old]])
  }
  names(df) <- nm
  if (!is.null(order)) {
    keep <- intersect(order, names(df))
    df <- df[, c(keep, setdiff(names(df), keep)), drop = FALSE]
  }
  df
}

.tj_pe_write <- function(df, path, title, footnotes) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  if (!exists("sci_xlsx_single_header_booktabs", mode = "function"))
    stop("sci_xlsx_single_header_booktabs 未加载", call. = FALSE)
  # 展示层保留 kg/m²
  for (j in seq_along(df)) {
    if (is.character(df[[j]]) || is.factor(df[[j]]))
      df[[j]] <- gsub("kg/m2", "kg/m\u00b2", as.character(df[[j]]), fixed = TRUE)
  }
  title <- gsub("kg/m2", "kg/m\u00b2", as.character(title), fixed = TRUE)
  footnotes <- gsub("kg/m2", "kg/m\u00b2", as.character(footnotes), fixed = TRUE)
  sci_xlsx_single_header_booktabs(
    filepath = path, title = title, df_body = df,
    footnotes = footnotes, blank_na_cells = TRUE
  )
  if (exists("pub_xlsx_strip", mode = "function")) {
    tryCatch(pub_xlsx_strip(path), error = function(e)
      warning("strip 失败: ", path, " / ", conditionMessage(e)))
  }
  if (exists("pub_xlsx_verify", mode = "function")) {
    v <- tryCatch(pub_xlsx_verify(path), error = function(e) NULL)
    if (!is.null(v) && !isTRUE(v$readable))
      warning("写出后仍不可读: ", path)
  }
  invisible(path)
}

.tj_pe_model_sets <- function(ctx) {
  ms <- ctx$config$joint_trajectory$model_sets %||% list()
  if (!length(ms) && exists("tj_model_covariates", mode = "function"))
    ms <- tj_model_covariates(ctx$config$joint_trajectory)
  ms
}

.tj_pe_model_fn <- function(ms, labels) {
  labs <- vapply(c("model1", "model2", "model3", "model4"), function(nm) {
    covs <- as.character(ms[[nm]] %||% character(0))
    covs <- covs[nzchar(covs)]
    txt <- if (!length(covs)) "unadjusted" else
      paste(vapply(covs, function(v) .tj_pe_vlab(v, labels), character(1)), collapse = ", ")
    paste0(sub("model", "Model ", nm), " = ", txt)
  }, character(1))
  paste(labs, collapse = "; ")
}

.tj_pe_class_ns <- function(df, gv, ev) {
  lv <- sort(unique(as.character(stats::na.omit(df[[gv]]))))
  stats::setNames(lapply(lv, function(z) {
    ii <- which(as.character(df[[gv]]) == z)
    list(n = length(ii), events = sum(as.integer(ev[ii]) == 1L, na.rm = TRUE))
  }), lv)
}

.tj_pe_fit_cox_hr <- function(df, gv, ev, tm, covs) {
  covs <- intersect(as.character(covs), names(df))
  d <- df
  d$.ev <- as.integer(ev)
  d$.tm <- as.numeric(tm)
  d <- d[!is.na(d[[gv]]) & !is.na(d$.tm) & d$.tm > 0 & !is.na(d$.ev), , drop = FALSE]
  lv <- sort(unique(as.character(d[[gv]])))
  if (length(lv) < 2L) return(NULL)
  d[[gv]] <- factor(d[[gv]], levels = lv)
  rhs <- paste(c(gv, covs), collapse = " + ")
  fit <- tryCatch(
    survival::coxph(stats::as.formula(paste0("survival::Surv(.tm, .ev) ~ ", rhs)),
                    data = d, ties = "efron"),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  sm <- summary(fit)
  cf <- sm$coefficients
  ci <- sm$conf.int
  rows <- list()
  for (z in lv[-1L]) {
    term <- paste0(gv, z)
    if (!term %in% rownames(cf)) {
      rows[[length(rows) + 1L]] <- data.frame(
        class = z, HR = NA_real_, lo = NA_real_, hi = NA_real_, p = NA_real_,
        stringsAsFactors = FALSE)
      next
    }
    rows[[length(rows) + 1L]] <- data.frame(
      class = z,
      HR = unname(ci[term, "exp(coef)"]),
      lo = unname(ci[term, "lower .95"]),
      hi = unname(ci[term, "upper .95"]),
      p = unname(cf[term, "Pr(>|z|)"]),
      stringsAsFactors = FALSE)
  }
  ph <- tryCatch({
    zph <- survival::cox.zph(fit)
    as.numeric(zph$table["GLOBAL", "p"])
  }, error = function(e) NA_real_)
  list(rows = do.call(rbind, rows), ph = ph, n = nrow(d), events = sum(d$.ev == 1L),
       fit = fit, data = d)
}

.tj_pe_refit_sensitivity <- function(df, systems, prefix, ev, tm, covs, id_col) {
  rows <- list()
  add_hr <- function(sys, tag, idx, extra = "", weights = NULL, gv_use = NULL) {
    gv <- gv_use %||% paste0(prefix, sys)
    d <- df[idx, , drop = FALSE]
    e <- ev[idx]; t <- tm[idx]
    covs2 <- intersect(covs, names(d))
    d$.ev <- as.integer(e); d$.tm <- as.numeric(t)
    keep <- !is.na(d[[gv]]) & !is.na(d$.tm) & d$.tm > 0 & !is.na(d$.ev)
    d <- d[keep, , drop = FALSE]
    if (!nrow(d)) return(invisible())
    lv <- sort(unique(as.character(d[[gv]])))
    if (length(lv) < 2L) return(invisible())
    d[[gv]] <- factor(d[[gv]], levels = lv)
    rhs <- paste(c(gv, covs2), collapse = " + ")
    if (nzchar(extra)) rhs <- paste0(rhs, extra)
    fit <- tryCatch(
      survival::coxph(stats::as.formula(paste0("survival::Surv(.tm, .ev) ~ ", rhs)),
                      data = d, ties = "efron", weights = weights[keep]),
      error = function(e) NULL)
    if (is.null(fit)) return(invisible())
    sm <- summary(fit)
    for (z in lv[-1L]) {
      term <- paste0(gv, z)
      if (!term %in% rownames(sm$coefficients)) next
      rows[[length(rows) + 1L]] <<- data.frame(
        system = sys, analysis = tag, class = z,
        HR = unname(sm$conf.int[term, "exp(coef)"]),
        lo = unname(sm$conf.int[term, "lower .95"]),
        hi = unname(sm$conf.int[term, "upper .95"]),
        p = unname(sm$coefficients[term, "Pr(>|z|)"]),
        n = nrow(d), events = sum(d$.ev == 1L),
        stringsAsFactors = FALSE)
    }
  }
  all_idx <- seq_len(nrow(df))
  for (sys in systems) {
    add_hr(sys, "S0_main", all_idx)
    if ("Pregestational_DM" %in% names(df)) {
      dm <- suppressWarnings(as.numeric(df$Pregestational_DM))
      add_hr(sys, "S3_exclude_DM", which(is.na(dm) | dm == 0))
    }
    if ("Chronic_HTN" %in% names(df)) {
      hb <- suppressWarnings(as.numeric(df$Chronic_HTN))
      add_hr(sys, "S4_exclude_HBP", which(is.na(hb) | hb == 0))
    }
    cc_cols <- intersect(c(covs, paste0(prefix, sys)), names(df))
    cc <- which(stats::complete.cases(df[, cc_cols, drop = FALSE]))
    add_hr(sys, "S5_complete_case", cc)
    add_hr(sys, "S9a_linear_time", all_idx, extra = " + .tm")
    add_hr(sys, "S9b_cubic_time", all_idx, extra = " + .tm + I(.tm^3)")
  }
  if (!length(rows)) return(data.frame())
  out <- do.call(rbind, rows)
  out$p_bh <- NA_real_
  grp <- interaction(out$system, out$analysis, drop = TRUE)
  for (g in levels(grp)) {
    i <- which(grp == g)
    out$p_bh[i] <- stats::p.adjust(out$p[i], method = "BH")
  }
  out
}

.tj_pe_pp_weights <- function(df, sys, prefix, id_col, unit_root) {
  pp_path <- file.path(unit_root, "results", "trajectories", paste0("posterior_", sys, ".csv"))
  if (!file.exists(pp_path)) return(NULL)
  p <- utils::read.csv(pp_path, stringsAsFactors = FALSE)
  gv <- paste0(prefix, sys)
  if (!gv %in% names(df) || !id_col %in% names(df)) return(NULL)
  lv <- as.integer(sub("^T", "", as.character(df[[gv]])))
  ri <- match(as.character(df[[id_col]]), as.character(p$id))
  wcols <- setdiff(names(p), "id")
  wmat <- as.matrix(p[, wcols, drop = FALSE])
  w <- rep(NA_real_, nrow(df))
  ok <- !is.na(ri) & !is.na(lv) & lv >= 1L & lv <= ncol(wmat)
  w[ok] <- wmat[cbind(ri[ok], lv[ok])]
  pmax(w, 0.1)
}

.tj_pe_class_levels <- function(x) {
  u <- unique(as.character(x[!is.na(x) & nzchar(as.character(x))]))
  num <- suppressWarnings(as.integer(sub("^T", "", u)))
  if (length(u) && all(is.finite(num))) u[order(num)] else sort(u)
}

.tj_pe_wald_p <- function(est, se) {
  est <- suppressWarnings(as.numeric(est)[1L])
  se <- suppressWarnings(as.numeric(se)[1L])
  if (!is.finite(est) || !is.finite(se) || se <= 0) return(NA_real_)
  2 * stats::pnorm(-abs(est / se))
}

.tj_pe_cox_trend_p <- function(d, covs, extra = "", weights = NULL) {
  covs2 <- intersect(as.character(covs), names(d))
  rhs <- paste(c(".score", covs2), collapse = " + ")
  if (nzchar(extra)) rhs <- paste0(rhs, extra)
  fit <- tryCatch({
    fml <- stats::as.formula(paste0("survival::Surv(.tm, .ev) ~ ", rhs))
    if (is.null(weights)) survival::coxph(fml, data = d, ties = "efron")
    else survival::coxph(fml, data = d, ties = "efron", weights = weights)
  }, error = function(e) NULL)
  if (is.null(fit)) return(NA_real_)
  sm <- tryCatch(summary(fit), error = function(e) NULL)
  if (is.null(sm) || !".score" %in% rownames(sm$coefficients)) return(NA_real_)
  p <- unname(sm$coefficients[".score", "Pr(>|z|)"])
  if (is.finite(p)) p else NA_real_
}

.tj_pe_cross_class <- function(df, sys, bl, wave_sfx) {
  pair <- as.character(unlist(bl$index_pairs[[sys]]))
  if (length(pair) < 2L) return(NULL)
  w1 <- as.integer(bl$waves %||% 1L)[1L]
  cols <- paste0(pair, wave_sfx, w1)
  if (!all(cols %in% names(df))) return(NULL)
  a <- as.numeric(df[[cols[[1L]]]])
  b <- as.numeric(df[[cols[[2L]]]])
  hi_a <- !is.na(a) & a > stats::median(a, na.rm = TRUE)
  hi_b <- !is.na(b) & b > stats::median(b, na.rm = TRUE)
  lab <- ifelse(is.na(a) | is.na(b), NA_character_,
                paste0("T", 1L + as.integer(hi_a) + 2L * as.integer(hi_b)))
  factor(lab, levels = paste0("T", 1:4))
}

# P trend：同一敏感性规格下，把有序类别记分（T1=1 … 末类=K）作连续项的 Wald P
.tj_pe_sens_trend_p <- function(df, sys, an, prefix, ev, tm, covs, id_col,
                                unit_root, bl, cr, wave_sfx) {
  gv <- paste0(prefix, sys)
  d0 <- df
  if (identical(an, "S10_cross_class")) {
    cc <- .tj_pe_cross_class(d0, sys, bl, wave_sfx)
    if (is.null(cc)) return(NA_real_)
    gv <- ".cc"
    d0[[gv]] <- cc
  }
  if (!gv %in% names(d0)) return(NA_real_)
  idx <- seq_len(nrow(d0))
  if (identical(an, "S3_exclude_DM") && "Pregestational_DM" %in% names(d0)) {
    dm <- suppressWarnings(as.numeric(d0$Pregestational_DM))
    idx <- which(is.na(dm) | dm == 0)
  } else if (identical(an, "S4_exclude_HBP") && "Chronic_HTN" %in% names(d0)) {
    hb <- suppressWarnings(as.numeric(d0$Chronic_HTN))
    idx <- which(is.na(hb) | hb == 0)
  } else if (identical(an, "S5_complete_case")) {
    cc_cols <- intersect(c(covs, gv), names(d0))
    idx <- if (length(cc_cols)) which(stats::complete.cases(d0[, cc_cols, drop = FALSE])) else idx
  }
  lv <- .tj_pe_class_levels(d0[[gv]][idx])
  if (length(lv) < 2L) return(NA_real_)

  if (identical(an, "S8_cloglog_interval")) {
    if (!exists("tj_cloglog_fit", mode = "function")) return(NA_real_)
    dfr <- d0[idx, , drop = FALSE]
    vcols <- intersect(as.character((bl$outcome$primary$visit_time_cols %||%
      c("tvisit_w1", "tvisit_w2", "tvisit_w3"))), names(dfr))
    half <- as.numeric((bl$sensitivity %||% list())$interval_half_months %||% 2)
    ww <- if (length(vcols) >= 2L && exists("tj_interval_windows", mode = "function")) {
      tj_interval_windows(dfr, vcols, ev[idx], tm[idx])
    } else {
      tt <- as.numeric(tm[idx])
      data.frame(L = pmax(0, tt - half), R = tt + half)
    }
    evv <- as.integer(ev[idx]); evv[is.na(evv)] <- 0L
    ww$R[evv == 0L] <- NA_real_
    ww$L[evv == 0L] <- pmax(0, as.numeric(tm[idx])[evv == 0L])
    ww$L[!is.finite(ww$L) | ww$L < 0] <- 0
    dfr$.score <- match(as.character(dfr[[gv]]), lv)
    dfr$.tj_L <- ww$L
    dfr$.tj_R <- ww$R
    keep <- !is.na(dfr$.score) & !is.na(dfr$.tj_L) & dfr$.tj_L >= 0 &
      (is.na(dfr$.tj_R) | dfr$.tj_R >= dfr$.tj_L)
    dfr <- dfr[keep, , drop = FALSE]
    if (nrow(dfr) < 10L) return(NA_real_)
    covs2 <- intersect(as.character(covs), names(dfr))
    rhs <- paste0(
      "survival::Surv(.tj_L, .tj_R, type='interval2') ~ .score",
      if (length(covs2)) paste0(" + ", paste(covs2, collapse = " + ")) else "")
    r <- tryCatch(tj_cloglog_fit(dfr, rhs), error = function(e) NULL)
    if (is.null(r) || !".score" %in% names(r$est)) return(NA_real_)
    return(.tj_pe_wald_p(r$est[".score"], sqrt(r$var[".score", ".score"])))
  }

  if (identical(an, "FineGray")) {
    if (!requireNamespace("cmprsk", quietly = TRUE)) return(NA_real_)
    death_col <- as.character(cr$death_event_col %||% "death_event")[1L]
    death_tcol <- as.character(cr$death_time_col %||% "death_time_m")[1L]
    cause <- as.integer(cr$cause %||% 1L)[1L]
    cencode <- as.integer(cr$cencode %||% 0L)[1L]
    death_cause <- as.integer(cr$death_cause %||% 2L)[1L]
    if (!death_col %in% names(d0)) return(NA_real_)
    d <- d0
    d$.tj_ev <- as.integer(ev)
    d$.tj_tm <- as.numeric(tm)
    d_ev <- as.integer(d[[death_col]])
    d$.tj_fs <- ifelse(d$.tj_ev == 1L, cause,
                       ifelse(!is.na(d_ev) & d_ev == 1L, death_cause, cencode))
    if (nzchar(death_tcol) && death_tcol %in% names(d)) {
      d_tm <- as.numeric(d[[death_tcol]])
      is_comp <- d$.tj_fs == death_cause
      bad <- is_comp & (is.na(d_tm) | d_tm <= 0)
      d$.tj_fs[bad] <- cencode
      is_comp <- d$.tj_fs == death_cause
      d$.tj_tm[is_comp] <- d_tm[is_comp]
    }
    d$.score <- match(as.character(d[[gv]]), lv)
    keep <- !is.na(d$.score) & !is.na(d$.tj_tm) & d$.tj_tm > 0 & !is.na(d$.tj_fs)
    d <- d[keep, , drop = FALSE]
    if (nrow(d) < 10L) return(NA_real_)
    covs2 <- intersect(as.character(covs), names(d))
    cov1 <- cbind(.score = d$.score)
    if (length(covs2)) {
      mm <- tryCatch(
        stats::model.matrix(
          stats::as.formula(paste("~", paste(covs2, collapse = " + "))),
          data = d),
        error = function(e) NULL)
      if (is.null(mm)) return(NA_real_)
      mm <- mm[, setdiff(colnames(mm), "(Intercept)"), drop = FALSE]
      cov1 <- cbind(cov1, mm)
    }
    fit <- tryCatch(
      cmprsk::crr(ftime = d$.tj_tm, fstatus = d$.tj_fs, cov1 = cov1,
                  failcode = cause, cencode = cencode),
      error = function(e) NULL)
    if (is.null(fit) || is.null(fit$coef) || !length(fit$coef)) return(NA_real_)
    v <- as.matrix(fit$var)
    nm <- names(fit$coef)
    if (is.null(nm) || !length(nm)) nm <- colnames(cov1)
    i <- match(".score", nm)
    if (is.na(i)) i <- 1L
    return(.tj_pe_wald_p(fit$coef[[i]], sqrt(v[i, i])))
  }

  d <- d0[idx, , drop = FALSE]
  d$.ev <- as.integer(ev[idx])
  d$.tm <- as.numeric(tm[idx])
  d$.score <- match(as.character(d[[gv]]), lv)
  keep <- !is.na(d$.score) & !is.na(d$.tm) & d$.tm > 0 & !is.na(d$.ev)
  w <- NULL
  if (identical(an, "S7_PP_weighted")) {
    w_all <- .tj_pe_pp_weights(d0, sys, prefix, id_col, unit_root)
    if (is.null(w_all)) return(NA_real_)
    w <- w_all[idx][keep]
  }
  d <- d[keep, , drop = FALSE]
  if (nrow(d) < 10L) return(NA_real_)
  extra <- if (identical(an, "S9a_linear_time")) " + .tm"
    else if (identical(an, "S9b_cubic_time")) " + .tm + I(.tm^3)"
    else ""
  .tj_pe_cox_trend_p(d, covs, extra = extra, weights = w)
}

.tj_pe_discrim <- function(df, systems, prefix, ev, tm, n_boot = 200L) {
  d <- df
  d$.ev <- as.integer(ev)
  d$.tm <- as.numeric(tm)
  d <- d[!is.na(d$.tm) & d$.tm > 0 & !is.na(d$.ev), , drop = FALSE]
  bc <- intersect("Age", names(d))
  if (!length(bc)) return(NULL)
  bfit <- tryCatch(
    survival::coxph(survival::Surv(.tm, .ev) ~ Age, data = d, x = TRUE),
    error = function(e) NULL)
  if (is.null(bfit)) return(NULL)
  b_lp <- as.numeric(stats::predict(bfit, type = "lp"))
  b_c <- survival::concordance(bfit)$concordance
  lp_map <- list(); c_map <- list()
  for (sys in systems) {
    gv <- paste0(prefix, sys)
    if (!gv %in% names(d)) next
    d$.cls <- factor(d[[gv]])
    fit <- tryCatch(
      survival::coxph(survival::Surv(.tm, .ev) ~ .cls + Age, data = d, x = TRUE),
      error = function(e) NULL)
    if (is.null(fit)) next
    lp_map[[sys]] <- as.numeric(stats::predict(fit, type = "lp"))
    c_map[[sys]] <- survival::concordance(fit)$concordance
  }
  nri_idi <- function(pb, pf, ev1) {
    up_e <- sum(pf[ev1] > pb[ev1] + 0.01); dn_e <- sum(pf[ev1] < pb[ev1] - 0.01)
    up_n <- sum(pf[!ev1] > pb[!ev1] + 0.01); dn_n <- sum(pf[!ev1] < pb[!ev1] - 0.01)
    nri <- (up_e - dn_e) / max(1L, sum(ev1)) + (dn_n - up_n) / max(1L, sum(!ev1))
    idi <- mean(pf[ev1] - pb[ev1]) - mean(pf[!ev1] - pb[!ev1])
    c(nri = nri, idi = idi)
  }
  ev1 <- d$.ev == 1L
  pb <- stats::plogis(b_lp)
  extra <- lapply(lp_map, function(lp) nri_idi(pb, stats::plogis(lp), ev1))

  # bootstrap CI / paired difference（C-statistic、NRI、IDI 同一套重抽样）
  set.seed(42L)
  boot_c <- list(base = numeric(n_boot))
  boot_nri <- list(); boot_idi <- list()
  for (sys in names(lp_map)) {
    boot_c[[sys]] <- numeric(n_boot)
    boot_nri[[sys]] <- numeric(n_boot)
    boot_idi[[sys]] <- numeric(n_boot)
  }
  boot_dc <- lapply(lp_map, function(...) numeric(n_boot))
  if (length(lp_map) >= 2L) {
    boot_pair <- numeric(n_boot)
    boot_nri_pair <- numeric(n_boot)
    boot_idi_pair <- numeric(n_boot)
  } else {
    boot_pair <- NULL
    boot_nri_pair <- NULL
    boot_idi_pair <- NULL
  }
  tm_v <- d$.tm; ev_v <- d$.ev
  sys_ord <- names(lp_map)
  for (i in seq_len(n_boot)) {
    k <- sample.int(nrow(d), replace = TRUE)
    sb <- tryCatch(survival::concordance(
      survival::Surv(tm_v[k], ev_v[k]) ~ b_lp[k], reverse = TRUE)$concordance,
      error = function(e) NA_real_)
    boot_c$base[i] <- sb
    cs <- c(); ns <- c(); ids <- c()
    evb <- ev_v[k] == 1L
    pbb <- stats::plogis(b_lp[k])
    for (sys in sys_ord) {
      ss <- tryCatch(survival::concordance(
        survival::Surv(tm_v[k], ev_v[k]) ~ lp_map[[sys]][k], reverse = TRUE)$concordance,
        error = function(e) NA_real_)
      boot_c[[sys]][i] <- ss
      boot_dc[[sys]][i] <- ss - sb
      cs[sys] <- ss
      ni <- nri_idi(pbb, stats::plogis(lp_map[[sys]][k]), evb)
      boot_nri[[sys]][i] <- unname(ni[["nri"]])
      boot_idi[[sys]][i] <- unname(ni[["idi"]])
      ns[sys] <- unname(ni[["nri"]])
      ids[sys] <- unname(ni[["idi"]])
    }
    if (!is.null(boot_pair) && length(cs) >= 2L) {
      boot_pair[i] <- cs[[1L]] - cs[[2L]]
      boot_nri_pair[i] <- ns[[1L]] - ns[[2L]]
      boot_idi_pair[i] <- ids[[1L]] - ids[[2L]]
    }
  }
  .ci <- function(x) {
    x <- x[is.finite(x)]
    if (length(x) < 50L) return(c(NA_real_, NA_real_))
    as.numeric(stats::quantile(x, c(0.025, 0.975), names = FALSE))
  }
  .p_diff <- function(x) {
    x <- x[is.finite(x)]
    if (length(x) < 50L) return(NA_real_)
    2 * min(mean(x >= 0), mean(x <= 0))
  }
  .fmt_c <- function(est, draws, digits = 3L) {
    ci <- .ci(draws)
    fmt <- paste0("%.", digits, "f")
    if (!all(is.finite(ci))) sprintf(fmt, est)
    else sprintf(paste0(fmt, " (", fmt, ", ", fmt, ")"), est, ci[1], ci[2])
  }
  syss <- names(lp_map)
  rows <- list()
  addm <- function(metric, vals, diff, p) {
    rec <- list(Metric = metric)
    rec[[.tj_pe_disp(syss[[1L]])]] <- vals[[1L]]
    if (length(syss) >= 2L) rec[[.tj_pe_disp(syss[[2L]])]] <- vals[[2L]]
    rec$Difference <- diff
    rec$`P value` <- p
    rows[[length(rows) + 1L]] <<- as.data.frame(rec, stringsAsFactors = FALSE, check.names = FALSE)
  }
  cvals <- vapply(syss, function(s) .fmt_c(c_map[[s]], boot_c[[s]], 3L), character(1))
  nri_vals <- vapply(syss, function(s) .fmt_c(extra[[s]][["nri"]], boot_nri[[s]], 3L), character(1))
  idi_vals <- vapply(syss, function(s) .fmt_c(extra[[s]][["idi"]], boot_idi[[s]], 4L), character(1))
  if (length(syss) >= 2L) {
    dc <- c_map[[syss[[1L]]]] - c_map[[syss[[2L]]]]
    dci <- .ci(boot_pair)
    dtxt <- if (all(is.finite(dci))) sprintf("%.3f (%.3f, %.3f)", dc, dci[1], dci[2]) else sprintf("%.3f", dc)
    addm("C-statistic", as.list(cvals), dtxt, .tj_pe_p(.p_diff(boot_pair)))
    dn <- extra[[syss[[1L]]]][["nri"]] - extra[[syss[[2L]]]][["nri"]]
    dnci <- .ci(boot_nri_pair)
    dntxt <- if (all(is.finite(dnci))) sprintf("%.3f (%.3f, %.3f)", dn, dnci[1], dnci[2]) else sprintf("%.3f", dn)
    addm("NRI", as.list(nri_vals), dntxt, .tj_pe_p(.p_diff(boot_nri_pair)))
    di <- extra[[syss[[1L]]]][["idi"]] - extra[[syss[[2L]]]][["idi"]]
    dici <- .ci(boot_idi_pair)
    ditxt <- if (all(is.finite(dici))) sprintf("%.4f (%.4f, %.4f)", di, dici[1], dici[2]) else sprintf("%.4f", di)
    addm("IDI", as.list(idi_vals), ditxt, .tj_pe_p(.p_diff(boot_idi_pair)))
  } else {
    addm("C-statistic", as.list(cvals), "-", "-")
    addm("NRI", as.list(nri_vals), "-", "-")
    addm("IDI", as.list(idi_vals), "-", "-")
  }
  list(
    table = do.call(rbind, rows),
    base_c = b_c,
    base_txt = .fmt_c(b_c, boot_c$base),
    n = nrow(d)
  )
}

#' 重算并写出一个 unit 的 11 张发表表
tj_pe_rebuild_tables <- function(unit_root, checkpoint = NULL, ctx = NULL) {
  unit_root <- normalizePath(unit_root, winslash = "/", mustWork = TRUE)
  root <- Sys.getenv("BLOCK_REPO_ROOT", unset = "")
  if (!nzchar(root) || !dir.exists(root)) {
    root <- if (dir.exists("/mnt/e/01block/01Block-new-Final")) "/mnt/e/01block/01Block-new-Final"
    else getwd()
  }
  Sys.setenv(MEDICAL_BLOCKS_ROOT = root, BLOCK_REPO_ROOT = root)
  suppressMessages({
    if (!exists("sci_xlsx_single_header_booktabs", mode = "function"))
      source(file.path(root, "R/utils.R"), local = FALSE)
    source(file.path(root, "R/literature_trajectory_joint.R"), local = FALSE)
    if (!exists("tj_joint_fmt_hr", mode = "function"))
      source(file.path(root, "R/tj_joint_lit_digits.R"), local = FALSE)
    if (!exists("tj_lit_merge_ic", mode = "function"))
      source(file.path(root, "R/literature_trajectory_joint_pub.R"), local = FALSE)
    if (!exists("pub_xlsx_strip", mode = "function"))
      source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)
  })
  if (!requireNamespace("survival", quietly = TRUE))
    stop("需要 survival", call. = FALSE)

  if (is.null(ctx)) {
    if (is.null(checkpoint)) {
      cands <- list.files(file.path(unit_root, "checkpoints"),
                          pattern = "step09_tj_lit_export\\.rds$", full.names = TRUE)
      if (!length(cands))
        cands <- list.files(file.path(unit_root, "checkpoints"),
                            pattern = "step08_tj_pub_export\\.rds$", full.names = TRUE)
      if (!length(cands)) stop("找不到检查点: ", unit_root, call. = FALSE)
      checkpoint <- cands[[1L]]
    }
    obj <- readRDS(checkpoint)
    ctx <- obj$ctx %||% obj
  }
  if (exists("pipeline_apply_pub_digits", mode = "function"))
    pipeline_apply_pub_digits(ctx$config)

  bl <- ctx$config$joint_trajectory
  pub <- bl$pub %||% list()
  labels <- pub$table1_labels %||% list()
  if (is.null(names(labels)) || !length(names(labels))) labels <- list()
  labels <- utils::modifyList(
    as.list(labels),
    list(SBP = "SBP, mmHg", DBP = "DBP, mmHg", MAP = "MAP, mmHg",
         Age = "Age, years", BMI = "BMI, kg/m\u00b2")
  )
  id_col <- bl$id_column %||% "id"
  prefix <- bl$group_col_prefix %||% "grp_"
  df <- ctx$data$cleaned %||% ctx$data$imputed %||% ctx$data$raw
  df_miss <- df
  waves <- as.integer(bl$waves %||% 1:3)
  wave_sfx <- as.character(bl$wave_suffix %||% "_w")[1L]
  systems <- names(bl$index_pairs)
  if (!length(systems)) systems <- names(ctx$results$tj_gbmtm)
  if (length(systems) > 2L) systems <- systems[1:2]
  olabel <- trimws(as.character(ctx$config$attrition$fork_case_label %||% "Preeclampsia")[1L])
  prim <- ctx$results$tj_outcome_pe %||% ctx$results$tj_outcome_primary
  ev <- as.integer(prim$event %||% df$pe_event)
  tm <- as.numeric(prim$time %||% df$pe_time_gw)
  n_all <- nrow(df)
  n_case <- sum(ev == 1L, na.rm = TRUE)
  n_ctrl <- sum(ev == 0L, na.rm = TRUE)
  ms <- .tj_pe_model_sets(ctx)
  cov4 <- as.character(ms$model4 %||% character(0))

  cont_vars <- intersect(as.character(pub$table1_cont %||%
    c("Age", "BMI", "MAP", "SBP", "DBP", "SII_w1", "NLR_w1", "PLR_w1")), names(df))
  expo_vars <- intersect(c("SII_w1", "NLR_w1", "PLR_w1"), names(df))
  # 本锚指标置前，其余暴露随后；一律放在基线表最下方
  anc <- unique(unlist(bl$index_pairs[systems]))
  expo_vars <- unique(c(intersect(paste0(anc, wave_sfx, "1"), expo_vars), expo_vars))
  cont_vars <- unique(c(setdiff(cont_vars, expo_vars), expo_vars))
  cat_vars <- intersect(as.character(pub$table1_cat %||%
    c("Primiparity", "Aspirin", "Obesity", "Chronic_HTN", "Pregestational_DM",
      "CKD_history", "Autoimmune", "Multiple_gestation", "IVF")), names(df))
  cat_vars <- setdiff(cat_vars, c("Group_ABC", "History_PE", "Family_PE"))
  if ("Aspirin_adherence" %in% names(df) && !"Aspirin_adherence" %in% cat_vars)
    cat_vars <- c(cat_vars, "Aspirin_adherence")

  TD <- file.path(unit_root, "summary_results", "Tables")
  dir.create(TD, recursive = TRUE, showWarnings = FALSE)
  old <- list.files(TD, pattern = "\\.(xlsx|csv)$", full.names = TRUE)
  if (length(old)) unlink(old)

  # ── Table 1 ────────────────────────────────────────────────────────
  t1 <- tj_table1_by_outcome(
    df, ev, cont_vars, cat_vars,
    case_lab = paste0("Incident ", olabel),
    ctrl_lab = paste0("No ", tolower(olabel)),
    var_labels = labels, tail_cont = expo_vars)
  names(t1)[names(t1) == "Variable"] <- "Characteristics"
  .tj_pe_write(
    t1, file.path(TD, "Table 1 - baseline characteristics by outcome.xlsx"),
    paste0("Table 1. Baseline characteristics of the study population stratified by incident ",
           olabel, " status"),
    c("Continuous variables: median [IQR]; categorical variables: n (%).",
      "P values: Wilcoxon rank-sum test for continuous variables; chi-square test for categorical variables when every expected count was at least 5, otherwise Fisher exact test.",
      "SMD = absolute standardized mean difference (event vs non-event).",
      "Exposure indices (wave 1) are listed at the bottom; later waves are summarised in Table S1."))

  # ── Table 2 / 3 ────────────────────────────────────────────────────
  for (k in seq_along(systems)) {
    sys <- systems[[k]]
    gv <- paste0(prefix, sys)
    if (!gv %in% names(df)) next
    tk <- tj_table1_by_class(
      df, gv, cont_vars, cat_vars,
      class_order = sort(unique(as.character(df[[gv]]))),
      var_labels = labels, event = ev, case_lab = olabel, tail_cont = expo_vars)
    names(tk)[names(tk) == "Variable"] <- "Characteristics"
    dest <- if (k == 1L)
      "Table 2 - baseline by trajectory class system 1.xlsx"
    else
      "Table 3 - baseline by trajectory class system 2.xlsx"
    title <- paste0("Table ", k + 1L, ". Baseline characteristics of participants stratified by ",
                    .tj_pe_disp(sys), " joint trajectory groups")
    .tj_pe_write(
      tk, file.path(TD, dest), title,
      c("Continuous variables: median [IQR]; categorical variables: n (%).",
        "P values: Kruskal-Wallis test for continuous variables; chi-square test for categorical variables when every expected count was at least 5, otherwise Fisher exact test.",
        "SMD = maximum absolute pairwise standardized mean difference across trajectory groups.",
        "T1 is the class with the lowest crude event rate; later classes are ordered by increasing event rate.",
        "Exposure indices (wave 1) are listed at the bottom; later waves are summarised in Table S1.",
        paste0("Incident ", olabel, " is shown for description and was not used to fit the trajectory model.")))
  }

  # ── Table S1 wave descriptives ─────────────────────────────────────
  inds <- unique(unlist(lapply(bl$index_pairs[systems], as.character)))
  s3 <- tj_lit_wave_desc_table(df, inds, waves, id_col = id_col, wave_suffix = wave_sfx)
  vis <- vapply(waves, function(w) {
    cn <- paste0("tvisit_w", w)
    if (!cn %in% names(df)) return(NA_real_)
    stats::median(as.numeric(df[[cn]]), na.rm = TRUE)
  }, numeric(1))
  vis_txt <- if (all(is.finite(vis)))
    paste0("Wave ", waves, " = scheduled visit at ", vis, " gestational weeks", collapse = "; ")
  else "Wave = scheduled visit order (1-3)."
  wave_no <- as.integer(sub("^Wave ", "", as.character(s3$Wave)))
  visit_lab <- vapply(wave_no, function(w) {
    ww <- vis[match(w, waves)]
    if (is.finite(ww)) sprintf("Wave %s (%s gestational weeks)", w, ww)
    else paste0("Wave ", w)
  }, character(1))
  s3 <- data.frame(
    Wave = wave_no,
    Visit = visit_lab,
    N = s3$N, Mean = s3$Mean, SD = s3$SD, Median = s3$Median,
    Q1 = s3$Q1, Q3 = s3$Q3, Min = s3$Min, Max = s3$Max,
    Variable = s3$Variable,
    stringsAsFactors = FALSE, check.names = FALSE)
  .tj_pe_write(
    s3, file.path(TD, "Table S1 - index descriptive statistics by wave.xlsx"),
    "Table S1. Descriptive statistics of longitudinal indices by wave",
    c(vis_txt,
      "Values are in original (non-standardised) units.",
      "N is the number of participants with a non-missing index at that wave."))

  # ── Table S2 fit indices ───────────────────────────────────────────
  ic_map <- lapply(systems, function(s) ctx$results$tj_gbmtm[[s]]$select$table)
  names(ic_map) <- systems
  k_opt <- vapply(systems, function(s) as.integer(ctx$results$tj_gbmtm[[s]]$K_opt %||% NA_integer_),
                  integer(1))
  names(k_opt) <- systems
  s4 <- tj_lit_merge_ic(ic_map, k_opt)
  s4$Entropy <- vapply(as.numeric(s4$Entropy), function(x)
    if (!is.finite(x)) "NA" else sprintf("%.2f", x), character(1))
  s4$MinAvePP <- vapply(as.numeric(s4$MinAvePP), function(x)
    if (!is.finite(x)) "NA" else sprintf("%.2f", x), character(1))
  s4$MinClassProp <- sprintf("%.2f%%", as.numeric(sub("%", "", s4$MinClassProp)))
  sel_txt <- paste(vapply(names(k_opt), function(s)
    sprintf("%s K = %s", .tj_pe_disp(s), k_opt[[s]]), character(1)), collapse = "; ")
  s4$Selected <- NULL
  s4 <- .tj_pe_align_headers(
    s4,
    c(System = "Method", MinAvePP = "AvePP", MinOCC = "OCC", MinClassProp = "MinClassProp"),
    order = c("Method", "K", "AIC", "BIC", "Entropy", "AvePP", "OCC", "MinClassProp"))
  .tj_pe_write(
    s4, file.path(TD, "Table S2 - model fit indices.xlsx"),
    "Table S2. Model fit indices for group-based multi-trajectory modeling across K = 2-6 trajectory groups",
    c("K = number of joint trajectory classes.",
      "AvePP, OCC and MinClassProp are the minimum values across classes.",
      "Soft gates: AvePP >= 0.70 and MinClassProp >= 5%; among gated solutions the lowest AIC/BIC is preferred.",
      paste0("Selected solution: ", sel_txt, ".")))

  # ── Table S3 detailed Cox ──────────────────────────────────────────
  cox <- ctx$results$tj_cox
  s5_rows <- list()
  for (sys in systems) {
    gv <- paste0(prefix, sys)
    ns <- .tj_pe_class_ns(df, gv, ev)
    lv <- names(ns)
    for (mn in c("model1", "model2", "model3", "model4")) {
      fitinfo <- .tj_pe_fit_cox_hr(df, gv, ev, tm, ms[[mn]] %||% character(0))
      ph <- if (!is.null(fitinfo)) fitinfo$ph else NA_real_
      n_event <- if (!is.null(fitinfo)) fitinfo$events else
        sum(vapply(ns, function(z) as.integer(z$events), integer(1)))
      n_class <- length(lv)
      sub <- cox[cox$system == sys & cox$model == mn, , drop = FALSE]
      p_bh <- if (nrow(sub)) stats::p.adjust(sub$p, method = "BH") else numeric(0)
      names(p_bh) <- sub$class
      # reference
      s5_rows[[length(s5_rows) + 1L]] <- data.frame(
        System = .tj_pe_disp(sys),
        Model = sub("model", "Model ", mn),
        `Trajectory class` = lv[[1L]],
        `Events/N` = paste0(.tj_pe_int(ns[[lv[[1L]]]]$events), "/", .tj_pe_int(ns[[lv[[1L]]]]$n)),
        `HR (95% CI)` = "1.00 (Ref.)",
        `P value` = "",
        `P FDR-adjusted` = "",
        `PH global P` = .tj_pe_p(ph),
        `Statistical Power` = "",
        stringsAsFactors = FALSE, check.names = FALSE)
      for (z in lv[-1L]) {
        hit <- sub[sub$class == z, , drop = FALSE]
        hr_txt <- if (nrow(hit)) .tj_pe_hr(hit$HR[1], hit$lo[1], hit$hi[1]) else "Not estimable"
        pw_txt <- if (identical(hr_txt, "Not estimable") || !nrow(hit)) "" else
          .tj_pe_power_txt(.tj_pe_posthoc_power(hit$HR[1], n_event, n_class))
        s5_rows[[length(s5_rows) + 1L]] <- data.frame(
          System = .tj_pe_disp(sys),
          Model = sub("model", "Model ", mn),
          `Trajectory class` = z,
          `Events/N` = paste0(.tj_pe_int(ns[[z]]$events), "/", .tj_pe_int(ns[[z]]$n)),
          `HR (95% CI)` = hr_txt,
          `P value` = if (nrow(hit)) .tj_pe_p(hit$p[1]) else "-",
          `P FDR-adjusted` = if (z %in% names(p_bh)) .tj_pe_p(p_bh[[z]]) else "-",
          `PH global P` = .tj_pe_p(ph),
          `Statistical Power` = pw_txt,
          stringsAsFactors = FALSE, check.names = FALSE)
      }
    }
  }
  s5 <- do.call(rbind, s5_rows)
  s5$Endpoint <- olabel
  s5 <- .tj_pe_align_headers(
    s5,
    c(System = "Method", `Trajectory class` = "Trajectory",
      `PH global P` = "PH Test P (Global)", `Events/N` = "Events/N (Trajectory)"),
    order = c("Method", "Endpoint", "Model", "Trajectory", "HR (95% CI)",
              "P value", "P FDR-adjusted", "PH Test P (Global)", "Events/N (Trajectory)",
              "Statistical Power"))
  .tj_pe_write(
    s5, file.path(TD, "Table S3 - detailed Cox proportional hazards.xlsx"),
    paste0("Table S3. Detailed Cox proportional hazards results for trajectory groups and incident ",
           olabel),
    c(.tj_pe_model_fn(ms, labels),
      "Time scale = gestational weeks. Reference class T1 = lowest crude event rate.",
      "P FDR-adjusted: Benjamini-Hochberg across non-reference classes within each system and model.",
      "PH global P: Schoenfeld residual test for the corresponding Cox model.",
      "Statistical Power: post hoc Schoenfeld estimate for each non-reference class versus T1, using the observed HR, total events in that model, two-sided alpha 0.05, and allocation probability 1/K, where K is the number of trajectory classes. Reference rows are blank. Values at or above 99.95% are shown as 100%.",
      "Covariates were complete in the analytic sample; estimates are from a single Cox fit on that sample."))

  # ── Table S4 subgroup ──────────────────────────────────────────────
  # 排除层与 Table S5 同一敏感性拟合，避免同模型 CI 末位漂移
  refit_shared <- .tj_pe_refit_sensitivity(df, systems, prefix, ev, tm, cov4, id_col)
  sg <- ctx$results$tj_subgroup
  pint <- ctx$results$tj_p_interaction
  s6_rows <- list()
  if (!is.null(sg) && nrow(sg)) {
    zero_event_sub <- unique(paste(sg$system, sg$subgroup, sep = "|")[sg$events == 0L])
    for (i in seq_len(nrow(sg))) {
      hr_use <- sg$HR[i]; lo_use <- sg$lo[i]; hi_use <- sg$hi[i]; p_use <- sg$p[i]
      lv_i <- as.character(sg$level[i])
      sub_i <- as.character(sg$subgroup[i])
      tag <- NA_character_
      if (identical(sub_i, "Chronic_HTN") && lv_i %in% c("No", "0")) tag <- "S4_exclude_HBP"
      if (identical(sub_i, "Pregestational_DM") && lv_i %in% c("No", "0")) tag <- "S3_exclude_DM"
      if (!is.na(tag) && nrow(refit_shared)) {
        hit_r <- refit_shared[
          refit_shared$system == sg$system[i] &
            refit_shared$analysis == tag &
            refit_shared$class == as.character(sg$class[i]),
          , drop = FALSE]
        if (nrow(hit_r)) {
          hr_use <- hit_r$HR[1]; lo_use <- hit_r$lo[1]
          hi_use <- hit_r$hi[1]; p_use <- hit_r$p[1]
        }
      }
      hr_txt <- if (identical(as.character(sg$status[i]), "NE") ||
                    !is.finite(hr_use) || hr_use > 50 ||
                    !is.finite(hi_use) || sg$events[i] == 0L)
        "Not estimable" else .tj_pe_hr(hr_use, lo_use, hi_use)
      p_txt <- if (identical(hr_txt, "Not estimable")) "-" else .tj_pe_p(p_use)
      key <- paste(sg$system[i], sg$subgroup[i], sep = "|")
      pi <- NA_real_
      if (!is.null(pint) && nrow(pint)) {
        hit <- pint[pint$system == sg$system[i] & pint$subgroup == sg$subgroup[i], , drop = FALSE]
        if (nrow(hit)) pi <- hit$p_interaction[1]
      }
      # 交互 P 属于整个亚组；与原文补充表一样，同一亚组的每一行都写同一个 P
      show_pi <- sg$subgroup[i] != "Overall"
      pi_txt <- if (!isTRUE(show_pi)) "" else if (key %in% zero_event_sub) "Not estimable" else .tj_pe_p(pi)
      s6_rows[[length(s6_rows) + 1L]] <- data.frame(
        System = .tj_pe_disp(sg$system[i]),
        Subgroup = .tj_pe_disp(sg$subgroup[i]),
        Level = as.character(sg$level[i]),
        N = .tj_pe_int(sg$n[i]),
        Events = .tj_pe_int(sg$events[i]),
        Class = as.character(sg$class[i]),
        `HR (95% CI)` = hr_txt,
        `P value` = p_txt,
        `P for interaction` = pi_txt,
        stringsAsFactors = FALSE, check.names = FALSE)
    }
  }
  s6 <- do.call(rbind, s6_rows)
  s6$Endpoint <- olabel
  s6 <- .tj_pe_align_headers(
    s6,
    c(System = "Method", Level = "Subgroup Value", Class = "Variable",
      `HR (95% CI)` = "HR CI", `P value` = "P display",
      `P for interaction` = "P Interaction"),
    order = c("Method", "Endpoint", "Subgroup", "Subgroup Value", "N", "Events",
              "Variable", "HR CI", "P display", "P Interaction"))
  .tj_pe_write(
    s6, file.path(TD, "Table S4 - subgroup analysis with interaction P.xlsx"),
    paste0("Table S4. Subgroup analysis with interaction P values for trajectory groups and incident ",
           olabel),
    c(paste0("Subgroup Cox models use the Model 4 covariate set, omitting the stratifying variable. ",
             .tj_pe_model_fn(ms, labels)),
      "Not estimable = no events in the stratum or quasi-complete separation.",
      "Age groups use the 35-year cutoff. P Interaction is from a class-by-subgroup product term and is repeated on every row of the same subgroup. Overall rows have no interaction P.",
      "All preeclampsia events occurred among participants who received low-dose aspirin; the aspirin-No stratum therefore has 0 events.",
      "When a subgroup level has 0 events, the class-by-subgroup interaction P is shown as Not estimable.",
      "Chronic hypertension No and pregestational diabetes No hazard ratios use the same Model 4 fits as the corresponding exclusion rows in Table S5."))

  # ── Table S5 sensitivity ───────────────────────────────────────────
  sens0 <- ctx$results$tj_sensitivity
  refit <- refit_shared
  # PP-weighted / cloglog / cross-class keep checkpoint (those items ran)
  keep_ck <- c("S7_PP_weighted", "S8_cloglog_interval", "S10_cross_class")
  extra <- if (!is.null(sens0) && nrow(sens0))
    sens0[sens0$analysis %in% keep_ck, , drop = FALSE] else data.frame()
  # overwrite S9 from refit if checkpoint missed a system
  sens_use <- refit
  if (nrow(extra)) {
    extra2 <- extra[, c("system", "analysis", "class", "HR", "lo", "hi", "p", "p_bh")]
    extra2$n <- n_all
    extra2$events <- n_case
    sens_use <- rbind(sens_use, extra2)
  }
  fg <- ctx$results$tj_fg
  if (!is.null(fg) && nrow(fg)) {
    fg4 <- fg[fg$model == "model4", , drop = FALSE]
    if (nrow(fg4)) {
      fg_rows <- data.frame(
        system = fg4$system, analysis = "FineGray", class = fg4$class,
        HR = fg4$sHR, lo = fg4$lo, hi = fg4$hi, p = fg4$p,
        p_bh = stats::ave(fg4$p, fg4$system, FUN = function(z) stats::p.adjust(z, "BH")),
        n = n_all, events = n_case, stringsAsFactors = FALSE)
      sens_use <- rbind(sens_use, fg_rows)
    }
  }
  lab_an <- c(
    S0_main = "Primary analysis",
    S3_exclude_DM = "Exclude pregestational diabetes",
    S4_exclude_HBP = "Exclude chronic hypertension",
    S5_complete_case = "Complete-case analysis",
    S7_PP_weighted = "Posterior-probability weighted Cox",
    S8_cloglog_interval = "Interval-censored complementary log-log",
    S9a_linear_time = "Linear follow-up time effect",
    S9b_cubic_time = "Cubic follow-up time effect",
    S10_cross_class = "Median-split cross-classification",
    FineGray = "Fine-Gray competing risk"
  )
  # S10 class labels
  s10_lab <- function(sys, cl) {
    pair <- as.character(unlist(bl$index_pairs[[sys]]))
    a <- pair[[1L]]; b <- if (length(pair) >= 2L) pair[[2L]] else "B"
    switch(as.character(cl),
           T1 = paste0("Low ", a, " / low ", b),
           T2 = paste0("High ", a, " / low ", b),
           T3 = paste0("Low ", a, " / high ", b),
           T4 = paste0("High ", a, " / high ", b),
           as.character(cl))
  }
  cr <- bl$competing_risk %||% list()
  # add reference rows; P trend only on the last trajectory row of each analysis
  s7_rows <- list()
  analyses <- unique(sens_use$analysis)
  for (sys in systems) {
    for (an in analyses) {
      sub <- sens_use[sens_use$system == sys & sens_use$analysis == an, , drop = FALSE]
      if (!nrow(sub)) next
      if (identical(an, "S10_cross_class")) {
        classes <- c("T1", "T2", "T3", "T4")
      } else {
        gv <- paste0(prefix, sys)
        classes <- .tj_pe_class_levels(df[[gv]])
      }
      p_tr <- .tj_pe_sens_trend_p(
        df, sys, an, prefix, ev, tm, cov4, id_col, unit_root, bl, cr, wave_sfx)
      p_tr_txt <- if (is.finite(p_tr)) .tj_pe_p(p_tr) else "-"
      block <- list()
      block[[length(block) + 1L]] <- data.frame(
        System = .tj_pe_disp(sys),
        `Sensitivity analysis` = unname(lab_an[[an]] %||% an),
        Class = if (identical(an, "S10_cross_class")) s10_lab(sys, classes[[1L]]) else classes[[1L]],
        `HR (95% CI)` = "1.00 (Ref.)",
        `P value` = "",
        `P trend` = "",
        stringsAsFactors = FALSE, check.names = FALSE)
      for (z in classes[-1L]) {
        hit <- sub[sub$class == z, , drop = FALSE]
        block[[length(block) + 1L]] <- data.frame(
          System = .tj_pe_disp(sys),
          `Sensitivity analysis` = unname(lab_an[[an]] %||% an),
          Class = if (identical(an, "S10_cross_class")) s10_lab(sys, z) else z,
          `HR (95% CI)` = if (nrow(hit)) .tj_pe_hr(hit$HR[1], hit$lo[1], hit$hi[1]) else "Not estimable",
          `P value` = if (nrow(hit)) .tj_pe_p(hit$p[1]) else "-",
          `P trend` = "",
          stringsAsFactors = FALSE, check.names = FALSE)
      }
      block[[length(block)]]$`P trend` <- p_tr_txt
      s7_rows <- c(s7_rows, block)
    }
  }
  s7 <- do.call(rbind, s7_rows)
  s7$Endpoint <- olabel
  s7 <- .tj_pe_align_headers(
    s7,
    c(System = "Method", `Sensitivity analysis` = "Sensitivity", Class = "Trajectory",
      `HR (95% CI)` = "HR CI", `P value` = "P display"),
    order = c("Method", "Sensitivity", "Endpoint", "Trajectory",
              "HR CI", "P display", "P trend"))
  n_dm <- sum(as.numeric(df$Pregestational_DM) == 1, na.rm = TRUE)
  n_hbp <- sum(as.numeric(df$Chronic_HTN) == 1, na.rm = TRUE)
  .tj_pe_write(
    s7, file.path(TD, "Table S5 - sensitivity analyses.xlsx"),
    paste0("Table S5. Sensitivity analysis results for trajectory groups and incident ", olabel),
    c(paste0("All sensitivity models use the Model 4 covariate set. ", .tj_pe_model_fn(ms, labels)),
      paste0("Exclude pregestational diabetes removed ", .tj_pe_int(n_dm),
             " participants; exclude chronic hypertension removed ", .tj_pe_int(n_hbp),
             " participants."),
      "Median-split cross-classification uses wave-1 values of the two indices in that system; the reference is both indices at or below the median. These labels are not the GBMTM classes.",
      "Fine-Gray competing event = delivery without preeclampsia.",
      "P trend is the Wald P for an ordered trajectory score (lowest class = 1 through the last class) fitted in the same Model 4 specification and analysis subset as the corresponding sensitivity model. The value is shown on the last trajectory row of each analysis; other rows are blank.",
      "Time scale = gestational weeks. Analytic covariates were complete, so complete-case analysis uses the same sample as the primary analysis.",
      if (!any(sens_use$analysis == "S9a_linear_time" & sens_use$system == systems[[1L]]))
        "Linear follow-up time effect did not converge for the first joint system and is omitted for that system."
      else NULL))

  # ── Table S6 discrimination ────────────────────────────────────────
  disc <- .tj_pe_discrim(df, systems, prefix, ev, tm, n_boot = 200L)
  s8 <- disc$table
  sys_labs <- vapply(systems, .tj_pe_disp, character(1))
  diff_nm <- if (length(sys_labs) >= 2L)
    paste0("Difference ", sys_labs[[1L]], " minus ", sys_labs[[2L]]) else "Difference"
  s8$Endpoint <- olabel
  if ("Difference" %in% names(s8)) names(s8)[names(s8) == "Difference"] <- diff_nm
  s8 <- .tj_pe_align_headers(
    s8, character(0),
    order = c("Endpoint", "Metric", sys_labs, diff_nm, "P value"))
  .tj_pe_write(
    s8, file.path(TD, "Table S6 - discriminative performance.xlsx"),
    "Table S6. Comparison of discriminative performance between the two joint trajectory approaches",
    c(paste0("Base model C-statistic (Age only) = ", disc$base_txt, "."),
      "Each trajectory model adds class indicators to Age.",
      "C-statistic, NRI and IDI confidence intervals and the paired difference P values are from 200 bootstrap resamples (seed 42).",
      "NRI and IDI are category-free comparisons versus the Age-only model; with 53 events they are directional.",
      paste0("Analytic n = ", .tj_pe_int(disc$n), ".")))

  invisible(list(dir = TD, files = list.files(TD, pattern = "\\.xlsx$")))
}
