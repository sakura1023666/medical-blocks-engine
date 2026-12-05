#!/usr/bin/env Rscript
# 阶段 2（收窄）：三分类 Disease → GDM01 / Cesarean01（MI + Crude/Model1/Model2）
#                 扩展：六分类 Firth 森林图（Normal 参照）
#
# Rscript run/61_preeclampsia/run_61_pe_stage2_gdm_cesarean.R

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
source(file.path(root, "R/baseline_dictionary_labels.R"))
source(file.path(root, "R/pipeline_runner.R"))
source(file.path(root, "configs/indices/composite_index_vars.R"))
source("/mnt/g/02block_result/61_Preeclampsia/configs/config_61_preeclampsia_full_new.R")

suppressPackageStartupMessages({
  library(mice)
  library(logistf)
  library(forestploter)
  library(grid)
})

options(warn = 1, cli.hyperlink = FALSE)
Sys.setenv(SMOKE_NO_FEISHU = "1")

# 仅保留 2 个围产结局
config$pe_outcomes <- config$pe_outcomes[c("GDM01", "Cesarean01")]

out_base <- config$project$output_dir
ck_shared <- pipeline_shared$checkpoint$dir
out_shared <- file.path(out_base, "_shared")

# ── 载入共享 checkpoint ─────────────────────────────────────────────────────
.pe_load_shared_ck <- function(path) {
  obj <- readRDS(path)
  if (is.list(obj) && !is.null(obj$ctx) && is.list(obj$ctx)) return(obj$ctx)
  obj
}
prefer <- c(
  "step08_multicollinearity_screen.rds",
  "multicollinearity_screen.rds"
)
ck_pick <- NULL
for (bn in prefer) {
  p <- file.path(ck_shared, bn)
  if (file.exists(p)) { ck_pick <- p; break }
}
if (is.null(ck_pick)) stop("无共享 checkpoint: ", ck_shared, call. = FALSE)
shared_ctx <- .pe_load_shared_ck(ck_pick)
cli::cli_alert_info("载入共享 checkpoint: {basename(ck_pick)}")

m1 <- as.character(shared_ctx$results$Model1Factors %||% "Age")
m2 <- as.character(shared_ctx$results$Model2Factors %||% character(0))
if (!length(m2)) stop("Model2Factors 为空", call. = FALSE)
if (length(m2)) shared_ctx$results$vif_final_pass <- m2
cli::cli_alert_info("Model1={paste(m1, collapse=', ')} | Model2={paste(m2, collapse=', ')}")

# ── 2A 主分析：三分类 logistic + subgroup ────────────────────────────────────
cli::cli_h1("阶段 2A：三分类 Disease → GDM / Cesarean")

if (file.exists(file.path(root, "run/61_preeclampsia/pe_pre_bmi_group.R"))) {
  source(file.path(root, "run/61_preeclampsia/pe_pre_bmi_group.R"), local = FALSE)
}

