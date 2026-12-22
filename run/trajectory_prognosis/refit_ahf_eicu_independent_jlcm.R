#!/usr/bin/env Rscript
# AHF：eICU 独立 Jointlcmm 重拟合（选类对照；主外验仍用转移赋类）
#
#   Rscript run/trajectory_prognosis/refit_ahf_eicu_independent_jlcm.R
#   Rscript run/trajectory_prognosis/refit_ahf_eicu_independent_jlcm.R --ng-max 4
#
# 规格对齐主分析：Weibull Specific、ns(time_day, df=2)、协变量 APSIII+CHARLSON+Weight+HR、
# gridsearch(rep=50, maxiter=10)。产物写入 summary_all Tables/Table S32 + _internal 模型。

suppressPackageStartupMessages({
  options(warn = 1)
  library(splines)
  library(survival)
  library(lcmm)  # gridsearch / Jointlcmm 须在 search path（.tfj02_gridsearch 用裸名 eval）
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
source("Blocks/26_trajectory/02block_trajectory_jlcm.R")

.args <- commandArgs(trailingOnly = TRUE)
.ng_max <- 4L
if (any(grepl("^--ng-max=", .args))) {
  .ng_max <- as.integer(sub("^--ng-max=", "", grep("^--ng-max=", .args, value = TRUE)[1]))
}

proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
sr <- file.path(proj, "summary_all")
tab_dir <- file.path(sr, "Tables")
internal <- file.path(sr, "_internal/eicu_independent_jlcm")
dir.create(internal, recursive = TRUE, showWarnings = FALSE)

.cov <- c("APSIII", "CHARLSON", "Weight", "HR")
.spline_df <- 2L
.hazard <- "Weibull"
.hazardtype <- "Specific"
.gs_rep <- 50L
.gs_maxiter <- 10L

.fmt_num <- function(x, d = 1) {
  if (!is.finite(x)) return("—")
  sprintf(paste0("%.", d, "f"), x)
}
.fmt_ent <- function(x) {
  if (!is.finite(x)) return("—")
  sprintf("%.6f", x)
}

.write_tab <- function(df, path, title, footnotes = character()) {
  sci_xlsx_single_header_booktabs(
    filepath = path, title = title, df_body = df, footnotes = footnotes
  )
}

.build_long <- function(index_lab) {
  e <- new.env(parent = emptyenv())
  load(file.path(sr, sprintf("Data/eicu/12_%s.RData", index_lab)), envir = e)
  w <- e$index_df
  w$subject_id <- as.character(w$subject_id)
  cols <- grep(paste0("^", index_lab, "_"), names(w), value = TRUE)
  long <- do.call(rbind, lapply(cols, function(cl) {
    data.frame(
      subject_id = w$subject_id,
      time_day = as.integer(sub(paste0("^", index_lab, "_"), "", cl)),
      scr_std = w[[cl]],
      stringsAsFactors = FALSE
    )
  }))
  long <- long[!is.na(long$scr_std) & is.finite(long$scr_std), , drop = FALSE]
  # 对齐 MIMIC 建模窗：day 1–28
  long <- long[long$time_day >= 1L & long$time_day <= 28L, , drop = FALSE]

  e2 <- new.env(parent = emptyenv())
  load(file.path(sr, "Data/eicu/D02_AHF_EICU_surv28.RData"), envir = e2)
  d02 <- e2$data_imp
  d02$subject_id <- as.character(d02$subject_id)
  keep <- c("subject_id", "survival_time_28d", "survival_28d", .cov)
  keep <- intersect(keep, names(d02))
  base <- d02[, keep, drop = FALSE]
  base$surv_time <- as.numeric(base$survival_time_28d)
  base$surv_event <- as.integer(
    base$survival_28d == 1 | base$survival_28d == "1" |
      tolower(as.character(base$survival_28d)) %in% c("expired", "death", "dead")
  )
  for (v in .cov) base[[v]] <- suppressWarnings(as.numeric(base[[v]]))

  md <- merge(long, base[, c("subject_id", "surv_time", "surv_event", .cov)],
              by = "subject_id", all.x = FALSE)
  md <- md[stats::complete.cases(md[, c("scr_std", "time_day", "surv_time", "surv_event", .cov)]), ]
  md$subject_id_num <- as.integer(factor(md$subject_id))
  # 一人一行生存信息一致
  md <- md[!duplicated(md[, c("subject_id_num", "time_day")]), , drop = FALSE]
  md
}

.pack_row <- function(m, index_lab, n_subj) {
  m <- .tfj02_unwrap_jointlcmm(m)
  row <- tryCatch(
    .tfj02_ic_row(m, Index = index_lab, D = "eICU_independent", n_subj = n_subj),
    error = function(e) NULL
  )
  # 兜底：直接从 Jointlcmm 对象取（防 ic_row 历史 return 坑）
  if (is.null(row) || !is.data.frame(row)) {
    ent <- if (isTRUE(as.integer(m$ng) == 1L)) 1 else NA_real_
    if (is.na(ent)) {
      ent <- tryCatch({
        pp <- as.data.frame(m$pprob)
        pcs <- grep("^prob", names(pp), value = TRUE)
        P <- pmax(as.matrix(pp[, pcs, drop = FALSE]), .Machine$double.eps)
        round(1 - (-sum(P * log(P)) / (nrow(P) * log(m$ng))), 4)
      }, error = function(e) NA_real_)
    }
    props <- tryCatch({
      pp <- as.data.frame(m$pprob)
      as.numeric(100 * prop.table(table(factor(pp$class, levels = seq_len(m$ng)))))
    }, error = function(e) rep(NA_real_, m$ng))
    row <- data.frame(
      Log_likelihood = as.numeric(m$loglik),
      BIC = as.numeric(m$BIC),
      Entropy = ent,
      Conv = as.integer(m$conv %||% NA_integer_),
      stringsAsFactors = FALSE
    )
    for (i in seq_along(props)) row[[paste0("Class_", i)]] <- props[i]
  }
  props <- rep(NA_real_, 5L)
  for (i in seq_len(5L)) {
    cn <- paste0("Class_", i)
    if (cn %in% names(row)) props[i] <- suppressWarnings(as.numeric(row[[cn]]))
  }
  data.frame(
    Index = index_lab,
    Cohort = "eICU independent Jointlcmm",
    `No. of classes` = as.integer(m$ng),
    `Log likelihood` = .fmt_num(suppressWarnings(as.numeric(row[["Log_likelihood"]])), 1),
    BIC = .fmt_num(suppressWarnings(as.numeric(row[["BIC"]])), 1),
    Entropy = .fmt_ent(suppressWarnings(as.numeric(row[["Entropy"]]))),
    Conv = as.integer(row[["Conv"]] %||% NA_integer_),
    `Class 1` = ifelse(is.finite(props[1]), sprintf("%.2f", props[1]), NA_character_),
    `Class 2` = ifelse(is.finite(props[2]), sprintf("%.2f", props[2]), NA_character_),
    `Class 3` = ifelse(is.finite(props[3]), sprintf("%.2f", props[3]), NA_character_),
    `Class 4` = ifelse(is.finite(props[4]), sprintf("%.2f", props[4]), NA_character_),
    `Class 5` = ifelse(is.finite(props[5]), sprintf("%.2f", props[5]), NA_character_),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
}

.fit_index <- function(index_lab) {
  cli::cli_h1("eICU independent Jointlcmm: {index_lab}")
  md_path <- file.path(internal, sprintf("model_data_%s.rds", index_lab))
  models_path <- file.path(internal, sprintf("models_%s.rds", index_lab))
  if (file.exists(md_path)) {
    md <- readRDS(md_path)
    cli::cli_alert_info("复用已落盘 model_data")
  } else {
    md <- .build_long(index_lab)
    saveRDS(md, md_path)
  }
  n_subj <- length(unique(md$subject_id_num))
  cli::cli_alert_info("{index_lab}: {nrow(md)} rows, {n_subj} subjects")

  models <- if (file.exists(models_path)) readRDS(models_path) else list()
  rows <- list()

  if (!is.null(models[["m1"]])) {
    m1 <- .tfj02_unwrap_jointlcmm(models[["m1"]])
    cli::cli_alert_success("复用 ng=1 BIC={m1$BIC} conv={m1$conv}")
  } else {
    cli::cli_h2("{index_lab} ng=1")
    m1 <- tryCatch(
      .tfj02_fit_jointlcmm(md, .spline_df, .cov, .hazard, .hazardtype, 1L),
      error = function(e) {
        cli::cli_alert_danger("ng=1 failed: {e$message}")
        NULL
      }
    )
    if (is.null(m1) || !isTRUE((m1$conv %||% NA) %in% c(1L, 2L, 3L))) {
      cli::cli_alert_danger("{index_lab}: ng=1 不可用，跳过后续")
      return(NULL)
    }
    models[["m1"]] <- m1
    saveRDS(models, models_path)
    cli::cli_alert_success("ng=1 BIC={m1$BIC} conv={m1$conv}")
  }
  rows[[1]] <- .pack_row(m1, index_lab, n_subj)

  for (g in seq.int(2L, as.integer(.ng_max))) {
    key <- paste0("m", g)
    if (!is.null(models[[key]]) && inherits(.tfj02_unwrap_jointlcmm(models[[key]]), "Jointlcmm")) {
      mg <- .tfj02_unwrap_jointlcmm(models[[key]])
      # 跳过曾失败留下的空壳：仅当有合理 BIC
      if (is.finite(mg$BIC)) {
        cli::cli_alert_success("复用 ng={g} BIC={mg$BIC} conv={mg$conv}")
        rows[[length(rows) + 1]] <- .pack_row(mg, index_lab, n_subj)
        next
      }
    }
    cli::cli_h2("{index_lab} gridsearch ng={g}")
    mg <- tryCatch(
      .tfj02_gridsearch_jointlcmm(
        md, .spline_df, .cov, .hazard, .hazardtype,
        ng = g, minit = m1, gs_rep = .gs_rep, gs_maxiter = .gs_maxiter
      ),
      error = function(e) {
        cli::cli_alert_danger("ng={g} failed: {e$message}")
        NULL
      }
    )
    mg <- .tfj02_unwrap_jointlcmm(mg)
    if (is.null(mg) || !inherits(mg, "Jointlcmm")) next
    models[[key]] <- mg
    rows[[length(rows) + 1]] <- .pack_row(mg, index_lab, n_subj)
    cli::cli_alert_success("ng={g} BIC={mg$BIC} conv={mg$conv}")
    saveRDS(mg, file.path(internal, sprintf("model_%s_ng%d.rds", index_lab, g)))
    saveRDS(models, models_path)
  }
  saveRDS(models, models_path)
  dplyr::bind_rows(rows)
}

.t0 <- Sys.time()
.rows_s <- .fit_index("Sodium")
.rows_g <- .fit_index("eGFR")
.tab <- dplyr::bind_rows(.rows_s, .rows_g)

# 并排对照：摘录 MIMIC 推导 BIC（已发表 S3/S7）
.mimic_note <- data.frame(
  Index = c("Sodium (MIMIC derivation, reference)", "eGFR (MIMIC derivation, reference)"),
  Cohort = "MIMIC Jointlcmm (primary)",
  `No. of classes` = c(2L, 2L),
  `Log likelihood` = c("-128819.8", "see Table S7"),
  BIC = c("257826.0", "see Table S7"),
  Entropy = c("0.920934", "see Table S7"),
  Conv = c(1L, NA_integer_),
  `Class 1` = c("1.47", NA_character_),
  `Class 2` = c("98.53", NA_character_),
  `Class 3` = c(NA_character_, NA_character_),
  `Class 4` = c(NA_character_, NA_character_),
  `Class 5` = c(NA_character_, NA_character_),
  check.names = FALSE,
  stringsAsFactors = FALSE
)

# 从已发表 S7 读 eGFR MIMIC ng=2
.s7 <- tryCatch({
  openxlsx::read.xlsx(
    file.path(tab_dir, "Table S7. Model fit metrics for eGFR classes in the derivation cohort.xlsx"),
    colNames = TRUE, startRow = 2
  )
}, error = function(e) NULL)
if (!is.null(.s7)) {
  r2 <- .s7[as.character(.s7[[1]]) == "2" | .s7[[1]] == 2, , drop = FALSE]
  if (nrow(r2)) {
    .mimic_note[2, "Log likelihood"] <- as.character(r2[[2]][1])
    .mimic_note[2, "BIC"] <- as.character(r2[[3]][1])
    .mimic_note[2, "Entropy"] <- as.character(r2[[4]][1])
    if (ncol(r2) >= 5) .mimic_note[2, "Class 1"] <- as.character(r2[[5]][1])
    if (ncol(r2) >= 6) .mimic_note[2, "Class 2"] <- as.character(r2[[6]][1])
  }
}

.out <- dplyr::bind_rows(.tab, .mimic_note)
utils::write.csv(.out, file.path(internal, "Table_S32_independent_jlcm_raw.csv"), row.names = FALSE)

.write_tab(
  .out,
  file.path(tab_dir, "Table S32. Independent Jointlcmm fit metrics on the validation cohort.xlsx"),
  "Table S32. Independent Jointlcmm fit metrics on the validation cohort",
  footnotes = c(
    "Independent Jointlcmm refit on eICU (ng = 1 to max) with the same specification as derivation: Weibull hazard (Specific), ns(time day, df = 2), survival covariates APSIII + CHARLSON + Weight + HR, gridsearch rep = 50 / maxiter = 10.",
    "Class columns = proportion of people (%). Conv = lcmm convergence code (1 = successful).",
    "Primary external-validation class assignment for all main analyses remains transferred from MIMIC Jointlcmm (Tables S5/S9); this table is a selection-sensitivity contrast only.",
    "MIMIC reference rows reprint the primary ng = 2 solution for side-by-side comparison (full grids in Tables S3/S7).",
    sprintf("Runtime started %s; elapsed %.1f min.", format(.t0), as.numeric(difftime(Sys.time(), .t0, units = "mins")))
  )
)

cli::cli_alert_success(
  "Table S32 updated; models in {internal}; elapsed {round(as.numeric(difftime(Sys.time(), .t0, units='mins')),1)} min"
)
invisible(TRUE)
