#!/usr/bin/env Rscript
# Full_pipeline_new 计划待补：step10–15
#   10 六分类基线表
#   11 六分类 Firth 围产森林图
#   12/13 迁移 Landmark 风险集与二分类 OR/ROC 到 step 目录
#   14 SPE 三分类多项 logistic
#   15 onset=0 上下界敏感性
#
# Rscript run/61_preeclampsia/run_61_pe_plan_steps_10_15.R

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
source(file.path(root, "run/61_preeclampsia/pe_temporal_exposure_clean.R"))
source(file.path(root, "run/61_preeclampsia/pe_landmark.R"))
suppressPackageStartupMessages({
  library(openxlsx)
  if (!requireNamespace("logistf", quietly = TRUE)) stop("需要 logistf", call. = FALSE)
  if (!requireNamespace("nnet", quietly = TRUE)) stop("需要 nnet", call. = FALSE)
  if (!requireNamespace("mice", quietly = TRUE)) stop("需要 mice", call. = FALSE)
  if (!requireNamespace("forestploter", quietly = TRUE)) stop("需要 forestploter", call. = FALSE)
  library(forestploter)
  library(grid)
})

options(warn = 1, cli.hyperlink = FALSE)
Sys.setenv(SMOKE_NO_FEISHU = "1")
options(pipeline.database_name = "Own")

out_shared <- file.path(config$project$output_dir, "_shared")
old_lm <- file.path(out_shared, "supplement_plan", "landmark")
supp <- file.path(out_shared, "supplement_plan")
dir.create(supp, recursive = TRUE, showWarnings = FALSE)