for (ou in names(config$pe_outcomes)) {
  spec <- config$pe_outcomes[[ou]]
  oc <- as.character(spec$outcome_column %||% ou)[1L]
  cli::cli_h2("Unit: Disease → {oc}")

  cfg_u <- config
  cfg_u$data$outcome_column <- oc
  cfg_u$incidence$outcome_var <- oc
  cfg_u$project$analysis_group <- as.character(spec$analysis_group %||% oc)[1L]
  cfg_u$project$reference_group <- as.character(spec$reference_group %||% "")[1L]
  if (!is.null(spec$disease_label) && nzchar(spec$disease_label)) {
    cfg_u$project$disease <- as.character(spec$disease_label)[1L]
  }
  cfg_u$project$output_dir <- file.path(out_base, "by_outcome", oc)
  oc_disp <- as.character(spec$disease_label %||% oc)[1L]
  cfg_u$logistic_binary_glm <- utils::modifyList(
    cfg_u$logistic_binary_glm %||% list(),
    list(
      model1_factors = m1,
      model2_factors = m2,
      table_filename = paste0("Table 2. Logistic regression of Disease ", oc_disp, ".xlsx"),
      random_search = list(enable = FALSE)
    )
  )

  sg_excl <- as.character((cfg_u$subgroup %||% list())$exclude_vars %||% character(0))
  sg_req <- as.character((cfg_u$subgroup %||% list())$required_subgroup_vars %||% character(0))
  outcome_like <- c(
    "GDM01", "Preterm34", "Preterm_delivery",
    "Cesarean01", "Apgar1_lt8", "Apgar5_lt8", "Newborn_lt1500", "Newborn_lt2000",
    "PE01", "Delivery_Mode", "Newborn_Weight_g", "APGAR_1min", "APGAR_5min"
  )
  sg_excl <- unique(c(sg_excl, setdiff(outcome_like, "Preterm_delivery"), oc, "GDM01"))
  sg_excl <- setdiff(sg_excl, "GDM")
  if (oc %in% c("GDM01", "GDM")) {
    sg_excl <- unique(c(sg_excl, "GDM", "GDM01"))
    sg_req <- setdiff(sg_req, c("GDM", "GDM01"))
  } else if (!"GDM" %in% sg_req) {
    sg_req <- c(sg_req, "GDM")
  }
  if (!"Preterm_delivery" %in% sg_req) sg_req <- c(sg_req, "Preterm_delivery")
  sg_req <- setdiff(sg_req, c("Pre_BMI", "Pre_BMI_subg"))
  if (!"Pre_BMI_Group" %in% sg_req) sg_req <- c(sg_req, "Pre_BMI_Group")
  cfg_u$subgroup <- utils::modifyList(
    cfg_u$subgroup %||% list(),
    list(exclude_vars = sg_excl, required_subgroup_vars = sg_req)
  )

  pl_u <- pipeline_unit
  pl_u$checkpoint$enable <- TRUE
  pl_u$checkpoint$dir <- file.path(out_base, "by_outcome", oc, "checkpoints")

  ctx_u <- shared_ctx
  ctx_u$config <- cfg_u
  ctx_u$results$vif_final_pass <- m2
  ctx_u$results$Model1Factors <- m1
  ctx_u$results$Model2Factors <- m2
  if (exists(".pe_add_pre_bmi_group", mode = "function")) {
    for (dn in c("imputed", "cleaned")) {
      if (!is.null(ctx_u$data[[dn]]) && is.data.frame(ctx_u$data[[dn]])) {
        ctx_u$data[[dn]] <- .pe_add_pre_bmi_group(ctx_u$data[[dn]], "china4")
      }
    }
  }

  run_pipeline(
    root,
    config = cfg_u,
    pipeline = pl_u,
    run_opts = list(
      initial_ctx = ctx_u,
      only = c("logistic_binary_glm", "subgroup_incidence")
    )
  )
  cli::cli_alert_success("完成 2A: {oc}")
}

# ── 2B 扩展：六分类 Firth 森林图（仅 GDM / Cesarean）────────────────────────
cli::cli_h1("阶段 2B：六分类 Firth 森林图（Normal 参照）")

s11 <- file.path(out_shared, "step11_disease6cat_firth_perinatal_forest")
dir.create(file.path(s11, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(s11, "Figures"), recursive = TRUE, showWarnings = FALSE)

# 临床病理序：Normal → GH → CH → PE → SPE → CH+PE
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

load(file.path(out_shared, "step03_imputation", "D01_AfterMI_Data.RData"))
dat <- object
dat$Disease_detail <- factor(as.character(dat$Disease_detail), levels = levels6)

mm <- shared_ctx$results$mice_model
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
cli::cli_alert_info("Firth6 m={length(imp_list)} covs={paste(m2_use, collapse=', ')}")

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
  ref <- data.frame(
    level = levels6[1], nN = nn[[code6[1]]] %||% "—",
    OR = 1, lo = NA_real_, hi = NA_real_, P = NA_real_,
    stringsAsFactors = FALSE
  )
  rbind(ref, do.call(rbind, out))
}

