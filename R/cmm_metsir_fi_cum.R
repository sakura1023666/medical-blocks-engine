###############################################################################
# cmm_metsir_fi_cum.R — Liu 2026 CMM × METS-IR/FI 两波累积与 k-means
#
# 仅由 Blocks/76 的 11–14 经 00common 加载。不改旧 CKM/ELSA/HRS 默认。
# METS-IR 使用论文公式 ln(2G+TG)×BMI/ln(HDL)，禁止改 Blocks/00_index 全局 METSIR。
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

cmm_native_path <- function(p) {
  p <- as.character(p %||% "")[1L]
  if (!nzchar(p)) return(p)
  if (.Platform$OS.type == "windows") {
    p <- sub("^/mnt/g/", "G:/", p, ignore.case = TRUE)
    p <- sub("^/mnt/e/", "E:/", p, ignore.case = TRUE)
  } else {
    p <- sub("^G:/", "/mnt/g/", p, ignore.case = TRUE)
    p <- sub("^E:/", "/mnt/e/", p, ignore.case = TRUE)
    p <- sub("^G:\\\\", "/mnt/g/", p, ignore.case = TRUE)
  }
  p
}

cmm_num <- function(x) suppressWarnings(as.numeric(as.character(x)))

cmm_yes <- function(x) {
  v <- cmm_num(x)
  ifelse(is.na(v), NA_integer_, as.integer(v == 1))
}

cmm_fmt_p <- function(p) {
  p <- suppressWarnings(as.numeric(p))
  if (!is.finite(p)) return("")
  if (p < 0.001) return("<0.001")
  if (p > 0.999) return(">0.999")
  if (exists("pub_format_p", mode = "function")) return(pub_format_p(p))
  sprintf("%.3f", p)
}

cmm_fmt_hr <- function(est, lo, hi) {
  if (!all(is.finite(c(est, lo, hi)))) return("NE")
  sprintf("%.3f (%.3f\u2013%.3f)", est, lo, hi)
}

cmm_index_spec <- function(idx) {
  idx <- as.character(idx)[1L]
  p <- if (exists("cmm_profile", mode = "function")) cmm_profile() else NULL
  lab_m <- if (!is.null(p) && isTRUE(p$active)) p$index_lab else "METS-IR"
  lab_j <- if (!is.null(p) && isTRUE(p$active)) p$joint_lab else "METS-IR-FI"
  if (identical(idx, "FI")) {
    return(list(id = "FI", lab = "FI", w1 = "FI_w1", w3 = "FI_w3",
                cum = "cum_FI", cls = "FI_Class"))
  }
  if (identical(idx, "METS_IR_FI") ||
      (!is.null(p) && isTRUE(p$active) && identical(idx, paste0(p$index_id, "_FI")))) {
    return(list(id = "METS_IR_FI", lab = lab_j, w1 = "METS_IR_FI_w1",
                w3 = "METS_IR_FI_w3", cum = "cum_METS_IR_FI", cls = "METS_IR_FI_Class"))
  }
  if (identical(idx, "METS_IR") || (!is.null(p) && isTRUE(p$multi_index))) {
    return(list(id = "METS_IR", lab = lab_m, w1 = "METS_IR_w1", w3 = "METS_IR_w3",
                cum = "cum_METS_IR", cls = "METS_IR_Class"))
  }
  stop("未知指标: ", idx, call. = FALSE)
}

cmm_read_csv <- function(path) {
  path <- cmm_native_path(path)
  if (!file.exists(path)) stop("找不到数据: ", path, call. = FALSE)
  utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                  fileEncoding = "UTF-8")
}

cmm_pick_qc <- function(d, qc, raw) {
  if (qc %in% names(d)) cmm_num(d[[qc]]) else cmm_num(d[[raw]])
}

cmm_clean_height_m <- function(height) {
  h <- cmm_num(height)
  h[!is.finite(h) | h < 1.2 | h > 2.0] <- NA_real_
  h
}

cmm_clean_bmi <- function(bmi, height) {
  b <- cmm_num(bmi)
  h <- cmm_clean_height_m(height)
  bad <- !is.finite(b) | b < 12 | b > 50 | (!is.na(height) & !is.finite(h))
  b[bad] <- NA_real_
  b
}

cmm_harmonize <- function(d) {
  nm <- names(d)
  sex_col <- nm[grepl("^sex", nm, ignore.case = TRUE)][1L]
  d$ID <- as.character(d$ID)
  if (exists("cmm_htn_flag_overlay", mode = "function")) d <- cmm_htn_flag_overlay(d)
  d$Age <- cmm_num(d$age_w1)
  sex <- cmm_num(d[[sex_col]])
  d$Gender <- factor(ifelse(sex == 1, "Male", ifelse(sex == 2, "Female", NA)),
                     levels = c("Female", "Male"))
  mstat <- cmm_num(d$mstat_w1)
  d$Marital <- factor(ifelse(mstat %in% c(1, 2), "Married",
                             ifelse(is.na(mstat), NA, "Other")),
                      levels = c("Married", "Other"))
  rur <- cmm_num(d$rural_residence_w1)
  d$Residence <- factor(ifelse(rur == 1, "Rural", ifelse(rur == 0, "Urban", NA)),
                        levels = c("Urban", "Rural"))
  edu <- cmm_num(d$raeduc_c)
  d$Education <- factor(
    ifelse(edu %in% c(1, 2, 3), "Below primary",
           ifelse(edu == 4, "Primary",
                  ifelse(edu == 5, "Middle school",
                         ifelse(edu %in% 6:10, "High school and above", NA)))),
    levels = c("Below primary", "Primary", "Middle school", "High school and above")
  )
  d$Smoke <- factor(ifelse(cmm_num(d$smoke_now_w1) == 1, "Current",
                           ifelse(is.na(cmm_num(d$smoke_now_w1)), NA, "No")),
                    levels = c("No", "Current"))
  d$Drink <- factor(ifelse(cmm_num(d$drink_lastyr_w1) == 1, "Current",
                           ifelse(is.na(cmm_num(d$drink_lastyr_w1)), NA, "No")),
                    levels = c("No", "Current"))
  yn <- function(col) {
    v <- cmm_num(d[[col]])
    factor(ifelse(v == 1, "Yes", ifelse(v == 0, "No", NA)), levels = c("No", "Yes"))
  }
  d$Hypertension <- yn("dx_hypertension_w1")
  d$Liver_disease <- yn("dx_liver_w1")
  d$Kidney_disease <- yn("dx_kidney_w1")
  d$Dyslipidemia <- yn("dx_dyslip_w1")
  d$Antihypertensive <- yn("rx_antihyp_w1")
  d$Glucose_lowering <- yn("rx_glucose_w1")
  d$Lipid_lowering <- yn("rx_lipid_w1")
  d$Height_m <- cmm_clean_height_m(d$height_w1)
  d$Weight_kg <- cmm_num(d$weight_w1)
  d$BMI <- cmm_clean_bmi(d$bmi_w1, d$height_w1)
  # 取数说明：公式原值含测量学不可能尾；分析用 _qc（glu 20-600, tg 10-2000, hdl 10-150, BMI 12-50）
  d$METS_IR_w1_raw <- cmm_num(d$metsir_w1)
  d$METS_IR_w3_raw <- cmm_num(d$metsir_w3)
  d$METS_IR_w1 <- cmm_pick_qc(d, "metsir_w1_qc", "metsir_w1")
  d$METS_IR_w3 <- cmm_pick_qc(d, "metsir_w3_qc", "metsir_w3")
  d$FI_w1 <- cmm_num(d$fi_main_w1)
  d$FI_w3 <- cmm_num(d$fi_main_w3)
  d$METS_IR_FI_w1 <- d$METS_IR_w1 * d$FI_w1
  d$METS_IR_FI_w3 <- d$METS_IR_w3 * d$FI_w3
  d$t_w1 <- cmm_num(d$t_w1)
  d$t_w3 <- cmm_num(d$t_w3)
  dt <- d$t_w3 - d$t_w1
  ok_dt <- is.finite(dt) & dt > 0
  d$cum_METS_IR <- ifelse(ok_dt & is.finite(d$METS_IR_w1) & is.finite(d$METS_IR_w3),
                          ((d$METS_IR_w1 + d$METS_IR_w3) / 2) * dt, NA_real_)
  d$cum_FI <- ifelse(ok_dt & is.finite(d$FI_w1) & is.finite(d$FI_w3),
                     ((d$FI_w1 + d$FI_w3) / 2) * dt, cmm_num(d$cum_fi))
  d$cum_METS_IR_FI <- ifelse(ok_dt & is.finite(d$METS_IR_FI_w1) & is.finite(d$METS_IR_FI_w3),
                             ((d$METS_IR_FI_w1 + d$METS_IR_FI_w3) / 2) * dt, NA_real_)
  d$cmm_first_wave <- cmm_num(d$cmm_first_wave)
  d$time_cmm_base <- cmm_num(d$time_cmm_base)
  d$time_cens_base <- cmm_num(d$time_cens_base)
  d$time_cmm_land <- cmm_num(d$time_cmm_land)
  d$time_cens_land <- cmm_num(d$time_cens_land)
  d$event_base <- as.integer(!is.na(d$cmm_first_wave) & d$cmm_first_wave >= 2)
  d$time_base <- ifelse(d$event_base == 1, d$time_cmm_base, d$time_cens_base)
  d$event_land <- as.integer(!is.na(d$cmm_first_wave) & d$cmm_first_wave >= 4)
  d$time_land <- ifelse(d$event_land == 1, d$time_cmm_land, d$time_cens_land)
  d$ldl_w1 <- cmm_num(d$ldl_w1)
  d$tc_w1 <- cmm_num(d$tc_w1)
  d$crp_w1 <- cmm_num(d$crp_w1)
  d$crea_w1 <- cmm_num(d$crea_w1)
  d$ua_w1 <- cmm_num(d$ua_w1)
  d$cmm1_dm <- cmm_num(d$cmm1_dm)
  d$cmm1_heart <- cmm_num(d$cmm1_heart)
  d$cmm1_stroke <- cmm_num(d$cmm1_stroke)
  d
}

cmm_age_gate <- function(d) {
  miss <- is.na(d$Age)
  young <- !miss & d$Age < 18
  keep <- !miss & d$Age >= 18
  list(data = d[keep, , drop = FALSE], n_miss = sum(miss), n_lt18 = sum(young),
       n_in = nrow(d), n_out = sum(keep))
}

cmm_model_covars <- function(model = c("crude", "m1", "m2"), drop = character(0),
                             paper_glucose = TRUE) {
  model <- match.arg(model)
  m1 <- c("Age", "Gender", "Marital")
  m2x <- c("Residence", "Drink", "Smoke", "Education", "Liver_disease",
           "Kidney_disease", "Dyslipidemia", "Hypertension",
           "Antihypertensive", "Lipid_lowering")
  if (isTRUE(paper_glucose)) m2x <- c(m2x, "Glucose_lowering")
  cov <- switch(model, crude = character(0), m1 = m1, m2 = c(m1, m2x))
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    cov <- setdiff(cov, c("Hypertension", "Antihypertensive"))
  }
  setdiff(cov, drop)
}

cmm_complete <- function(d, cols) {
  cols <- cols[cols %in% names(d)]
  ok <- stats::complete.cases(d[, cols, drop = FALSE])
  d[ok, , drop = FALSE]
}

cmm_cox_one <- function(d, time, event, expo, covars) {
  need <- c(time, event, expo, covars)
  dd <- cmm_complete(d, need)
  dd <- dd[is.finite(dd[[time]]) & dd[[time]] > 0, , drop = FALSE]
  if (nrow(dd) < 20L || length(unique(dd[[event]])) < 2L) {
    return(list(hr = NA_real_, lo = NA_real_, hi = NA_real_, p = NA_real_, n = nrow(dd),
                events = sum(dd[[event]] == 1, na.rm = TRUE), fit = NULL))
  }
  rhs <- paste(c(expo, covars), collapse = " + ")
  fml <- stats::as.formula(paste0("survival::Surv(", time, ", ", event, ") ~ ", rhs))
  fit <- tryCatch(survival::coxph(fml, data = dd), error = function(e) NULL)
  if (is.null(fit)) {
    return(list(hr = NA_real_, lo = NA_real_, hi = NA_real_, p = NA_real_, n = nrow(dd),
                events = sum(dd[[event]] == 1), fit = NULL))
  }
  sm <- summary(fit)
  rn <- grep(paste0("^", expo), rownames(sm$coefficients), value = TRUE)[1L]
  if (is.na(rn) || !nzchar(rn)) {
    return(list(hr = NA_real_, lo = NA_real_, hi = NA_real_, p = NA_real_, n = nrow(dd),
                events = sum(dd[[event]] == 1), fit = fit))
  }
  list(
    hr = unname(sm$conf.int[rn, "exp(coef)"]),
    lo = unname(sm$conf.int[rn, "lower .95"]),
    hi = unname(sm$conf.int[rn, "upper .95"]),
    p = unname(sm$coefficients[rn, "Pr(>|z|)"]),
    n = nrow(dd), events = sum(dd[[event]] == 1), fit = fit, data = dd
  )
}

