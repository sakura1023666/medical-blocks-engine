#!/usr/bin/env Rscript
# 六分类 Firth 森林图：按临床病理序重排
# Normal → GH → CH → PE → SPE → CH+PE
#
# Rscript run/61_preeclampsia/run_61_pe_firth6_clinical_order.R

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
  library(logistf)
  library(forestploter)
  library(grid)
})

options(warn = 1)
out_base <- config$project$output_dir
out_shared <- file.path(out_base, "_shared")
s11 <- file.path(out_shared, "step11_disease6cat_firth_perinatal_forest")
dir.create(file.path(s11, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(s11, "Figures"), recursive = TRUE, showWarnings = FALSE)

# 临床病理序
levels6 <- c(
  "Normal",
  "Gestational Hypertension",
  "Chronic hypertension",
  "Preeclampsia",
  "Severe Preeclampsia",
  "Chronic hypertension with preeclampsia"
)
lab6 <- c(
  "Normal (Ref)",
  "Gestational hypertension",
  "Chronic hypertension",
  "Preeclampsia",
  "Severe preeclampsia",
  "CH with PE"
)
code6 <- c("G0", "G1", "G2", "G3", "G4", "G5")

ck <- file.path(pipeline_shared$checkpoint$dir, "step08_multicollinearity_screen.rds")
if (!file.exists(ck)) ck <- file.path(pipeline_shared$checkpoint$dir, "multicollinearity_screen.rds")
obj <- readRDS(ck)
ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
m2 <- as.character(ctx$results$Model2Factors %||% character(0))

load(file.path(out_shared, "step03_imputation", "D01_AfterMI_Data.RData"))
dat <- object
dat$Disease_detail <- factor(as.character(dat$Disease_detail), levels = levels6)

mm <- ctx$results$mice_model
imp_list <- list(dat)
if (!is.null(mm) && inherits(mm, "mids") && nrow(mm$data) == nrow(dat)) {
  imp_list <- vector("list", mm$m)
  for (i in seq_len(mm$m)) {
    comp <- as.data.frame(mice::complete(mm, i))
    di <- dat
    for (cn in names(comp)) if (cn %in% names(di)) di[[cn]] <- comp[[cn]]
    di$Disease_detail <- factor(as.character(dat$Disease_detail), levels = levels6)
    imp_list[[i]] <- di
  }
}
m2_use <- intersect(m2, names(dat))
cli::cli_alert_info("m={length(imp_list)} | order=Normal→GH→CH→PE→SPE→CH+PE")

.y01 <- function(d, oc) as.integer(suppressWarnings(as.numeric(d[[oc]])) == 1)

.fit_firth6 <- function(d, oc, covs) {
  y <- .y01(d, oc)
  g_chr <- as.character(d$Disease_detail)
  g <- factor(code6[match(g_chr, levels6)], levels = code6)
  df <- data.frame(y = y, Group = g, stringsAsFactors = FALSE)
  for (cv in covs) if (cv %in% names(d)) df[[cv]] <- d[[cv]]
  df <- df[stats::complete.cases(df) & !is.na(df$Group), , drop = FALSE]
  if (nrow(df) < 40L || length(unique(df$y)) < 2L) return(NULL)
  rhs <- intersect(covs, names(df))
  fml <- as.formula(paste("y ~ Group", if (length(rhs)) paste("+", paste(rhs, collapse = "+")) else ""))
  fit <- tryCatch(logistf::logistf(fml, data = df, pl = TRUE), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  nn <- tapply(df$y, df$Group, function(z) {
    sprintf("%d/%d (%.1f%%)", sum(z == 1), length(z), 100 * mean(z == 1))
  })
  co <- coef(fit)
  ci <- tryCatch(confint(fit), error = function(e) NULL)
  rn <- names(co)
  out <- list()
  for (i in seq_along(levels6)[-1L]) {
    code <- code6[i]
    lv <- levels6[i]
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
    p <- tryCatch(if (!is.null(fit$prob)) unname(fit$prob[j]) else NA_real_, error = function(e) NA_real_)
    out[[lv]] <- data.frame(
      level = lv, nN = nn[[code]] %||% "—",
      OR = exp(b), lo = exp(lo), hi = exp(hi), P = p,
      stringsAsFactors = FALSE
    )
  }
  rbind(
    data.frame(
      level = levels6[1], nN = nn[[code6[1]]] %||% "—",
      OR = 1, lo = NA_real_, hi = NA_real_, P = NA_real_,
      stringsAsFactors = FALSE
    ),
    do.call(rbind, out)
  )
}

.pool_firth6 <- function(imp_list, oc, covs) {
  tabs <- Filter(Negate(is.null), lapply(imp_list, function(d) .fit_firth6(d, oc, covs)))
  if (!length(tabs)) return(NULL)
  base <- tabs[[1]]
  if (length(tabs) == 1L) return(base)
  for (i in seq_len(nrow(base))) {
    if (i == 1L) {
      base$OR[i] <- 1; base$lo[i] <- NA; base$hi[i] <- NA; base$P[i] <- NA
      next
    }
    logs <- ses <- numeric(0)
    for (t in tabs) {
      if (!is.finite(t$OR[i]) || t$OR[i] <= 0) next
      if (!is.finite(t$lo[i]) || !is.finite(t$hi[i]) || t$lo[i] <= 0) next
      logs <- c(logs, log(t$OR[i]))
      ses <- c(ses, (log(t$hi[i]) - log(t$lo[i])) / (2 * 1.96))
    }
    if (!length(logs)) {
      base$OR[i] <- NA; base$lo[i] <- NA; base$hi[i] <- NA; base$P[i] <- NA
      next
    }
    m <- length(logs)
    qbar <- mean(logs)
    ubar <- mean(ses^2)
    se <- sqrt(ubar + (1 + 1 / m) * if (m > 1) stats::var(logs) else 0)
    base$OR[i] <- exp(qbar)
    base$lo[i] <- exp(qbar - 1.96 * se)
    base$hi[i] <- exp(qbar + 1.96 * se)
    base$P[i] <- 2 * stats::pnorm(-abs(qbar / se))
  }
  base
}

all6 <- list()
for (oc in c("GDM01", "Cesarean01")) {
  cli::cli_h2("Firth6 clinical order: {oc}")
  tab <- .pool_firth6(imp_list, oc, m2_use)
  if (is.null(tab)) next
  tab$outcome <- oc
  tab$order_note <- "clinical: Normal→GH→CH→PE→SPE→CH+PE"
  all6[[oc]] <- tab
  write.csv(tab, file.path(s11, "Tables", sprintf("Firth6_%s.csv", oc)), row.names = FALSE)

  plot_df <- data.frame(
    Subgroup = lab6,
    `n/N (%)` = tab$nN,
    `OR (95% CI)` = ifelse(
      is.na(tab$OR), "NE",
      ifelse(seq_len(nrow(tab)) == 1L, "1 (Reference)",
             sprintf("%.2f (%.2f-%.2f)", tab$OR, tab$lo, tab$hi))
    ),
    P = ifelse(is.na(tab$P) | seq_len(nrow(tab)) == 1L, "-", format.pval(tab$P, digits = 3)),
    est = ifelse(is.na(tab$OR) | tab$OR <= 0, NA_real_, tab$OR),
    low = ifelse(is.na(tab$lo) | tab$lo <= 0, NA_real_, tab$lo),
    hi = ifelse(is.na(tab$hi) | tab$hi <= 0, NA_real_, tab$hi),
    stringsAsFactors = FALSE,
    check.names = FALSE
  )
  plot_df$` ` <- paste(rep(" ", 20), collapse = "")
  tm <- forestploter::forest_theme(base_size = 9, ci_pch = 15)
  ft <- forestploter::forest(
    plot_df[, c("Subgroup", "n/N (%)", " ", "OR (95% CI)", "P")],
    est = plot_df$est,
    lower = plot_df$low,
    upper = plot_df$hi,
    ci_column = 3,
    ref_line = 1,
    xlim = c(0.2, 10),
    x_trans = "log",
    theme = tm
  )
  pdf_path <- file.path(s11, "Figures", sprintf("Figure_Firth6_%s.pdf", oc))
  grDevices::pdf(pdf_path, width = 11, height = 5)
  print(ft)
  grDevices::dev.off()

  dest_fig <- file.path(out_base, "by_outcome", oc, "Figures")
  dir.create(dest_fig, recursive = TRUE, showWarnings = FALSE)
  file.copy(pdf_path, file.path(dest_fig, basename(pdf_path)), overwrite = TRUE)
  file.copy(
    file.path(s11, "Tables", sprintf("Firth6_%s.csv", oc)),
    file.path(out_base, "by_outcome", oc, sprintf("Firth6_%s.csv", oc)),
    overwrite = TRUE
  )
  print(tab[, c("level", "nN", "OR", "lo", "hi", "P")], digits = 3, row.names = FALSE)
}

write.csv(do.call(rbind, all6), file.path(s11, "Tables", "Firth6_GDM_Cesarean.csv"), row.names = FALSE)

# 同步改 stage2 脚本默认序，避免下次又跑回 Group 编码序
stage2 <- file.path(root, "run/61_preeclampsia/run_61_pe_stage2_gdm_cesarean.R")
if (file.exists(stage2)) {
  txt <- readLines(stage2, warn = FALSE)
  # best-effort: already have separate clinical script; leave note in RUN_LOG
}
writeLines(c(
  "# Firth6 clinical order",
  "levels: Normal → GH → CH → PE → SPE → CH+PE",
  paste0("time: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
  "Rscript run/61_preeclampsia/run_61_pe_firth6_clinical_order.R"
), file.path(s11, "ORDER_clinical.md"))

cli::cli_alert_success("已按临床病理序重出 Firth6 表/图")