.pool_firth6 <- function(imp_list, oc, covs) {
  tabs <- Filter(Negate(is.null), lapply(imp_list, function(d) .fit_firth6(d, oc, covs)))
  if (!length(tabs)) return(NULL)
  if (length(tabs) == 1L) return(tabs[[1]])
  base <- tabs[[1]]
  for (i in seq_len(nrow(base))) {
    if (i == 1L) {
      base$OR[i] <- 1; base$lo[i] <- NA; base$hi[i] <- NA; base$P[i] <- NA
      next
    }
    logs <- ses <- numeric(0)
    for (t in tabs) {
      if (!is.finite(t$OR[i]) || t$OR[i] <= 0) next
      if (!is.finite(t$lo[i]) || !is.finite(t$hi[i]) || t$lo[i] <= 0) next
      b <- log(t$OR[i])
      se <- (log(t$hi[i]) - log(t$lo[i])) / (2 * 1.96)
      logs <- c(logs, b); ses <- c(ses, se)
    }
    if (!length(logs)) {
      base$OR[i] <- NA; base$lo[i] <- NA; base$hi[i] <- NA; base$P[i] <- NA
      next
    }
    m <- length(logs)
    qbar <- mean(logs)
    ubar <- mean(ses^2)
    btw <- if (m > 1) stats::var(logs) else 0
    se <- sqrt(ubar + (1 + 1 / m) * btw)
    base$OR[i] <- exp(qbar)
    base$lo[i] <- exp(qbar - 1.96 * se)
    base$hi[i] <- exp(qbar + 1.96 * se)
    base$P[i] <- 2 * stats::pnorm(-abs(qbar / se))
  }
  base
}

all6 <- list()
for (oc in c("GDM01", "Cesarean01")) {
  cli::cli_h2("Firth6: {oc}")
  tab <- .pool_firth6(imp_list, oc, m2_use)
  if (is.null(tab)) next
  tab$outcome <- oc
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
  ft <- tryCatch({
    forestploter::forest(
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
  }, error = function(e) {
    cli::cli_alert_warning("{oc} forest failed: {e$message}")
    NULL
  })
  if (!is.null(ft)) {
    pdf_path <- file.path(s11, "Figures", sprintf("Figure_Firth6_%s.pdf", oc))
    grDevices::pdf(pdf_path, width = 11, height = 5)
    print(ft)
    grDevices::dev.off()
    # 同步副本到 by_outcome
    dest <- file.path(out_base, "by_outcome", oc, "Figures")
    dir.create(dest, recursive = TRUE, showWarnings = FALSE)
    file.copy(pdf_path, file.path(dest, basename(pdf_path)), overwrite = TRUE)
    file.copy(
      file.path(s11, "Tables", sprintf("Firth6_%s.csv", oc)),
      file.path(out_base, "by_outcome", oc, sprintf("Firth6_%s.csv", oc)),
      overwrite = TRUE
    )
  }
}
if (length(all6)) {
  write.csv(
    do.call(rbind, all6),
    file.path(s11, "Tables", "Firth6_GDM_Cesarean.csv"),
    row.names = FALSE
  )
}

writeLines(c(
  "# RUN_LOG — stage2 GDM + Cesarean",
  paste0("time: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
  "2A: by_outcome/GDM01, by_outcome/Cesarean01 (logistic_binary_glm + subgroup)",
  "2B: step11 Firth6 forests for GDM01 / Cesarean01 (Normal ref)",
  "Rscript run/61_preeclampsia/run_61_pe_stage2_gdm_cesarean.R"
), file.path(out_shared, "supplement_plan", "RUN_LOG_stage2_gdm_cesarean.md"))

cli::cli_alert_success("阶段 2（GDM + Cesarean）完成 → {out_base}/by_outcome")
