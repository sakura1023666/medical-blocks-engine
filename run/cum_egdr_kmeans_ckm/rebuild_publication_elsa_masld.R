#!/usr/bin/env Rscript
###############################################################################
# rebuild_publication_elsa_masld.R
# ELSA MASLD · 两波累计暴露 k-means · 多指标发表重导（薄编排 CLI）
#
# 方法归属（禁止在本文件堆新逻辑）：
#   Blocks/76_cum_egdr_kmeans_ckm_full/   ← register_block 方法块
#   R/literature_ckm_cum_egdr.R           ← OR/HR / drop_constant_covars
#   R/cum_egdr_kmeans_pub.R               ← 表图 / forest / Methods / finalize
#   入口统一：00common_ckm_helpers.R → .ckm76_source_helpers()
#
# 对齐交付：
#   by_index/【success】<INDEX>/summary_results/
#   {Figures,Tables,Methods_*,中期,Data,项目信息}
#
# Usage:
#   Rscript run/cum_egdr_kmeans_ckm/rebuild_publication_elsa_masld.R
#   Rscript run/cum_egdr_kmeans_ckm/rebuild_publication_elsa_masld.R --index BRI
#   Rscript run/cum_egdr_kmeans_ckm/rebuild_publication_elsa_masld.R --dry-run
###############################################################################

args <- commandArgs(trailingOnly = TRUE)
if ("--help" %in% args || "-h" %in% args) {
  cat(
    "rebuild_publication_elsa_masld.R\n",
    "  --index NAME   Only rebuild one success index (default: all five)\n",
    "  --dry-run      Resolve paths; exit\n",
    sep = ""
  )
  quit(save = "no", status = 0)
}

.is_linux <- identical(.Platform$OS.type, "unix")
.root_wsl <- "/mnt/e/01block/01Block-new-Final"
.root_win <- "E:/01block/01Block-new-Final"
.res_wsl <- "/mnt/g/02block_result"
.res_win <- "G:/02block_result"
root <- if (.is_linux && dir.exists(.root_wsl)) .root_wsl else if (dir.exists(.root_win)) .root_win else .root_wsl
res_root <- if (.is_linux && dir.exists(.res_wsl)) .res_wsl else if (dir.exists(.res_win)) .res_win else .res_wsl
Sys.setenv(
  BLOCK_REPO_ROOT = root,
  BLOCK_RESULT_ROOT = res_root,
  MEDICAL_BLOCKS_ROOT = root,
  SMOKE_NO_FEISHU = "1"
)
setwd(root)

source(file.path(root, "R/utils.R"))
source(file.path(root, "R/pub_figure_export.R"))
source(file.path(root, "Blocks/00_index/01block_index.R"))  # pipeline_index_raw_components
source(file.path(root, "R/literature_ckm_cum_egdr.R"))
source(file.path(root, "R/cum_egdr_kmeans_pub.R"))

.study_rel <- file.path("62_MASLD", "cum_egdr_kmeans_41654871")
.proj <- file.path(res_root, .study_rel)
.shared_fig <- file.path(.proj, "_shared", "Figures")
.scan_success_indices <- function() {
  roots <- list.dirs(file.path(.proj, "by_index"), recursive = FALSE, full.names = FALSE)
  roots <- roots[grepl("^\u3010success\u3011", roots)]
  sort(sub("^\u3010success\u3011", "", roots))
}
.default_indices <- {
  sc <- .scan_success_indices()
  if (length(sc)) sc else c("WWI", "AIP", "AIP_BMI", "AIP_WC", "AIP_WHtR")
}

.index_arg <- {
  i <- match("--index", args)
  if (!is.na(i) && i < length(args)) args[[i + 1L]] else NA_character_
}
.indices <- if (!is.na(.index_arg) && nzchar(.index_arg)) {
  trimws(strsplit(as.character(.index_arg), ",", fixed = TRUE)[[1L]])
} else {
  .default_indices
}

.message_banner <- function(...) message(paste0(...))

.paths_for <- function(index) {
  unit <- file.path(.proj, "by_unit", paste0("\u3010success\u3011", index))
  list(
    index = index,
    unit = unit,
    checkpoint = file.path(unit, "checkpoints", "table1_by_class_ckm.rds"),
    elbow_csv = file.path(unit, "by_index", index, "Tables", "Kmeans_elbow_WCSS.csv"),
    unit_code = file.path(unit, "code"),
    summary = file.path(.proj, "by_index", paste0("\u3010success\u3011", index), "summary_results"),
    tables = file.path(.proj, "by_index", paste0("\u3010success\u3011", index), "summary_results", "Tables"),
    figures = file.path(.proj, "by_index", paste0("\u3010success\u3011", index), "summary_results", "Figures"),
    code = file.path(.proj, "by_index", paste0("\u3010success\u3011", index), "summary_results", "code")
  )
}

.copy_dir_contents <- function(src, dest) {
  if (!dir.exists(src)) return(invisible(FALSE))
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  for (f in list.files(src, full.names = TRUE, recursive = TRUE)) {
    if (dir.exists(f)) next
    rel <- substring(normalizePath(f, winslash = "/", mustWork = FALSE),
                     nchar(normalizePath(src, winslash = "/", mustWork = FALSE)) + 2L)
    d <- file.path(dest, rel)
    dir.create(dirname(d), recursive = TRUE, showWarnings = FALSE)
    file.copy(f, d, overwrite = TRUE)
  }
  invisible(TRUE)
}

.purge_stale_figures <- function(fig_dir, index) {
  ix_keep <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(index)
  } else {
    gsub("_", " ", as.character(index)[1L], fixed = TRUE)
  }
  keep_stems <- c(
    "Figure 1. Inclusion exclusion flowchart",
    sprintf("Figure 2. %s change patterns", ix_keep),
    sprintf("Figure 3. RCS of cumulative %s and MASLD", ix_keep),
    sprintf("Figure S1. RCS cumulative %s Cox HR", ix_keep),
    sprintf("Figure S2. Cumulative %s subgroup HR", ix_keep),
    sprintf("Figure S3. Cumulative %s subgroup OR", ix_keep)
  )
  junk_dir <- file.path(dirname(fig_dir), "_archive_stale_figures")
  dir.create(junk_dir, recursive = TRUE, showWarnings = FALSE)
  moved <- character(0)
  for (sub in c("", "pdf", "png", "tiff", "image_information")) {
    base <- if (nzchar(sub)) file.path(fig_dir, sub) else fig_dir
    if (!dir.exists(base)) next
    for (f in list.files(base, full.names = TRUE)) {
      if (dir.exists(f)) next
      bn <- basename(f)
      stem <- sub("\\.(pdf|png|tiff|md)$", "", bn, ignore.case = TRUE)
      if (!(stem %in% keep_stems)) {
        dest <- file.path(junk_dir, if (nzchar(sub)) paste0(sub, "__", bn) else bn)
        file.rename(f, dest)
        moved <- c(moved, bn)
      }
    }
  }
  invisible(unique(moved))
}

.archive_non_pub <- function(tab_dir, fig_dir, sr) {
  moved <- ckm_stroke_clean_summary_junk(tab_dir, fig_dir, sr)
  junk_dir <- file.path(sr, "_archive_non_pub_tables")
  dir.create(junk_dir, recursive = TRUE, showWarnings = FALSE)
  keep_xlsx <- c(
    "^Table 1\\. Baseline characteristics by .* change patterns\\.xlsx$",
    "^Table 2\\. Associations of .* with MASLD\\.xlsx$",
    "^Table 3\\. Subgroup analysis of .* change patterns\\.xlsx$",
    "^Table S1\\. Cox associations of .* with MASLD\\.xlsx$",
    "^Table S2\\. Cox subgroup analysis of .* change patterns\\.xlsx$",
    "^Table S3\\. Cox after MICE\\.xlsx$",
    "^Table S4\\. Logistic after MICE\\.xlsx$"
  )
  for (f in list.files(tab_dir, full.names = TRUE)) {
    if (dir.exists(f)) next
    bn <- basename(f)
    if (grepl("\\.xlsx$", bn, ignore.case = TRUE)) {
      if (!any(vapply(keep_xlsx, function(p) grepl(p, bn), logical(1)))) {
        file.rename(f, file.path(junk_dir, bn))
        moved <- c(moved, bn)
      }
    } else if (grepl("\\.(csv)$", bn, ignore.case = TRUE)) {
      # 中间 CSV 不进发表 Tables（含 attrition / UV-VIF / forest_rows）
      file.rename(f, file.path(junk_dir, bn))
      moved <- c(moved, bn)
    } else if (grepl("\\.txt$", bn, ignore.case = TRUE)) {
      # 保留 Methods_software_versions.txt
      if (identical(bn, "Methods_software_versions.txt")) next
      file.rename(f, file.path(junk_dir, bn))
      moved <- c(moved, bn)
    }
  }
  invisible(unique(moved))
}