cmm_cox_factor <- function(d, time, event, expo, covars, ref = NULL) {
  need <- c(time, event, expo, covars)
  dd <- cmm_complete(d, need)
  dd <- dd[is.finite(dd[[time]]) & dd[[time]] > 0, , drop = FALSE]
  dd[[expo]] <- factor(dd[[expo]])
  if (!is.null(ref)) dd[[expo]] <- stats::relevel(dd[[expo]], ref = ref)
  levs <- levels(dd[[expo]])
  rhs <- paste(c(expo, covars), collapse = " + ")
  fml <- stats::as.formula(paste0("survival::Surv(", time, ", ", event, ") ~ ", rhs))
  fit <- tryCatch(survival::coxph(fml, data = dd), error = function(e) NULL)
  out <- lapply(levs, function(lv) {
    if (!is.null(ref) && identical(lv, ref) || is.null(ref) && identical(lv, levs[1L])) {
      return(list(level = lv, hr = "Reference", p = "", n = sum(dd[[expo]] == lv),
                  events = sum(dd[[event]] == 1 & dd[[expo]] == lv)))
    }
    if (is.null(fit)) return(list(level = lv, hr = "NE", p = "", n = NA, events = NA))
    sm <- summary(fit)
    rn <- paste0(expo, lv)
    if (!rn %in% rownames(sm$coefficients)) {
      return(list(level = lv, hr = "NE", p = "", n = sum(dd[[expo]] == lv),
                  events = sum(dd[[event]] == 1 & dd[[expo]] == lv)))
    }
    list(
      level = lv,
      hr = cmm_fmt_hr(sm$conf.int[rn, "exp(coef)"], sm$conf.int[rn, "lower .95"],
                      sm$conf.int[rn, "upper .95"]),
      p = cmm_fmt_p(sm$coefficients[rn, "Pr(>|z|)"]),
      n = sum(dd[[expo]] == lv),
      events = sum(dd[[event]] == 1 & dd[[expo]] == lv)
    )
  })
  # trend
  dd$trend <- as.numeric(dd[[expo]])
  tr <- cmm_cox_one(dd, time, event, "trend", covars)
  list(rows = out, trend_p = tr$p, n = nrow(dd), events = sum(dd[[event]] == 1), fit = fit)
}

cmm_tertile <- function(x) {
  qs <- stats::quantile(x, probs = c(1/3, 2/3), na.rm = TRUE, names = FALSE)
  cut(x, breaks = c(-Inf, qs[1], qs[2], Inf), labels = c("T1", "T2", "T3"),
      include.lowest = TRUE)
}

cmm_kmeans_fit <- function(w1, w3, k = 3L, seed = 2026L, nstart = 25L) {
  mat <- cbind(w1 = as.numeric(w1), w3 = as.numeric(w3))
  ok <- stats::complete.cases(mat)
  set.seed(as.integer(seed)[1L])
  km <- stats::kmeans(mat[ok, , drop = FALSE], centers = as.integer(k)[1L],
                      nstart = as.integer(nstart)[1L], iter.max = 100L)
  means <- rowMeans(km$centers)
  ord <- order(means)
  map <- integer(k)
  map[ord] <- seq_len(k)
  cls <- rep(NA_integer_, length(w1))
  cls[ok] <- map[km$cluster]
  list(class = cls, centers = km$centers[ord, , drop = FALSE],
       tot_withinss = km$tot.withinss, ok = ok, raw = km)
}

cmm_elbow <- function(w1, w3, k_max = 10L, seed = 2026L, nstart = 25L) {
  mat <- cbind(as.numeric(w1), as.numeric(w3))
  mat <- mat[stats::complete.cases(mat), , drop = FALSE]
  set.seed(as.integer(seed)[1L])
  wcss <- vapply(seq_len(k_max), function(k) {
    stats::kmeans(mat, centers = k, nstart = nstart, iter.max = 100L)$tot.withinss
  }, numeric(1))
  data.frame(k = seq_len(k_max), WCSS = wcss, stringsAsFactors = FALSE)
}

cmm_rubin <- function(ests, vars) {
  ok <- is.finite(ests) & is.finite(vars) & vars > 0
  ests <- ests[ok]; vars <- vars[ok]
  m <- length(ests)
  if (m < 2L) return(list(est = NA_real_, lo = NA_real_, hi = NA_real_, p = NA_real_))
  qbar <- mean(ests)
  ubar <- mean(vars)
  b <- stats::var(ests)
  t <- ubar + (1 + 1/m) * b
  se <- sqrt(t)
  z <- qbar / se
  p <- 2 * stats::pnorm(-abs(z))
  list(est = exp(qbar), lo = exp(qbar - 1.96 * se), hi = exp(qbar + 1.96 * se), p = p)
}

cmm_mice_covars <- function(d, covars, m = 5L, seed = 2026L) {
  cols <- covars[covars %in% names(d)]
  sub <- d[, cols, drop = FALSE]
  if (!anyNA(sub)) {
    return(lapply(seq_len(m), function(i) d))
  }
  meth <- mice::make.method(sub)
  pred <- mice::make.predictorMatrix(sub)
  set.seed(as.integer(seed)[1L])
  imp <- tryCatch(
    mice::mice(sub, m = as.integer(m)[1L], maxit = 5L, method = meth,
               predictorMatrix = pred, printFlag = FALSE),
    error = function(e) NULL
  )
  if (is.null(imp)) return(lapply(seq_len(m), function(i) d))
  lapply(seq_len(m), function(i) {
    di <- d
    ci <- mice::complete(imp, i)
    for (cn in cols) di[[cn]] <- ci[[cn]]
    di
  })
}

cmm_nri_cont <- function(y, p_new, p_old) {
  y <- as.integer(y)
  ok <- is.finite(p_new) & is.finite(p_old) & y %in% c(0L, 1L)
  y <- y[ok]; p_new <- p_new[ok]; p_old <- p_old[ok]
  ev <- y == 1; ne <- y == 0
  nri_e <- mean(p_new[ev] > p_old[ev]) - mean(p_new[ev] < p_old[ev])
  nri_ne <- mean(p_new[ne] < p_old[ne]) - mean(p_new[ne] > p_old[ne])
  nri <- nri_e + nri_ne
  # bootstrap CI
  set.seed(2026L)
  B <- 200L
  bs <- replicate(B, {
    i <- sample.int(length(y), replace = TRUE)
    yy <- y[i]; a <- p_new[i]; b <- p_old[i]
    ev <- yy == 1; ne <- yy == 0
    (mean(a[ev] > b[ev]) - mean(a[ev] < b[ev])) +
      (mean(a[ne] < b[ne]) - mean(a[ne] > b[ne]))
  })
  list(nri = 100 * nri, lo = 100 * stats::quantile(bs, 0.025, names = FALSE),
       hi = 100 * stats::quantile(bs, 0.975, names = FALSE))
}

cmm_display_label <- function(x) {
  x <- as.character(x)
  map <- c(
    No_incident_CMM = "No incident CMM",
    Incident_CMM = "Incident CMM",
    Age_Group = "Age group",
    Liver_disease = "Liver disease",
    Kidney_disease = "Kidney disease",
    Glucose_lowering = "Glucose-lowering medication",
    Lipid_lowering = "Lipid-lowering medication",
    Baseline_HR = "Baseline HR (95% CI)",
    Baseline_P = "Baseline P",
    Cumulative_HR = "Cumulative HR (95% CI)",
    Cumulative_P = "Cumulative P",
    METS_IR_w1 = "Wave 1 METS-IR",
    FI_w1 = "Wave 1 FI",
    METS_IR_FI_w1 = "Wave 1 METS-IR-FI",
    Global_PH_P = "Global PH P",
    DeLong_P = "DeLong P",
    `DeLong P` = "DeLong P",
    METS_IR_w3 = "Wave 3 METS-IR",
    FI_w3 = "Wave 3 FI",
    METS_IR_FI_w3 = "Wave 3 METS-IR-FI",
    cum_METS_IR = "Cumulative METS-IR",
    cum_FI = "Cumulative FI",
    cum_METS_IR_FI = "Cumulative METS-IR-FI",
    Dyslipidemia = "Dyslipidemia",
    Antihypertensive = "Antihypertensive medication",
    Gender = "Sex",
    Smoke = "Current smoking",
    Drink = "Current drinking"
  )
  hit <- unname(map[x])
  out <- ifelse(!is.na(hit), hit, gsub("_", " ", x, fixed = TRUE))
  if (exists("cmm_relabel", mode = "function")) out <- cmm_relabel(out)
  out
}

cmm_write_xlsx <- function(df, path, title) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  # 本套路直接写 xlsx，避免 export_sci_table 队列改名为 UnknownDB 且未即时落盘
  names(df) <- cmm_display_label(names(df))
  for (nm in names(df)) {
    if (is.character(df[[nm]]) || is.factor(df[[nm]])) {
      df[[nm]] <- cmm_display_label(df[[nm]])
    }
  }
  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "Table")
  openxlsx::writeData(wb, "Table", title, startRow = 1, startCol = 1)
  openxlsx::writeData(wb, "Table", df, startRow = 3, startCol = 1)
  # openxlsx 会把列名空格改成点；表头单独回写展示名
  hdr <- names(df)
  hdr[hdr == "DeLong.P"] <- "DeLong P"
  openxlsx::writeData(wb, "Table", t(hdr), startRow = 3, startCol = 1, colNames = FALSE)
  openxlsx::addStyle(wb, "Table", openxlsx::createStyle(fontName = "Times New Roman", textDecoration = "bold"),
                     rows = 1, cols = 1)
  openxlsx::addStyle(wb, "Table", openxlsx::createStyle(fontName = "Times New Roman"),
                     rows = 3:(nrow(df) + 3), cols = seq_len(ncol(df)), gridExpand = TRUE, stack = TRUE)
  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  tmp <- paste0(path, ".tmp")
  if (file.exists(tmp)) unlink(tmp)
  surg <- "R/pub_xlsx_surgical.R"
  if (!file.exists(surg)) surg <- "E:/01block/01Block-new-Final/R/pub_xlsx_surgical.R"
  if (file.exists(surg) && !exists("pub_xlsx_strip", mode = "function")) {
    try(source(surg, local = FALSE), silent = TRUE)
  }
  if (exists("pub_xlsx_strip", mode = "function")) {
    try(pub_xlsx_strip(path), silent = TRUE)
  }
  invisible(path)
}

cmm_plot_family <- function() {
  if (identical(.Platform$OS.type, "windows")) return("Times New Roman")
  if (exists("resolve_plot_font_family", mode = "function")) {
    return(resolve_plot_font_family("Times New Roman"))
  }
  "Times New Roman"
}

cmm_pdf <- function(path, width, height) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  ff <- cmm_plot_family()
  if (isTRUE(capabilities("cairo"))) {
    grDevices::cairo_pdf(path, width = width, height = height, family = ff)
  } else if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(path, width, height, family = ff)
  } else {
    grDevices::cairo_pdf(path, width = width, height = height, family = "Times")
  }
}