.step <- function(n, name) {
  p <- file.path(out_shared, sprintf("step%02d_%s", n, name))
  dir.create(file.path(p, "Tables"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(p, "Figures"), recursive = TRUE, showWarnings = FALSE)
  dir.create(file.path(p, "Data"), recursive = TRUE, showWarnings = FALSE)
  p
}

.levels6 <- c(
  "Normal",
  "Gestational Hypertension",
  "Preeclampsia",
  "Severe Preeclampsia",
  "Chronic hypertension",
  "Chronic hypertension with preeclampsia"
)
.lab6 <- c(
  "Normal (Group 0)",
  "Gestational hypertension (Group 1)",
  "Preeclampsia (Group 2)",
  "Severe preeclampsia (Group 3)",
  "Chronic hypertension (Group 4)",
  "CH with PE (Group 5)"
)

.outcomes <- c(
  "Preterm34", "GDM01", "Cesarean01",
  "Apgar1_lt8", "Apgar5_lt8", "Newborn_lt1500", "Newborn_lt2000"
)
.disp <- function(v) {
  labs <- tryCatch(.pe_display_labels, error = function(e) NULL)
  if (is.list(labs) && !is.null(labs[[v]])) return(as.character(labs[[v]]))
  v
}

# ── load AfterMI + ensure outcomes / Disease_detail ──────────────────────────
load(file.path(out_shared, "step03_imputation", "D01_AfterMI_Data.RData"))
dat <- object
if (!"Disease_detail" %in% names(dat) || all(is.na(dat$Disease_detail))) {
  # fallback: analysis baseline Disease is 6-level
  load(file.path(out_shared, "step00_qc_baseline", "D01_Analysis_Baseline.RData"))
  bl <- baseline
  id <- config$data$id_column
  if (id %in% names(dat) && id %in% names(bl)) {
    m <- match(as.character(dat[[id]]), as.character(bl[[id]]))
    dat$Disease_detail <- as.character(bl$Disease)[m]
  } else if (nrow(dat) == nrow(bl)) {
    dat$Disease_detail <- as.character(bl$Disease)
  }
}
dat$Disease_detail <- factor(as.character(dat$Disease_detail), levels = .levels6)

# patch rare outcomes if needed
if (!"Apgar5_lt8" %in% names(dat) && "APGAR_5min" %in% names(dat)) {
  a5 <- suppressWarnings(as.numeric(dat$APGAR_5min))
  dat$Apgar5_lt8 <- as.integer(is.finite(a5) & a5 < 8)
}
for (oc in c("Newborn_lt1500", "Newborn_lt2000", "Apgar1_lt8", "Cesarean01", "GDM01")) {
  if (!oc %in% names(dat) && identical(oc, "GDM01") && "GDM" %in% names(dat)) {
    dat$GDM01 <- as.integer(grepl("^\\s*Yes", as.character(dat$GDM), ignore.case = TRUE))
  }
}

.y01 <- function(d, oc) {
  y <- d[[oc]]
  if (identical(oc, "Preterm34")) return(as.integer(as.character(y) == "Preterm34"))
  as.integer(suppressWarnings(as.numeric(y)) == 1)
}

# ============================================================================
# step10: 六分类基线补充表
# ============================================================================
cli::cli_h1("step10 baseline multiclass 6cat")
s10 <- .step(10L, "baseline_multiclass_6cat")

.med_iqr <- function(x) {
  x <- suppressWarnings(as.numeric(x))
  x <- x[is.finite(x)]
  if (!length(x)) return("—")
  sprintf(
    "%.2f (%.2f, %.2f)",
    stats::median(x), stats::quantile(x, 0.25), stats::quantile(x, 0.75)
  )
}
.n_pct <- function(x, lev) {
  x <- as.character(x)
  n <- sum(x == lev, na.rm = TRUE)
  sprintf("%d (%.1f%%)", n, 100 * n / length(x))
}

cont_vars <- c(
  "Age", "Height_cm", "Pre_Weight", "Pre_BMI", "Parity", "Pregnancy_Delivery",
  "Gestational_Week_Onset", "Gestational_Week_Delivery",
  "Newborn_Weight_g", "APGAR_1min", "APGAR_5min"
)
cont_vars <- intersect(cont_vars, names(dat))
# Non-PE onset NA display already in 3cat table; for 6cat Normal/GH/CH keep onset as-is from detail data
# For Normal/GH/CH onset may be 0 — OK for 6cat descriptive of raw coding; optional mask Non-PE-like
onset_mask <- as.character(dat$Disease_detail) %in% c(
  "Normal", "Gestational Hypertension", "Chronic hypertension"
)
dat$Gestational_Week_Onset_tbl <- suppressWarnings(as.numeric(dat$Gestational_Week_Onset))
dat$Gestational_Week_Onset_tbl[onset_mask] <- NA_real_

cat_vars <- c("Assisted_Reproduction", "Is_Twin", "Tandem_Screening", "GDM", "Delivery_Mode", "Preterm_delivery")
cat_vars <- intersect(cat_vars, names(dat))

mk_row <- function(char, stat, overall, by_lev, p = "") {
  out <- data.frame(
    Characteristic = char, Statistic = stat, Overall = overall,
    stringsAsFactors = FALSE, check.names = FALSE
  )
  for (i in seq_along(.levels6)) out[[.lab6[i]]] <- by_lev[i]
  out$`P value` <- p
  out
}

rows <- list(mk_row(
  "N", "", as.character(nrow(dat)),
  as.character(as.integer(table(factor(dat$Disease_detail, levels = .levels6))))
))

for (v in cont_vars) {
  vv <- if (identical(v, "Gestational_Week_Onset")) "Gestational_Week_Onset_tbl" else v
  x <- dat[[vv]]
  by <- vapply(.levels6, function(lv) {
    .med_iqr(x[as.character(dat$Disease_detail) == lv])
  }, character(1))
  # kruskal
  p <- tryCatch({
    dfp <- data.frame(x = suppressWarnings(as.numeric(x)), g = dat$Disease_detail)
    dfp <- dfp[is.finite(dfp$x), , drop = FALSE]
    if (nrow(dfp) < 10) "" else format.pval(stats::kruskal.test(x ~ g, data = dfp)$p.value, digits = 3)
  }, error = function(e) "")
  lab <- if (identical(v, "Gestational_Week_Onset")) "Gestational week of onset" else .disp(v)
  rows[[length(rows) + 1L]] <- mk_row(lab, "Median (Q1, Q3)", .med_iqr(x), by, p)
}

for (v in cat_vars) {
  x <- as.character(dat[[v]])
  levs <- sort(unique(x[!is.na(x) & nzchar(x)]))
  # overall chisq
  p <- tryCatch({
    format.pval(stats::chisq.test(table(dat$Disease_detail, x))$p.value, digits = 3)
  }, error = function(e) "")
  lab <- .disp(v)
  rows[[length(rows) + 1L]] <- mk_row(lab, "", "", rep("", 6), p)
  for (lv in levs) {
    by <- vapply(.levels6, function(g) {
      xi <- x[as.character(dat$Disease_detail) == g]
      .n_pct(xi, lv)
    }, character(1))
    rows[[length(rows) + 1L]] <- mk_row(paste0("  ", lv), "n (%)", .n_pct(x, lv), by, "")
  }
}

tab10 <- do.call(rbind, rows)
fpath10 <- file.path(s10, "Tables", "Table S-Own. Baseline characteristics by Disease 6 categories.xlsx")
if (exists(".table_queue_env") && is.environment(.table_queue_env)) .table_queue_env$items <- list()
export_sci_table(tab10, fpath10, title = "Table S-Own. Baseline characteristics by Disease 6 categories")
if (exists("flush_pub_output_queues", mode = "function")) {
  flush_pub_output_queues(list(config = config, output_dir = s10, output_dir_tables = file.path(s10, "Tables")))
}
write.csv(tab10, file.path(s10, "Tables", "baseline_6cat.csv"), row.names = FALSE)
cli::cli_alert_success("step10 done → {s10}")

# ============================================================================
# step11: 六分类 Firth 森林图
# ============================================================================
cli::cli_h1("step11 disease6cat Firth perinatal forest")
s11 <- .step(11L, "disease6cat_firth_perinatal_forest")

# mice list if available
ck <- file.path(pipeline_shared$checkpoint$dir, "step08_multicollinearity_screen.rds")
if (!file.exists(ck)) ck <- file.path(pipeline_shared$checkpoint$dir, "multicollinearity_screen.rds")
ctx <- NULL
imp_list <- list(dat)
m2_default <- c(
  "Age", "Height_cm", "Assisted_Reproduction", "Is_Twin",
  "Parity", "Pre_BMI", "Pregnancy_Delivery", "Tandem_Screening"
)
m2 <- m2_default
if (file.exists(ck)) {
  obj <- readRDS(ck)
  ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
  m2_ck <- as.character(ctx$results$Model2Factors %||% character(0))
  if (length(m2_ck)) m2 <- m2_ck
  mm <- ctx$results$mice_model
  if (!is.null(mm) && inherits(mm, "mids") && nrow(mm$data) == nrow(dat)) {
    imp_list <- vector("list", mm$m)
    for (i in seq_len(mm$m)) {
      comp <- as.data.frame(mice::complete(mm, i))
      di <- dat
      for (cn in names(comp)) if (cn %in% names(di)) di[[cn]] <- comp[[cn]]
      di$Disease_detail <- factor(as.character(dat$Disease_detail), levels = .levels6)
      imp_list[[i]] <- di
    }
  }
}
m2 <- intersect(m2, names(dat))
cli::cli_alert_info("Model2 covs: {paste(m2, collapse=', ')} | m={length(imp_list)}")

# short codes avoid spaces in logistf term names
.code6 <- c("G0", "G1", "G2", "G3", "G4", "G5")
.fit_firth6 <- function(d, oc, covs) {
  y <- .y01(d, oc)
  g_chr <- as.character(d$Disease_detail)
  g <- factor(.code6[match(g_chr, .levels6)], levels = .code6)
  df <- data.frame(y = y, Group = g, stringsAsFactors = FALSE)
  for (cv in covs) if (cv %in% names(d)) df[[cv]] <- d[[cv]]
  df <- df[stats::complete.cases(df) & !is.na(df$Group), , drop = FALSE]
  if (nrow(df) < 40L || length(unique(df$y)) < 2L) return(NULL)
  rhs_cov <- intersect(covs, names(df))
  fml <- as.formula(paste("y ~ Group", if (length(rhs_cov)) paste("+", paste(rhs_cov, collapse = "+")) else ""))
  fit <- tryCatch(logistf::logistf(fml, data = df, pl = TRUE), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  nn <- tapply(df$y, df$Group, function(z) sprintf("%d/%d (%.1f%%)", sum(z == 1), length(z), 100 * mean(z == 1)))
  co <- coef(fit)
  ci <- tryCatch(confint(fit), error = function(e) NULL)
  rn <- names(co)
  out <- list()
  for (i in seq_along(.levels6)[-1L]) {
    code <- .code6[i]
    lv <- .levels6[i]
    j <- match(paste0("Group", code), rn)
    if (is.na(j)) {
      out[[lv]] <- data.frame(
        level = lv, nN = nn[[code]] %||% "—",
        OR = NA_real_, lo = NA_real_, hi = NA_real_, P = NA_real_,
        stringsAsFactors = FALSE
      )
      next
    }
    b <- unname(co[j])
    if (!is.null(ci) && nrow(ci) >= j) {
      lo <- ci[j, 1]; hi <- ci[j, 2]
    } else {
      se <- tryCatch(sqrt(diag(vcov(fit)))[j], error = function(e) NA_real_)
      lo <- b - 1.96 * se; hi <- b + 1.96 * se
    }
    p <- tryCatch({
      if (!is.null(fit$prob)) unname(fit$prob[j]) else NA_real_
    }, error = function(e) NA_real_)
    out[[lv]] <- data.frame(
      level = lv, nN = nn[[code]] %||% "—",
      OR = exp(b), lo = exp(lo), hi = exp(hi), P = p,
      stringsAsFactors = FALSE
    )
  }
  ref <- data.frame(
    level = .levels6[1], nN = nn[[.code6[1]]] %||% "—",
    OR = 1, lo = NA_real_, hi = NA_real_, P = NA_real_,
    stringsAsFactors = FALSE
  )
  rbind(ref, do.call(rbind, out))
}

# Rubin pool across m for each outcome-level: average logOR and mean var
.pool_firth6 <- function(imp_list, oc, covs) {
  tabs <- lapply(imp_list, function(d) .fit_firth6(d, oc, covs))
  tabs <- Filter(Negate(is.null), tabs)
  if (!length(tabs)) return(NULL)
  if (length(tabs) == 1L) return(tabs[[1]])
  lev <- tabs[[1]]$level
  or <- lo <- hi <- p <- nn <- character(0)
  # use first table nN from first imputation complete cases approx — recompute on imp_list[[1]]
  base <- tabs[[1]]
  for (i in seq_along(lev)) {
    if (i == 1L) {
      base$OR[i] <- 1; base$lo[i] <- NA; base$hi[i] <- NA; base$P[i] <- NA
      next
    }
    logs <- ses <- ps <- numeric(0)
    for (t in tabs) {
      if (!is.finite(t$OR[i]) || t$OR[i] <= 0) next
      b <- log(t$OR[i])
      # SE from CI
      if (is.finite(t$lo[i]) && is.finite(t$hi[i]) && t$lo[i] > 0) {
        se <- (log(t$hi[i]) - log(t$lo[i])) / (2 * 1.96)
      } else next
      logs <- c(logs, b); ses <- c(ses, se); ps <- c(ps, t$P[i])
    }
    if (!length(logs)) {
      base$OR[i] <- NA; base$lo[i] <- NA; base$hi[i] <- NA; base$P[i] <- NA
      next
    }
    m <- length(logs)
    qbar <- mean(logs)
    ubar <- mean(ses^2)
    btw <- if (m > 1) stats::var(logs) else 0
    t <- ubar + (1 + 1 / m) * btw
    se <- sqrt(t)
    base$OR[i] <- exp(qbar)
    base$lo[i] <- exp(qbar - 1.96 * se)
    base$hi[i] <- exp(qbar + 1.96 * se)
    base$P[i] <- 2 * stats::pnorm(-abs(qbar / se))
  }
  base
}

all11 <- list()
for (oc in .outcomes) {
  if (!oc %in% names(dat)) {
    cli::cli_alert_warning("跳过 {oc}：列不存在")
    next
  }
  cli::cli_h2("Firth 6cat: {oc}")
  tab <- .pool_firth6(imp_list, oc, m2)
  if (is.null(tab)) next
  tab$outcome <- oc
  all11[[oc]] <- tab
  write.csv(tab, file.path(s11, "Tables", sprintf("Firth6_%s.csv", oc)), row.names = FALSE)

  # forest plot
  plot_df <- data.frame(
    Subgroup = c("Normal (Ref)", .lab6[-1]),
    `n/N (%)` = tab$nN,
    `OR (95% CI)` = ifelse(
      is.na(tab$OR), "NE",
      ifelse(seq_len(nrow(tab)) == 1L, "1 (Reference)",
             sprintf("%.2f (%.2f–%.2f)", tab$OR, tab$lo, tab$hi))
    ),
    P = ifelse(is.na(tab$P) | seq_len(nrow(tab)) == 1L, "—", format.pval(tab$P, digits = 3)),
    est = ifelse(is.na(tab$OR) | tab$OR <= 0, NA_real_, tab$OR),
    low = ifelse(is.na(tab$lo) | tab$lo <= 0, NA_real_, tab$lo),
    hi = ifelse(is.na(tab$hi) | tab$hi <= 0, NA_real_, tab$hi),
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
  plot_df$` ` <- paste(rep(" ", 20), collapse = "")
  tm <- forestploter::forest_theme(base_size = 9, ci_pch = 15)
  ft <- tryCatch({
    forestploter::forest(
      plot_df[, c("Subgroup", "n/N (%)", " ", "OR (95% CI)", "P")],
      est = plot_df$est,
      lower = plot_df$low,
      upper = plot_df$hi,
      ci_column = 3,
      ref_line = 1,
      xlim = c(0.05, 20),
      x_trans = "log",
      theme = tm
    )
  }, error = function(e) {
    cli::cli_alert_warning("{oc} forest failed: {e$message}")
    NULL
  })
  if (!is.null(ft)) {
    pdf_path <- file.path(s11, "Figures", sprintf("Figure_Firth6_%s.pdf", oc))
    grDevices::pdf(pdf_path, width = 11, height = 5)
    print(ft)
    grDevices::dev.off()
  }
}
if (length(all11)) {
  write.csv(do.call(rbind, all11), file.path(s11, "Tables", "Firth6_all_outcomes.csv"), row.names = FALSE)
}
cli::cli_alert_success("step11 done → {s11}")

# ============================================================================
# step12 / step13: 迁移 landmark
# ============================================================================
cli::cli_h1("step12/13 migrate landmark products")
s12 <- .step(12L, "landmark_riskset")
s13 <- .step(13L, "landmark_mi_or_roc_binary")
if (!dir.exists(old_lm)) stop("缺少旧 landmark 目录: ", old_lm, call. = FALSE)

.cp_pat <- function(patterns, dest) {
  for (pat in patterns) {
    fs <- Sys.glob(file.path(old_lm, pat))
    if (length(fs)) file.copy(fs, dest, overwrite = TRUE)
  }
}
.cp_pat(
  c(
    "Crude_LM*_riskset_*.rds", "Crude_LM*_riskset_*.csv",
    "AfterMI_LM*_riskset_*.rds", "AfterMI_LM*_riskset_*.csv",
    "landmark_riskset_summary.csv", "landmark_attrition.csv", "landmark_exposure_n.csv",
    "METHODS_landmark.md"
  ),
  file.path(s12, "Data")
)
file.copy(file.path(old_lm, "landmark_riskset_summary.csv"), file.path(s12, "Tables"), overwrite = TRUE)
file.copy(file.path(old_lm, "landmark_attrition.csv"), file.path(s12, "Tables"), overwrite = TRUE)
file.copy(file.path(old_lm, "landmark_exposure_n.csv"), file.path(s12, "Tables"), overwrite = TRUE)

.cp_pat(
  c(
    "MI_LM*.rds", "landmark_OR_Rubin.csv", "landmark_ROC_calibration.csv",
    "landmark_MI_meta.csv", "METHODS_landmark.md"
  ),
  file.path(s13, "Data")
)
file.copy(file.path(old_lm, "landmark_OR_Rubin.csv"), file.path(s13, "Tables"), overwrite = TRUE)
file.copy(file.path(old_lm, "landmark_ROC_calibration.csv"), file.path(s13, "Tables"), overwrite = TRUE)
file.copy(file.path(old_lm, "landmark_MI_meta.csv"), file.path(s13, "Tables"), overwrite = TRUE)
# index pointer
writeLines(c(
  "# Landmark products relocated",
  paste0("- Riskset: ", s12),
  paste0("- Binary MI/OR/ROC: ", s13),
  paste0("- Legacy folder kept: ", old_lm)
), file.path(old_lm, "README_relocated.md"))
cli::cli_alert_success("step12/13 migrated")

# ============================================================================
# step14: SPE 三分类多项 logistic
# ============================================================================
cli::cli_h1("step14 landmark SPE multinomial")
s14 <- .step(14L, "landmark_spe_multinomial")

.y3_from_disease <- function(dis, y_new, drop_chpe = FALSE) {
  d <- as.character(dis)
  y <- as.integer(y_new)
  out <- rep(NA_character_, length(d))
  out[y == 0L] <- "Non-PE"
  out[y == 1L & d == "Preeclampsia"] <- "PE"
  out[y == 1L & d == "Severe Preeclampsia"] <- "SPE"
  out[y == 1L & d == "Chronic hypertension with preeclampsia"] <- if (drop_chpe) NA_character_ else "PE"
  factor(out, levels = c("Non-PE", "PE", "SPE"))
}

.run_multi <- function(rs_path, lm_id, expos, drop_chpe = FALSE) {
  rs <- readRDS(rs_path)
  # ensure Height_cm
  if (!"Height_cm" %in% names(rs)) {
    load(file.path(out_shared, "step00_qc_baseline", "D01_Analysis_Baseline.RData"))
    if (nrow(baseline) >= max(as.integer(rownames(rs)), na.rm = TRUE)) {
      # riskset rows are subset; use Admission if present — else skip Height
    }
  }
  y3 <- .y3_from_disease(rs$Disease, rs$y_new_pe_after_t, drop_chpe = drop_chpe)
  keep <- !is.na(y3)
  rs <- rs[keep, , drop = FALSE]
  y3 <- y3[keep]
  covs <- intersect(c("Age", "Parity", "Assisted_Reproduction", "Is_Twin"), names(rs))
  # MI within risk set including y3
  use_expo <- intersect(expos, names(rs))
  mi_vars <- unique(c(use_expo, covs))
  mi_dat <- rs[, mi_vars, drop = FALSE]
  mi_dat$y3 <- y3
  for (cv in c("Assisted_Reproduction", "Is_Twin")) {
    if (cv %in% names(mi_dat) && !is.factor(mi_dat[[cv]])) mi_dat[[cv]] <- factor(mi_dat[[cv]])
  }
  set.seed(20261202L)
  imp <- mice::mice(mi_dat, m = 5, maxit = 5, method = "cart", printFlag = FALSE, seed = 20261202L)
  tag <- if (drop_chpe) paste0(lm_id, "_noCHPE") else lm_id
  saveRDS(imp, file.path(s14, "Data", sprintf("MI_%s_y3_m5.rds", tag)))

  rows <- list()
  for (x in use_expo) {
    est_list <- list() # named by coef name
    for (i in seq_len(5)) {
      di <- mice::complete(imp, i)
      di$y3 <- factor(di$y3, levels = c("Non-PE", "PE", "SPE"))
      if (length(unique(di$y3)) < 2) next
      rhs <- c(x, intersect(covs, names(di)))
      fml <- as.formula(paste("y3 ~", paste(rhs, collapse = "+")))
      fit <- tryCatch(nnet::multinom(fml, data = di, trace = FALSE), error = function(e) NULL)
      if (is.null(fit)) next
      cf <- summary(fit)$coefficients
      se <- summary(fit)$standard.errors
      # rows = PE, SPE vs Non-PE
      for (rn in rownames(cf)) {
        if (!x %in% colnames(cf)) next
        key <- paste(rn, x, sep = "::")
        est_list[[key]] <- rbind(
          est_list[[key]] %||% NULL,
          data.frame(est = cf[rn, x], se = se[rn, x], stringsAsFactors = FALSE)
        )
      }
    }
    for (key in names(est_list)) {
      parts <- strsplit(key, "::", fixed = TRUE)[[1]]
      ee <- est_list[[key]]
      m <- nrow(ee)
      qbar <- mean(ee$est)
      ubar <- mean(ee$se^2)
      b <- if (m > 1) stats::var(ee$est) else 0
      tt <- ubar + (1 + 1 / m) * b
      se <- sqrt(tt)
      rows[[length(rows) + 1L]] <- data.frame(
        landmark = tag,
        contrast = paste0(parts[1], " vs Non-PE"),
        exposure = parts[2],
        model = "adjusted",
        m_fit = m,
        OR = exp(qbar),
        CI_low = exp(qbar - 1.96 * se),
        CI_high = exp(qbar + 1.96 * se),
        P = 2 * stats::pnorm(-abs(qbar / se)),
        n = nrow(rs),
        n_NonPE = sum(y3 == "Non-PE"),
        n_PE = sum(y3 == "PE"),
        n_SPE = sum(y3 == "SPE"),
        stringsAsFactors = FALSE
      )
    }
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

expo14 <- c("LM_BMI", "LM_Weight")
expo28 <- c(
  "LM_BMI", "LM_Weight", "LM_FFA_Cholesterol", "LM_LDL_Cholesterol",
  "LM_Total_Cholesterol", "LM_Triglycerides", "LM_HDL_Cholesterol", "LM_Uric_Acid"
)
res14 <- .run_multi(file.path(s12, "Data", "Crude_LM14_riskset_last.rds"), "LM14", expo14, FALSE)
res28 <- .run_multi(file.path(s12, "Data", "Crude_LM28_riskset_last.rds"), "LM28", expo28, FALSE)
res14b <- .run_multi(file.path(s12, "Data", "Crude_LM14_riskset_last.rds"), "LM14", expo14, TRUE)
res28b <- .run_multi(file.path(s12, "Data", "Crude_LM28_riskset_last.rds"), "LM28", expo28, TRUE)
tab14 <- do.call(rbind, Filter(Negate(is.null), list(res14, res28, res14b, res28b)))
write.csv(tab14, file.path(s14, "Tables", "landmark_SPE_multinomial_OR.csv"), row.names = FALSE)
cli::cli_alert_success("step14 done rows={nrow(tab14)}")

# ============================================================================
# step15: onset=0 上下界
# ============================================================================
cli::cli_h1("step15 landmark onset bounds")
s15 <- .step(15L, "landmark_onset_bounds")

# Identify PE onset==0 in analysis baseline
load(file.path(out_shared, "step00_qc_baseline", "D01_Analysis_Baseline.RData"))
bl <- baseline
is_pe <- bl$Disease %in% c("Preeclampsia", "Severe Preeclampsia", "Chronic hypertension with preeclampsia")
onset <- suppressWarnings(as.numeric(bl$Gestational_Week_Onset))
unk_idx <- which(is_pe & is.finite(onset) & onset == 0)
cli::cli_alert_info("onset==0 PE谱: {length(unk_idx)}")

.bound_or <- function(t, expos, scenario = c("exclude", "all_early", "all_late")) {
  scenario <- match.arg(scenario)
  # rebuild riskset-like from baseline with modified onset for unk
  onset2 <- onset
  if (identical(scenario, "all_early")) onset2[unk_idx] <- t # <=t → exclude as cases already diseased
  if (identical(scenario, "all_late")) onset2[unk_idx] <- t + 1 # >t → enter as events
  # exclude: leave 0 → treated unknown by clean
  bl2 <- bl
  bl2$Gestational_Week_Onset <- onset2
  if (identical(scenario, "exclude")) {
    # force unknown stay as 0
    bl2$Gestational_Week_Onset[unk_idx] <- 0
  }
  lmdef <- if (t == 14) {
    list(id = "LM14", t = 14, waves = c("Pre"), delta = 0, label = "LM14")
  } else {
    list(id = "LM28", t = 28, waves = c("Pre", "Early"), delta = 0, label = "LM28")
  }
  built <- .pe_build_landmark_frame(bl2, landmark = lmdef, agg = "last")
  rs <- built$frame_risk_set
  rows <- list()
  for (x in intersect(expos, names(rs))) {
    # complete-case logistic adjusted
    covs <- intersect(c("Age", "Parity", "Assisted_Reproduction", "Is_Twin"), names(rs))
    df <- rs[, c("y_new_pe_after_t", x, covs), drop = FALSE]
    df <- df[stats::complete.cases(df), , drop = FALSE]
    if (nrow(df) < 50 || length(unique(df$y_new_pe_after_t)) < 2) next
    fml <- as.formula(paste("y_new_pe_after_t ~", paste(c(x, covs), collapse = "+")))
    fit <- tryCatch(stats::glm(fml, data = df, family = binomial()), error = function(e) NULL)
    if (is.null(fit)) next
    cf <- summary(fit)$coefficients
    if (!x %in% rownames(cf)) next
    b <- cf[x, 1]; se <- cf[x, 2]
    rows[[length(rows) + 1L]] <- data.frame(
      landmark = lmdef$id, scenario = scenario, exposure = x,
      n_risk_set = nrow(rs), n_event = sum(rs$y_new_pe_after_t == 1),
      n_complete = nrow(df),
      OR = exp(b), CI_low = exp(b - 1.96 * se), CI_high = exp(b + 1.96 * se),
      P = cf[x, 4],
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

bound_rows <- list()
for (sc in c("exclude", "all_early", "all_late")) {
  bound_rows[[length(bound_rows) + 1L]] <- .bound_or(14, expo14, sc)
  bound_rows[[length(bound_rows) + 1L]] <- .bound_or(28, expo28, sc)
}
tab15 <- do.call(rbind, Filter(Negate(is.null), bound_rows))
write.csv(tab15, file.path(s15, "Tables", "landmark_onset0_bounds_OR.csv"), row.names = FALSE)
idc <- config$data$id_column %||% "Admission_Num"
onset0_tab <- data.frame(
  id = if (idc %in% names(bl)) bl[[idc]][unk_idx] else unk_idx,
  Disease = as.character(bl$Disease[unk_idx]),
  onset = onset[unk_idx],
  stringsAsFactors = FALSE
)
names(onset0_tab)[1] <- idc
write.csv(onset0_tab, file.path(s15, "Tables", "onset0_PE_cases.csv"), row.names = FALSE)
cli::cli_alert_success("step15 done")

# ============================================================================
# docs
# ============================================================================
cli::cli_h1("METHODS / RUN_LOG")
writeLines(c(
  "# RUN_LOG — steps 10–15",
  paste0("时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
  "",
  "## Step map",
  "- step10_baseline_multiclass_6cat",
  "- step11_disease6cat_firth_perinatal_forest",
  "- step12_landmark_riskset",
  "- step13_landmark_mi_or_roc_binary",
  "- step14_landmark_spe_multinomial",
  "- step15_landmark_onset_bounds",
  "",
  "## Group coding",
  "0 Normal; 1 GH; 2 PE; 3 SPE; 4 CH; 5 CH+PE",
  "",
  "## Commands",
  "```",
  "Rscript run/61_preeclampsia/run_61_pe_plan_steps_10_15.R",
  "```"
), file.path(supp, "RUN_LOG_steps_10_15.md"))

writeLines(c(
  "# METHODS — steps 10–15 补充",
  "",
  "## 六分类（原始 Group）",
  "见计划：0对照/1妊娠期高血压/2子痫前期/3重度/4慢性高血压/5慢高合并PE。",
  "分析列：`Disease_detail`（= Group）。",
  "",
  "## step11",
  "Firth logistic，Normal 为参照；Model2 先验协变量；m 套插补 Rubin 合并（若有 mice）。",
  "",
  "## step12–13",
  "由 supplement_plan/landmark 迁入 step 目录；主分析仍为二分类新发 PE。",
  "",
  "## step14",
  "同一 Crude 风险集内重新 MI（含 y3=Non-PE/PE/SPE），nnet::multinom，Rubin 合并；CH+PE 默认并入 PE，*_noCHPE 剔除。",
  "",
  "## step15",
  "对 PE 谱 onset==0：exclude（主分析）/ all_early（视为≤t剔除）/ all_late（视为>t事件）三种边界下重估关键暴露 OR（完整病例调整模型）。"
), file.path(supp, "METHODS_steps_10_15.md"))

cli::cli_alert_success("全部 step10–15 完成")