.prepare_data <- function(data0, index) {
  data <- ckm_stroke_harmonize_columns(data0)
  if (!"Hypertension" %in% names(data) && "Hypertension_w4" %in% names(data)) {
    data$Hypertension <- data$Hypertension_w4
  }
  if (!"Triglycerides" %in% names(data) && "TG" %in% names(data)) {
    data$Triglycerides <- data$TG
  }
  if (!"Total_Cholesterol" %in% names(data) && "TC" %in% names(data)) {
    data$Total_Cholesterol <- data$TC
  }
  data <- ckm_stroke_add_futime(data)
  if (!"status" %in% names(data) && "MASLD" %in% names(data)) {
    data$status <- as.integer(as.numeric(data$MASLD) == 1L)
  }
  if (!"futime" %in% names(data) || all(!is.finite(as.numeric(data$futime)))) {
    data$futime <- 4
  }
  data <- ckm_stroke_prepare_age_group(data, 60L)
  # 先挂固定编号；参照类在 .rebuild_one 里按指标重挑后再 relevel
  data <- ckm_stroke_attach_class_paper(data, "eGDR_Class", ckm_stroke_class_map_paper())
  if ("Gender" %in% names(data)) {
    data$Gender <- factor(as.character(data$Gender), levels = c("Female", "Male"))
  }
  if ("Marital" %in% names(data)) {
    mv <- as.character(data$Marital)
    mv[mv %in% c("Other", "Unmarried", "Single", "Divorced", "Widowed", "Separated")] <- "Single"
    mv[mv %in% c("Married", "Partnered")] <- "Married"
    data$Marital <- factor(mv, levels = c("Single", "Married"))
  }
  data
}