cmm_table1 <- function(d) {
  ev1 <- if (exists("cmm_profile", mode = "function")) cmm_profile()$outcome_event else "Incident CMM"
  ev0 <- if (exists("cmm_profile", mode = "function")) cmm_profile()$outcome_none else "No incident CMM"
  d$Incident_CMM <- factor(ifelse(d$event_base == 1, ev1, ev0),
                           levels = c(ev0, ev1))
  vars_c <- c("Age", "Height_m", "Weight_kg", "BMI",
              "METS_IR_w1", "FI_w1", "METS_IR_FI_w1",
              "METS_IR_w3", "FI_w3", "METS_IR_FI_w3",
              "cum_METS_IR", "cum_FI", "cum_METS_IR_FI")
  labs_c <- c(Age = "Age, years", Height_m = "Height, m", Weight_kg = "Weight, kg",
              BMI = "BMI, kg/m\u00b2", METS_IR_w1 = "Wave 1 METS-IR", FI_w1 = "Wave 1 FI",
              METS_IR_FI_w1 = "Wave 1 METS-IR-FI", METS_IR_w3 = "Wave 3 METS-IR",
              FI_w3 = "Wave 3 FI", METS_IR_FI_w3 = "Wave 3 METS-IR-FI",
              cum_METS_IR = "Cumulative METS-IR", cum_FI = "Cumulative FI",
              cum_METS_IR_FI = "Cumulative METS-IR-FI")
  if (exists("cmm_relabel", mode = "function")) labs_c <- stats::setNames(cmm_relabel(unname(labs_c)), names(labs_c))
  vars_k <- c("Gender", "Marital", "Residence", "Education", "Smoke", "Drink",
              "Hypertension", "Liver_disease", "Kidney_disease", "Dyslipidemia",
              "Glucose_lowering", "Antihypertensive", "Lipid_lowering")
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    vars_k <- setdiff(vars_k, c("Hypertension", "Antihypertensive"))
  }
  labs_k <- c(Gender = "Sex", Marital = "Marital status", Residence = "Residence",
              Education = "Education", Smoke = "Current smoking", Drink = "Current drinking",
              Hypertension = "Hypertension", Liver_disease = "Liver disease",
              Kidney_disease = "Kidney disease", Dyslipidemia = "Dyslipidemia",
              Glucose_lowering = "Glucose-lowering medication",
              Antihypertensive = "Antihypertensive medication",
              Lipid_lowering = "Lipid-lowering medication")
  rows <- list()
  n0 <- sum(d$Incident_CMM == ev0, na.rm = TRUE)
  n1 <- sum(d$Incident_CMM == ev1, na.rm = TRUE)
  rows[[1]] <- data.frame(
    Characteristic = "No. of participants",
    No_incident_CMM = as.character(n0), Incident_CMM = as.character(n1),
    Overall = as.character(nrow(d)), P = "", stringsAsFactors = FALSE
  )
  mean_sd <- function(x) {
    x <- x[is.finite(x)]
    if (!length(x)) return("")
    sprintf("%.2f (%.2f)", mean(x), stats::sd(x))
  }
  med_iqr <- function(x) {
    x <- x[is.finite(x)]
    if (!length(x)) return("")
    qs <- stats::quantile(x, c(0.25, 0.5, 0.75), na.rm = TRUE, names = FALSE)
    sprintf("%.2f (%.2f-%.2f)", qs[2], qs[1], qs[3])
  }
  median_vars <- c("FI_w1", "METS_IR_FI_w1", "FI_w3", "METS_IR_FI_w3", "cum_FI", "cum_METS_IR_FI")
  for (v in vars_c) {
    if (!v %in% names(d)) next
    x0 <- d[[v]][d$Incident_CMM == ev0]
    x1 <- d[[v]][d$Incident_CMM == ev1]
    p <- tryCatch(stats::wilcox.test(x0, x1)$p.value, error = function(e) NA_real_)
    fmt <- if (v %in% median_vars) med_iqr else mean_sd
    rows[[length(rows) + 1L]] <- data.frame(
      Characteristic = unname(labs_c[[v]] %||% v), No_incident_CMM = fmt(x0),
      Incident_CMM = fmt(x1),
      Overall = fmt(d[[v]]), P = cmm_fmt_p(p), stringsAsFactors = FALSE
    )
  }
  class_map <- c(METS_IR_Class = "METS-IR trajectory class",
                 FI_Class = "FI trajectory class",
                 METS_IR_FI_Class = "METS-IR-FI trajectory class")
  if (exists("cmm_relabel", mode = "function")) class_map <- stats::setNames(cmm_relabel(unname(class_map)), names(class_map))
  for (v in names(class_map)) {
    if (!v %in% names(d)) next
    cls <- factor(paste0("Class ", d[[v]]), levels = c("Class 1", "Class 2", "Class 3"))
    tab <- table(cls, d$Incident_CMM, useNA = "no")
    p <- tryCatch(stats::chisq.test(tab)$p.value, error = function(e) NA_real_)
    rows[[length(rows) + 1L]] <- data.frame(
      Characteristic = unname(class_map[[v]]), No_incident_CMM = "", Incident_CMM = "", Overall = "",
      P = cmm_fmt_p(p), stringsAsFactors = FALSE
    )
    n0c <- n0
    n1c <- n1
    for (lv in rownames(tab)) {
      a <- tab[lv, ev0]; b <- tab[lv, ev1]
      rows[[length(rows) + 1L]] <- data.frame(
        Characteristic = paste0("  ", lv),
        No_incident_CMM = sprintf("%d (%.1f%%)", a, 100 * a / max(n0c, 1)),
        Incident_CMM = sprintf("%d (%.1f%%)", b, 100 * b / max(n1c, 1)),
        Overall = sprintf("%d (%.1f%%)", a + b, 100 * (a + b) / max(nrow(d), 1)),
        P = "", stringsAsFactors = FALSE
      )
    }
    miss0 <- sum(d$Incident_CMM == ev0 & is.na(cls))
    miss1 <- sum(d$Incident_CMM == ev1 & is.na(cls))
    if ((miss0 + miss1) > 0L) {
      rows[[length(rows) + 1L]] <- data.frame(
        Characteristic = "  Unclassified, no paired Wave 3",
        No_incident_CMM = sprintf("%d (%.1f%%)", miss0, 100 * miss0 / max(n0c, 1)),
        Incident_CMM = sprintf("%d (%.1f%%)", miss1, 100 * miss1 / max(n1c, 1)),
        Overall = sprintf("%d (%.1f%%)", miss0 + miss1, 100 * (miss0 + miss1) / max(nrow(d), 1)),
        P = "", stringsAsFactors = FALSE
      )
    }
  }
  for (v in vars_k) {
    if (!v %in% names(d)) next
    tab <- table(d[[v]], d$Incident_CMM, useNA = "no")
    p <- tryCatch(stats::chisq.test(tab)$p.value, error = function(e) NA_real_)
    rows[[length(rows) + 1L]] <- data.frame(
      Characteristic = unname(labs_k[[v]] %||% v), No_incident_CMM = "", Incident_CMM = "", Overall = "",
      P = cmm_fmt_p(p), stringsAsFactors = FALSE
    )
    for (lv in rownames(tab)) {
      a <- tab[lv, ev0]; b <- tab[lv, ev1]
      rows[[length(rows) + 1L]] <- data.frame(
        Characteristic = paste0("  ", lv),
        No_incident_CMM = sprintf("%d (%.1f%%)", a, 100 * a / max(n0, 1)),
        Incident_CMM = sprintf("%d (%.1f%%)", b, 100 * b / max(n1, 1)),
        Overall = sprintf("%d (%.1f%%)", a + b, 100 * (a + b) / max(nrow(d), 1)),
        P = "", stringsAsFactors = FALSE
      )
    }
  }
  do.call(rbind, rows)
}

cmm_assoc_block <- function(d, time, event, expo, label, paper_glucose = TRUE) {
  sd <- stats::sd(d[[expo]], na.rm = TRUE)
  d$expo_sd <- d[[expo]] / sd
  d$tert <- cmm_tertile(d[[expo]])
  recs <- list()
  add_hr <- function(name, model, fit) {
    recs[[length(recs) + 1L]] <<- data.frame(
      Exposure = name, Model = model,
      HR = if (is.finite(fit$hr)) cmm_fmt_hr(fit$hr, fit$lo, fit$hi) else "NE",
      P = cmm_fmt_p(fit$p), N = fit$n, Events = fit$events,
      stringsAsFactors = FALSE
    )
  }
  for (m in c("crude", "m1", "m2")) {
    cov <- cmm_model_covars(m, paper_glucose = paper_glucose)
    add_hr(paste0(label, " (per SD increase)"), m, cmm_cox_one(d, time, event, "expo_sd", cov))
  }
  for (m in c("crude", "m1", "m2")) {
    cov <- cmm_model_covars(m, paper_glucose = paper_glucose)
    ft <- cmm_cox_factor(d, time, event, "tert", cov, ref = "T1")
    for (rw in ft$rows) {
      recs[[length(recs) + 1L]] <- data.frame(
        Exposure = paste0(label, " ", rw$level), Model = m,
        HR = rw$hr, P = rw$p, N = ft$n, Events = ft$events,
        stringsAsFactors = FALSE
      )
    }
    recs[[length(recs) + 1L]] <- data.frame(
      Exposure = paste0(label, " P for trend"), Model = m,
      HR = "", P = cmm_fmt_p(ft$trend_p), N = ft$n, Events = ft$events,
      stringsAsFactors = FALSE
    )
  }
  do.call(rbind, recs)
}

cmm_wide_model_table <- function(long) {
  if (!is.data.frame(long) || !nrow(long)) return(long)
  models <- c(crude = "Crude model", m1 = "Model 1", m2 = "Model 2")
  expos <- unique(as.character(long$Exposure))
  rows <- lapply(expos, function(ex) {
    rec <- data.frame(Exposure = ex, stringsAsFactors = FALSE)
    for (m in names(models)) {
      hit <- long[as.character(long$Exposure) == ex & as.character(long$Model) == m, , drop = FALSE]
      hr <- if (nrow(hit)) as.character(hit$HR[1]) else ""
      pv <- if (nrow(hit)) as.character(hit$P[1]) else ""
      rec[[paste0(models[[m]], " HR (95% CI)")]] <- hr
      rec[[paste0(models[[m]], " P value")]] <- pv
    }
    rec
  })
  do.call(rbind, rows)
}

cmm_class_block <- function(d, time, event, cls, label, paper_glucose = TRUE) {
  recs <- list()
  d$cls_f <- factor(paste0("Class ", d[[cls]]), levels = c("Class 1", "Class 2", "Class 3"))
  for (m in c("crude", "m1", "m2")) {
    cov <- cmm_model_covars(m, paper_glucose = paper_glucose)
    ft <- cmm_cox_factor(d, time, event, "cls_f", cov, ref = "Class 1")
    for (rw in ft$rows) {
      recs[[length(recs) + 1L]] <- data.frame(
        Exposure = paste0(label, " ", rw$level), Model = m,
        HR = rw$hr, P = rw$p, N = ft$n, Events = ft$events,
        stringsAsFactors = FALSE
      )
    }
  }
  do.call(rbind, recs)
}

cmm_subgroup_one <- function(d, time, event, expo, strata, paper_glucose = TRUE) {
  sd <- stats::sd(d[[expo]], na.rm = TRUE)
  d$expo_sd <- d[[expo]] / sd
  out <- list()
  levs <- if (is.factor(d[[strata]])) levels(d[[strata]]) else unique(stats::na.omit(d[[strata]]))
  cov0 <- cmm_model_covars("m2", drop = strata, paper_glucose = paper_glucose)
  # drop derived Age_Group companions
  if (identical(strata, "Age_Group")) cov0 <- setdiff(cov0, "Age")
  for (lv in levs) {
    sub <- d[!is.na(d[[strata]]) & d[[strata]] == lv, , drop = FALSE]
    fit <- cmm_cox_one(sub, time, event, "expo_sd", cov0)
    out[[length(out) + 1L]] <- data.frame(
      Subgroup = strata, Level = as.character(lv),
      HR = if (is.finite(fit$hr)) cmm_fmt_hr(fit$hr, fit$lo, fit$hi) else "NE",
      P = cmm_fmt_p(fit$p), N = fit$n, Events = fit$events,
      stringsAsFactors = FALSE
    )
  }
  # interaction
  dd <- d
  dd$strata_f <- factor(dd[[strata]])
  cov <- cmm_model_covars("m2", drop = strata, paper_glucose = paper_glucose)
  if (identical(strata, "Age_Group")) cov <- setdiff(cov, "Age")
  need <- c(time, event, "expo_sd", "strata_f", cov)
  d2 <- cmm_complete(dd, need)
  p_int <- NA_real_
  if (nrow(d2) > 30L) {
    rhs <- paste(c("expo_sd * strata_f", cov), collapse = " + ")
    fml <- stats::as.formula(paste0("survival::Surv(", time, ", ", event, ") ~ ", rhs))
    fit <- tryCatch(survival::coxph(fml, data = d2), error = function(e) NULL)
    if (!is.null(fit)) {
      an <- tryCatch(survival::coxph(fml, data = d2), error = function(e) NULL)
      sm <- summary(fit)$coefficients
      hit <- grep("expo_sd:strata_f", rownames(sm), value = TRUE)
      if (length(hit)) p_int <- min(sm[hit, "Pr(>|z|)"], na.rm = TRUE)
    }
  }
  list(rows = do.call(rbind, out), p_int = p_int)
}

cmm_assign_classes <- function(base, land, cfg) {
  seed <- as.integer(cfg$seed %||% 2026L)[1L]
  nstart <- as.integer(cfg$nstart %||% 25L)[1L]
  k <- as.integer(cfg$force_k %||% 3L)[1L]
  specs <- lapply(c("METS_IR", "FI", "METS_IR_FI"), cmm_index_spec)
  km_store <- list()
  for (sp in specs) {
    fit <- cmm_kmeans_fit(land[[sp$w1]], land[[sp$w3]], k = k, seed = seed, nstart = nstart)
    land[[sp$cls]] <- fit$class
    # Fig2 descriptive: assign anyone with paired exposures by nearest center
    centers <- fit$centers
    paired <- is.finite(base[[sp$w1]]) & is.finite(base[[sp$w3]])
    cls_b <- rep(NA_integer_, nrow(base))
    if (any(paired) && nrow(centers)) {
      mat <- cbind(base[[sp$w1]][paired], base[[sp$w3]][paired])
      distm <- sapply(seq_len(nrow(centers)), function(i) {
        (mat[, 1] - centers[i, 1])^2 + (mat[, 2] - centers[i, 2])^2
      })
      cls_b[paired] <- max.col(-distm)
    }
    base[[sp$cls]] <- cls_b
    km_store[[sp$id]] <- list(fit = fit, elbow = cmm_elbow(land[[sp$w1]], land[[sp$w3]],
                                                          k_max = 10L, seed = seed, nstart = nstart),
                              centers = centers)
  }
  list(base = base, land = land, km = km_store)
}

cmm_draw_fig1 <- function(rows, path) {
  if (!exists("attrition_draw_pdf", mode = "function")) {
    src <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "")
    # caller should have sourced attrition_log
  }
  fork <- list(
    left_lab = "No incident CMM", left_n = rows$fork_left[nrow(rows)],
    right_lab = "Incident CMM", right_n = rows$fork_right[nrow(rows)],
    left_fill = "#E8F5E9", right_fill = "#FFEBEE"
  )
  attrition_draw_pdf(rows, title = "Figure 1. Participant selection", pdf_path = path,
                     font_family = "Times New Roman", footnote = character(0), fork = fork)
}

cmm_draw_fig2 <- function(base, land, km, path) {
  cmm_pdf(path, 11, 10)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mfrow = c(4, 3), mar = c(4, 4, 2, 1), family = cmm_plot_family())
  ids <- c("METS_IR", "FI", "METS_IR_FI")
  labs <- c("METS-IR", "FI", "METS-IR-FI")
  for (i in seq_along(ids)) {
    el <- km[[ids[i]]]$elbow
    plot(el$k, el$WCSS, type = "b", pch = 19, xlab = "k", ylab = "WCSS",
         main = paste0(LETTERS[i], "  ", labs[i], " elbow"))
    abline(v = 3, lty = 2, col = "grey40")
  }
  cols <- c("#4C78A8", "#F58518", "#54A24B")
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    cls <- land[[sp$cls]]
    plot(land[[sp$w1]], land[[sp$w3]], col = cols[cls], pch = 16, cex = 0.5,
         xlab = paste0("Wave 1 ", labs[i]), ylab = paste0("Wave 3 ", labs[i]),
         main = paste0(LETTERS[i + 3], "  paired values"))
  }
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m1 <- tapply(land[[sp$w1]], land[[sp$cls]], mean, na.rm = TRUE)
    m3 <- tapply(land[[sp$w3]], land[[sp$cls]], mean, na.rm = TRUE)
    plot(c(1, 3), range(c(m1, m3), na.rm = TRUE), type = "n",
         xlab = "Wave", ylab = labs[i], xaxt = "n",
         main = paste0(LETTERS[i + 6], "  class means"))
    axis(1, at = c(1, 3), labels = c("Wave 1", "Wave 3"))
    for (k in 1:3) lines(c(1, 3), c(m1[k], m3[k]), col = cols[k], lwd = 2, type = "b", pch = 19)
  }
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    pr <- tapply(base$event_base, base[[sp$cls]], mean, na.rm = TRUE)
    pr <- pr[order(suppressWarnings(as.integer(names(pr))))]
    mat <- rbind(`No CMM` = 100 * (1 - pr), CMM = 100 * pr)
    bp <- barplot(mat, beside = TRUE, names.arg = paste0("Cluster ", names(pr)),
                  col = c("#D9E8F5", "#F4A6A6"), ylab = "Proportion", ylim = c(0, 125),
                  main = paste0(LETTERS[i + 9], "  ", labs[i], ": CMM outcomes by cluster"))
    usr <- graphics::par("usr")
    yleg <- usr[4] - 0.04 * (usr[4] - usr[3])
    x0 <- usr[1] + 0.28 * (usr[2] - usr[1])
    graphics::rect(x0, yleg - 2.2, x0 + 0.08 * (usr[2] - usr[1]), yleg + 2.2,
                   col = "#D9E8F5", border = NA)
    graphics::text(x0 + 0.10 * (usr[2] - usr[1]), yleg, "No CMM", adj = c(0, 0.5), cex = 0.8)
    x1 <- usr[1] + 0.62 * (usr[2] - usr[1])
    graphics::rect(x1, yleg - 2.2, x1 + 0.08 * (usr[2] - usr[1]), yleg + 2.2,
                   col = "#F4A6A6", border = NA)
    graphics::text(x1 + 0.10 * (usr[2] - usr[1]), yleg, "CMM", adj = c(0, 0.5), cex = 0.8)
    text(bp, as.vector(mat) + 4, labels = sprintf("%.1f%%", as.vector(mat)), cex = 0.8)
  }
}

