#!/usr/bin/env Rscript
# Landmark 正式分析：风险集内 MI（含结局 y）→ Rubin OR + 各 m ROC/校准均值合并
#
#   Rscript run/61_preeclampsia/run_61_pe_landmark_mi_or_roc.R

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) return(normalizePath(dirname(sub("^--file=", "", f[1L])), winslash = "/"))
  normalizePath(getwd(), winslash = "/")
}
`%||%` <- function(a, b) if (!is.null(a)) a else b

script_path <- .init_script_dir()
root <- if (basename(script_path) == "61_preeclampsia" && basename(dirname(script_path)) == "run") {
  normalizePath(file.path(script_path, "..", ".."), winslash = "/")
} else {
  normalizePath(Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd()), winslash = "/")
}
setwd(root)

suppressPackageStartupMessages({
  library(mice)
  library(pROC)
})

.out_dir <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/supplement_plan/landmark"
dir.create(.out_dir, recursive = TRUE, showWarnings = FALSE)

.seed <- 20261201L
.m <- 5L
.maxit <- 5L

.covars <- c("Age", "Parity", "Assisted_Reproduction", "Is_Twin", "Height_cm")

.exposures_lm14 <- c("LM_BMI", "LM_Weight")
.exposures_lm28 <- c(
  "LM_BMI", "LM_Weight",
  "LM_Total_Cholesterol", "LM_Triglycerides", "LM_HDL_Cholesterol",
  "LM_LDL_Cholesterol", "LM_FFA_Cholesterol",
  "LM_Uric_Acid", "LM_Creatinine", "LM_Urea", "LM_Urine_Protein"
)

.rubin_logit <- function(ests, ses) {
  m <- length(ests)
  qbar <- mean(ests)
  ubar <- mean(ses^2)
  b <- if (m > 1) stats::var(ests) else 0
  t <- ubar + (1 + 1 / m) * b
  se <- sqrt(t)
  z <- qbar / se
  p <- 2 * stats::pnorm(-abs(z))
  list(est = qbar, se = se, or = exp(qbar),
       or_lo = exp(qbar - 1.96 * se), or_hi = exp(qbar + 1.96 * se), p = p)
}

