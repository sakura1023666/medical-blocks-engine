#!/usr/bin/env Rscript
# 阶段 3D：8 项核心指标 → 疾病亚型 aOR 梯度
#   主分析：LM28 风险集，Normal 参照，multinom 新发 PE / SPE；1-SD；P for trend
#   敏感性：Non-PE(Normal+GH) 参照
#   扩展：全队列 Early，Normal 参照 5 个一对一 Firth
#
# Rscript run/61_preeclampsia/run_61_pe_8markers_6cat_or_trend.R

`%||%` <- function(a, b) if (!is.null(a)) a else b

.root <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    sp <- normalizePath(dirname(sub("^--file=", "", f[1L])), winslash = "/")
    if (basename(sp) == "61_preeclampsia" && basename(dirname(sp)) == "run") {
      return(normalizePath(file.path(sp, "..", ".."), winslash = "/"))
    }
  }
  normalizePath(Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd()), winslash = "/")
}

root <- .root()
setwd(root)
source(file.path(root, "R/utils.R"))
source("/mnt/g/02block_result/61_Preeclampsia/configs/config_61_preeclampsia_full_new.R")

suppressPackageStartupMessages({
  library(mice)
  library(nnet)
  library(logistf)
  library(ggplot2)
})

options(warn = 1, cli.hyperlink = FALSE)
Sys.setenv(SMOKE_NO_FEISHU = "1")

.seed <- 20261203L
.m <- 5L
.maxit <- 5L