cmm_draw_km_panel <- function(d, group, title) {
  dd <- d[is.finite(d$time_base) & d$time_base > 0 & !is.na(d[[group]]), , drop = FALSE]
  dd$grp <- factor(dd[[group]])
  fit <- survival::survfit(survival::Surv(time_base, event_base) ~ grp, data = dd)
  # cumulative hazard
  plot(fit, fun = "cumhaz", col = seq_along(levels(dd$grp)), lwd = 2,
       xlab = "Years from Wave 1", ylab = "Cumulative hazard", main = title)
  sdif <- survival::survdiff(survival::Surv(time_base, event_base) ~ grp, data = dd)
  p <- 1 - stats::pchisq(sdif$chisq, length(sdif$n) - 1)
  p_txt <- cmm_fmt_p(p)
  p_lab <- if (startsWith(p_txt, "<") || startsWith(p_txt, ">")) {
    paste0("Log-rank P ", p_txt)
  } else {
    paste0("Log-rank P = ", p_txt)
  }
  graphics::legend("topleft", legend = c(levels(dd$grp), p_lab),
                   col = c(seq_along(levels(dd$grp)), NA), lwd = 2, bty = "n", cex = 0.7)
}

cmm_draw_fig3 <- function(base, land, path) {
  # Fig3 uses time from Wave 1 in all panels; attach landmark classes/cum tertiles onto baseline by ID
  m <- merge(base, land[, c("ID", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI",
                            "METS_IR_Class", "FI_Class", "METS_IR_FI_Class")],
             by = "ID", suffixes = c("", "_L"))
  for (v in c("cum_METS_IR", "cum_FI", "cum_METS_IR_FI")) {
    if (paste0(v, "_L") %in% names(m)) m[[v]] <- m[[paste0(v, "_L")]]
  }
  cmm_pdf(path, 11, 10)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mfrow = c(3, 3), mar = c(4, 4, 2, 1), family = cmm_plot_family())
  ids <- c("METS_IR", "FI", "METS_IR_FI")
  labs <- c("METS-IR", "FI", "METS-IR-FI")
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$tert_b <- cmm_tertile(m[[sp$w1]])
    cmm_draw_km_panel(m, "tert_b", paste0(labs[i], " Wave 1 tertile"))
  }
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$tert_c <- cmm_tertile(m[[sp$cum]])
    cmm_draw_km_panel(m, "tert_c", paste0("Cumulative ", labs[i], " tertile"))
  }
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$cls_f <- ifelse(is.na(m[[sp$cls]]), NA, paste0("Class ", m[[sp$cls]]))
    cmm_draw_km_panel(m, "cls_f", paste0(labs[i], " profile"))
  }
}

cmm_rcs_panel <- function(d, time, event, expo, ref, title) {
  cov <- cmm_model_covars("m2", paper_glucose = TRUE)
  dd <- cmm_complete(d, c(time, event, expo, cov))
  dd <- dd[is.finite(dd[[time]]) & dd[[time]] > 0, , drop = FALSE]
  knots <- stats::quantile(dd[[expo]], probs = c(0.05, 0.35, 0.65, 0.95), na.rm = TRUE)
  dd$rcs1 <- NULL
  # rms
  dd$y_time <- dd[[time]]; dd$y_event <- dd[[event]]; dd$x <- dd[[expo]]
  assign <- paste(cov, collapse = " + ")
  ok <- requireNamespace("rms", quietly = TRUE)
  if (!ok) {
    plot.new(); title(paste(title, "rms missing")); return(invisible(NULL))
  }
  keep_cols <- unique(c("y_time", "y_event", "x", cov))
  dd2 <- dd[, keep_cols, drop = FALSE]
  for (cv in cov) {
    if (is.factor(dd2[[cv]]) || is.character(dd2[[cv]])) dd2[[cv]] <- factor(dd2[[cv]])
  }
  ddist <- rms::datadist(dd2)
  assign("ddist", ddist, envir = .GlobalEnv)
  options(datadist = "ddist")
  fml <- stats::as.formula(paste0("survival::Surv(y_time, y_event) ~ rms::rcs(x, parms = c(",
                                  paste(as.numeric(knots), collapse = ","), ")) + ", assign))
  fit <- tryCatch(rms::cph(fml, data = dd2, x = TRUE, y = TRUE), error = function(e) NULL)
  if (is.null(fit)) { plot.new(); title(title); return(invisible(NULL)) }
  an <- tryCatch(anova(fit), error = function(e) NULL)
  p_all <- NA_real_; p_nl <- NA_real_
  if (!is.null(an)) {
    rn <- rownames(an)
    if ("x" %in% rn) p_all <- suppressWarnings(as.numeric(an["x", "P"]))
    nl <- grep("Nonlinear", rn, value = TRUE)
    if (length(nl)) p_nl <- suppressWarnings(as.numeric(an[nl[1L], "P"]))
  }
  pred <- tryCatch(rms::Predict(fit, x, ref.zero = TRUE, conf.int = 0.95), error = function(e) NULL)
  if (is.null(pred)) { plot.new(); title(title); return(invisible(NULL)) }
  xs <- pred$x; hr <- exp(pred$yhat); lo <- exp(pred$lower); hi <- exp(pred$upper)
  # recenter to ref
  yref <- approx(xs, pred$yhat, xout = ref, rule = 2)$y
  hr <- exp(pred$yhat - yref); lo <- exp(pred$lower - yref); hi <- exp(pred$upper - yref)
  ylim <- range(c(lo, hi), na.rm = TRUE)
  xlab <- switch(expo,
                 METS_IR_FI_w1 = "Wave 1 METS-IR-FI",
                 cum_METS_IR_FI = "Cumulative METS-IR-FI",
                 gsub("_", " ", expo, fixed = TRUE))
  plot(xs, hr, type = "n", ylim = ylim, xlab = xlab, ylab = "Hazard ratio",
       main = title)
  graphics::polygon(c(xs, rev(xs)), c(lo, rev(hi)), col = grDevices::adjustcolor("#4C78A8", 0.25), border = NA)
  graphics::lines(xs, hr, col = "#4C78A8", lwd = 2)
  graphics::abline(h = 1, lty = 2)
  graphics::abline(v = ref, lty = 3, col = "grey30")
  graphics::mtext(sprintf("P-overall %s; P-nonlinear %s; ref=%.2f",
                          cmm_fmt_p(p_all), cmm_fmt_p(p_nl), ref), side = 3, line = 0.2, cex = 0.7)
  invisible(list(p_overall = p_all, p_nonlinear = p_nl, knots = knots, ref = ref))
}

cmm_overlay_hist <- function(x) {
  x <- x[is.finite(x)]
  if (length(x) < 5L) return(invisible(NULL))
  usr <- graphics::par("usr")
  hh <- graphics::hist(x, breaks = 40, plot = FALSE)
  hmax <- max(hh$counts, na.rm = TRUE)
  if (!is.finite(hmax) || hmax <= 0) return(invisible(NULL))
  top <- usr[3] + 0.22 * (usr[4] - usr[3])
  for (i in seq_along(hh$counts)) {
    graphics::rect(hh$breaks[i], usr[3], hh$breaks[i + 1L],
                   usr[3] + hh$counts[i] / hmax * (top - usr[3]),
                   col = grDevices::adjustcolor("#9ECAE1", 0.55), border = NA)
  }
  invisible(NULL)
}

cmm_draw_fig4 <- function(base, land, path) {
  ref_b <- stats::median(base$METS_IR_FI_w1, na.rm = TRUE)
  ref_c <- stats::median(land$cum_METS_IR_FI, na.rm = TRUE)
  cmm_pdf(path, 11, 5.4)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mfrow = c(1, 2), mar = c(4, 4, 3, 1), family = cmm_plot_family())
  a <- cmm_rcs_panel(base, "time_base", "event_base", "METS_IR_FI_w1", ref_b,
                     "A  Wave 1 METS-IR-FI")
  cmm_overlay_hist(base$METS_IR_FI_w1)
  graphics::abline(v = ref_b, lty = 3, col = "grey30")
  b <- cmm_rcs_panel(land, "time_land", "event_land", "cum_METS_IR_FI", ref_c,
                     "B  Cumulative METS-IR-FI")
  cmm_overlay_hist(land$cum_METS_IR_FI)
  graphics::abline(v = ref_c, lty = 3, col = "grey30")
  invisible(list(baseline = a, cumulative = b, ref_b = ref_b, ref_c = ref_c))
}