.fit_or_one <- function(dat, y, x, covs, model = c("crude", "adjusted")) {
  model <- match.arg(model)
  rhs <- if (identical(model, "crude")) x else c(x, intersect(covs, names(dat)))
  fml <- as.formula(paste(y, "~", paste(rhs, collapse = "+")))
  fit <- tryCatch(
    stats::glm(fml, data = dat, family = binomial()),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  cf <- summary(fit)$coefficients
  if (!x %in% rownames(cf)) return(NULL)
  list(est = unname(cf[x, "Estimate"]), se = unname(cf[x, "Std. Error"]))
}

.auc_calib_one <- function(dat, y, x, covs) {
  rhs <- c(x, intersect(covs, names(dat)))
  fml <- as.formula(paste(y, "~", paste(rhs, collapse = "+")))
  fit <- tryCatch(stats::glm(fml, data = dat, family = binomial()), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  pr <- as.numeric(stats::predict(fit, type = "response"))
  yy <- as.numeric(dat[[y]])
  if (length(unique(yy[!is.na(yy)])) < 2) return(NULL)
  roc <- tryCatch(pROC::roc(yy, pr, quiet = TRUE, direction = "<"), error = function(e) NULL)
  auc <- if (!is.null(roc)) as.numeric(pROC::auc(roc)) else NA_real_
  # 校准：logit(p) ~ y 的反回归近似用 glm(y~logit(p)) 斜率/截距
  lp <- stats::qlogis(pmin(pmax(pr, 1e-6), 1 - 1e-6))
  cal <- tryCatch(stats::glm(yy ~ lp, family = binomial()), error = function(e) NULL)
  slope <- if (!is.null(cal)) unname(coef(cal)[["lp"]]) else NA_real_
  intercept <- if (!is.null(cal)) unname(coef(cal)[["(Intercept)"]]) else NA_real_
  list(auc = auc, cal_slope = slope, cal_intercept = intercept)
}

.run_landmark_mi_or_roc <- function(lm_id, exposures, exclude_chpe = FALSE) {
  rds <- file.path(.out_dir, sprintf("Crude_%s_riskset_last.rds", lm_id))
  stopifnot(file.exists(rds))
  rs <- readRDS(rds)
  if (exclude_chpe) {
    rs <- rs[as.character(rs$Disease) != "Chronic hypertension with preeclampsia" &
               !(rs$is_pe_ever & grepl("Chronic hypertension with preeclampsia",
                                       as.character(rs$Disease), fixed = TRUE)), , drop = FALSE]
    # Crude Disease 可能是细分类；AfterMI 三分类也兼容
    if ("Disease" %in% names(rs)) {
      dch <- as.character(rs$Disease)
      drop <- grepl("Chronic hypertension with preeclampsia", dch, fixed = TRUE)
      # 对事件：若是 CH+PE 且 y=1，主敏感性排除所有 CH+PE 诊断者
      # 上面逻辑已尽量；再按 Disease 精确剔
      rs <- rs[!grepl("Chronic hypertension with preeclampsia", dch, fixed = TRUE), , drop = FALSE]
    }
  }
  y <- "y_new_pe_after_t"
  stopifnot(y %in% names(rs))

  use_expo <- intersect(exposures, names(rs))
  use_cov <- intersect(.covars, names(rs))
  # 因子化辅助生殖/双胎
  for (cv in c("Assisted_Reproduction", "Is_Twin")) {
    if (cv %in% names(rs) && !is.factor(rs[[cv]])) {
      rs[[cv]] <- factor(rs[[cv]])
    }
  }

  mi_vars <- unique(c(use_expo, use_cov, y))
  mi_dat <- rs[, mi_vars, drop = FALSE]
  # 确保 y 为 0/1 数值
  mi_dat[[y]] <- as.integer(mi_dat[[y]])

  set.seed(.seed)
  imp <- mice::mice(
    mi_dat,
    m = .m,
    maxit = .maxit,
    method = "cart",
    printFlag = FALSE,
    seed = .seed
  )
  tag <- if (exclude_chpe) paste0(lm_id, "_noCHPE") else lm_id
  saveRDS(imp, file.path(.out_dir, sprintf("MI_%s_m%s.rds", tag, .m)))

  or_rows <- list()
  roc_rows <- list()

  for (x in use_expo) {
    for (model in c("crude", "adjusted")) {
      ests <- ses <- numeric(0)
      for (i in seq_len(.m)) {
        di <- mice::complete(imp, i)
        one <- .fit_or_one(di, y, x, use_cov, model = model)
        if (is.null(one)) next
        ests <- c(ests, one$est)
        ses <- c(ses, one$se)
      }
      if (!length(ests)) next
      pooled <- .rubin_logit(ests, ses)
      or_rows[[length(or_rows) + 1L]] <- data.frame(
        landmark = tag,
        exposure = x,
        model = model,
        m_fit = length(ests),
        OR = pooled$or,
        CI_low = pooled$or_lo,
        CI_high = pooled$or_hi,
        P = pooled$p,
        stringsAsFactors = FALSE
      )
    }
    # ROC / 校准：各 m 算完取均值 + 范围
    aucs <- slopes <- ints <- numeric(0)
    for (i in seq_len(.m)) {
      di <- mice::complete(imp, i)
      one <- .auc_calib_one(di, y, x, use_cov)
      if (is.null(one)) next
      aucs <- c(aucs, one$auc)
      slopes <- c(slopes, one$cal_slope)
      ints <- c(ints, one$cal_intercept)
    }
    if (!length(aucs)) next
    roc_rows[[length(roc_rows) + 1L]] <- data.frame(
      landmark = tag,
      exposure = x,
      model = "adjusted",
      m_fit = length(aucs),
      AUC_mean = mean(aucs),
      AUC_min = min(aucs),
      AUC_max = max(aucs),
      cal_slope_mean = mean(slopes, na.rm = TRUE),
      cal_slope_min = min(slopes, na.rm = TRUE),
      cal_slope_max = max(slopes, na.rm = TRUE),
      cal_intercept_mean = mean(ints, na.rm = TRUE),
      cal_intercept_min = min(ints, na.rm = TRUE),
      cal_intercept_max = max(ints, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  }

  list(
    or = if (length(or_rows)) do.call(rbind, or_rows) else NULL,
    roc = if (length(roc_rows)) do.call(rbind, roc_rows) else NULL,
    n = nrow(rs),
    n_event = sum(rs[[y]] == 1L, na.rm = TRUE)
  )
}

cli::cli_h1("Landmark 风险集内 MI → OR / ROC")

all_or <- list()
all_roc <- list()
meta <- list()

for (spec in list(
  list(id = "LM14", expo = .exposures_lm14, chpe = FALSE),
  list(id = "LM28", expo = .exposures_lm28, chpe = FALSE),
  list(id = "LM14", expo = .exposures_lm14, chpe = TRUE),
  list(id = "LM28", expo = .exposures_lm28, chpe = TRUE)
)) {
  cli::cli_h2("{spec$id} | exclude_CHPE={spec$chpe}")
  res <- .run_landmark_mi_or_roc(spec$id, spec$expo, exclude_chpe = spec$chpe)
  tag <- if (spec$chpe) paste0(spec$id, "_noCHPE") else spec$id
  meta[[length(meta) + 1L]] <- data.frame(
    landmark = tag, n_risk_set = res$n, n_event = res$n_event,
    seed = .seed, m = .m, stringsAsFactors = FALSE
  )
  if (!is.null(res$or)) all_or[[length(all_or) + 1L]] <- res$or
  if (!is.null(res$roc)) all_roc[[length(all_roc) + 1L]] <- res$roc
}

or_df <- do.call(rbind, all_or)
roc_df <- do.call(rbind, all_roc)
meta_df <- do.call(rbind, meta)

write.csv(or_df, file.path(.out_dir, "landmark_OR_Rubin.csv"), row.names = FALSE)
write.csv(roc_df, file.path(.out_dir, "landmark_ROC_calibration.csv"), row.names = FALSE)
write.csv(meta_df, file.path(.out_dir, "landmark_MI_meta.csv"), row.names = FALSE)

cli::cli_alert_success("OR 行={nrow(or_df)}; ROC 行={nrow(roc_df)} → {.path {(.out_dir)}}")
print(meta_df)
print(utils::head(or_df, 20))