out_shared <- file.path(config$project$output_dir, "_shared")
s16 <- file.path(out_shared, "step16_8markers_subtype_or")
dir.create(file.path(s16, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(s16, "Figures"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(s16, "Data"), recursive = TRUE, showWarnings = FALSE)

# ── marker maps ──────────────────────────────────────────────────────────────
.markers_lm <- c(
  TC = "LM_Total_Cholesterol",
  LDL = "LM_LDL_Cholesterol",
  HDL = "LM_HDL_Cholesterol",
  TG = "LM_Triglycerides",
  UA = "LM_Uric_Acid",
  BMI = "LM_BMI",
  Weight = "LM_Weight",
  Age = "Age"
)
.markers_early <- c(
  TC = "Early_Total_Cholesterol",
  LDL = "Early_LDL_Cholesterol",
  HDL = "Early_HDL_Cholesterol",
  TG = "Early_Triglycerides",
  UA = "Early_Uric_Acid",
  BMI = "Early_BMI",
  Weight = "Early_Weight",
  Age = "Age"
)
.marker_labs <- c(
  TC = "Total cholesterol",
  LDL = "LDL-C",
  HDL = "HDL-C",
  TG = "Triglycerides",
  UA = "Uric acid",
  BMI = "BMI",
  Weight = "Weight",
  Age = "Age"
)

.base_covs <- c("Age", "Parity", "Assisted_Reproduction", "Is_Twin")

.covs_for_marker <- function(mk, available) {
  drop <- character(0)
  if (identical(mk, "Age")) drop <- c(drop, "Age")
  if (identical(mk, "BMI")) drop <- c(drop, "BMI", "Weight", "LM_BMI", "LM_Weight", "Early_BMI", "Early_Weight", "Pre_BMI")
  if (identical(mk, "Weight")) drop <- c(drop, "BMI", "Weight", "LM_BMI", "LM_Weight", "Early_BMI", "Early_Weight", "Pre_BMI")
  # also drop the exposure column name itself if it appears in cov list
  setdiff(intersect(.base_covs, available), drop)
}

.rubin <- function(ests, ses) {
  ok <- is.finite(ests) & is.finite(ses)
  ests <- ests[ok]; ses <- ses[ok]
  if (!length(ests)) {
    return(list(est = NA_real_, se = NA_real_, or = NA_real_,
                or_lo = NA_real_, or_hi = NA_real_, p = NA_real_, m = 0L))
  }
  m <- length(ests)
  qbar <- mean(ests)
  ubar <- mean(ses^2)
  b <- if (m > 1) stats::var(ests) else 0
  t <- ubar + (1 + 1 / m) * b
  se <- sqrt(max(t, 0))
  z <- if (se > 0) qbar / se else NA_real_
  p <- if (is.finite(z)) 2 * stats::pnorm(-abs(z)) else NA_real_
  list(
    est = qbar, se = se, or = exp(qbar),
    or_lo = exp(qbar - 1.96 * se), or_hi = exp(qbar + 1.96 * se),
    p = p, m = m
  )
}

.factorize <- function(d) {
  for (cv in c("Assisted_Reproduction", "Is_Twin")) {
    if (cv %in% names(d) && !is.factor(d[[cv]])) d[[cv]] <- factor(d[[cv]])
  }
  d
}

.nN_by <- function(y, x_finite) {
  # y factor, among rows with finite exposure (pre-SD; use complete after MI)
  vapply(levels(y), function(lv) {
    ii <- y == lv & x_finite
    sprintf("%d/%d", sum(ii, na.rm = TRUE), sum(y == lv, na.rm = TRUE))
  }, character(1))
}

# ============================================================================
# 主分析 + 敏感性：LM28
# ============================================================================
cli::cli_h1("3D main: LM28 Normal vs PE vs SPE (multinom)")

rs_path <- file.path(out_shared, "step12_landmark_riskset", "Data", "Crude_LM28_riskset_last.rds")
if (!file.exists(rs_path)) {
  rs_path <- file.path(out_shared, "supplement_plan", "landmark", "Crude_LM28_riskset_last.rds")
}
rs <- readRDS(rs_path)
rs <- .factorize(rs)
dlab <- as.character(rs$Disease)

# 主分析样本：Normal / PE / SPE
keep_main <- dlab %in% c("Normal", "Preeclampsia", "Severe Preeclampsia")
rs_main <- rs[keep_main, , drop = FALSE]
rs_main$y3 <- factor(
  ifelse(as.character(rs_main$Disease) == "Normal", "Normal",
         ifelse(as.character(rs_main$Disease) == "Preeclampsia", "PE", "SPE")),
  levels = c("Normal", "PE", "SPE")
)
cli::cli_alert_info(
  "主分析 N={nrow(rs_main)} | {paste(names(table(rs_main$y3)), table(rs_main$y3), sep='=', collapse=', ')}"
)

# 敏感性：Non-PE(Normal+GH) / PE / SPE（排除 CH/CH+PE）
keep_sens <- dlab %in% c(
  "Normal", "Gestational Hypertension", "Preeclampsia", "Severe Preeclampsia"
)
rs_sens <- rs[keep_sens, , drop = FALSE]
rs_sens$y3 <- factor(
  ifelse(
    as.character(rs_sens$Disease) %in% c("Normal", "Gestational Hypertension"), "Non-PE",
    ifelse(as.character(rs_sens$Disease) == "Preeclampsia", "PE", "SPE")
  ),
  levels = c("Non-PE", "PE", "SPE")
)
cli::cli_alert_info(
  "敏感性 N={nrow(rs_sens)} | {paste(names(table(rs_sens$y3)), table(rs_sens$y3), sep='=', collapse=', ')}"
)

.run_lm28_multinom <- function(dat, marker_map, analysis_tag, ref_lab) {
  use_markers <- marker_map[marker_map %in% names(dat)]
  use_cov <- intersect(.base_covs, names(dat))
  mi_vars <- unique(c(unname(use_markers), use_cov, "y3"))
  mi_dat <- dat[, mi_vars, drop = FALSE]
  # numeric markers
  for (vn in unname(use_markers)) {
    mi_dat[[vn]] <- suppressWarnings(as.numeric(mi_dat[[vn]]))
  }
  if ("Parity" %in% names(mi_dat)) {
    mi_dat$Parity <- suppressWarnings(as.numeric(mi_dat$Parity))
  }
  set.seed(.seed)
  imp <- mice::mice(
    mi_dat, m = .m, maxit = .maxit, method = "cart",
    printFlag = FALSE, seed = .seed
  )
  saveRDS(imp, file.path(s16, "Data", sprintf("MI_%s_m5.rds", analysis_tag)))

  rows <- list()
  for (mk in names(use_markers)) {
    vn <- use_markers[[mk]]
    cli::cli_h2("{analysis_tag}: {mk} ({vn})")
    est_pe <- se_pe <- est_spe <- se_spe <- est_tr <- se_tr <- numeric(0)
    nN_ref <- nN_pe <- nN_spe <- NA_character_
    sd_used <- NA_real_

    for (i in seq_len(.m)) {
      di <- mice::complete(imp, i)
      di$y3 <- factor(di$y3, levels = levels(dat$y3))
      x <- suppressWarnings(as.numeric(di[[vn]]))
      sdx <- stats::sd(x[is.finite(x)])
      if (!is.finite(sdx) || sdx <= 0) next
      di$x_sd <- (x - mean(x, na.rm = TRUE)) / sdx
      if (i == 1L) {
        sd_used <- sdx
        fin <- is.finite(di$x_sd)
        nN_ref <- sprintf(
          "%d/%d",
          sum(di$y3 == levels(di$y3)[1] & fin, na.rm = TRUE),
          sum(di$y3 == levels(di$y3)[1], na.rm = TRUE)
        )
        nN_pe <- sprintf(
          "%d/%d",
          sum(di$y3 == "PE" & fin, na.rm = TRUE),
          sum(di$y3 == "PE", na.rm = TRUE)
        )
        nN_spe <- sprintf(
          "%d/%d",
          sum(di$y3 == "SPE" & fin, na.rm = TRUE),
          sum(di$y3 == "SPE", na.rm = TRUE)
        )
      }
      covs <- .covs_for_marker(mk, names(di))
      # drop rows with NA in model vars
      use_cols <- c("y3", "x_sd", covs)
      dd <- di[, use_cols, drop = FALSE]
      dd <- dd[stats::complete.cases(dd), , drop = FALSE]
      if (nrow(dd) < 50 || nlevels(droplevels(dd$y3)) < 2) next

      fml <- as.formula(paste("y3 ~ x_sd", if (length(covs)) paste("+", paste(covs, collapse = "+")) else ""))
      fit <- tryCatch(nnet::multinom(fml, data = dd, trace = FALSE, maxit = 300), error = function(e) NULL)
      if (is.null(fit)) next
      sm <- summary(fit)
      cf <- sm$coefficients
      se <- sm$standard.errors
      # rows named PE / SPE (or relative to first level)
      rn <- rownames(cf)
      if ("PE" %in% rn && "x_sd" %in% colnames(cf)) {
        est_pe <- c(est_pe, cf["PE", "x_sd"])
        se_pe <- c(se_pe, se["PE", "x_sd"])
      }
      if ("SPE" %in% rn && "x_sd" %in% colnames(cf)) {
        est_spe <- c(est_spe, cf["SPE", "x_sd"])
        se_spe <- c(se_spe, se["SPE", "x_sd"])
      }

      # trend: Normal/Non-PE=0, PE=1, SPE=2
      dd$score <- as.integer(dd$y3) - 1L
      fml_t <- as.formula(paste("score ~ x_sd", if (length(covs)) paste("+", paste(covs, collapse = "+")) else ""))
      ft <- tryCatch(stats::lm(fml_t, data = dd), error = function(e) NULL)
      if (!is.null(ft)) {
        ct <- summary(ft)$coefficients
        if ("x_sd" %in% rownames(ct)) {
          est_tr <- c(est_tr, ct["x_sd", "Estimate"])
          se_tr <- c(se_tr, ct["x_sd", "Std. Error"])
        }
      }
    }

    rp <- .rubin(est_pe, se_pe)
    rsp <- .rubin(est_spe, se_spe)
    rtr <- .rubin(est_tr, se_tr)

    rows[[length(rows) + 1L]] <- data.frame(
      analysis = analysis_tag,
      marker = mk,
      marker_label = .marker_labs[[mk]] %||% mk,
      exposure_var = vn,
      SD_m1 = sd_used,
      ref = ref_lab,
      contrast = "PE vs Ref",
      nN_ref = nN_ref,
      nN_case = nN_pe,
      m_fit = rp$m,
      aOR_1SD = rp$or,
      CI_low = rp$or_lo,
      CI_high = rp$or_hi,
      P = rp$p,
      P_for_trend = rtr$p,
      stringsAsFactors = FALSE
    )
    rows[[length(rows) + 1L]] <- data.frame(
      analysis = analysis_tag,
      marker = mk,
      marker_label = .marker_labs[[mk]] %||% mk,
      exposure_var = vn,
      SD_m1 = sd_used,
      ref = ref_lab,
      contrast = "SPE vs Ref",
      nN_ref = nN_ref,
      nN_case = nN_spe,
      m_fit = rsp$m,
      aOR_1SD = rsp$or,
      CI_low = rsp$or_lo,
      CI_high = rsp$or_hi,
      P = rsp$p,
      P_for_trend = rtr$p,
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

tab_main <- .run_lm28_multinom(rs_main, .markers_lm, "LM28_main_Normal_ref", "Normal")
tab_sens <- .run_lm28_multinom(rs_sens, .markers_lm, "LM28_sens_NonPE_ref", "Non-PE (Normal+GH)")
tab_lm <- rbind(tab_main, tab_sens)
write.csv(
  tab_lm,
  file.path(s16, "Tables", "LM28_8markers_PE_SPE_multinom_OR.csv"),
  row.names = FALSE
)
cli::cli_alert_success("主分析表写出 rows={nrow(tab_lm)}")

# ============================================================================
# 扩展：全队列 Early Firth 一对一
# ============================================================================
cli::cli_h1("3D extension: full cohort Early Firth 6cat")

load(file.path(out_shared, "step03_imputation", "D01_AfterMI_Data.RData"))
fc <- .factorize(object)
# 临床病理序：Normal → GH → CH → PE → SPE → CH+PE
levels6 <- c(
  "Normal",
  "Gestational Hypertension",
  "Chronic hypertension",
  "Preeclampsia",
  "Severe Preeclampsia",
  "Chronic hypertension with preeclampsia"
)
fc$Disease_detail <- factor(as.character(fc$Disease_detail), levels = levels6)

# 扩展专用 MI（自然单位）：
# 共享层 mice 里 Age/Pre_BMI 等是 z 分，若写回会与「按岁/原始单位再 /SD」叠加，Age OR 会被夸大到上百。
# 因此：Age/Parity 等协变量保持 AfterMI 原始尺度；仅对 Early 暴露做集内 cart 插补。
early_expo_vars <- unname(.markers_early[names(.markers_early) != "Age"])
early_expo_vars <- intersect(early_expo_vars, names(fc))
mi_vars <- unique(c(early_expo_vars, intersect(.base_covs, names(fc))))
mi_dat <- fc[, mi_vars, drop = FALSE]
for (vn in early_expo_vars) mi_dat[[vn]] <- suppressWarnings(as.numeric(mi_dat[[vn]]))
if ("Parity" %in% names(mi_dat)) mi_dat$Parity <- suppressWarnings(as.numeric(mi_dat$Parity))
if ("Age" %in% names(mi_dat)) mi_dat$Age <- suppressWarnings(as.numeric(mi_dat$Age))
set.seed(.seed + 16L)
imp_ext <- mice::mice(
  mi_dat, m = .m, maxit = .maxit, method = "cart",
  printFlag = FALSE, seed = .seed + 16L
)
saveRDS(imp_ext, file.path(s16, "Data", "MI_FullCohort_Early_m5.rds"))
imp_list <- vector("list", .m)
for (i in seq_len(.m)) {
  comp <- mice::complete(imp_ext, i)
  di <- fc
  for (cn in names(comp)) if (cn %in% names(di)) di[[cn]] <- comp[[cn]]
  di$Disease_detail <- factor(as.character(fc$Disease_detail), levels = levels6)
  imp_list[[i]] <- .factorize(di)
}
cli::cli_alert_info("扩展插补套数 m={length(imp_list)}（Early 暴露自然单位；未使用共享层 z 分 Age）")

# SD from Early on analysis baseline (m1 / observed Early)
.sd_early <- list()
for (mk in names(.markers_early)) {
  vn <- .markers_early[[mk]]
  x <- suppressWarnings(as.numeric(fc[[vn]]))
  .sd_early[[mk]] <- stats::sd(x[is.finite(x)])
}

# 展示/输出序与临床病理一致：GH → CH → PE → SPE → CH+PE（均 vs Normal）
.contrasts6 <- list(
  GH = "Gestational Hypertension",
  CH = "Chronic hypertension",
  PE = "Preeclampsia",
  SPE = "Severe Preeclampsia",
  CHPE = "Chronic hypertension with preeclampsia"
)

.fit_firth_pair <- function(d, y01, x_sd, covs) {
  df <- data.frame(y = y01, x_sd = x_sd)
  for (cv in covs) df[[cv]] <- d[[cv]]
  df <- df[stats::complete.cases(df), , drop = FALSE]
  if (nrow(df) < 30 || length(unique(df$y)) < 2) return(NULL)
  fml <- as.formula(paste("y ~ x_sd", if (length(covs)) paste("+", paste(covs, collapse = "+")) else ""))
  fit <- tryCatch(logistf::logistf(fml, data = df, pl = FALSE), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  rn <- names(coef(fit))
  j <- match("x_sd", rn)
  if (is.na(j)) return(NULL)
  b <- unname(coef(fit)[j])
  se <- tryCatch(sqrt(diag(vcov(fit)))[j], error = function(e) NA_real_)
  list(est = b, se = se, n = nrow(df), n_event = sum(df$y == 1))
}

ext_rows <- list()
for (mk in names(.markers_early)) {
  vn <- .markers_early[[mk]]
  if (!vn %in% names(fc)) {
    cli::cli_alert_warning("缺列 {vn}，跳过")
    next
  }
  sdx <- .sd_early[[mk]]
  if (!is.finite(sdx) || sdx <= 0) next
  cli::cli_h2("Firth6: {mk}")

  # trend Normal=0, GH=1, PE=2, SPE=3 （排除 CH/CH+PE）
  est_tr <- se_tr <- numeric(0)
  for (i in seq_along(imp_list)) {
    di <- imp_list[[i]]
    dch <- as.character(di$Disease_detail)
    keep <- dch %in% c(
      "Normal", "Gestational Hypertension", "Preeclampsia", "Severe Preeclampsia"
    )
    di <- di[keep, , drop = FALSE]
    dch <- dch[keep]
    score <- ifelse(dch == "Normal", 0,
             ifelse(dch == "Gestational Hypertension", 1,
             ifelse(dch == "Preeclampsia", 2,
             ifelse(dch == "Severe Preeclampsia", 3, NA_real_))))
    x <- suppressWarnings(as.numeric(di[[vn]]))
    x_sd <- (x - mean(x, na.rm = TRUE)) / sdx
    covs <- .covs_for_marker(mk, names(di))
    df <- data.frame(score = score, x_sd = x_sd)
    for (cv in covs) df[[cv]] <- di[[cv]]
    df <- df[stats::complete.cases(df), , drop = FALSE]
    if (nrow(df) < 50) next
    fml <- as.formula(paste("score ~ x_sd", if (length(covs)) paste("+", paste(covs, collapse = "+")) else ""))
    ft <- tryCatch(stats::lm(fml, data = df), error = function(e) NULL)
    if (is.null(ft)) next
    ct <- summary(ft)$coefficients
    if ("x_sd" %in% rownames(ct)) {
      est_tr <- c(est_tr, ct["x_sd", "Estimate"])
      se_tr <- c(se_tr, ct["x_sd", "Std. Error"])
    }
  }
  rtr <- .rubin(est_tr, se_tr)

  for (cname in names(.contrasts6)) {
    lev <- .contrasts6[[cname]]
    ests <- ses <- numeric(0)
    nN_case <- nN_ref <- NA_character_
    for (i in seq_along(imp_list)) {
      di <- imp_list[[i]]
      keep <- as.character(di$Disease_detail) %in% c("Normal", lev)
      di <- di[keep, , drop = FALSE]
      y01 <- as.integer(as.character(di$Disease_detail) == lev)
      x <- suppressWarnings(as.numeric(di[[vn]]))
      x_sd <- (x - mean(x, na.rm = TRUE)) / sdx
      covs <- .covs_for_marker(mk, names(di))
      fr <- .fit_firth_pair(di, y01, x_sd, covs)
      if (is.null(fr)) next
      ests <- c(ests, fr$est)
      ses <- c(ses, fr$se)
      if (i == 1L) {
        fin <- is.finite(x_sd)
        nN_ref <- sprintf("%d/%d", sum(y01 == 0 & fin, na.rm = TRUE), sum(y01 == 0))
        nN_case <- sprintf("%d/%d", sum(y01 == 1 & fin, na.rm = TRUE), sum(y01 == 1))
      }
    }
    rr <- .rubin(ests, ses)
    ext_rows[[length(ext_rows) + 1L]] <- data.frame(
      analysis = "FullCohort_Early_Firth",
      marker = mk,
      marker_label = .marker_labs[[mk]] %||% mk,
      exposure_var = vn,
      SD_cohort = sdx,
      ref = "Normal",
      contrast = paste0(cname, " vs Normal"),
      subtype = lev,
      nN_ref = nN_ref,
      nN_case = nN_case,
      m_fit = rr$m,
      aOR_1SD = rr$or,
      CI_low = rr$or_lo,
      CI_high = rr$or_hi,
      P = rr$p,
      P_for_trend_GH_PE_SPE = rtr$p,
      stringsAsFactors = FALSE
    )
  }
}

tab_ext <- do.call(rbind, ext_rows)
write.csv(
  tab_ext,
  file.path(s16, "Tables", "FullCohort_8markers_6cat_Firth_OR.csv"),
  row.names = FALSE
)
cli::cli_alert_success("扩展表写出 rows={nrow(tab_ext)}")

# ============================================================================
# Figure: 8 facets
# ============================================================================
cli::cli_h1("Figure")

.plot_df_main <- tab_main
.plot_df_main$subtype <- ifelse(.plot_df_main$contrast == "PE vs Ref", "PE", "SPE")
.plot_df_main$subtype <- factor(.plot_df_main$subtype, levels = c("PE", "SPE"))
.plot_df_main$panel <- "LM28: new-onset PE / SPE (ref = Normal)"

.plot_df_ext <- tab_ext
.plot_df_ext$subtype <- ifelse(
  .plot_df_ext$contrast == "GH vs Normal", "GH",
  ifelse(.plot_df_ext$contrast == "CH vs Normal", "CH",
  ifelse(.plot_df_ext$contrast == "PE vs Normal", "PE",
  ifelse(.plot_df_ext$contrast == "SPE vs Normal", "SPE",
  ifelse(.plot_df_ext$contrast == "CHPE vs Normal", "CH+PE", NA_character_))))
)
.plot_df_ext$subtype <- factor(
  .plot_df_ext$subtype,
  levels = c("GH", "CH", "PE", "SPE", "CH+PE")
)
.plot_df_ext$panel <- "Full cohort Early: 6-category spectrum (ref = Normal)"

# 作图：仅保证正值；各分面 free_y，避免 Age 等大 OR 被统一截到 8
.cap <- function(df, hi_cap = Inf) {
  df$OR_plot <- pmax(df$aOR_1SD, 1e-3)
  df$lo_plot <- pmax(df$CI_low, 1e-3)
  df$hi_plot <- pmin(pmax(df$CI_high, 1e-3), hi_cap)
  # 主分析 OR 温和，可略封顶；扩展 Age CI 可达上千，不截断点估计，仅可选截断 CI 上端以免轴爆炸
  df
}
pm <- .cap(.plot_df_main, hi_cap = Inf)
# 扩展：CI 上端封到 500（仍远高于旧 cap=8），点估计不截断，Age 分面可拉开
pe <- .cap(.plot_df_ext, hi_cap = 500)
pe$OR_plot <- pmax(pe$aOR_1SD, 1e-3)

mk_levels <- names(.marker_labs)
pm$marker_label <- factor(pm$marker_label, levels = unname(.marker_labs[mk_levels]))
pe$marker_label <- factor(pe$marker_label, levels = unname(.marker_labs[mk_levels]))

p1 <- ggplot(pm, aes(x = subtype, y = OR_plot, ymin = lo_plot, ymax = hi_plot)) +
  geom_hline(yintercept = 1, linetype = 2, linewidth = 0.3, colour = "grey40") +
  geom_pointrange(size = 0.35) +
  facet_wrap(~marker_label, nrow = 2, scales = "free_y") +
  scale_y_log10() +
  labs(
    title = "Stage 3D: 1-SD aOR across disease subtypes",
    subtitle = "Main — LM28 risk set, multinomial (Normal reference)",
    x = NULL, y = "aOR per 1-SD (log scale)"
  ) +
  theme_bw(base_size = 10) +
  theme(
    strip.background = element_rect(fill = "grey95", colour = NA),
    panel.grid.minor = element_blank()
  )

p2 <- ggplot(pe, aes(x = subtype, y = OR_plot, ymin = lo_plot, ymax = hi_plot)) +
  geom_hline(yintercept = 1, linetype = 2, linewidth = 0.3, colour = "grey40") +
  geom_pointrange(size = 0.3) +
  facet_wrap(~marker_label, nrow = 2, scales = "free_y") +
  scale_y_log10() +
  labs(
    title = "Extension — full cohort Early Firth (Normal reference)",
    subtitle = "CH / CH+PE = concomitant association with chronic hypertension; not prospective causal claims",
    x = NULL, y = "aOR per 1-SD (log scale)"
  ) +
  theme_bw(base_size = 10) +
  theme(
    strip.background = element_rect(fill = "grey95", colour = NA),
    panel.grid.minor = element_blank()
  )

fig_path <- file.path(s16, "Figures", "Fig_8markers_disease_spectrum_aOR.pdf")
grDevices::pdf(fig_path, width = 11, height = 8)
print(p1)
print(p2)
grDevices::dev.off()
cli::cli_alert_success("图已写出 {fig_path}")

# METHODS
writeLines(c(
  "# METHODS — step16 8 markers → disease subtype aOR",
  "",
  "## 方向",
  "阶段 3D：早孕/基线暴露 → 疾病亚型（≠ 阶段 2 疾病→围产结局）。",
  "",
  "## 主分析（LM28）",
  "- 风险集内仅 Normal / 新发 PE / 新发 SPE；排除 GH、CH、CH+PE。",
  "- last 暴露（优先近波次，回退 Pre）；集内 MICE m=5。",
  "- nnet::multinom，Normal 参照；指标按各 m 内 1-SD 标准化；Rubin 合并。",
  "- P for trend：Normal=0, PE=1, SPE=2，线性模型合并。",
  "- 敏感性：参照改为 Non-PE(Normal+GH)，仍排除 CH/CH+PE。",
  "",
  "## 扩展（全队列 Early）",
  "- Disease_detail 六分类；Normal 参照的 5 个一对一 Firth + Rubin。",
  "- 1-SD 基于全队列 Early（Age=基线岁）观测 SD；扩展 MI 保持自然单位（不用共享层 z 分 Age，避免二次标准化夸大 OR）。",
  "- CH/CH+PE 为伴随关联，不作前瞻因果解读。",
  "- 六分类展示序：Normal → GH → CH → PE → SPE → CH+PE。",
  "- 六分类趋势（不含 CH/CH+PE）仍为 Normal→GH→PE→SPE。",
  "- 作图：各分面 free_y；扩展 CI 展示上端可截断至 500。",
  "",
  paste0("运行时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
), file.path(s16, "METHODS_step16_8markers.md"))

writeLines(c(
  "# RUN_LOG step16",
  paste0("time: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
  "Rscript run/61_preeclampsia/run_61_pe_8markers_6cat_or_trend.R",
  paste0("out: ", s16)
), file.path(s16, "RUN_LOG.md"))

cli::cli_alert_success("阶段 3D 完成 → {s16}")