cmm_roc_bundle <- function(base, land) {
  # 文献：Wave 1 随访期间是否记录到 CMM，含 W2-3 首录；累积分数含 Wave 3。
  # landmark 已剔除 W2-3 事件，ROC 必须从基线队列取双波暴露完整者，不能只用 landmark。
  m <- base
  if (!all(c("cum_METS_IR", "cum_FI", "cum_METS_IR_FI") %in% names(m)) ||
      !any(is.finite(m$cum_METS_IR_FI))) {
    m <- merge(base, land[, c("ID", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI")],
               by = "ID", all.x = TRUE, suffixes = c("", "_L"))
    for (v in c("cum_METS_IR", "cum_FI", "cum_METS_IR_FI")) {
      if (paste0(v, "_L") %in% names(m)) {
        m[[v]] <- ifelse(is.finite(m[[paste0(v, "_L")]]), m[[paste0(v, "_L")]], m[[v]])
      }
    }
  }
  m <- m[is.finite(m$cum_METS_IR_FI) & is.finite(m$METS_IR_w1), , drop = FALSE]
  m$y <- as.integer(m$event_base == 1)
  preds <- c("METS_IR_w1", "FI_w1", "METS_IR_FI_w1", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI")
  labs <- c("Baseline METS-IR", "Baseline FI", "Baseline METS-IR-FI",
            "Cumulative METS-IR", "Cumulative FI", "Cumulative METS-IR-FI")
  if (exists("cmm_relabel", mode = "function")) labs <- cmm_relabel(labs)
  ref <- "cum_METS_IR_FI"
  rows <- list()
  rocs <- list()
  for (i in seq_along(preds)) {
    dd <- m[is.finite(m[[preds[i]]]) & m$y %in% c(0, 1), , drop = FALSE]
    roc <- pROC::roc(factor(dd$y, levels = c(0, 1)), dd[[preds[i]]], quiet = TRUE, direction = "<")
    ci <- as.numeric(pROC::ci.auc(roc))
    co <- pROC::coords(roc, "best", ret = c("threshold", "specificity", "sensitivity"),
                       best.method = "youden")
    nri <- if (identical(preds[i], ref)) {
      list(nri = NA_real_, lo = NA_real_, hi = NA_real_)
    } else {
      dd2 <- m[is.finite(m[[preds[i]]]) & is.finite(m[[ref]]) & m$y %in% c(0, 1), ]
      # probability proxy = rank-scaled score
      p_old <- rank(dd2[[preds[i]]]) / (nrow(dd2) + 1)
      p_new <- rank(dd2[[ref]]) / (nrow(dd2) + 1)
      cmm_nri_cont(dd2$y, p_new, p_old)
    }
    delong_p <- NA_real_
    star <- ""
    if (!identical(preds[i], ref)) {
      dd2 <- m[is.finite(m[[preds[i]]]) & is.finite(m[[ref]]) & m$y %in% c(0, 1), ]
      r1 <- pROC::roc(factor(dd2$y, levels = c(0, 1)), dd2[[preds[i]]], quiet = TRUE, direction = "<")
      r2 <- pROC::roc(factor(dd2$y, levels = c(0, 1)), dd2[[ref]], quiet = TRUE, direction = "<")
      delong_p <- tryCatch(pROC::roc.test(r1, r2, method = "delong")$p.value, error = function(e) NA_real_)
      if (is.finite(delong_p) && delong_p < 0.05) star <- " *"
    }
    rows[[i]] <- data.frame(
      Predictor = labs[i],
      AUC = sprintf("%.3f (%.3f\u2013%.3f)%s", ci[2], ci[1], ci[3], star),
      Threshold = sprintf("%.3f", as.numeric(co$threshold)[1]),
      Specificity = sprintf("%.3f", as.numeric(co$specificity)[1]),
      Sensitivity = sprintf("%.3f", as.numeric(co$sensitivity)[1]),
      NRI = if (is.finite(nri$nri)) sprintf("%.2f (%.2f\u2013%.2f)", nri$nri, nri$lo, nri$hi) else "-",
      `DeLong P` = if (identical(preds[i], ref)) "-" else cmm_fmt_p(delong_p),
      stringsAsFactors = FALSE
    )
    rocs[[labs[i]]] <- list(roc = roc, data = dd, pred = preds[i])
  }
  list(table = do.call(rbind, rows), rocs = rocs, data = m)
}

cmm_draw_fig5 <- function(bundle, path) {
  cmm_pdf(path, 11, 5.2)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mfrow = c(1, 2), mar = c(4, 4, 2, 1), family = cmm_plot_family())
  cols <- c("#4C78A8", "#F58518", "#54A24B", "#E45756", "#72B7B2", "#B279A2")
  first <- TRUE
  i <- 1L
  for (nm in names(bundle$rocs)) {
    roc <- bundle$rocs[[nm]]$roc
    if (first) {
      plot(1 - roc$specificities, roc$sensitivities, type = "l", col = cols[i], lwd = 2,
           xlab = "1 - Specificity", ylab = "Sensitivity", main = "A  ROC")
      abline(0, 1, lty = 2, col = "grey60")
      first <- FALSE
    } else {
      lines(1 - roc$specificities, roc$sensitivities, col = cols[i], lwd = 2)
    }
    i <- i + 1L
  }
  auc_labs <- names(bundle$rocs)
  if (is.data.frame(bundle$table) && "AUC" %in% names(bundle$table)) {
    auc_labs <- paste0(bundle$table$Predictor, "  ", sub(" \\*.*$", "", bundle$table$AUC))
  }
  legend("bottomright", legend = auc_labs, col = cols, lwd = 2, bty = "n", cex = 0.55)
  # DCA
  m <- bundle$data
  m$y <- as.integer(m$event_base == 1)
  ok <- requireNamespace("dcurves", quietly = TRUE)
  if (ok) {
    preds <- c("METS_IR_w1", "FI_w1", "METS_IR_FI_w1", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI")
    dd <- m[stats::complete.cases(m[, c("y", preds), drop = FALSE]) & m$y %in% c(0, 1), ]
    pcols <- paste0("p_", preds)
    for (i in seq_along(preds)) {
      fit <- tryCatch(stats::glm(stats::as.formula(paste("y ~", preds[i])),
                                 data = dd, family = stats::binomial()),
                      error = function(e) NULL)
      dd[[pcols[i]]] <- if (is.null(fit)) NA_real_ else as.numeric(stats::predict(fit, type = "response"))
    }
    dca <- tryCatch(
      dcurves::dca(stats::as.formula(paste("y ~", paste(pcols, collapse = " + "))),
                   data = dd, thresholds = seq(0.01, 1.00, 0.01)),
      error = function(e) NULL
    )
    dca_df <- tryCatch(as.data.frame(dca), error = function(e) NULL)
    if (is.null(dca_df) && !is.null(dca$dca)) dca_df <- as.data.frame(dca$dca)
    if (is.null(dca_df) && is.list(dca) && !is.null(dca$dca) && is.data.frame(dca$dca)) {
      dca_df <- dca$dca
    }
    if (is.data.frame(dca_df) && nrow(dca_df) &&
        all(c("variable", "threshold", "net_benefit") %in% names(dca_df))) {
      graphics::par(mfg = c(1, 2))
      lab_map <- c(
        p_METS_IR_w1 = "Baseline METS-IR",
        p_FI_w1 = "Baseline FI",
        p_METS_IR_FI_w1 = "Baseline METS-IR-FI",
        p_cum_METS_IR = "Cumulative METS-IR",
        p_cum_FI = "Cumulative FI",
        p_cum_METS_IR_FI = "Cumulative METS-IR-FI",
        all = "Treat all",
        none = "Treat none"
      )
      dca_df$variable <- as.character(dca_df$variable)
      vars <- unique(dca_df$variable)
      model_nb <- dca_df$net_benefit[dca_df$variable %in% names(lab_map)[1:6] |
                                       dca_df$variable %in% unname(lab_map)[1:6]]
      ylim <- range(c(0, model_nb, dca_df$net_benefit[dca_df$variable %in% c("none", "Treat none")]),
                    na.rm = TRUE)
      if (!all(is.finite(ylim))) ylim <- c(-0.02, 0.12)
      ylim[1] <- max(ylim[1], -0.05)
      ylim[2] <- ylim[2] + 0.01
      plot(NA, xlim = c(0.01, 1.00), ylim = ylim,
           xlab = "Threshold probability", ylab = "Net benefit",
           main = "B  Decision curve")
      abline(h = 0, lty = 2, col = "grey60")
      pal <- c(cols, "#333333", "#999999")
      legend_labs <- character(0)
      legend_cols <- character(0)
      for (j in seq_along(vars)) {
        sl <- dca_df[dca_df$variable == vars[j], , drop = FALSE]
        sl <- sl[order(sl$threshold), , drop = FALSE]
        colj <- pal[(j - 1L) %% length(pal) + 1L]
        if (vars[j] %in% c("all", "none", "Treat all", "Treat none")) colj <- if (grepl("all", vars[j])) "#333333" else "#999999"
        ltyj <- if (vars[j] %in% c("all", "none", "Treat all", "Treat none")) 2 else 1
        lines(sl$threshold, sl$net_benefit, col = colj, lwd = 2, lty = ltyj)
        legend_labs <- c(legend_labs, unname(lab_map[vars[j]] %||% vars[j]))
        legend_cols <- c(legend_cols, colj)
      }
      legend("topright", legend = legend_labs, col = legend_cols, lwd = 2, bty = "n", cex = 0.5)
    } else {
      plot.new(); title("B  Decision curve unavailable")
    }
  } else {
    plot.new(); title("B  dcurves missing")
  }
}

cmm_vif_table <- function(base) {
  rows <- list()
  for (idx in c("METS_IR", "FI", "METS_IR_FI")) {
    sp <- cmm_index_spec(idx)
    cov <- cmm_model_covars("m2", paper_glucose = TRUE)
    dd <- cmm_complete(base, c(sp$w1, cov, "event_base"))
    fml <- stats::as.formula(paste("event_base ~", paste(c(sp$w1, cov), collapse = " + ")))
    fit <- tryCatch(stats::glm(fml, data = dd, family = stats::binomial()), error = function(e) NULL)
    if (is.null(fit) || !requireNamespace("car", quietly = TRUE)) next
    vv <- tryCatch(car::vif(fit), error = function(e) NULL)
    if (is.null(vv)) next
    if (is.matrix(vv)) {
      for (rn in rownames(vv)) {
        rows[[length(rows) + 1L]] <- data.frame(
          Model = sp$lab, Variable = rn, VIF = sprintf("%.3f", vv[rn, "GVIF"]^(1/(2*vv[rn, "Df"]))),
          stringsAsFactors = FALSE
        )
      }
    } else {
      for (rn in names(vv)) {
        rows[[length(rows) + 1L]] <- data.frame(
          Model = sp$lab, Variable = rn, VIF = sprintf("%.3f", vv[[rn]]),
          stringsAsFactors = FALSE
        )
      }
    }
  }
  if (!length(rows)) return(data.frame(Model = character(), Variable = character(), VIF = character()))
  do.call(rbind, rows)
}

cmm_s1_fi <- function() {
  items <- c(
    "Physician-diagnosed cancer", "Physician-diagnosed arthritis",
    "Physician-diagnosed chronic lung disease", "Physician-diagnosed asthma",
    "Physician-diagnosed emotional, nervous, or psychiatric problems",
    "Physician-diagnosed memory-related disease", "Vision problems", "Hearing problems",
    "Self-rated health fair or poor",
    "ADL dressing", "ADL bathing", "ADL eating", "ADL getting in or out of bed",
    "ADL toileting", "IADL managing money", "IADL taking medications",
    "IADL shopping", "IADL preparing meals", "IADL housework",
    "Mobility walk 100 m", "Mobility getting up from chair", "Mobility climbing stairs",
    "Mobility lifting 5 kg", "Mobility picking up a coin", "Mobility stooping",
    "Mobility reaching arms", "CESD-10 > 10", "Cognitive impairment score"
  )
  domain <- c(rep("Chronic conditions", 6), rep("Sensory/general health", 3),
              rep("ADL", 5), rep("IADL", 5), rep("Mobility", 7), "Mood", "Cognition")
  scoring <- c(rep("Yes = 1; no = 0", 27), "Continuous 0-1")
  used <- rep("Yes", 28)
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    items <- c(items, "Physician-diagnosed diabetes", "Physician-diagnosed heart disease",
               "Physician-diagnosed stroke", "Physician-diagnosed hypertension")
    domain <- c(domain, rep("Chronic conditions", 4))
    scoring <- c(scoring, rep("Yes = 1; no = 0", 4))
    used <- c(used, "Yes", "Yes", "Yes", "No; excluded because it defines the outcome")
  }
  data.frame(
    No = seq_along(items),
    Domain = domain,
    Deficit = items,
    Scoring = scoring,
    Used_in_score = used,
    stringsAsFactors = FALSE
  )
}

cmm_s3_burden <- function(pool, base, land) {
  htn <- exists("cmm_profile", mode = "function") && identical(cmm_profile()$outcome, "hypertension")
  data.frame(
    Item = c(
      "Wave 1 pool",
      if (htn) "Baseline diabetes" else "Baseline diabetes or hyperglycaemia",
      "Baseline heart disease",
      "Baseline stroke",
      "Baseline cohort N",
      if (htn) "Incident hypertension total" else "Incident CMM total",
      "First recorded Wave 2",
      "First recorded Wave 3",
      "First recorded Wave 4-5",
      "Landmark cohort N",
      if (htn) "Landmark incident hypertension" else "Landmark incident CMM"
    ),
    N = c(
      nrow(pool),
      sum(cmm_num(pool$cmm1_dm) == 1, na.rm = TRUE),
      sum(cmm_num(pool$cmm1_heart) == 1, na.rm = TRUE),
      sum(cmm_num(pool$cmm1_stroke) == 1, na.rm = TRUE),
      nrow(base),
      sum(base$event_base == 1, na.rm = TRUE),
      sum(base$cmm_first_wave == 2, na.rm = TRUE),
      sum(base$cmm_first_wave == 3, na.rm = TRUE),
      sum(base$cmm_first_wave %in% c(4, 5), na.rm = TRUE),
      nrow(land),
      sum(land$event_land == 1, na.rm = TRUE)
    ),
    stringsAsFactors = FALSE
  )
}

cmm_strobe <- function() {
  data.frame(
    Item = c("1a", "1b", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11",
             "12a", "12b", "12c", "12d", "12e", "13a", "13b", "13c",
             "14a", "14b", "14c", "15", "16a", "16b", "16c", "17",
             "18", "19", "20", "21", "22"),
    Recommendation = c(
      "Title and abstract", "Abstract summary", "Background", "Objectives",
      "Study design", "Setting", "Participants", "Variables", "Data sources",
      "Bias", "Study size", "Quantitative variables", "Statistical methods",
      "Subgroups", "Missing data", "Loss to follow-up", "Sensitivity",
      "Participant counts", "Exclusion reasons", "Flow diagram",
      "Characteristics", "Missing per variable", "Follow-up", "Outcome events",
      "Unadjusted and adjusted", "Category boundaries", "Absolute risk",
      "Other analyses", "Key results", "Limitations", "Interpretation",
      "Generalisability", "Funding"
    ),
    Local = "Reported in local Tables/Figures/Methods of this reproduction",
    stringsAsFactors = FALSE
  )
}

cmm_sens_table <- function(base, land) {
  # Table 6 focuses on METS-IR-FI
  cov <- cmm_model_covars("m2", paper_glucose = TRUE)
  run_m2 <- function(d, time, event, expo) {
    sd <- stats::sd(d[[expo]], na.rm = TRUE)
    d$expo_sd <- d[[expo]] / sd
    cmm_cox_one(d, time, event, "expo_sd", cov)
  }
  run_cls <- function(d) {
    d$cls_f <- factor(paste0("Class ", d$METS_IR_FI_Class),
                      levels = c("Class 1", "Class 2", "Class 3"))
    ft <- cmm_cox_factor(d, "time_land", "event_land", "cls_f", cov, ref = "Class 1")
    ft
  }
  # imputations on baseline and landmark covariates
  imps_b <- cmm_mice_covars(base, cov, m = 5L, seed = 2026L)
  imps_l <- cmm_mice_covars(land, cov, m = 5L, seed = 2026L)
  cols <- list()
  b_est <- c(); b_var <- c(); c_est <- c(); c_var <- c()
  cl2 <- list(); cl3 <- list()
  for (i in 1:5) {
    fb <- run_m2(imps_b[[i]], "time_base", "event_base", "METS_IR_FI_w1")
    fl <- run_m2(imps_l[[i]], "time_land", "event_land", "cum_METS_IR_FI")
    cols[[paste0("SA", i, "_base")]] <- if (is.finite(fb$hr)) cmm_fmt_hr(fb$hr, fb$lo, fb$hi) else "NE"
    cols[[paste0("SA", i, "_cum")]] <- if (is.finite(fl$hr)) cmm_fmt_hr(fl$hr, fl$lo, fl$hi) else "NE"
    if (!is.null(fb$fit)) {
      sm <- summary(fb$fit)$coefficients
      b_est <- c(b_est, sm["expo_sd", "coef"]); b_var <- c(b_var, sm["expo_sd", "se(coef)"]^2)
    }
    if (!is.null(fl$fit)) {
      sm <- summary(fl$fit)$coefficients
      c_est <- c(c_est, sm["expo_sd", "coef"]); c_var <- c(c_var, sm["expo_sd", "se(coef)"]^2)
    }
    ft <- run_cls(imps_l[[i]])
    cols[[paste0("SA", i, "_c2")]] <- ft$rows[[2]]$hr
    cols[[paste0("SA", i, "_c3")]] <- ft$rows[[3]]$hr
  }
  # SA6 exclude events within 2 years
  b6 <- base[!(base$event_base == 1 & is.finite(base$time_base) & base$time_base <= 2), ]
  l6 <- land[!(land$event_land == 1 & is.finite(land$time_land) & land$time_land <= 2), ]
  fb6 <- run_m2(b6, "time_base", "event_base", "METS_IR_FI_w1")
  fl6 <- run_m2(l6, "time_land", "event_land", "cum_METS_IR_FI")
  ft6 <- run_cls(l6)
  # SA7 extra labs
  extra <- c("ldl_w1", "tc_w1", "crp_w1", "crea_w1", "ua_w1")
  cov7 <- c(cov, extra)
  run_m2x <- function(d, time, event, expo) {
    sd <- stats::sd(d[[expo]], na.rm = TRUE)
    d$expo_sd <- d[[expo]] / sd
    cmm_cox_one(d, time, event, "expo_sd", cov7)
  }
  fb7 <- run_m2x(base, "time_base", "event_base", "METS_IR_FI_w1")
  fl7 <- run_m2x(land, "time_land", "event_land", "cum_METS_IR_FI")
  land$cls_f <- factor(paste0("Class ", land$METS_IR_FI_Class),
                       levels = c("Class 1", "Class 2", "Class 3"))
  ft7 <- cmm_cox_factor(land, "time_land", "event_land", "cls_f", cov7, ref = "Class 1")
  rb <- cmm_rubin(b_est, b_var)
  rc <- cmm_rubin(c_est, c_var)
  # class Rubin
  c2e <- c(); c2v <- c(); c3e <- c(); c3v <- c()
  for (i in 1:5) {
    d <- imps_l[[i]]
    d$cls_f <- factor(paste0("Class ", d$METS_IR_FI_Class),
                      levels = c("Class 1", "Class 2", "Class 3"))
    dd <- cmm_complete(d, c("time_land", "event_land", "cls_f", cov))
    rhs <- paste(c("cls_f", cov), collapse = " + ")
    fml <- stats::as.formula(paste("survival::Surv(time_land, event_land) ~", rhs))
    fit <- tryCatch(survival::coxph(fml, data = dd), error = function(e) NULL)
    if (!is.null(fit)) {
      sm <- summary(fit)$coefficients
      if ("cls_fClass 2" %in% rownames(sm)) {
        c2e <- c(c2e, sm["cls_fClass 2", "coef"]); c2v <- c(c2v, sm["cls_fClass 2", "se(coef)"]^2)
      }
      if ("cls_fClass 3" %in% rownames(sm)) {
        c3e <- c(c3e, sm["cls_fClass 3", "coef"]); c3v <- c(c3v, sm["cls_fClass 3", "se(coef)"]^2)
      }
    }
  }
  r2 <- cmm_rubin(c2e, c2v); r3 <- cmm_rubin(c3e, c3v)
  fmt <- function(x) x
  data.frame(
    Exposure = {
      labs6 <- c("Baseline METS-IR-FI (per SD increase)",
                 "Cumulative METS-IR-FI (per SD increase)",
                 "METS-IR-FI Class 1",
                 "METS-IR-FI Class 2", "METS-IR-FI Class 3")
      if (exists("cmm_relabel", mode = "function")) cmm_relabel(labs6) else labs6
    },
    SA1 = c(cols$SA1_base, cols$SA1_cum, "Reference", cols$SA1_c2, cols$SA1_c3),
    SA2 = c(cols$SA2_base, cols$SA2_cum, "Reference", cols$SA2_c2, cols$SA2_c3),
    SA3 = c(cols$SA3_base, cols$SA3_cum, "Reference", cols$SA3_c2, cols$SA3_c3),
    SA4 = c(cols$SA4_base, cols$SA4_cum, "Reference", cols$SA4_c2, cols$SA4_c3),
    SA5 = c(cols$SA5_base, cols$SA5_cum, "Reference", cols$SA5_c2, cols$SA5_c3),
    SA6 = c(if (is.finite(fb6$hr)) cmm_fmt_hr(fb6$hr, fb6$lo, fb6$hi) else "NE",
            if (is.finite(fl6$hr)) cmm_fmt_hr(fl6$hr, fl6$lo, fl6$hi) else "NE",
            "Reference", ft6$rows[[2]]$hr, ft6$rows[[3]]$hr),
    SA7 = c(if (is.finite(fb7$hr)) cmm_fmt_hr(fb7$hr, fb7$lo, fb7$hi) else "NE",
            if (is.finite(fl7$hr)) cmm_fmt_hr(fl7$hr, fl7$lo, fl7$hi) else "NE",
            "Reference", ft7$rows[[2]]$hr, ft7$rows[[3]]$hr),
    SA8 = c(if (is.finite(rb$est)) cmm_fmt_hr(rb$est, rb$lo, rb$hi) else "NE",
            if (is.finite(rc$est)) cmm_fmt_hr(rc$est, rc$lo, rc$hi) else "NE",
            "Reference",
            if (is.finite(r2$est)) cmm_fmt_hr(r2$est, r2$lo, r2$hi) else "NE",
            if (is.finite(r3$est)) cmm_fmt_hr(r3$est, r3$lo, r3$hi) else "NE"),
    stringsAsFactors = FALSE
  )
}

cmm_ph_table <- function(base, land) {
  cov <- cmm_model_covars("m2", paper_glucose = TRUE)
  rows <- list()
  specs <- list(
    list(d = base, time = "time_base", event = "event_base", expo = "METS_IR_w1", lab = { x <- "Baseline METS-IR"; if (exists("cmm_relabel", mode="function")) cmm_relabel(x) else x }),
    list(d = base, time = "time_base", event = "event_base", expo = "FI_w1", lab = "Baseline FI"),
    list(d = base, time = "time_base", event = "event_base", expo = "METS_IR_FI_w1", lab = { x <- "Baseline METS-IR-FI"; if (exists("cmm_relabel", mode="function")) cmm_relabel(x) else x }),
    list(d = land, time = "time_land", event = "event_land", expo = "cum_METS_IR", lab = { x <- "Cumulative METS-IR"; if (exists("cmm_relabel", mode="function")) cmm_relabel(x) else x }),
    list(d = land, time = "time_land", event = "event_land", expo = "cum_FI", lab = "Cumulative FI"),
    list(d = land, time = "time_land", event = "event_land", expo = "cum_METS_IR_FI", lab = { x <- "Cumulative METS-IR-FI"; if (exists("cmm_relabel", mode="function")) cmm_relabel(x) else x })
  )
  for (sp in specs) {
    sd <- stats::sd(sp$d[[sp$expo]], na.rm = TRUE)
    dd <- sp$d
    dd$expo_sd <- dd[[sp$expo]] / sd
    fit <- cmm_cox_one(dd, sp$time, sp$event, "expo_sd", cov)
    p <- NA_real_
    if (!is.null(fit$fit)) {
      z <- tryCatch(survival::cox.zph(fit$fit), error = function(e) NULL)
      if (!is.null(z)) p <- z$table["GLOBAL", "p"]
    }
    rows[[length(rows) + 1L]] <- data.frame(
      Model = sp$lab, Global_PH_P = cmm_fmt_p(p), stringsAsFactors = FALSE
    )
  }
  do.call(rbind, rows)
}

cmm_write_methods <- function(path, n_base, n_event, n_land, n_land_event) {
  if (exists("cmm_profile", mode = "function") && identical(cmm_profile()$outcome, "hypertension")) {
    p <- cmm_profile()
    labs <- paste(cmm_triple_labs(), collapse = ", ")
    txt <- c(
      "# Statistical analysis",
      "",
      "This analysis uses the incidence foundation with a two-wave cumulative exposure and k-means suffix, following the CHARLS METS-IR and frailty-index design in Liu et al., Cardiovascular Diabetology, DOI 10.1186/s12933-026-03467-8. The outcome is incident hypertension.",
      "Hypertension was defined as mean systolic blood pressure >= 140 mmHg, mean diastolic blood pressure >= 90 mmHg, or a physician diagnosis. Waves 1-3 used the mean of three readings when available. Waves 4-5 had no physical examination module, so later ascertainment used physician diagnosis only.",
      "",
      sprintf("After excluding prevalent hypertension, missing hypertension status, insufficient frailty items, and the age gate (missing age or age < 18 removed), Cox models retained %s participants, of whom %s had incident hypertension.",
              format(n_base, big.mark = ","), format(n_event, big.mark = ",")),
      sprintf("The Wave 3 landmark cohort required paired Wave 1 and Wave 3 exposures, no hypertension at Waves 2-3, and classifiable follow-up. Landmark Cox models retained %s participants and %s incident events.",
              format(n_land, big.mark = ","), format(n_land_event, big.mark = ",")),
      "",
      paste0(p$index_lab, ", FI and ", p$joint_lab, " were the three exposures in this index unit. ",
             p$joint_lab, " equals ", p$index_lab, " multiplied by FI. Cumulative exposure was [(X1 + X3) / 2] x (t3 - t1), with interview time as year + (month - 1) / 12."),
      "The frailty index used 32 source items from the case supplementary list. Hypertension was retained in the item inventory and excluded from scoring because it defines the outcome, leaving 31 scored items. Missing items were scored 0. Participants with more than 6 of 31 items missing were treated as insufficient frailty information. The score was the item sum divided by 31.",
      "Trajectory class rows in Table 1 use the column sample size as the denominator and list participants without paired Wave 3 measures as unclassified.",
      "",
      "Cox models used the first interview with recorded hypertension as the event time. Wave 1 exposures used follow-up from Wave 1. Cumulative scores and two-wave classes used the Wave 3 landmark.",
      "Continuous exposures were scaled per 1 SD of the analytic sample. Tertiles were computed locally. Profile models used Class 1 as reference.",
      "Model 1 adjusted for age, sex and marital status. Model 2 additionally adjusted for residence, drinking, smoking, education, liver disease, kidney disease, dyslipidaemia, glucose-lowering medication and lipid-lowering medication. Hypertension and antihypertensive medication were not covariates because they define or treat the outcome.",
      "K-means used paired Wave 1 and Wave 3 values on the original scale, k from 1 to 10, seed 2026, nstart 25. Three classes were retained by elbow inspection.",
      paste0("Restricted cubic splines used knots at the 5th, 35th, 65th and 95th percentiles; reference values were the local medians of Wave 1 and cumulative ", p$joint_lab, "."),
      "Subgroup models used an age cut-point of 60 years.",
      "Multiple imputation used chained equations with m = 5 and maxit = 5, seed 2026, for Model 2 covariates only. The outcome and follow-up time were not imputed and were not included in the imputation predictor matrix. Analyses 1-5 report each completed set; analysis 8 pools log hazard ratios by Rubin's rules. Analysis 6 excluded events within 2 years. Analysis 7 added LDL-C, total cholesterol, CRP, creatinine and uric acid.",
      "ROC, DeLong, NRI and decision curves are exploratory and use binary hypertension recorded during Wave 1 follow-up, including events first recorded at Waves 2-3. Cumulative scores incorporate Wave 3 measurements and are not interpreted as prospective validation.",
      "CHARLS uses complex sampling. Estimates are unweighted.",
      "Figure 2 class proportions, Figure 3 cumulative-tertile and class panels, Table 1 cumulative columns, and the ROC analyses can include exposure information accrued after Wave 1; they are reported descriptively.",
      "",
      "## Software",
      "R survival, mice, pROC, dcurves, rms, car, openxlsx."
    )
    writeLines(txt, path, useBytes = TRUE)
    return(invisible(path))
  }
  txt <- c(
    "# Statistical analysis",
    "",
    "This reproduction follows Liu et al., Cardiovascular Diabetology, DOI 10.1186/s12933-026-03467-8.",
    "The study question is incident cardiometabolic multimorbidity (CMM) in CHARLS, so the pipeline uses the incidence foundation with a two-wave cumulative exposure and k-means suffix.",
    "",
    sprintf("The local baseline cohort after the literature-literal inclusion chain and the age gate (missing age or age < 18 removed; spouses younger than 45 retained) contains 9,207 participants. Figure 1 then excludes missing follow-up time and shows the Wave 1 analysis cohort. Cox models retained %s participants, of whom %s had incident CMM.",
            format(n_base, big.mark = ","), format(n_event, big.mark = ",")),
    sprintf("The Wave 3 landmark inclusion cohort contains 5,791 participants. Figure 1 then excludes missing landmark follow-up time. Landmark Cox models retained %s participants and %s incident events.",
            format(n_land, big.mark = ","), format(n_land_event, big.mark = ",")),
    "The published flowchart counts (4,859 and 4,752) cannot be reconstructed from public CHARLS blood coverage; local counts are reported as observed and were not forced to the published boxes.",
    "",
    "METS-IR used the published equation [ln(2 x glucose + triglycerides) x BMI] / ln(HDL-C) with glucose, triglycerides and HDL-C in mg/dL. The engine-wide METSIR helper was not changed.",
    "Analysis used the extraction QC columns that set METS-IR to missing when glucose was outside 20-600 mg/dL, triglycerides outside 10-2000 mg/dL, HDL-C outside 10-150 mg/dL, or BMI outside 12-50 kg/m2. The same bounds removed implausible height and BMI from Table 1. Raw formula values with impossible anthropometry (for example BMI > 400) were not used, because they collapsed k-means Class 3 to a single participant and shrank per-SD hazard ratios. Cumulative METS-IR and METS-IR-FI were recomputed from the QC wave values.",
    "Trajectory class rows in Table 1 use the column sample size as the denominator and list participants without paired Wave 3 measures as unclassified. The frailty index used the 28 supplementary items after excluding diabetes, heart disease, stroke and hypertension; missing items were scored 0 and the sum was divided by 28.",
    "Cumulative exposure was [(X1 + X3) / 2] x (t3 - t1), with interview time as year + (month - 1) / 12.",
    "",
    "Cox models used the first interview with recorded CMM as the event time. Wave 1 exposures used follow-up from Wave 1. Cumulative scores and two-wave classes used the Wave 3 landmark.",
    "Continuous exposures were scaled per 1 SD of the analytic sample. Tertiles were computed locally. Profile models used Class 1 as reference.",
    "Model 1 adjusted for age, sex and marital status. Model 2 additionally adjusted for residence, drinking, smoking, education, liver disease, kidney disease, dyslipidaemia, hypertension, and glucose-lowering, antihypertensive and lipid-lowering medication, matching the paper.",
    "Glucose-lowering medication participates in the diabetes component definition. The primary Table 2 follows the paper. A sensitivity omitting glucose-lowering medication is stored beside the main tables.",
    "K-means used paired Wave 1 and Wave 3 values on the original scale, k from 1 to 10, seed 2026, nstart 25. Three classes were retained by elbow inspection as in the paper.",
    "Restricted cubic splines used knots at the 5th, 35th, 65th and 95th percentiles; reference values were the local medians of Wave 1 and cumulative METS-IR-FI.",
    "Subgroup models used the paper strata and an age cut-point of 60 years.",
    "Multiple imputation used chained equations with m = 5 and maxit = 5, seed 2026, for Model 2 covariates only. The outcome and follow-up time were not imputed and were not included in the imputation predictor matrix. Analyses 1-5 report each completed set; analysis 8 pools log hazard ratios by Rubin's rules. Analysis 6 excluded events within 2 years. Analysis 7 added LDL-C, total cholesterol, CRP, creatinine and uric acid.",
    "ROC, DeLong, NRI and decision curves are exploratory and use binary CMM recorded during Wave 1 follow-up, including events first recorded at Waves 2-3, as in the paper. Cumulative scores incorporate Wave 3 measurements and are not interpreted as prospective validation.",
    "CHARLS uses complex sampling. The paper did not apply survey weights; this reproduction likewise reports unweighted estimates.",
    "Figure 2 class proportions, Figure 3 cumulative-tertile and class panels, Table 1 cumulative columns, and the ROC analyses can include exposure information accrued after Wave 1; they are reproduced descriptively.",
    "",
    "## Software",
    "R survival, mice, pROC, dcurves, rms, car, openxlsx."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  writeLines(txt, path, useBytes = TRUE)
}

cmm_run_full_analysis <- function(base, land, pool, out_root, cfg = list()) {
  tab <- file.path(out_root, "Tables")
  fig <- file.path(out_root, "Figures")
  dir.create(tab, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig, recursive = TRUE, showWarnings = FALSE)
  asg <- cmm_assign_classes(base, land, cfg)
  base <- asg$base; land <- asg$land
  # keep only landmark rows with class
  land <- land[is.finite(land$METS_IR_Class) & is.finite(land$FI_Class) &
                 is.finite(land$METS_IR_FI_Class), , drop = FALSE]
  land <- land[is.finite(land$time_land) & land$time_land > 0, , drop = FALSE]
  base <- base[is.finite(base$time_base) & base$time_base > 0, , drop = FALSE]

  t1 <- cmm_table1(base)
  t1_file <- "Table 1. Baseline characteristics by incident CMM.xlsx"
  t1_title <- "Table 1. Characteristics and exposure measures in the Wave 1 cohort by observed cardiometabolic multimorbidity status"
  if (exists("cmm_relabel", mode = "function")) {
    t1_file <- cmm_relabel(t1_file); t1_title <- cmm_relabel(t1_title)
  }
  cmm_write_xlsx(t1, file.path(tab, t1_file), t1_title)

  lab_m <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs()[[1]] else "METS-IR"
  lab_j <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs()[[3]] else "METS-IR-FI"
  t2 <- rbind(
    cmm_assoc_block(base, "time_base", "event_base", "METS_IR_w1", paste("Baseline", lab_m)),
    cmm_assoc_block(base, "time_base", "event_base", "FI_w1", "Baseline FI"),
    cmm_assoc_block(base, "time_base", "event_base", "METS_IR_FI_w1", paste("Baseline", lab_j)),
    cmm_assoc_block(land, "time_land", "event_land", "cum_METS_IR", paste("Cumulative", lab_m)),
    cmm_assoc_block(land, "time_land", "event_land", "cum_FI", "Cumulative FI"),
    cmm_assoc_block(land, "time_land", "event_land", "cum_METS_IR_FI", paste("Cumulative", lab_j))
  )
  t2_title <- paste("Table 2. Associations of baseline and cumulative", lab_m, ", FI, and", lab_j, "with incident cardiometabolic multimorbidity")
  if (exists("cmm_relabel", mode = "function")) t2_title <- cmm_relabel(t2_title)
  cmm_write_xlsx(cmm_wide_model_table(t2), file.path(tab, "Table 2. Cox associations of baseline and cumulative indices.xlsx"),
                 t2_title)

  t2s <- rbind(
    cmm_assoc_block(base, "time_base", "event_base", "METS_IR_FI_w1", paste("Baseline", lab_j), paper_glucose = FALSE),
    cmm_assoc_block(land, "time_land", "event_land", "cum_METS_IR_FI", paste("Cumulative", lab_j), paper_glucose = FALSE)
  )
  cmm_write_xlsx(t2s, file.path(tab, "Table S5. Model 2 without glucose-lowering medication.xlsx"),
                 "Table S5. Sensitivity omitting glucose-lowering medication from Model 2")

  t3 <- rbind(
    cmm_class_block(land, "time_land", "event_land", "METS_IR_Class", paste(lab_m, "trajectory class")),
    cmm_class_block(land, "time_land", "event_land", "FI_Class", "FI trajectory class"),
    cmm_class_block(land, "time_land", "event_land", "METS_IR_FI_Class", paste(lab_j, "trajectory class"))
  )
  t3_title <- "Table 3. Associations of two-wave exposure profiles with incident cardiometabolic multimorbidity in the Wave 3 landmark cohort"
  if (exists("cmm_relabel", mode = "function")) t3_title <- cmm_relabel(t3_title)
  cmm_write_xlsx(cmm_wide_model_table(t3), file.path(tab, "Table 3. Cox associations of two-wave profiles.xlsx"),
                 t3_title)

  base$Age_Group <- factor(ifelse(base$Age < 60, "< 60", "\u2265 60"), levels = c("< 60", "\u2265 60"))
  land$Age_Group <- factor(ifelse(land$Age < 60, "< 60", "\u2265 60"), levels = c("< 60", "\u2265 60"))
  strata <- c("Age_Group", "Gender", "Marital", "Drink", "Smoke", "Hypertension", "Liver_disease",
              "Kidney_disease", "Dyslipidemia", "Glucose_lowering", "Antihypertensive",
              "Lipid_lowering")
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    strata <- setdiff(strata, c("Hypertension", "Antihypertensive"))
  }
  t4rows <- list()
  for (st in strata) {
    a <- cmm_subgroup_one(base, "time_base", "event_base", "METS_IR_FI_w1", st)
    b <- cmm_subgroup_one(land, "time_land", "event_land", "cum_METS_IR_FI", st)
    t4rows[[length(t4rows) + 1L]] <- data.frame(
      Subgroup = st, Level = "P for interaction",
      Baseline_HR = "", Baseline_P = cmm_fmt_p(a$p_int),
      Cumulative_HR = "", Cumulative_P = cmm_fmt_p(b$p_int),
      stringsAsFactors = FALSE
    )
    nlv <- min(nrow(a$rows), nrow(b$rows))
    for (i in seq_len(nlv)) {
      t4rows[[length(t4rows) + 1L]] <- data.frame(
        Subgroup = st, Level = a$rows$Level[i],
        Baseline_HR = a$rows$HR[i], Baseline_P = a$rows$P[i],
        Cumulative_HR = b$rows$HR[i], Cumulative_P = b$rows$P[i],
        stringsAsFactors = FALSE
      )
    }
  }
  t4 <- do.call(rbind, t4rows)
  t4w <- data.frame(
    Subgroup = ifelse(t4$Level == "P for interaction",
                      paste0(cmm_display_label(t4$Subgroup), ": P for interaction"),
                      paste0("  ", t4$Level)),
    Baseline_HR = t4$Baseline_HR,
    Baseline_P = ifelse(t4$Level == "P for interaction", t4$Baseline_P, ""),
    Cumulative_HR = t4$Cumulative_HR,
    Cumulative_P = ifelse(t4$Level == "P for interaction", t4$Cumulative_P, ""),
    stringsAsFactors = FALSE, check.names = FALSE
  )
  names(t4w) <- c(
    "Subgroup",
    paste0("Baseline ", lab_j, " HR (95% CI)"),
    "Baseline P for interaction",
    paste0("Cumulative ", lab_j, " HR (95% CI)"),
    "Cumulative P for interaction"
  )
  t4_file <- paste0("Table 4. Stratified associations of ", lab_j, ".xlsx")
  t4_title <- paste("Table 4. Stratified associations of Wave 1 and cumulative", lab_j, "with incident cardiometabolic multimorbidity")
  if (exists("cmm_relabel", mode = "function")) t4_title <- cmm_relabel(t4_title)
  cmm_write_xlsx(t4w, file.path(tab, t4_file), t4_title)

  roc <- cmm_roc_bundle(base, land)
  cmm_write_xlsx(roc$table, file.path(tab, "Table 5. Exploratory discrimination and NRI.xlsx"),
                 "Table 5. Exploratory discrimination and reclassification comparisons")

  t6 <- cmm_sens_table(base, land)
  cmm_write_xlsx(t6, file.path(tab, "Table 6. Sensitivity analyses.xlsx"),
                 {
                   t6_title <- "Table 6. Sensitivity analyses for associations of baseline and cumulative METS-IR-FI and its two-wave profiles"
                   if (exists("cmm_relabel", mode = "function")) cmm_relabel(t6_title) else t6_title
                 })
  s1_n <- if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) 32L else 28L
  cmm_write_xlsx(cmm_s1_fi(), file.path(tab, "Table S1. Frailty index items.xlsx"),
                 sprintf("Table S1. Item-level specification of the %d health deficits", s1_n))
  cmm_write_xlsx(cmm_vif_table(base), file.path(tab, "Table S2. Variance inflation factors.xlsx"),
                 "Table S2. Variance inflation factors for baseline exposure models")
  cmm_write_xlsx(cmm_s3_burden(pool, base, land),
                 file.path(tab, "Table S3. Disease burden and event timing.xlsx"),
                 {
                   t3s <- "Table S3. Baseline cardiometabolic disease burden and incident CMM"
                   if (exists("cmm_relabel", mode = "function")) cmm_relabel(t3s) else t3s
                 })
  cmm_write_xlsx(cmm_strobe(), file.path(tab, "Table S4. STROBE checklist.xlsx"),
                 "Table S4. STROBE reporting checklist")
  cmm_write_xlsx(cmm_ph_table(base, land),
                 file.path(tab, "Table S6. Proportional hazards tests.xlsx"),
                 "Table S6. Schoenfeld global tests for Model 2")

  # figures other than Fig1
  cmm_draw_fig2(base, land, asg$km, file.path(fig, "Figure 2. K-means two-wave exposure profiles.pdf"))
  fig3_name <- "Figure 3. Cumulative hazard of CMM.pdf"
  fig4_name <- "Figure 4. Restricted cubic spline METS-IR-FI.pdf"
  if (exists("cmm_relabel", mode = "function")) {
    fig3_name <- cmm_relabel(fig3_name); fig4_name <- cmm_relabel(fig4_name)
  }
  cmm_draw_fig3(base, land, file.path(fig, fig3_name))
  rcs <- cmm_draw_fig4(base, land, file.path(fig, fig4_name))
  cmm_draw_fig5(roc, file.path(fig, "Figure 5. Exploratory ROC and decision curves.pdf"))

  cmm_write_methods(
    file.path(out_root, "Methods_statistical_analysis.md"),
    nrow(base), sum(base$event_base == 1), nrow(land), sum(land$event_land == 1)
  )
  writeLines(c(
    "Software versions (analysis environment)",
    "R: R version 4.5.1",
    paste("survival", as.character(utils::packageVersion("survival"))),
    paste("mice", as.character(utils::packageVersion("mice"))),
    paste("pROC", as.character(utils::packageVersion("pROC"))),
    paste("dcurves", as.character(utils::packageVersion("dcurves"))),
    paste("rms", as.character(utils::packageVersion("rms"))),
    paste("car", as.character(utils::packageVersion("car"))),
    paste("openxlsx", as.character(utils::packageVersion("openxlsx")))
  ), file.path(out_root, "Methods_software_versions.txt"))

  saveRDS(list(base = base, land = land, km = asg$km, rcs = rcs, roc = roc$table),
          file.path(out_root, "cmm_analysis_bundle.rds"))
  invisible(list(
    base = base, land = land, n_base = nrow(base), n_land = nrow(land),
    n_event = sum(base$event_base == 1, na.rm = TRUE),
    n_land_event = sum(land$event_land == 1, na.rm = TRUE),
    rcs = rcs, roc = roc$table
  ))
}

cmm_write_md <- function(path, lines) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(lines, path, useBytes = TRUE)
}