.rebuild_one <- function(pp) {
  index <- pp$index
  message("========== rebuild ", index, " ==========")
  stopifnot(file.exists(pp$checkpoint))
  dir.create(pp$tables, recursive = TRUE, showWarnings = FALSE)
  dir.create(pp$figures, recursive = TRUE, showWarnings = FALSE)

  data0 <- readRDS(pp$checkpoint)$ctx$data$cleaned
  stopifnot(!is.null(data0))
  data <- .prepare_data(data0, index)

  # 按指标重挑参照类（higher-worse→最低 Wave2 均值类；eGDR→最高）
  # MASLD 暴露波次 = Wave 2 / Wave 4（t1/t2），勿写骨质疏松 Wave 4/6
  cmap <- ckm_stroke_class_map_for_index(
    data,
    index_name = index,
    class_col = "Class_paper",
    t1_col = "eGDR_t1",
    outcome = "MASLD",
    policy = "direction_mean",
    t1_wave_lab = "Wave 2"
  )
  data <- ckm_stroke_attach_class_paper(data, "eGDR_Class", cmap)
  message(sprintf(
    "  class ref[%s]: %s (%s) | %s",
    index, cmap$ref_class, cmap$ref_semantic, cmap$ref_reason
  ))

  # 与 batch config 对齐：uv_vif → Model2 人口学 / Model3 + 其他；成分变量按指标剔除
  # 读课题 config 的 force_adjust_by_index（若存在）
  .cfg_force <- list()
  .cfg_path <- file.path(.proj, "configs", "config_cum_kmeans_elsa_masld_batch.R")
  if (file.exists(.cfg_path)) {
    .cfg_env <- new.env(parent = globalenv())
    tryCatch(sys.source(.cfg_path, envir = .cfg_env), error = function(e) NULL)
    if (exists("config", envir = .cfg_env, inherits = FALSE)) {
      .ck <- get("config", envir = .cfg_env, inherits = FALSE)
      .cfg_force <- .ck$cum_egdr_kmeans$force_adjust_by_index %||% list()
    }
  }
  bl <- list(
    covariate_mode = "uv_vif",
    uv_alpha = 0.05,
    vif_threshold = 4,
    force_demo = c("Age"),
    demo_pool = c("Age", "Gender", "Marital", "Education"),
    clinical_pool = c("BMI", "Smoke", "Drink", "Dyslipidemia", "Diabetes", "Hypertension"),
    model2 = c("Age", "Gender", "Marital"),
    model3 = c("Age", "Gender", "Marital", "BMI", "Education", "Smoke", "Drink",
               "Dyslipidemia", "Diabetes", "Hypertension"),
    force_adjust_by_index = .cfg_force,
    current_index = index
  )
  models <- ckm_stroke_model_sets(bl, data, index_name = index, outcome = "MASLD")
  # 全文锁定：同一套 Model2/Model3 用于 Table2/S1/S3/S4/Table3/RCS/森林/Methods
  locked_m2 <- as.character(models$Model2 %||% character(0))
  locked_m3 <- as.character(models$Model3 %||% character(0))
  if (!is.null(models$force_adjust_note)) message("  ", models$force_adjust_note)
  if (!is.null(models$uv_vif$uv_table)) {
    .internal <- file.path(pp$summary, "_internal")
    dir.create(.internal, recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(
      models$uv_vif$uv_table,
      file.path(.internal, "Covariate_UV_VIF_selection.csv"),
      row.names = FALSE
    )
    writeLines(
      c(
        sprintf("index=%s", index),
        sprintf("ref_class=%s", cmap$ref_class),
        sprintf("ref_semantic=%s", cmap$ref_semantic),
        sprintf("ref_reason=%s", cmap$ref_reason),
        sprintf("Model2=%s", paste(locked_m2, collapse = ",")),
        sprintf("Model3=%s", paste(locked_m3, collapse = ","))
      ),
      file.path(.internal, "Locked_models_and_ref_class.txt")
    )
  }
  message(sprintf(
    "  covariates[%s]: M2=%s; M3=%s",
    bl$covariate_mode,
    paste(locked_m2, collapse = "+"),
    paste(locked_m3, collapse = "+")
  ))
  class_disp <- ckm_stroke_class_display_labels(
    data, t1_col = "eGDR_t1", t2_col = "eGDR_t2", cmap = cmap,
    t1_wave_lab = "Wave 2", t2_wave_lab = "Wave 4"
  )
  ref_disp <- class_disp$summary$display[class_disp$summary$class == cmap$ref_class][1L]
  if (!length(ref_disp) || is.na(ref_disp)) ref_disp <- cmap$ref_semantic
  # 分位数跟 worker 锁定（Model1 级联可能改为 2/4）；缺省三分位
  .n_q_lock <- 3L
  .lock_csv <- file.path(pp$unit %||% file.path(.proj, "by_unit", paste0("\u3010success\u3011", index)),
                         "by_index", index, "Tables", "Model1_scheme_lock.csv")
  if (!file.exists(.lock_csv)) {
    .lock_csv <- file.path(.proj, "by_unit", paste0("\u3010success\u3011", index),
                           "by_index", index, "Tables", "Model1_scheme_lock.csv")
  }
  if (file.exists(.lock_csv)) {
    .lk <- tryCatch(utils::read.csv(.lock_csv, stringsAsFactors = FALSE), error = function(e) NULL)
    if (!is.null(.lk) && nrow(.lk) && "locked_n_quantile" %in% names(.lk)) {
      .n_q_lock <- as.integer(.lk$locked_n_quantile[[1L]])
    }
  }
  if (!is.finite(.n_q_lock) || .n_q_lock < 2L) .n_q_lock <- 3L
  if ("eGDR_tertile" %in% names(data)) {
    .have_nq <- nlevels(factor(data$eGDR_tertile))
    if (is.finite(.have_nq) && .have_nq >= 2L) .n_q_lock <- as.integer(.have_nq)
  } else if ("cum_eGDR" %in% names(data)) {
    data$eGDR_tertile <- ckm_stroke_cut_quantile(as.numeric(data$cum_eGDR), n = .n_q_lock)
  }
  .q_ref <- if (exists("ckm_stroke_quantile_ref_level", mode = "function")) {
    ckm_stroke_quantile_ref_level(.n_q_lock)
  } else {
    if (identical(as.integer(.n_q_lock), 3L)) "T1" else "Q1"
  }
  .ref_fn <- paste0(
    "Reference: ", cmap$ref_class, " (", ref_disp, "); ", .q_ref, ". ",
    cmap$ref_reason, "."
  )
  tert_cuts <- as.numeric(stats::quantile(
    as.numeric(data$cum_eGDR),
    probs = seq(0, 1, length.out = .n_q_lock + 1L)[-c(1L, .n_q_lock + 1L)],
    na.rm = TRUE, names = FALSE
  ))
  n_all <- nrow(data)
  n_by_class <- as.integer(table(data$Class_paper))
  names(n_by_class) <- names(table(data$Class_paper))
  .k_use <- length(as.character(cmap$order_paper %||% names(n_by_class)))
  if (!is.finite(.k_use) || .k_use < 1L) .k_use <- length(n_by_class)
  tab_dir <- pp$tables
  fig_dir <- pp$figures
  sr <- pp$summary
  outcome <- "MASLD"
  # 展示名禁下划线（CRI_II → CRI II；图面/文件名/表题同源）
  ix_lab <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(index)
  } else {
    gsub("_", " ", as.character(index)[1L], fixed = TRUE)
  }
  .k_note <- if (toupper(as.character(index)[1L]) %in% c("EPWV", "BRI") &&
                 identical(as.integer(.k_use), 3L)) {
    sprintf(
      "k-means: unstandardized Wave 2 and Wave 4 values; nstart=25; seed=2026; iter.max=100; k=3 pre-specified for %s (force_k_by_index).",
      ix_lab
    )
  } else {
    sprintf(
      "k-means: unstandardized Wave 2 and Wave 4 values; nstart=25; seed=2026; iter.max=100; k=%d (elbow with visual cap of 4, or index-specific force_k).",
      as.integer(.k_use)
    )
  }

  options(medical_blocks.pub_db_label = "ELSA")
  Sys.setenv(MEDICAL_BLOCKS_PUB_DB = "ELSA")
  options(pipeline.database_name = "")

  expo_labs <- c(
    cum = sprintf("Cumulative %s, mean (SD)", ix_lab),
    t1 = sprintf("%s Wave 2, mean (SD)", ix_lab),
    t2 = sprintf("%s Wave 4, mean (SD)", ix_lab)
  )

  message("  Table 1...")
  t1b <- ckm_stroke_build_table1_by_class(
    data, cmap = cmap,
    exposure_labs = expo_labs,
    outcome = outcome,
    outcome_lab = "Incident MASLD, n (%)"
  )
  export_sci_table(
    t1b$df,
    file.path(tab_dir, sprintf("Table 1. Baseline characteristics by %s change patterns.xlsx", ix_lab)),
    title = sprintf("Table 1. Baseline characteristics according to %s change patterns", ix_lab),
    table_footnotes = c(
      sprintf("Values are mean (SD) or n (%%). P from Kruskal-Wallis / chi-square across Class 1\u2013%d.", as.integer(.k_use)),
      "Percentages use the non-missing denominator for that variable.",
      "Age is age at Wave 4 (risk-origin covariates). Eligibility required Age \u2265 50 years at Wave 2.",
      class_disp$footnote,
      sprintf("Analytic N = %s (ELSA Waves 2\u21924 exposure; Wave 6 incident MASLD).", format(n_all, big.mark = ",")),
      "Section order: Demographics; Vital signs and laboratory tests; Comorbidities; Exposure."
    ),
    excel_level_row_idx = t1b$excel_level_row_idx,
    excel_use_prepared = FALSE,
    latex_include_colnames = TRUE
  )

  message("  Table 2 / S1 / S3 / S4...")
  .ud <- ckm_stroke_cont_unit_delta(ix_lab)
  .ud_lab <- ckm_stroke_unit_delta_label(.ud)
  .cum_sd <- stats::sd(as.numeric(data$cum_eGDR), na.rm = TRUE)
  if (!isTRUE(all.equal(.ud, 1))) {
    data$cum_eGDR_udelta <- as.numeric(data$cum_eGDR) / .ud
  }
  t2b <- ckm_stroke_build_table2_assoc(
    data, models, is_hr = FALSE, outcome = outcome, cmap = cmap, index_lab = ix_lab,
    unit_delta = .ud
  )
  ckm_stroke_export_assoc_xlsx(
    t2b,
    file.path(tab_dir, sprintf("Table 2. Associations of %s patterns and cumulative %s with MASLD.xlsx", ix_lab, ix_lab)),
    sprintf("Table 2. Logistic regression for associations between %s change patterns, cumulative %s, and incident MASLD", ix_lab, ix_lab),
    {
      .m3_cols <- unique(c("MASLD", "cum_eGDR", models$Model3))
      .m3_ok <- stats::complete.cases(data[, intersect(.m3_cols, names(data)), drop = FALSE])
      .m3_n <- sum(.m3_ok)
      .m3_ev <- sum(as.integer(as.numeric(data$MASLD[.m3_ok]) == 1L), na.rm = TRUE)
      c(
        "Model 1: unadjusted.",
        paste0(
          "Model 2: adjusted for ",
          paste(models$Model2, collapse = ", "),
          if (length(models$Model2) >= 2L) "." else "."
        ),
        paste0(
          "Model 3: adjusted for ", paste(models$Model3, collapse = ", "), ". ",
          if (!is.null(models$force_adjust_index)) {
            "Covariates were selected based on previous literature."
          } else if ("Age" %in% models$Model3) {
            "Candidates (Age forced when Age is not an exposure component) were screened at univariate P<0.05, then VIF<4."
          } else {
            "Candidates were screened at univariate P<0.05, then VIF<4 (Age omitted because it enters the exposure formula)."
          }
        ),
        if (identical(toupper(ix_lab), "WWI")) {
          "Waist circumference, weight, and BMI were excluded as WWI components or adiposity proxies."
        } else if (identical(toupper(ix_lab), "BRI")) {
          "Waist circumference, height, and BMI were excluded as BRI components or adiposity proxies."
        } else if (identical(toupper(ix_lab), "EPWV")) {
          "Age, blood pressure, and Hypertension were excluded as ePWV formula components or BP proxies."
        } else if (!is.null(models$force_adjust_index)) {
          "Exposure-component variables and proxies were excluded from Models 2–3."
        } else {
          "Exposure-component variables and their clinical proxies were removed from the candidate set before screening."
        },
        .ref_fn,
        class_disp$footnote,
        sprintf(
          "%s cuts of cumulative %s: %s.",
          if (identical(as.integer(.n_q_lock), 3L)) "Tertile" else if (identical(as.integer(.n_q_lock), 2L)) "Binary" else "Quantile",
          ix_lab,
          paste(sprintf("%.3f", tert_cuts), collapse = " and ")
        ),
        "Incident MASLD = Wave 6 (2012) strict DN = 1. The risk set requires Wave 4 (2008) strict DN = 0. Wave 2 DN is not an exclusion flag.",
        sprintf("Cumulative %s = ((%s Wave 2 + %s Wave 4)/2) \u00d7 4 (ELSA wave span).", ix_lab, ix_lab, ix_lab),
        if (!isTRUE(all.equal(.ud, 1))) {
          sprintf(
            "Continuous cumulative %s OR is per %s increase (analytic SD of cumulative %s = %.3f).",
            ix_lab, .ud_lab, ix_lab, .cum_sd
          )
        } else {
          sprintf("Continuous cumulative %s OR is per 1-unit increase.", ix_lab)
        },
        sprintf(
          "Analytic N = %s. Model 3 complete-case N = %s (events = %s) for adjusted estimates.",
          format(n_all, big.mark = ","), format(.m3_n, big.mark = ","), format(.m3_ev, big.mark = ",")
        ),
        ckm_stroke_software_footnote()
      )
    }
  )
  s1b <- ckm_stroke_build_table_s1_cox(
    data, models, outcome = outcome, cmap = cmap, index_lab = ix_lab,
    unit_delta = .ud
  )
  ckm_stroke_export_assoc_xlsx(
    s1b,
    file.path(tab_dir, sprintf("Table S1. Cox associations of %s patterns and cumulative %s with MASLD.xlsx", ix_lab, ix_lab)),
    sprintf("Table S1. Cox regression for associations between %s change patterns, cumulative %s, and incident MASLD", ix_lab, ix_lab),
    c(
      "HR (95% CI). Follow-up is a fixed Wave 4 to Wave 6 interval (4 years) for Table S1 and Figure S1 (same futime=4); this is an interval check of a binary outcome rather than continuous-time survival.",
      "Model 1: unadjusted.",
      paste0("Model 2: adjusted for ", paste(models$Model2, collapse = ", "), "."),
      paste0(
        "Model 3: adjusted for ", paste(models$Model3, collapse = ", "), ". ",
        if (!is.null(models$force_adjust_index)) {
          "Covariates were selected based on previous literature."
        } else if ("Age" %in% models$Model3) {
          "Candidates (Age forced when Age is not an exposure component) were screened at univariate P<0.05, then VIF<4."
        } else {
          "Candidates were screened at univariate P<0.05, then VIF<4 (Age omitted because it enters the exposure formula)."
        }
      ),
      if (identical(toupper(ix_lab), "WWI")) {
        "Waist circumference, weight, and BMI were excluded as WWI components or adiposity proxies."
      } else if (identical(toupper(ix_lab), "BRI")) {
        "Waist circumference, height, and BMI were excluded as BRI components or adiposity proxies."
      } else if (identical(toupper(ix_lab), "EPWV")) {
        "Age, blood pressure, and Hypertension were excluded as ePWV formula components or BP proxies."
      } else if (!is.null(models$force_adjust_index)) {
        "Exposure-component variables and proxies were excluded from Models 2–3."
      } else {
        "Exposure-component variables and their clinical proxies were removed before screening."
      },
      .ref_fn,
      class_disp$footnote,
      sprintf("Tertile cuts of cumulative %s: %.3f and %.3f.", ix_lab, tert_cuts[1], tert_cuts[2]),
      if (!isTRUE(all.equal(.ud, 1))) {
        sprintf(
          "Continuous cumulative %s HR is per %s increase (analytic SD of cumulative %s = %.3f).",
          ix_lab, .ud_lab, ix_lab, .cum_sd
        )
      } else {
        sprintf("Continuous cumulative %s HR is per 1-unit increase.", ix_lab)
      },
      .k_note,
      ckm_stroke_software_footnote()
    )
  )
  .write_cont_precision <- function(built, stem) {
    cf <- built$cont_fits
    if (is.null(cf)) return(invisible(NULL))
    prec <- do.call(rbind, lapply(names(cf), function(mn) {
      r <- cf[[mn]]
      if (is.null(r) || !nrow(r)) return(NULL)
      data.frame(model = mn, r, stringsAsFactors = FALSE)
    }))
    if (is.null(prec) || !nrow(prec)) return(invisible(NULL))
    dir.create(.internal, recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(prec, file.path(.internal, paste0(stem, "_continuous_full_precision.csv")), row.names = FALSE)
  }
  .write_cont_precision(t2b, "Table2")
  .write_cont_precision(s1b, "TableS1")

  message("  MICE Rubin pool for S3/S4...")
  .mice_need <- unique(c(
    outcome, "futime", "status", "eGDR_Class", "cum_eGDR",
    if (!isTRUE(all.equal(.ud, 1))) "cum_eGDR_udelta" else NULL,
    "eGDR_tertile", models$Model3
  ))
  .mice_need <- intersect(.mice_need, names(data))
  .mice_md <- data[, .mice_need, drop = FALSE]
  .mice_md$eGDR_Class <- stats::relevel(factor(.mice_md$eGDR_Class), ref = cmap$ref_semantic)
  .mice_md$eGDR_tertile <- stats::relevel(factor(.mice_md$eGDR_tertile), ref = "T1")
  .mice_md$T_num <- as.integer(.mice_md$eGDR_tertile)
  .mice_impute <- setdiff(
    names(.mice_md),
    c(outcome, "futime", "status", "eGDR_Class", "cum_eGDR", "cum_eGDR_udelta",
      "eGDR_tertile", "T_num")
  )
  .mice_prep <- ckm_stroke_prepare_mice(.mice_md, .mice_impute, m = 5L, maxit = 5L, seed = 2026L)
  .mice_exported <- FALSE
  if (is.null(.mice_prep)) {
    # 协变量无缺失时禁止壳表：不出 S3/S4，并清掉旧残留
    message("  MICE skipped (no covariate missingness); omitting Table S3/S4 shell tables.")
    for (.old_mi in c(
      "Table S3. Cox after MICE.xlsx",
      "Table S4. Logistic after MICE.xlsx"
    )) {
      .p_old <- file.path(tab_dir, .old_mi)
      if (file.exists(.p_old)) {
        .arch_mi <- file.path(dirname(tab_dir), "_archive_non_pub_tables")
        dir.create(.arch_mi, recursive = TRUE, showWarnings = FALSE)
        file.rename(.p_old, file.path(.arch_mi, paste0(format(Sys.time(), "%Y%m%d_%H%M%S_"), .old_mi)))
      }
    }
  } else {
    .mice_row <- function(is_hr) {
      function(dd, expo, cov) {
        ckm_stroke_mice_fit_row(.mice_prep$imp, expo, cov, is_hr = is_hr, outcome = outcome)
      }
    }
    .mice_trend <- function(is_hr) {
      function() {
        vapply(c("Model1", "Model2", "Model3"), function(mn) {
          row <- ckm_stroke_mice_fit_row(
            .mice_prep$imp, "T_num", models[[mn]], is_hr = is_hr, outcome = outcome
          )
          if (is.null(row) || !nrow(row)) return("")
          ckm_stroke_fmt_p(row$P[1L])
        }, character(1))
      }
    }
    .mice_fn <- c(
      sprintf("Multiple imputation with mice, m=5, maxit=5, seed=2026. Imputed covariates: %s.",
              paste(.mice_prep$imputed, collapse = ", ")),
      "The outcome and the exposures are predictors in the imputation model and are not themselves imputed. Coefficients are combined with Rubin's rules (mice::pool).",
      "Model 1 has no covariates, so its imputed-data estimate can match the complete-case crude estimate. Model 2 and Model 3 must not.",
      .ref_fn,
      class_disp$footnote
    )
    s3b <- ckm_stroke_build_table_s1_cox(
      data, models, outcome = outcome, cmap = cmap, index_lab = ix_lab,
      unit_delta = .ud,
      row_fit = .mice_row(TRUE), trend_p = .mice_trend(TRUE)
    )
    ckm_stroke_assert_mice_not_shell(s1b$df, s3b$df)
    ckm_stroke_export_assoc_xlsx(
      s3b, file.path(tab_dir, "Table S3. Cox after MICE.xlsx"),
      sprintf("Table S3. Association between %s change patterns, cumulative %s, and MASLD: Cox regression after multiple imputation", ix_lab, ix_lab),
      .mice_fn
    )
    s4b <- ckm_stroke_build_table2_assoc(
      data, models, is_hr = FALSE, outcome = outcome, cmap = cmap, index_lab = ix_lab,
      unit_delta = .ud,
      row_fit = .mice_row(FALSE), trend_p = .mice_trend(FALSE)
    )
    ckm_stroke_assert_mice_not_shell(t2b$df, s4b$df)
    ckm_stroke_export_assoc_xlsx(
      s4b, file.path(tab_dir, "Table S4. Logistic after MICE.xlsx"),
      sprintf("Table S4. Association between %s change patterns, cumulative %s, and MASLD: logistic regression after multiple imputation", ix_lab, ix_lab),
      .mice_fn
    )
    .mice_exported <- TRUE
  }

  message("  Table 3 / S2...")
  sg_defs <- list(
    list(label = "Age, years", var = "Age_Group"),
    list(label = "Gender", var = "Gender"),
    list(label = "BMI, kg/m\u00b2", var = "BMI_Group"),
    list(label = "Current smoking", var = "Smoke_ne"),
    list(label = "Drink", var = "Drink_ne"),
    list(label = "Dyslipidemia", var = "Dyslipidemia"),
    list(label = "Diabetes", var = "Diabetes"),
    list(label = "Hypertension", var = "Hypertension")
  )
  t3b <- ckm_stroke_build_table3_subgroup(
    data, models, outcome = outcome, cmap = cmap, sg_defs = sg_defs
  )
  export_sci_table(
    t3b$df,
    file.path(tab_dir, sprintf("Table 3. Subgroup analysis of %s change patterns.xlsx", ix_lab)),
    title = sprintf("Table 3. Subgroup analysis of %s change patterns and incident MASLD (ELSA)", ix_lab),
    table_footnotes = c(
      paste0("Adjusted for locked Model 3 covariates (", paste(locked_m3, collapse = ", "), ") except the stratification variable."),
      paste0(
        cmap$ref_class, " (", ref_disp, ") is the reference. Columns ordered ",
        paste(cmap$order_table_ref_first, collapse = ", "), ". ", cmap$ref_reason, "."
      ),
      class_disp$footnote,
      sprintf(
        "k-means classes are nominal, so this table has no P for trend across Class 1 to %d. Tertile trend stays in Table 2. P for interaction is a likelihood-ratio test for class contrasts within strata, and is omitted (em dash) when only one level remains estimable.",
        as.integer(.k_use)
      ),
      "Table 3 interaction P is for k-means class contrasts. Figure S2/S3 interaction P is for continuous cumulative exposure and must not be read as the same test.",
      "Levels with no estimable class contrast (typically 0 events in the reference class) are omitted.",
      "Education strata for the continuous exposure are in Figure S2 (Cox) and Figure S3 (logistic), not in this class table.",
      "Smoke levels are Never/Current (current smoking status), matching source coding.",
      "Gender levels ordered Female then Male."
    ),
    excel_level_row_idx = t3b$excel_level_row_idx,
    excel_use_prepared = FALSE
  )
  tS2 <- ckm_stroke_build_table_s2_long(
    data, models, outcome = outcome, cmap = cmap, sg_defs = sg_defs
  )
  export_sci_table(
    tS2$df,
    file.path(tab_dir, sprintf("Table S2. Cox subgroup analysis of %s change patterns.xlsx", ix_lab)),
    title = sprintf("Table S2. Subgroup analysis of %s change patterns and incident MASLD (Cox, ELSA)", ix_lab),
    table_footnotes = c(
      paste0("Adjusted for locked Model 3 covariates (", paste(locked_m3, collapse = ", "), ") except the stratification variable."),
      "Each stratum N counts non-missing values only. Missing values are not assigned to both levels.",
      sprintf(
        "k-means classes are nominal. This table does not report a P for trend across Class 1 to %d.",
        as.integer(.k_use)
      ),
      "NE marks a contrast that is not estimable. Its P value is an em dash.",
      "Smoke levels are Never/Current (current smoking status), matching source coding.",
      "Table S2 interaction P is for k-means class contrasts (Cox). Figure S2 interaction P is for continuous cumulative exposure.",
      paste0(cmap$ref_class, " (", ref_disp, ") is the reference. ", cmap$ref_reason, "."),
      class_disp$footnote
    ),
    excel_use_prepared = FALSE
  )

  # ---- Figures ----
  message("  Figure 1 (data-driven ELSA MASLD flowchart; refuse hardcoded 11050)...")
  ckm_stroke_kill_fig2_splits(fig_dir)
  n_all <- nrow(data)
  .data_dir <- file.path(.proj, "data")
  .att_csv <- file.path(.data_dir, "elsa_masld_attrition_pool.csv")
  .w2004 <- {
    cand <- c(
      file.path(.data_dir, "from_34_ELSA", "ELSA-MASLD-wave2004-\u5168\u4f53\u4eba\u7fa4_9432.csv"),
      file.path(sr, "Data", "from_34_ELSA", "ELSA-MASLD-wave2004-\u5168\u4f53\u4eba\u7fa4_9432.csv")
    )
    hit <- cand[file.exists(cand)]
    if (length(hit)) hit[[1L]] else NA_character_
  }
  .fig1 <- ckm_stroke_elsa_masld_fig1_attrition(
    attrition_pool_csv = .att_csv,
    wave2004_csv = .w2004,
    n_analytic = as.integer(n_all),
    index_lab = ix_lab,
    min_age = 50L
  )
  attr_list <- .fig1$attrition
  steps_remain <- .fig1$steps_remain
  steps_excl <- .fig1$steps_excl
  step_labs <- .fig1$step_labs
  excl_labs <- .fig1$excl_labs
  ckm_stroke_fig1_flowchart(
    file.path(fig_dir, "Figure 1. Inclusion exclusion flowchart.pdf"),
    attrition = attr_list,
    class_n = n_by_class,
    cohort_lab = .fig1$cohort_lab,
    excl1_lab = .fig1$excl1_lab,
    eligible_lab = .fig1$eligible_lab,
    excl2_lab = .fig1$excl2_lab,
    note = NULL,
    width = 8.8, height = 8.2
  )
  .internal <- file.path(pp$summary, "_internal")
  dir.create(.internal, recursive = TRUE, showWarnings = FALSE)
  .flow_df <- data.frame(
    step = paste0("N", c(0L, seq_along(steps_remain[-1L]))),
    label = step_labs,
    n_remain = steps_remain,
    n_exclude = steps_excl,
    exclude_label = excl_labs,
    stringsAsFactors = FALSE
  )
  utils::write.csv(.flow_df, file.path(.internal, "Flowchart_attrition.csv"), row.names = FALSE)
  # 交付可核：同步到 Data/（finalize 会 prune _internal）
  dir.create(file.path(sr, "Data"), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(.flow_df, file.path(sr, "Data", "Flowchart_attrition.csv"), row.names = FALSE)

  message("  Figure 2...")
  ckm_stroke_fig2_abc(
    data, elbow_csv = pp$elbow_csv,
    outfile = file.path(fig_dir, sprintf("Figure 2. %s change patterns.pdf", ix_lab)),
    cmap = cmap,
    chosen_k = as.integer(.k_use),
    # MASLD 暴露波次 Wave 2 (2004) → Wave 4 (2008)；禁止骨质疏松 2008/2012
    year_labs = c(2004L, 2008L),
    ylab_c = sprintf("Mean %s (\u00b1 SE)", ix_lab),
    xlab_b = sprintf("%s (Wave 2)", ix_lab),
    ylab_b = sprintf("%s (Wave 4)", ix_lab),
    xlab_c = "ELSA wave year",
    cluster_labels = class_disp$labels
  )

  message("  Figure 3 / S1 RCS (Overall | BMI<30 | Age\u226560; 3 knots)...")
  covars <- intersect(locked_m3, names(data))
  stopifnot(identical(sort(covars), sort(intersect(locked_m3, names(data)))))
  .nk <- 3L
  data_age <- ckm_stroke_prepare_age_group(data, 60L)
  age_hi <- !is.na(data_age$Age_Group) &
    grepl("60", as.character(data_age$Age_Group)) &
    grepl("\u2265|>=|\u2265", as.character(data_age$Age_Group))
  bmi_lt30 <- is.finite(as.numeric(data$BMI)) & as.numeric(data$BMI) < 30
  xlab_cum <- sprintf("Cumulative %s", ix_lab)
  # 收左右极端分位：median-ref 时左尾 OR 近 0、右尾 CI 极宽，易穿框
  .rcs_xlim <- c(0.15, 0.95)
  p3a <- ckm_stroke_rcs_one_panel(
    data, "cum_eGDR", TRUE, "A  Overall", "Odds Ratio of MASLD", covars,
    outcome = outcome, xlab = xlab_cum, nknots = .nk, xlim_probs = .rcs_xlim
  )
  p3b <- ckm_stroke_rcs_one_panel(
    data[bmi_lt30, , drop = FALSE], "cum_eGDR", TRUE, "B  BMI < 30", "Odds Ratio of MASLD",
    covars, outcome = outcome, xlab = xlab_cum, nknots = .nk, xlim_probs = .rcs_xlim
  )
  p3c <- ckm_stroke_rcs_one_panel(
    data_age[age_hi, , drop = FALSE], "cum_eGDR", TRUE, "C  Age \u2265 60", "Odds Ratio of MASLD",
    setdiff(covars, "Age"), outcome = outcome, xlab = xlab_cum, nknots = .nk,
    xlim_probs = .rcs_xlim
  )
  .p3 <- ckm_stroke_rcs_harmonize_ylim(list(p3a, p3b, p3c))
  p3a <- .p3[[1L]]; p3b <- .p3[[2L]]; p3c <- .p3[[3L]]
  .fig3_pdf <- file.path(fig_dir, sprintf("Figure 3. RCS of cumulative %s and MASLD.pdf", ix_lab))
  if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(.fig3_pdf, width = 12.8, height = 4.8)
  } else {
    grDevices::cairo_pdf(.fig3_pdf, width = 12.8, height = 4.8)
  }
  gridExtra::grid.arrange(p3a, p3b, p3c, ncol = 3)
  grDevices::dev.off()

  # Fig S1：MASLD 主 Cox 为 Wave4→Wave6 固定 4 年区间；勿套骨质疏松 W8−W6 probe
  data_s1 <- data
  if (!"futime" %in% names(data_s1) || !any(is.finite(as.numeric(data_s1$futime)))) {
    data_s1$futime <- 4
  }
  data_s1 <- data_s1[is.finite(as.numeric(data_s1$futime)) & as.numeric(data_s1$futime) > 0, , drop = FALSE]
  if (!"status" %in% names(data_s1)) {
    data_s1$status <- as.integer(as.numeric(data_s1[[outcome]]) == 1L)
  }
  data_s1_age <- ckm_stroke_prepare_age_group(data_s1, 60L)
  age_hi_s1 <- !is.na(data_s1_age$Age_Group) &
    grepl("60", as.character(data_s1_age$Age_Group)) &
    grepl("\u2265|>=|\u2265", as.character(data_s1_age$Age_Group))
  bmi_lt30_s1 <- is.finite(as.numeric(data_s1$BMI)) & as.numeric(data_s1$BMI) < 30
  pS1a <- ckm_stroke_rcs_one_panel(
    data_s1, "cum_eGDR", FALSE, "A  Overall", "Hazard Ratio of MASLD", covars,
    outcome = outcome, xlab = xlab_cum, nknots = .nk, xlim_probs = .rcs_xlim
  )
  pS1b <- ckm_stroke_rcs_one_panel(
    data_s1[bmi_lt30_s1, , drop = FALSE], "cum_eGDR", FALSE, "B  BMI < 30", "Hazard Ratio of MASLD",
    covars, outcome = outcome, xlab = xlab_cum, nknots = .nk, xlim_probs = .rcs_xlim
  )
  pS1c <- ckm_stroke_rcs_one_panel(
    data_s1_age[age_hi_s1, , drop = FALSE], "cum_eGDR", FALSE, "C  Age \u2265 60", "Hazard Ratio of MASLD",
    setdiff(covars, "Age"), outcome = outcome, xlab = xlab_cum, nknots = .nk,
    xlim_probs = .rcs_xlim
  )
  .pS1 <- ckm_stroke_rcs_harmonize_ylim(list(pS1a, pS1b, pS1c))
  pS1a <- .pS1[[1L]]; pS1b <- .pS1[[2L]]; pS1c <- .pS1[[3L]]
  .figs1_pdf <- file.path(fig_dir, sprintf("Figure S1. RCS cumulative %s Cox HR.pdf", ix_lab))
  if (exists("pipeline_pdf_device", mode = "function")) {
    pipeline_pdf_device(.figs1_pdf, width = 12.8, height = 4.8)
  } else {
    grDevices::cairo_pdf(.figs1_pdf, width = 12.8, height = 4.8)
  }
  gridExtra::grid.arrange(pS1a, pS1b, pS1c, ncol = 3)
  grDevices::dev.off()

  message("  Figure S2 / S3 forests...")
  model3_forest <- intersect(covars, names(data))
  model3_forest <- setdiff(
    model3_forest,
    if (grepl("BMI|WHtR|WWI|AIP_BMI", index, ignore.case = TRUE)) "BMI" else character(0)
  )
  s2_rows <- ckm_stroke_forest_free_stats(
    data, "cum_eGDR", TRUE,
    file.path(fig_dir, sprintf("Figure S2. Cumulative %s subgroup HR.pdf", ix_lab)),
    title = sprintf("Figure S2. Cumulative %s subgroup HR", ix_lab),
    outcome = outcome,
    expo_lab = paste("cumulative", ix_lab),
    index_lab = ix_lab,
    model3 = model3_forest,
    scale = "unit",
    unit_delta = .ud,
    mice_keep = unique(c(outcome, "futime", "status", "eGDR_Class", "cum_eGDR", "eGDR_tertile", model3_forest)),
    mice_impute = model3_forest
  )
  s3_rows <- ckm_stroke_forest_free_stats(
    data, "cum_eGDR", FALSE,
    file.path(fig_dir, sprintf("Figure S3. Cumulative %s subgroup OR.pdf", ix_lab)),
    title = sprintf("Figure S3. Cumulative %s subgroup OR", ix_lab),
    outcome = outcome,
    expo_lab = paste("cumulative", ix_lab),
    index_lab = ix_lab,
    model3 = model3_forest,
    scale = "unit",
    unit_delta = .ud,
    mice_keep = unique(c(outcome, "futime", "status", "eGDR_Class", "cum_eGDR", "eGDR_tertile", model3_forest)),
    mice_impute = model3_forest
  )
  utils::write.csv(s2_rows, file.path(.internal, "Figure_S2_forest_rows.csv"), row.names = FALSE)
  utils::write.csv(s3_rows, file.path(.internal, "Figure_S3_forest_rows.csv"), row.names = FALSE)

  message("  Flush tables / figure formats...")
  render_queued_tables(list(config = list(project = list(root = root, output_dir = .proj))))
  # 对齐 ABSI summary_results：pdf + png + tiff + image_information
  # 交付默认 PDF + image_information（全项目铁律）；不强制 png/tiff
  config_stub <- list(
    project = list(root = root, output_dir = .proj, database = "ELSA"),
    pub_figures = list(export_png = FALSE, export_tiff = FALSE, dpi = 600L, formats_dir = TRUE)
  )
  pub_figure_ensure_formats(
    fig_dir,
    meta = list(study = "ELSA_cum_kmeans_MASLD", index = index),
    config = config_stub, purge = FALSE
  )

  source(file.path(root, "R/pub_xlsx_surgical.R"), local = TRUE)
  for (.xf in list.files(tab_dir, pattern = "\\.xlsx$", full.names = TRUE)) {
    try(pub_xlsx_strip(.xf), silent = TRUE)
  }
  .t1 <- list.files(tab_dir, pattern = "^Table 1\\.", full.names = TRUE)
  .t1 <- .t1[grepl("\\.xlsx$", .t1, ignore.case = TRUE)][1]
  if (length(.t1) && !is.na(.t1) && file.exists(.t1)) {
    try(ckm_stroke_style_table1_xlsx(.t1), silent = TRUE)
  }
  .soft_extra <- c(
    "Study title: association of trajectory clusters and cumulative exposure with incident MASLD (logistic, Cox, and restricted cubic splines). This is not a predictive model and not an artificial-intelligence analysis.",
    "Inclusion: baseline age at least 50 years, applied at data ingest.",
    "Incident MASLD equals a positive Wave 6 MASLD status. The risk set requires Wave 4 free of MASLD. Wave 2 MASLD status is not an exclusion flag.",
    gsub("^k-means: ", "k-means uses ", .k_note, fixed = FALSE),
    "Class display names are taken from the observed mean trajectory. A decline is called rapid only when the absolute mean change is at least 25 percent of the between-class Wave 2 range.",
    "When Model 2/3 are pre-specified for an index, screening language does not apply. Most-adjusted Model 3 is not a claim of complete confounding control. Smoke = current smoking (Never vs Current).",
    if (isTRUE(.mice_exported)) {
      "Multiple imputation tables use mice with m=5 and Rubin's rules. They are not copies of the complete-case tables."
    } else {
      "Model 3 covariates had no missing values in this analytic sample, so Table S3/S4 multiple-imputation sensitivity tables were omitted (shell tables are not exported)."
    },
    "Author adjudication (retained): Figure 3 RCS P-overall may differ from the Table 2 linear continuous P, because the functional forms differ."
  )
  try(
    ckm_stroke_write_software_versions(tab_dir, extra = .soft_extra),
    silent = TRUE
  )
  .methods_txt <- file.path(tab_dir, "Methods_software_versions.txt")
  if (file.exists(.methods_txt)) {
    file.copy(.methods_txt, file.path(sr, "Methods_software_versions.txt"), overwrite = TRUE)
  }

  # 命名原子向量缺名时 [[ ]] 会 subscript out of bounds；用 [ ] + NA 兜底
  .n_class <- function(nm) {
    v <- suppressWarnings(as.integer(n_by_class[nm][1L]))
    if (!length(v) || is.na(v)) 0L else v
  }
  .class_levels <- as.character(cmap$order_paper %||% names(n_by_class))
  if (!length(.class_levels)) .class_levels <- names(n_by_class)
  .k_use <- length(.class_levels)
  .class_n_txt <- paste(
    vapply(.class_levels, function(cl) {
      sprintf("%s=%s", gsub(" ", "", cl, fixed = TRUE), format(.n_class(cl), big.mark = ","))
    }, character(1)),
    collapse = ", "
  )
  .class_span <- if (.k_use <= 1L) {
    .class_levels[1L]
  } else {
    sprintf("Class 1\u2013%d", .k_use)
  }

  fig1_md <- file.path(fig_dir, "image_information", "Figure 1. Inclusion exclusion flowchart.md")
  dir.create(dirname(fig1_md), recursive = TRUE, showWarnings = FALSE)
  .fig1_lines <- c(
    "# Figure 1. Inclusion exclusion flowchart",
    "",
    "## \u56fe\u9762\u8bf4\u660e",
    sprintf(
      "CONSORT \u5f0f\u7eb3\u6392\u6d41\u7a0b\u56fe\uff08ELSA / %s\uff09\uff1a\u4e3b\u5e72\u4e3a\u9010\u6b65\u7eb3\u5165\uff0c\u53f3\u4fa7 Exclude \u6846\u4e3a\u76f8\u90bb\u6b65\u5dee\u989d\uff0c\u5e95\u90e8\u5206\u53c9\u4e3a %s\u3002",
      ix_lab, .class_span
    ),
    "",
    "### \u9010\u6b65\u4eba\u6570"
  )
  for (i in seq_along(steps_remain)) {
    if (i == 1L) {
      .fig1_lines <- c(.fig1_lines, sprintf("- %s：n=%s", step_labs[i], format(steps_remain[i], big.mark = ",")))
    } else {
      .fig1_lines <- c(
        .fig1_lines,
        sprintf(
          "- %s：n=%s（本步排除 %s 人%s）",
          step_labs[i],
          format(steps_remain[i], big.mark = ","),
          format(steps_excl[i], big.mark = ","),
          if (!is.na(excl_labs[i]) && nzchar(excl_labs[i])) paste0("；", excl_labs[i]) else ""
        )
      )
    }
  }
  .fig1_lines <- c(
    .fig1_lines,
    "",
    "### \u56fe\u4e0a\u6807\u6ce8",
    sprintf("- Class n：%s", .class_n_txt),
    "",
    "## \u5206\u6790\u4e0a\u4e0b\u6587",
    sprintf("暴露：%s（两波累计 + k-means）。结局：新发MASLD。样本量 N=%s（ELSA）。", ix_lab, format(n_all, big.mark = ",")),
    sprintf("数据库：ELSA。Grouping：%s。", .class_span)
  )
  writeLines(.fig1_lines, fig1_md)

  fig2_md <- file.path(fig_dir, "image_information", sprintf("Figure 2. %s change patterns.md", ix_lab))
  dir.create(dirname(fig2_md), recursive = TRUE, showWarnings = FALSE)
  writeLines(c(
    sprintf("# Figure 2. %s change patterns", ix_lab),
    "",
    "## \u56fe\u9762\u8bf4\u660e",
    "三面板合并图：",
    sprintf("- A：肘部法则（WCSS vs k，虚线标 k=%d）", .k_use),
    sprintf("- B：%s Wave 2 vs Wave 4 散点 + 各类凸包着色云", ix_lab),
    sprintf("- C：%d 类 mean\u00b1SE %s 轨迹（Wave 2\u2192Wave 4）", .k_use, ix_lab),
    "",
    "### \u56fe\u4e0a\u6807\u6ce8",
    sprintf("- A：chosen k = %d", .k_use),
    sprintf("- Class n：%s（合计 %s）", .class_n_txt, format(n_all, big.mark = ",")),
    "",
    "## \u5206\u6790\u4e0a\u4e0b\u6587",
    sprintf("暴露：%s 轨迹类别（k-means, k=%d）。结局：MASLD。样本量 N=%s（ELSA）。", ix_lab, .k_use, format(n_all, big.mark = ",")),
    class_disp$footnote,
    "数据库：ELSA。暴露波次 Wave 2 (2004) + Wave 4 (2008)。"
  ), fig2_md)

  .ckm_rcs_p <- function(p, nm) {
    v <- attr(p, nm)
    if (is.null(v) || !is.finite(as.numeric(v)[1L])) return("未收获")
    if (identical(nm, "rcs_ref")) return(sprintf("%.2f", as.numeric(v)[1L]))
    pv <- as.numeric(v)[1L]
    if (pv < 0.001) "<0.001" else sprintf("%.3f", pv)
  }
  .ckm_rcs_p_phrase <- function(lab, p, nm) {
    s <- .ckm_rcs_p(p, nm)
    if (identical(s, "未收获")) return(paste0(lab, " = 未收获"))
    if (grepl("^[<>]", s)) paste(lab, s) else paste0(lab, " = ", s)
  }
  fig3_md <- file.path(
    fig_dir, "image_information",
    sprintf("Figure 3. RCS of cumulative %s and MASLD.md", ix_lab)
  )
  .nl3 <- ckm_stroke_rcs_nonlinear_narrative(list(p3a, p3b, p3c))
  writeLines(c(
    sprintf("# Figure 3. RCS of cumulative %s and MASLD", ix_lab),
    "",
    "## \u56fe\u9762\u8bf4\u660e",
    "三面板限制性立方样条（RCS, 3 knots）+ Model 3：累计暴露与MASLD OR。",
    "- A：Overall",
    "- B：BMI < 30",
    "- C：Age \u2265 60",
    .nl3,
    sprintf("- A Overall：%s；%s；Ref. point = %s",
            .ckm_rcs_p_phrase("P for overall", p3a, "rcs_p_overall"),
            .ckm_rcs_p_phrase("P for non-linearity", p3a, "rcs_p_nonlin"),
            .ckm_rcs_p(p3a, "rcs_ref")),
    sprintf("- B BMI < 30：%s；%s；Ref. point = %s",
            .ckm_rcs_p_phrase("P for overall", p3b, "rcs_p_overall"),
            .ckm_rcs_p_phrase("P for non-linearity", p3b, "rcs_p_nonlin"),
            .ckm_rcs_p(p3b, "rcs_ref")),
    sprintf("- C Age ≥ 60：%s；%s；Ref. point = %s",
            .ckm_rcs_p_phrase("P for overall", p3c, "rcs_p_overall"),
            .ckm_rcs_p_phrase("P for non-linearity", p3c, "rcs_p_nonlin"),
            .ckm_rcs_p(p3c, "rcs_ref")),
    "",
    "## \u5206\u6790\u4e0a\u4e0b\u6587",
    sprintf(
      "暴露：累计 %s。结局：新发MASLD。纳入年龄至少 50 岁（Wave 2）。Model 3 = %s。N=%s。数据库：ELSA。面板 A 为全分析集，B 为 BMI < 30，C 为年龄至少 60 岁。",
      ix_lab, paste(covars, collapse = ", "), format(n_all, big.mark = ",")
    )
  ), fig3_md)

  fig_s1_md <- file.path(
    fig_dir, "image_information",
    sprintf("Figure S1. RCS cumulative %s Cox HR.md", ix_lab)
  )
  .nl_s1 <- ckm_stroke_rcs_nonlinear_narrative(list(pS1a, pS1b, pS1c))
  writeLines(c(
    sprintf("# Figure S1. RCS cumulative %s Cox HR", ix_lab),
    "",
    "## \u56fe\u9762\u8bf4\u660e",
    "面板同 Fig3（Overall | BMI < 30 | Age \u2265 60）；Cox HR；futime = Wave 4\u2192Wave 6 固定 4 年区间（与 Table S1 一致；非访视月随访）。",
    .nl_s1,
    sprintf("- A Overall：%s；%s；Ref. point = %s",
            .ckm_rcs_p_phrase("P for overall", pS1a, "rcs_p_overall"),
            .ckm_rcs_p_phrase("P for non-linearity", pS1a, "rcs_p_nonlin"),
            .ckm_rcs_p(pS1a, "rcs_ref")),
    sprintf("- B BMI < 30：%s；%s；Ref. point = %s",
            .ckm_rcs_p_phrase("P for overall", pS1b, "rcs_p_overall"),
            .ckm_rcs_p_phrase("P for non-linearity", pS1b, "rcs_p_nonlin"),
            .ckm_rcs_p(pS1b, "rcs_ref")),
    sprintf("- C Age ≥ 60：%s；%s；Ref. point = %s",
            .ckm_rcs_p_phrase("P for overall", pS1c, "rcs_p_overall"),
            .ckm_rcs_p_phrase("P for non-linearity", pS1c, "rcs_p_nonlin"),
            .ckm_rcs_p(pS1c, "rcs_ref")),
    "",
    "## \u5206\u6790\u4e0a\u4e0b\u6587",
    sprintf(
      "Model 3 = %s。N=%s（固定 4 年区间分析集，与 Table S1 同口径）。纳入年龄至少 50 岁（Wave 2）。ELSA。面板 A 为全分析集，B 为 BMI < 30，C 为年龄至少 60 岁。",
      paste(covars, collapse = ", "), format(nrow(data_s1), big.mark = ",")
    )
  ), fig_s1_md)

  moved <- .archive_non_pub(tab_dir, fig_dir, sr)
  stale <- .purge_stale_figures(fig_dir, index)
  if (length(stale)) moved <- c(moved, paste0("fig:", stale))
  ckm_stroke_kill_fig2_splits(fig_dir)
  # 二次四目录：清掉残留后保证仅 keep stems
  pub_figure_ensure_formats(
    fig_dir,
    meta = list(study = "ELSA_cum_kmeans_MASLD", index = index),
    config = config_stub, purge = FALSE
  )

  # ---- code bundle：写到同级 workspace，不进交付根白名单 ----
  message("  code/ (archive side) ...")
  .code_arch <- file.path(
    dirname(sr),
    paste0(basename(sr), "_delivery_workspace"),
    paste0("code_", format(Sys.time(), "%Y%m%d_%H%M%S"))
  )
  if (dir.exists(pp$unit_code)) {
    dir.create(.code_arch, recursive = TRUE, showWarnings = FALSE)
    .copy_dir_contents(pp$unit_code, .code_arch)
  } else {
    warning("unit code missing for ", index, ": ", pp$unit_code)
  }

  # 交付面：Methods md + 软件版本 txt + 白名单修剪（Figures/Tables/Methods/软件/中期）
  message("  finalize delivery whitelist...")
  .fin <- ckm_stroke_finalize_summary_delivery(
    summary_root = sr,
    index_lab = ix_lab,
    n_analytic = n_all,
    model2_covars = locked_m2,
    model3_covars = locked_m3,
    ref_class_note = cmap$ref_reason,
    unit_delta = .ud,
    min_age = 50L,
    database = "ELSA",
    outcome_lab = "incident MASLD",
    k_clusters = .k_use,
    k_note = if (toupper(as.character(index)[1L]) %in% c("EPWV", "BRI") &&
                 identical(as.integer(.k_use), 3L)) {
      sprintf("k was pre-specified as 3 for %s.", ix_lab)
    } else {
      sprintf("k = %d (elbow with visual cap of 4, or index-specific pre-specification).", as.integer(.k_use))
    },
    covariate_scheme = if (!is.null(models$force_adjust_index)) "prespecified" else "uv_vif",
    covariate_note = NULL,
    elsa_wave_scheme = "masld",
    forest_s2_rows = s2_rows,
    forest_s3_rows = s3_rows,
    software_extra = c(
      class_disp$footnote,
      sprintf("Reference class: %s (%s).", cmap$ref_class, cmap$ref_reason),
      sprintf("Locked Model2=%s; Model3=%s.", paste(locked_m2, collapse = "+"), paste(locked_m3, collapse = "+")),
      "Figure 3 / S1 panels: Overall | BMI < 30 | Age >= 60 (RCS, 3 knots).",
      "Exposure waves Wave 2 + Wave 4; incident MASLD at Wave 6.",
      sprintf("Junk archived before prune: %s",
              if (length(moved)) paste(moved, collapse = ", ") else "(none)")
    ),
    prune = TRUE
  )

  # 引擎级中期（客户 vivili；不写日期）→ 再 prune 白名单
  message("  midterm PDF...")
  .formula_lines <- {
    .known <- c(
      HbA1c_HDL_C = "HbA1c / HDL",
      CRI_II = "LDL / HDL",
      CHG = "ln[TC × Glucose / (2 × HDL)]",
      LCI = "((TC/38.67)×(TG/88.57)×(LDL/38.67))/(HDL/38.67)",
      TCBI = "TG × TC × Weight / 1000",
      HGI = "HbA1c − (0.01×Glucose + 5.04)",
      sdLDL_C = "LDL − lbLDL；lbLDL = 1.43×LDL − 0.14×ln(TG)×LDL − 8.99",
      METS_VF = "4.466 + 0.011×[ln(METSIR)]³ + 3.239×[ln(WC/Height)]³ + 0.319×Gender + 0.594×ln(Age)",
      ePWV = "Greve CVD-risk ePWV (Age, MBP)",
      ABSI = "WC / (BMI^(2/3) × Height^(1/2))",
      BRI = "364.2 − 365.5 × √(1 − ((WC/(2π))/(0.5×Height))²)",
      WWI = "WC / √Weight",
      Conicity = "WC(m) / (0.109 × √(Weight/Height(m)))",
      Ponderal = "Weight / Height(m)³",
      RFM = "相对脂肪量（性别特异腰围身高公式）",
      MCMI = "课题复合代谢指标（见 Methods）",
      TyG_WWI = "TyG × WWI",
      TyG_ABSI = "TyG × ABSI"
    )
    # 原子 named vector 对缺失名用 [[ 会 subscript out of bounds；须先 %in% names
    expr <- if (as.character(index)[1L] %in% names(.known)) unname(.known[[as.character(index)[1L]]]) else NA_character_
    out <- character(0)
    if (!is.na(expr) && nzchar(expr)) out <- c(out, sprintf("%s = %s", ix_lab, expr))
    c(out, sprintf("累计 %s = ((%s Wave 2 + %s Wave 4)/2) × 4", ix_lab, ix_lab, ix_lab))
  }
  .mid_client <- "vivili"
  if (file.exists(.cfg_path)) {
    .cfg_env2 <- new.env(parent = globalenv())
    tryCatch(sys.source(.cfg_path, envir = .cfg_env2), error = function(e) NULL)
    if (exists("config", envir = .cfg_env2, inherits = FALSE)) {
      .ck2 <- get("config", envir = .cfg_env2, inherits = FALSE)
      if (!is.null(.ck2$cum_egdr_kmeans$midterm_client)) {
        .mid_client <- as.character(.ck2$cum_egdr_kmeans$midterm_client)[1L]
      }
    }
  }
  .mid_pdf <- tryCatch(
    ckm_stroke_write_midterm_report(
      summary_root = sr,
      index_lab = ix_lab,
      client = .mid_client,
      no_date = TRUE,
      formula_lines = .formula_lines,
      model2_covars = locked_m2,
      model3_covars = locked_m3,
      n_analytic = n_all,
      outcome_lab = "新发MASLD",
      database = "ELSA"
    ),
    error = function(e) {
      warning("midterm failed: ", conditionMessage(e))
      NULL
    }
  )

  # P0-5：分析脚本进交付 Data/（引擎 helper；禁止课题手写 copy）
  message("  Data/analysis_scripts ...")
  .flow_src <- NULL
  if (exists(".flow_df", inherits = FALSE) && is.data.frame(.flow_df)) {
    .flow_tmp <- file.path(.internal, "Flowchart_attrition.csv")
    dir.create(.internal, recursive = TRUE, showWarnings = FALSE)
    utils::write.csv(.flow_df, .flow_tmp, row.names = FALSE)
    .flow_src <- .flow_tmp
  } else if (file.exists(file.path(.internal, "Flowchart_attrition.csv"))) {
    .flow_src <- file.path(.internal, "Flowchart_attrition.csv")
  }
  ckm_stroke_package_delivery_analysis_scripts(
    summary_root = sr,
    script_paths = c(
      file.path(root, "run/cum_egdr_kmeans_ckm/prepare_elsa_masld_cum_kmeans_wide.R"),
      file.path(root, "run/cum_egdr_kmeans_ckm/rebuild_publication_elsa_masld.R"),
      file.path(root, "Blocks/76_cum_egdr_kmeans_ckm_full/00block_ckm_attrition_flowchart.R"),
      file.path(root, "R/cum_egdr_kmeans_pub.R"),
      file.path(root, "R/literature_ckm_cum_egdr.R")
    ),
    flowchart_csv = .flow_src,
    readme_lines = c(
      "# ELSA MASLD cum\u00d7k-means analysis scripts",
      "",
      "Delivery copies. Source of truth: `Blocks/76` + `R/` + thin `run/`.",
      "",
      "| File | Role |",
      "|---|---|",
      "| `prepare_elsa_masld_cum_kmeans_wide.R` | Wave 2/4/6 assemble + attrition pool（数据准备，非 Block） |",
      "| `rebuild_publication_elsa_masld.R` | 发表重导薄入口 |",
      "| `00block_ckm_attrition_flowchart.R` | Fig1 纳排 Block（`attrition_scheme=elsa_masld`） |",
      "| `cum_egdr_kmeans_pub.R` | Fig1/RCS/forest/Methods helpers |",
      "| `literature_ckm_cum_egdr.R` | Harmonize / model sets |",
      "",
      "Fig1：`elsa_masld_attrition_pool.csv` + Wave 2004 CSV（n=9,432）；禁硬编码 11,050（Wave 2008）。",
      "Age 门控 = Wave 2；Table 1 Age = Wave 4；Cox/Fig S1 futime = 4y Wave4\u2013Wave6。"
    )
  )
  # midterm 后再 prune 一次，避免中期旁路文件进根；保留 Data/
  if (exists("pub_prune_delivery_root", mode = "function")) {
    try(pub_prune_delivery_root(sr), silent = TRUE)
  } else if (exists("ckm_stroke_finalize_summary_delivery", mode = "function")) {
    try(
      ckm_stroke_finalize_summary_delivery(
        summary_root = sr,
        index_lab = ix_lab,
        n_analytic = n_all,
        model2_covars = locked_m2,
        model3_covars = locked_m3,
        min_age = 50L,
        database = "ELSA",
        outcome_lab = "incident MASLD",
        k_clusters = .k_use,
        elsa_wave_scheme = "masld",
        prune = TRUE
      ),
      silent = TRUE
    )
  }

  message(
    "  DONE ", index,
    " | Tables: ", paste(list.files(tab_dir, pattern = "\\.xlsx$"), collapse = " | "),
    " | methods=", file.exists(.fin$methods),
    " | software=", file.exists(.fin$software),
    " | midterm=", if (!is.null(.mid_pdf) && file.exists(.mid_pdf)) basename(.mid_pdf) else "NO",
    " | pruned=", length(.fin$moved %||% character(0))
  )
  invisible(TRUE)
}

# ---- main ----
message("engine: ", root)
message("project: ", .proj)
message("indices: ", paste(.indices, collapse = ", "))

if ("--dry-run" %in% args) {
  for (ix in .indices) {
    pp <- .paths_for(ix)
    message(ix, " checkpoint=", file.exists(pp$checkpoint),
            " elbow=", file.exists(pp$elbow_csv),
            " unit_code=", dir.exists(pp$unit_code),
            " summary=", pp$summary)
  }
  quit(save = "no", status = 0)
}

suppressPackageStartupMessages({
  library(ggplot2)
  library(gridExtra)
  library(survival)
  library(rms)
  library(grid)
  library(forestploter)
})

.ok <- character(0)
.fail <- character(0)
for (ix in .indices) {
  pp <- .paths_for(ix)
  tryCatch({
    .rebuild_one(pp)
    .ok <- c(.ok, ix)
  }, error = function(e) {
    message("FAIL ", ix, ": ", conditionMessage(e))
    .fail <<- c(.fail, ix)
  })
}

message("==== summary ====")
message("OK: ", paste(.ok, collapse = ", "))
if (length(.fail)) {
  message("FAIL: ", paste(.fail, collapse = ", "))
  quit(save = "no", status = 1L)
}
# 结构 QC 骨架（禁下划线 / Times / 四目录）；Agent 仍须接 Nature Layer D + 中期
if (!identical(Sys.getenv("MEDICAL_BLOCKS_AUTO_PUB_QC", "1"), "0")) {
  qc_script <- file.path(root, "run/pub/run_pub_qc_after_project.R")
  if (file.exists(qc_script)) {
    message("==== auto pub QC (structure) ====")
    tryCatch({
      if (!exists("pub_qc_run_after_project", mode = "function")) {
        source(file.path(root, "R/pub_qc_after_finalize.R"), local = FALSE)
      }
      pub_qc_run_after_project(.proj)
      message("pub QC skeleton written under reports/")
    }, error = function(e) {
      warning("auto pub QC failed (non-fatal): ", conditionMessage(e))
    })
  }
}
message("ALL DONE")
message("Next (engine policy): Nature Layer D (statistics + figure) → clear P0 → midterm PDF → prune summary_results whitelist.")