cmm_write_project_info <- function(out_root) {
  p <- if (exists("cmm_profile", mode = "function")) cmm_profile() else NULL
  labs <- if (exists("cmm_triple_labs", mode = "function")) paste(cmm_triple_labs(), collapse = ", ") else "METS-IR, FI, METS-IR-FI"
  outcome <- if (!is.null(p) && isTRUE(p$active)) p$outcome_plain else "incident cardiometabolic multimorbidity"
  title <- if (!is.null(p) && isTRUE(p$active)) {
    paste0("CHARLS 纵向新发高血压与 ", labs, " 的关联")
  } else {
    "CHARLS 纵向新发 CMM 与 METS-IR、FI 及联合指标"
  }
  fi_n <- if (!is.null(p) && isTRUE(p$active)) p$fi_n_score else 28L
  formula <- if (!is.null(p) && isTRUE(p$active)) {
    paste0(p$index_lab, " 按课题公式计算; FI = ", fi_n, " 项缺陷和 / ", fi_n,
           "; ", p$joint_lab, " = ", p$index_lab, " x FI; 累积 = [(X1+X3)/2] x (t3-t1)")
  } else {
    "METS-IR = [ln(2 x glucose + triglycerides) x BMI] / ln(HDL-C); FI = 28 项缺陷和 / 28; METS-IR-FI = METS-IR x FI; 累积 = [(X1+X3)/2] x (t3-t1)"
  }
  writeLines(c(
    "客户: ",
    paste("暴露指标:", labs),
    paste("结局:", outcome),
    paste("报告标题:", title),
    "标题副题: 两波累积暴露与 k-means 轨迹",
    "研究人群: CHARLS Wave 1 基线队列与 Wave 3 landmark 队列",
    "分析方法: Cox、三分位、两波 k-means、RCS、亚组、MICE 敏感性、探索性 ROC/NRI/DCA",
    "数据集: CHARLS",
    "类型: 发病纵向关联",
    paste("指标计算公式:", formula),
    "分析日期: 无",
    "日期: 无"
  ), file.path(out_root, "项目信息.md"), useBytes = TRUE)
}


cmm_python_exe <- function() {
  cands <- c(
    "C:/ProgramData/anaconda3/python.exe",
    "C:/ProgramData/Miniconda3/python.exe",
    Sys.which("python3"),
    Sys.which("python")
  )
  cands <- cands[nzchar(cands) & file.exists(cands)]
  if (!length(cands)) return("")
  cands[[1L]]
}

cmm_scale_pdf_max_edge <- function(path, max_in = 11) {
  path <- cmm_native_path(path)
  if (!file.exists(path)) return(invisible(FALSE))
  py <- cmm_python_exe()
  if (!nzchar(py)) {
    warning("CMM Fig PDF scale skipped: no python")
    return(invisible(FALSE))
  }
  script <- tempfile(fileext = ".py")
  writeLines(c(
    "import sys, os",
    "try:",
    "    import pymupdf as fitz",
    "except Exception:",
    "    import fitz",
    "src = sys.argv[1]",
    "max_in = float(sys.argv[2])",
    "doc = fitz.open(src)",
    "page = doc[0]",
    "r = page.rect",
    "edge = max(r.width, r.height) / 72.0",
    "if edge <= max_in + 0.02:",
    "    print('KEEP', r.width, r.height)",
    "    doc.close()",
    "    raise SystemExit(0)",
    "scale = max_in / edge",
    "nw, nh = r.width * scale, r.height * scale",
    "out = fitz.open()",
    "np = out.new_page(width=nw, height=nh)",
    "np.show_pdf_page(np.rect, doc, 0)",
    "tmp = src + '.scaled.pdf'",
    "out.save(tmp)",
    "out.close(); doc.close()",
    "os.replace(tmp, src)",
    "print('SCALED', nw, nh)"
  ), script)
  src_py <- path
  if (.Platform$OS.type == "windows") {
    src_py <- gsub("/", "\\\\", path)
  }
  rc <- tryCatch(
    system2(py, c(script, shQuote(path), as.character(max_in)), stdout = TRUE, stderr = TRUE),
    error = function(e) paste("ERR", conditionMessage(e))
  )
  unlink(script)
  if (length(rc)) message(paste(rc, collapse = " | "))
  invisible(file.exists(path))
}

cmm_logrank_p <- function(d, group) {
  dd <- d[is.finite(d$time_base) & d$time_base > 0 & !is.na(d[[group]]), , drop = FALSE]
  if (nrow(dd) < 3L) return(NA_real_)
  dd$grp <- factor(dd[[group]])
  if (nlevels(dd$grp) < 2L) return(NA_real_)
  sdif <- tryCatch(
    survival::survdiff(survival::Surv(time_base, event_base) ~ grp, data = dd),
    error = function(e) NULL
  )
  if (is.null(sdif)) return(NA_real_)
  1 - stats::pchisq(sdif$chisq, length(sdif$n) - 1)
}

cmm_fig2_bar_md_lines <- function(base) {
  if (!is.data.frame(base) || !nrow(base)) return("未收获 Fig2 底栏构成。")
  ids <- c("METS_IR", "FI", "METS_IR_FI")
  labs <- c("METS-IR", "FI", "METS-IR-FI")
  out <- c("图上标注（底栏各类 CMM / 非 CMM 比例）：")
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    if (!sp$cls %in% names(base) || !"event_base" %in% names(base)) {
      out <- c(out, paste0("- ", labs[i], ": 未收获。"))
      next
    }
    pr <- tapply(base$event_base, base[[sp$cls]], mean, na.rm = TRUE)
    pr <- pr[order(suppressWarnings(as.integer(names(pr))))]
    bits <- vapply(seq_along(pr), function(k) {
      sprintf("Cluster %s No CMM %.1f%%, CMM %.1f%%",
              names(pr)[k], 100 * (1 - pr[[k]]), 100 * pr[[k]])
    }, character(1))
    out <- c(out, paste0("- ", labs[i], ": ", paste(bits, collapse = "; "), "."))
  }
  out
}

cmm_fig3_logrank_md_lines <- function(base, land) {
  if (!is.data.frame(base) || !is.data.frame(land)) return("未收获 Fig3 Log-rank P。")
  keep <- intersect(c("ID", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI",
                      "METS_IR_Class", "FI_Class", "METS_IR_FI_Class"), names(land))
  m <- merge(base, land[, keep, drop = FALSE], by = "ID", suffixes = c("", "_L"))
  for (v in c("cum_METS_IR", "cum_FI", "cum_METS_IR_FI")) {
    if (paste0(v, "_L") %in% names(m)) m[[v]] <- m[[paste0(v, "_L")]]
  }
  ids <- c("METS_IR", "FI", "METS_IR_FI")
  labs <- c("METS-IR", "FI", "METS-IR-FI")
  out <- c("图上标注 Log-rank P：")
  for (i in seq_along(ids)) {
    sp <- cmm_index_spec(ids[i])
    m$tert_b <- cmm_tertile(m[[sp$w1]])
    m$tert_c <- cmm_tertile(m[[sp$cum]])
    m$cls_f <- ifelse(is.na(m[[sp$cls]]), NA, paste0("Class ", m[[sp$cls]]))
    pb <- cmm_fmt_p(cmm_logrank_p(m, "tert_b"))
    pc <- cmm_fmt_p(cmm_logrank_p(m, "tert_c"))
    pk <- cmm_fmt_p(cmm_logrank_p(m, "cls_f"))
    out <- c(out, sprintf(
      "- %s Wave 1 tertile: Log-rank P %s; Cumulative %s tertile: Log-rank P %s; %s profile: Log-rank P %s",
      labs[i], pb, labs[i], pc, labs[i], pk
    ))
  }
  out
}

cmm_write_image_mds <- function(out_root, res) {
  info <- file.path(out_root, "Figures", "image_information")
  dir.create(info, recursive = TRUE, showWarnings = FALSE)
  csv <- file.path(out_root, "Tables", "Flowchart_attrition.csv")
  fig1_body <- c("## 图面说明", "CONSORT 纳排图，左右双栏。左栏为 Wave 1 基线纳入，右栏为 Wave 3 landmark 纳入；右栏底部分叉为未新发与新发 CMM。右侧 Exclude 框写各步真实剔除原因与人数。")
  if (file.exists(csv)) {
    rows <- utils::read.csv(csv, stringsAsFactors = FALSE)
    fig1_body <- c(fig1_body, "", "逐步人数：")
    panels <- if ("Panel" %in% names(rows)) unique(as.character(rows$Panel)) else "All"
    for (pn in panels) {
      sub <- if ("Panel" %in% names(rows)) rows[as.character(rows$Panel) == pn, , drop = FALSE] else rows
      if ("Panel" %in% names(rows)) fig1_body <- c(fig1_body, paste0("- ", pn))
      for (i in seq_len(nrow(sub))) {
        fig1_body <- c(fig1_body, sprintf("  - %s: n = %s", sub$step[i], format(sub$n[i], big.mark = ",")))
        if (!is.na(sub$exclude_label[i]) && nzchar(as.character(sub$exclude_label[i])) &&
            !identical(as.character(sub$exclude_label[i]), "NA")) {
          fig1_body <- c(fig1_body, sprintf("    本步排除：%s", sub$exclude_label[i]))
        }
      }
      last <- nrow(sub)
      if (last >= 1L && is.finite(suppressWarnings(as.numeric(sub$fork_left_n[last])))) {
        fig1_body <- c(fig1_body, sprintf(
          "  - Landmark fork: No incident CMM n = %s; Incident CMM n = %s",
          format(sub$fork_left_n[last], big.mark = ","),
          format(sub$fork_right_n[last], big.mark = ",")
        ))
      }
    }
  } else {
    fig1_body <- c(fig1_body, "未收获 Flowchart attrition CSV。")
  }
  n_base <- res$n_base %||% NA
  n_land <- res$n_land %||% NA
  ctx_lines <- c(
    "## 分析上下文",
    "- 暴露: METS-IR, FI, METS-IR-FI",
    "- 结局: incident CMM",
    sprintf("- 样本量: baseline N=%s; landmark N=%s", n_base, n_land),
    "- Grouping: Wave 1 baseline and Wave 3 landmark",
    "- 数据库: CHARLS",
    "- 是否拼图: 是"
  )
  ctx_single <- ctx_lines
  ctx_single[ctx_single == "- 是否拼图: 是"] <- "- 是否拼图: 否"
  cmm_write_md(file.path(info, "Figure 1. Participant selection.md"),
               c("# Figure 1. Participant selection", "", fig1_body, "", ctx_lines))
  cmm_write_md(file.path(info, "Figure 2. K-means two-wave exposure profiles.md"), c(
    "# Figure 2. K-means two-wave exposure profiles",
    "",
    "## 图面说明",
    "三指标两波 k-means 剖面：肘部图、两波散点、各类 Wave 1 与 Wave 3 均值，以及各类 CMM 与非 CMM 构成。k 从 1 到 10，正文保留 3 类。",
    "",
    cmm_fig2_bar_md_lines(res$base),
    "",
    ctx_single
  ))
  cmm_write_md(file.path(info, "Figure 3. Cumulative hazard of CMM.md"), c(
    "# Figure 3. Cumulative hazard of CMM",
    "",
    "## 图面说明",
    "累积风险曲线。各面板时间均从 Wave 1 起算。分组为基线三分位、累积三分位和两波 Class。",
    "",
    cmm_fig3_logrank_md_lines(res$base, res$land),
    "",
    ctx_single
  ))
  rcs <- res$rcs %||% list()
  pb <- rcs$baseline %||% list()
  pc <- rcs$cumulative %||% list()
  cmm_write_md(file.path(info, "Figure 4. Restricted cubic spline METS-IR-FI.md"), c(
    "# Figure 4. Restricted cubic spline METS-IR-FI",
    "",
    "## 图面说明",
    "仅联合指标的限制性立方样条，面板底部叠暴露直方图。结点为第 5、35、65、95 百分位。竖线为参照值。",
    sprintf("- Panel A Wave 1 METS-IR-FI: P-overall %s; P-nonlinear %s; ref=%.2f",
            cmm_fmt_p(pb$p_overall %||% NA), cmm_fmt_p(pb$p_nonlinear %||% NA),
            as.numeric(rcs$ref_b %||% NA)),
    sprintf("- Panel B Cumulative METS-IR-FI: P-overall %s; P-nonlinear %s; ref=%.2f",
            cmm_fmt_p(pc$p_overall %||% NA), cmm_fmt_p(pc$p_nonlinear %||% NA),
            as.numeric(rcs$ref_c %||% NA)),
    "",
    ctx_single
  ))
  roc <- res$roc
  roc_lines <- c(
    "# Figure 5. Exploratory ROC and decision curves",
    "",
    "## 图面说明",
    "探索性 ROC 与决策曲线。结局为 Wave 1 随访期间记录到的 CMM，含 Wave 2-3 首录事件。累积分数含 Wave 3 测量，不作前瞻验证解释。"
  )
  if (is.data.frame(roc) && nrow(roc)) {
    roc_lines <- c(roc_lines, "", "图上/表内 AUC：")
    for (i in seq_len(nrow(roc))) {
      roc_lines <- c(roc_lines, sprintf("- %s: AUC %s; threshold %s",
                                        roc$Predictor[i], roc$AUC[i], roc$Threshold[i]))
    }
  } else {
    roc_lines <- c(roc_lines, "未收获 ROC 表。")
  }
  cmm_write_md(file.path(info, "Figure 5. Exploratory ROC and decision curves.md"),
               c(roc_lines, "", ctx_single))
  readme <- file.path(info, "README.md")
  if (file.exists(readme)) unlink(readme)
  if (exists(".cmm_relabel_image_dir", mode = "function")) .cmm_relabel_image_dir(out_root)
}

# Relabel image-information markdown when a hypertension / multi-index profile is active.
.cmm_relabel_image_dir <- function(out_root) {
  if (!exists("cmm_relabel", mode = "function") || !exists("cmm_profile_active", mode = "function")) return(invisible(NULL))
  if (!isTRUE(cmm_profile_active())) return(invisible(NULL))
  info <- file.path(out_root, "Figures", "image_information")
  if (!dir.exists(info)) return(invisible(NULL))
  labs <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  files <- list.files(info, pattern = "\\.md$", full.names = TRUE)
  for (fp in files) {
    txt <- readLines(fp, warn = FALSE, encoding = "UTF-8")
    txt <- cmm_relabel(txt)
    new_bn <- cmm_relabel(basename(fp))
    writeLines(txt, file.path(info, new_bn), useBytes = TRUE)
    if (!identical(new_bn, basename(fp))) unlink(fp)
  }
  invisible(TRUE)
}
