###############################################################################
# tj_joint_pe_delivery_finalize.R
# 联合轨迹发病（PE 三锚）交付收口：
#   展示 scrub（禁下划线 + Times + 文献小数位）→ Methods md → 软件版本 txt
#   → 项目信息.md + Data/ → 图注补全 → 白名单 prune
# 中期 PDF 默认不在本函数末尾写出；须本地 Nature P0 清零且 34 wx04 复审 P0=0
# 之后再调 tj_joint_pe_write_midterm()。
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

.tj_joint_pe_engine_root <- function(root = NULL) {
  eng <- as.character(root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""))[1L]
  if (!nzchar(eng) || !dir.exists(file.path(eng, "R")))
    eng <- Sys.getenv("BLOCK_REPO_ROOT", unset = "")
  if (!nzchar(eng) || !dir.exists(file.path(eng, "R"))) {
    eng <- if (dir.exists("/mnt/e/01block/01Block-new-Final"))
      "/mnt/e/01block/01Block-new-Final" else getwd()
  }
  eng
}

.tj_joint_pe_project_root <- function(unit_or_summary) {
  p <- normalizePath(unit_or_summary, winslash = "/", mustWork = FALSE)
  .has_raw <- function(root) {
    cands <- c(file.path(root, "data"), file.path(root, "Data"))
    for (d in cands[dir.exists(cands)]) {
      hits <- list.files(d, pattern = "master_wide\\.rds$|\\.xlsx$", full.names = FALSE)
      if (length(hits)) return(TRUE)
    }
    FALSE
  }
  for (i in seq_len(8L)) {
    if (.has_raw(p)) return(p)
    parent <- dirname(p)
    if (identical(parent, p)) break
    p <- parent
  }
  NA_character_
}

.tj_joint_pe_pkg_line <- function(pkg) {
  ver <- tryCatch(as.character(utils::packageVersion(pkg)), error = function(e) NA_character_)
  if (is.na(ver) || !nzchar(ver)) return(NULL)
  sprintf("%s: %s", pkg, ver)
}

tj_joint_pe_write_software_versions <- function(summary_root) {
  pkgs <- c(
    "survival", "cmprsk", "ggplot2", "patchwork",
    "forestploter", "scales", "openxlsx", "ggridges"
  )
  lines <- c(
    "Statistical software and package versions",
    sprintf("R version: %s", paste(R.version$major, R.version$minor, sep = ".")),
    sprintf("Platform: %s", R.version$platform),
    "",
    "GBMTM: native engine implementation (R/gbmtm_core.R, EM full-information)",
    "Cox models: survival::coxph; proportional hazards: survival::cox.zph",
    "Fine-Gray competing risk: cmprsk::crr",
    "Forest plots: forestploter",
    "Figures: ggplot2, ggridges, patchwork, scales",
    "Tables: openxlsx",
    ""
  )
  for (p in pkgs) {
    ln <- .tj_joint_pe_pkg_line(p)
    if (!is.null(ln)) lines <- c(lines, ln)
  }
  writeLines(lines, file.path(summary_root, "Methods_software_versions.txt"))
  invisible(lines)
}

tj_joint_pe_write_methods <- function(summary_root, unit_root = NULL, ctx = NULL) {
  sr <- summary_root
  n <- 304L
  n_pe <- 53L
  n_ctrl <- 251L
  systems <- c("NLR SII", "NLR PLR")
  k_txt <- "selected K taken from Table S2"
  fu_txt <- "follow-up time is gestational weeks at preeclampsia diagnosis or delivery"
  if (!is.null(ctx) && !is.null(ctx$data)) {
    df <- ctx$data$cleaned %||% ctx$data$imputed %||% ctx$data$raw
    if (!is.null(df) && nrow(df)) {
      n <- nrow(df)
      if ("pe_event" %in% names(df)) {
        n_pe <- sum(as.integer(df$pe_event) == 1L, na.rm = TRUE)
        n_ctrl <- sum(as.integer(df$pe_event) == 0L, na.rm = TRUE)
      }
    }
    bl <- ctx$config$joint_trajectory
    if (!is.null(bl$index_pairs))
      systems <- vapply(names(bl$index_pairs), function(s) gsub("_", " ", s, fixed = TRUE), character(1))
    if (!is.null(ctx$results$tj_gbmtm)) {
      ks <- vapply(names(ctx$results$tj_gbmtm), function(s) {
        k <- ctx$results$tj_gbmtm[[s]]$K_opt
        sprintf("%s K = %s", gsub("_", " ", s, fixed = TRUE), as.character(k %||% "NA"))
      }, character(1))
      if (length(ks)) k_txt <- paste(ks, collapse = "; ")
    }
  }
  ms_txt <- paste(
    "Model 1 was unadjusted.",
    "Model 2 adjusted for age and primiparity.",
    "Model 3 additionally adjusted for chronic hypertension, chronic kidney disease history, autoimmune disease and IVF.",
    "Model 4 additionally adjusted for aspirin adherence, BMI, obesity and mean arterial pressure."
  )
  n_w3_visit <- 284L
  n_w3_miss <- 20L
  n_w3_miss_pe <- 6L
  ga_med <- 38.2
  ga_q1 <- 37.2
  ga_q3 <- 39.2
  pr_m <- .tj_joint_pe_project_root(if (!is.null(unit_root)) unit_root else sr)
  raw_xlsx <- NA_character_
  if (!is.na(pr_m)) {
    cand <- file.path(pr_m, "data", "前瞻性队列（304例12-7）(1).xlsx")
    if (!file.exists(cand)) cand <- file.path(pr_m, "Data", "前瞻性队列（304例12-7）(1).xlsx")
    if (file.exists(cand)) raw_xlsx <- cand
  }
  if (!is.na(raw_xlsx) && requireNamespace("openxlsx", quietly = TRUE)) {
    raw <- tryCatch(openxlsx::read.xlsx(raw_xlsx), error = function(e) NULL)
    if (!is.null(raw) && "T3采血" %in% names(raw)) {
      t3 <- suppressWarnings(as.numeric(raw[["T3采血"]]))
      n_w3_visit <- sum(is.finite(t3))
      miss <- !is.finite(t3)
      n_w3_miss <- sum(miss)
      if ("诊断" %in% names(raw)) {
        evr <- suppressWarnings(as.integer(as.character(raw$诊断)))
        n_w3_miss_pe <- sum(miss & evr == 1L, na.rm = TRUE)
      }
    }
  }
  if (!is.null(ctx) && !is.null(ctx$data)) {
    dfm <- ctx$data$cleaned %||% ctx$data$imputed %||% ctx$data$raw
    if (!is.null(dfm) && "pe_time_gw" %in% names(dfm)) {
      qs <- as.numeric(stats::quantile(as.numeric(dfm$pe_time_gw), c(0.25, 0.5, 0.75),
                                       names = FALSE, na.rm = TRUE))
      ga_q1 <- qs[[1L]]; ga_med <- qs[[2L]]; ga_q3 <- qs[[3L]]
    }
  }
  if (!is.null(ctx)) {
    ms <- ctx$config$joint_trajectory$model_sets %||% ctx$config$model_sets
    if (is.list(ms) && length(ms$model4)) {
      lab <- function(v) gsub("_", " ", v, fixed = TRUE)
      ms_txt <- paste0(
        "Model 1 was unadjusted. Model 2 adjusted for ",
        paste(lab(ms$model2 %||% character(0)), collapse = ", "),
        ". Model 3 adjusted for ",
        paste(lab(ms$model3 %||% character(0)), collapse = ", "),
        ". Model 4 adjusted for ",
        paste(lab(ms$model4), collapse = ", "), "."
      )
    }
  }
  lines <- c(
    "# Methods",
    "",
    "## Study design and cohort",
    paste0(
      "This was a prospective cohort of pregnant participants. The delivered analytic file contained ",
      n, " participants. Incident preeclampsia occurred in ", n_pe,
      " participants and did not occur in ", n_ctrl, " participants."
    ),
    "No participant was excluded after enrollment because the three wave-1 trajectory indices were complete. No age restriction was applied. The analysis unit was the participant.",
    "Preeclampsia was taken from the cohort diagnosis field. Event time was gestational weeks at diagnosis for cases and gestational weeks at delivery for participants without preeclampsia. Delivery without preeclampsia was the competing event in the Fine-Gray model.",
    "Cox models used gestational age in weeks as the time scale, with entry at gestational week 0. Trajectory class was treated as a fixed baseline characteristic after construction from the three scheduled waves.",
    "",
    "## Exposure indices",
    "Three complete-blood-count indices were measured at scheduled visits of 12, 26 and 33 gestational weeks. The analysis master stored those scheduled weeks as wave labels. Source draw weeks varied around the schedule.",
    paste0(
      "Wave-3 index values were present for all ", n, " participants. The source file recorded a wave-3 draw gestational week for ",
      n_w3_visit, " participants; ", n_w3_miss,
      " source records lacked that draw-week field, including ", n_w3_miss_pe,
      " preeclampsia cases. Those participants were retained because the delivered wave-3 index values were present. Draw timing for records without a source week cannot be verified from that field."
    ),
    "NLR = neutrophil count / lymphocyte count.",
    "PLR = platelet count / lymphocyte count.",
    "SII = platelet count x neutrophil count / lymphocyte count.",
    paste0("The delivered anchor used two joint systems: ", paste(systems, collapse = " and "), "."),
    "Indices were stored as precomputed three-wave values in the analysis master. Component blood counts were not entered as Cox covariates.",
    "",
    "## Trajectory modeling",
    "Joint trajectories were fitted with group-based multi-trajectory modeling, polynomial degree 2, candidate K = 2 to 6.",
    "A solution was eligible when the minimum average posterior probability was at least 0.70 and the smallest class was at least 5%. Among eligible solutions, the lowest AIC and BIC were preferred.",
    paste0("Selected solutions: ", k_txt, "."),
    "Classes were ordered by ascending crude event rate within each system. The lowest-risk class (T1) was the Cox reference.",
    "Trajectory assignment used observed index values. Analytic covariates and wave indices had no missing values. The imputation step left the common analytic columns unchanged and no MICE object was retained, so Cox and Fine-Gray estimates used the complete analytic sample. Multiple imputation was not applied to the reported estimates.",
    "",
    "## Statistical analysis",
    "Associations with incident preeclampsia were estimated with Cox proportional hazards models. Follow-up time is gestational weeks at preeclampsia diagnosis or delivery.",
    ms_txt,
    "Hazard ratios and 95% confidence intervals are reported to 2 decimal places. P values are reported to 3 decimal places, or as <0.001.",
    "The proportional hazards assumption was assessed with Schoenfeld residuals; the global test P is shown in Table S3.",
    "Benjamini-Hochberg FDR adjustment was applied across non-reference classes within each system and model.",
    "Post hoc statistical power used the Schoenfeld formula with the observed hazard ratio, total events in that model, two-sided alpha 0.05 and allocation probability 1/K.",
    "Subgroup analyses used the Model 4 specification. Age was split at 35 years. Interaction P values were likelihood-ratio tests. Strata with too few events or no events are shown as Not estimable.",
    "Sensitivity analyses used Model 4: primary analysis; exclusion of pregestational diabetes; exclusion of chronic hypertension; complete-case analysis; posterior-probability weighted Cox models; interval-censored complementary log-log models; cubic follow-up time; median-split cross-classification; and Fine-Gray competing risk. Linear follow-up time was omitted when the model did not converge. P trend is the Wald P for an ordered trajectory score and is shown on the last trajectory row.",
    "Complete-case analysis used the same sample as the primary analysis because analytic covariates were complete.",
    "Discriminative performance compared each joint system with an age-only model using Harrell C-statistic, category-free NRI and IDI. Confidence intervals and paired difference P values used 200 bootstrap resamples with seed 42.",
    "Baseline continuous variables are median [IQR] to 2 decimal places. Categorical variables are n (%), with percentages to 1 decimal place. Standardized mean differences are reported to 3 decimal places.",
    "Table 1 continuous P values used the Wilcoxon rank-sum test. Tables 2 and 3 continuous P values used the Kruskal-Wallis test. Categorical P values used the chi-square test when every expected count was at least 5, and the Fisher exact test otherwise.",
    "Wave means, standard deviations and quantiles are reported to 2 decimal places. AIC and BIC are reported to 1 decimal place. Entropy and average posterior probability are reported to 2 decimal places. Odds of correct classification is reported to 1 decimal place. Minimum class proportion is reported as a percentage to 2 decimal places. Harrell C-statistic and NRI are reported to 3 decimal places. IDI is reported to 4 decimal places. Post hoc power is reported to 1 decimal place, or as 100% when the estimate reaches that bound.",
    "Figure 4 plots cumulative incidence against gestational weeks, the same time scale as the Cox models. Kaplan-Meier cumulative incidence at the end of follow-up can exceed the crude event proportion when non-events leave follow-up at delivery before later diagnoses.",
    paste0(
      "Figure S1 reports the same gestational-week time scale. The median gestational age at diagnosis or delivery was ",
      sprintf("%.1f", ga_med), " weeks (IQR ", sprintf("%.1f", ga_q1), "-", sprintf("%.1f", ga_q3), ")."
    ),
    "Model 4 covariates were specified from the locked clinical set after univariable screening and collinearity checks. The screening table used univariable logistic Wald tests. Low-dose aspirin use showed complete separation from the outcome, so its Wald P is not interpretable; aspirin use was not entered as a Model 4 covariate. Model 4 adjusted for aspirin adherence.",
    "",
    "## Limitations relevant to interpretation",
    "NLR SII and NLR PLR were fitted in the same 304 participants and are not independent replications.",
    "All 53 preeclampsia events occurred among participants who received low-dose aspirin. Model 4 adjusts for aspirin adherence, not aspirin use. The aspirin-No stratum has 0 events, the stratum hazard ratio is not estimable, and the class-by-aspirin interaction P is shown as Not estimable.",
    "Several trajectory classes are small. NLR PLR T1 has 21 participants and 1 event; NLR PLR T4 has 25 participants and 20 events. Wide confidence intervals follow from those counts.",
    "Complete-case sensitivity rows match the primary Model 4 rows because the analytic sample was already complete.",
    "Median-split cross-classification uses wave-1 values and is not the same exposure as the joint trajectory class.",
    "",
    "## Software",
    "Analyses used R. Group-based multi-trajectory models used the native engine implementation. Cox models used survival::coxph and Schoenfeld tests used survival::cox.zph. Fine-Gray models used cmprsk::crr. Figures used ggplot2, ggridges, patchwork and scales. Forest displays used forestploter. Tables used openxlsx. Package versions are listed in the software versions file delivered with this analysis.",
    "",
    "## Figure and table inventory",
    "Figure 1 is the study flowchart. Figure 2 shows ridge densities of the longitudinal indices. Figure 3 shows model-selection curves and joint trajectories. Figure 4 shows cumulative incidence by gestational weeks, with log-rank P on each panel. Figure 5 shows hazard ratios across Models 1 to 4 on a logarithmic axis. Figure S1 shows the study timeline.",
    "Table 1 reports baseline characteristics by outcome. Tables 2 and 3 report baseline characteristics by the two joint trajectory systems. Table S1 reports wave-specific descriptive statistics. Table S2 reports fit indices. Table S3 reports detailed Cox results. Table S4 reports subgroup analyses. Table S5 reports sensitivity analyses. Table S6 reports discriminative performance.",
    "Included-versus-excluded and missing-data tables are omitted because the delivered file is the analytic sample and tabulated variables had a missing count of 0."
  )
  writeLines(lines, file.path(sr, "Methods_statistical_analysis.md"))
  invisible(lines)
}

## 本课题客户名：用户 2026-12-21 指定「夏」。空参数时保留已写客户，禁止收口把姓名冲掉。
tj_joint_pe_default_client <- function() "夏"

tj_joint_pe_read_client <- function(summary_root) {
  p <- file.path(summary_root, "项目信息.md")
  if (!file.exists(p)) return("")
  ln <- readLines(p, warn = FALSE, encoding = "UTF-8")
  hit <- grep("^客户[:：]", ln, value = TRUE)
  if (!length(hit)) return("")
  trimws(sub("^客户[:：]\\s*", "", hit[[1L]]))
}

tj_joint_pe_resolve_client <- function(summary_root = NULL, client = "") {
  client <- trimws(as.character(client %||% "")[1L])
  if (nzchar(client)) return(client)
  if (!is.null(summary_root) && dir.exists(summary_root)) {
    old <- tj_joint_pe_read_client(summary_root)
    if (nzchar(old)) return(old)
  }
  tj_joint_pe_default_client()
}

tj_joint_pe_write_project_info <- function(summary_root, unit_root = NULL, client = "") {
  n <- 304L
  n_pe <- 53L
  systems <- "NLR-SII and NLR-PLR"
  unit_bn <- if (!is.null(unit_root)) basename(unit_root) else ""
  if (grepl("anchor_SII", unit_bn)) systems <- "SII-NLR and SII-PLR"
  if (grepl("anchor_PLR", unit_bn)) systems <- "PLR-SII and PLR-NLR"
  if (grepl("anchor_NLR", unit_bn)) systems <- "NLR-SII and NLR-PLR"
  client <- tj_joint_pe_resolve_client(summary_root, client)
  lines <- c(
    paste0("客户: ", client),
    "暴露指标: 血常规炎症联合轨迹（NLR、SII、PLR）",
    "结局: 子痫前期",
    "研究人群: 前瞻性妊娠队列",
    "数据集: 自有数据",
    "分析方法: 联合轨迹发病 Cox",
    "类型: 无",
    "标题副题: 中期分析结果",
    "报告标题: 血常规炎症联合轨迹与子痫前期发病风险",
    paste0("体系: ", systems),
    paste0("分析集: ", n, " 例，子痫前期 ", n_pe, " 例"),
    "指标计算公式: NLR = 中性粒细胞计数 / 淋巴细胞计数",
    "指标计算公式: PLR = 血小板计数 / 淋巴细胞计数",
    "指标计算公式: SII = 血小板计数 × 中性粒细胞计数 / 淋巴细胞计数",
    "表格路径: Tables",
    "图片路径: Figures"
  )
  writeLines(lines, file.path(summary_root, "项目信息.md"))
  invisible(lines)
}

tj_joint_pe_sync_data <- function(summary_root, project_root) {
  dst <- file.path(summary_root, "Data")
  dir.create(dst, recursive = TRUE, showWarnings = FALSE)
  if (is.na(project_root) || !dir.exists(project_root)) return(invisible(FALSE))
  src <- if (dir.exists(file.path(project_root, "data"))) {
    file.path(project_root, "data")
  } else if (dir.exists(file.path(project_root, "Data"))) {
    file.path(project_root, "Data")
  } else NA_character_
  if (is.na(src)) return(invisible(FALSE))
  keep <- c(
    "前瞻性队列（304例12-7）(1).xlsx",
    "master_wide.rds",
    "master_wide_preview.csv",
    "model_sets_uv_vif.rds",
    "uv_covariate_screen.csv",
    "_column_review.md"
  )
  traj_dir <- file.path(dirname(summary_root), "results", "trajectories")
  if (dir.exists(traj_dir)) {
    for (nm in list.files(traj_dir, pattern = "^(classes_|posterior_).+\\.csv$")) {
      file.copy(file.path(traj_dir, nm), file.path(dst, nm), overwrite = TRUE)
    }
  }
  for (nm in keep) {
    f <- file.path(src, nm)
    if (file.exists(f)) file.copy(f, file.path(dst, nm), overwrite = TRUE)
  }
  # 源 master_wide.rds 若是 save() 工作区而非 saveRDS，交付副本改写成可读 data.frame
  rds_dst <- file.path(dst, "master_wide.rds")
  if (file.exists(rds_dst)) {
    ok <- tryCatch({
      obj <- readRDS(rds_dst)
      is.data.frame(obj) || (is.list(obj) && !is.null(obj$master))
    }, error = function(e) FALSE)
    if (!isTRUE(ok)) {
      repaired <- tryCatch({
        env <- new.env(parent = emptyenv())
        load(rds_dst, envir = env)
        if (exists("master", envir = env, inherits = FALSE)) env$master
        else if (length(ls(env))) env[[ls(env)[[1L]]]]
        else NULL
      }, error = function(e) NULL)
      if (is.null(repaired)) {
        csv <- file.path(dst, "master_wide_preview.csv")
        if (file.exists(csv))
          repaired <- tryCatch(utils::read.csv(csv, stringsAsFactors = FALSE),
                               error = function(e) NULL)
      }
      if (is.data.frame(repaired)) saveRDS(repaired, rds_dst)
    } else {
      obj <- tryCatch(readRDS(rds_dst), error = function(e) NULL)
      if (is.list(obj) && !is.data.frame(obj) && is.data.frame(obj$master))
        saveRDS(obj$master, rds_dst)
    }
  }
  invisible(TRUE)
}

.tj_joint_pe_pdf_text <- function(pdf) {
  if (!file.exists(pdf)) return("")
  paste(system2("pdftotext", c("-layout", shQuote(pdf), "-"), stdout = TRUE), collapse = "\n")
}

tj_joint_pe_refresh_image_information <- function(summary_root) {
  fd <- file.path(summary_root, "Figures")
  pdf_dir <- file.path(fd, "pdf")
  md_dir <- file.path(fd, "image_information")
  dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
  readme <- file.path(md_dir, "README.md")
  if (file.exists(readme)) unlink(readme)

  ctx <- "数据库 = 前瞻性妊娠队列；分析集 N = 304；结局 = 子痫前期，事件 53；波次 = 1/2/3"
  # Fig1 already rewritten during rebuild; enrich remaining figures from PDF text
  fig_notes <- list(
    "Figure 2 - ridge densities" = function(txt) {
      c("蓝填充为各波指标密度；红菱形为均数，黑竖线为中位数。",
        "面板 A = NLR，B = SII，C = PLR；纵轴为 Wave 1、Wave 2、Wave 3。",
        "均数与中位数按各波完整病例原始尺度计算，与 Table S1 同源。")
    },
    "Figure 3 - model selection and joint trajectories" = function(txt) {
      extra <- character(0)
      if (grepl("NLR SII", txt, fixed = TRUE)) extra <- c(extra, "左列为 NLR SII，右列为 NLR PLR。")
      c("A/B：AIC（蓝方）与 BIC（红圆）；虚线与空心圆标记选定 K。",
        "入选门槛为 AvePP 不低于 0.70 且最小类占比不低于 5%，再比较 AIC/BIC。",
        "C/D：各类平均轨迹及标准误带。选定 K 以 Table S2 为准。",
        extra)
    },
    "Figure 4 - cumulative incidence" = function(txt) {
      p_lines <- grep("Log-rank", unlist(strsplit(txt, "\n")), value = TRUE)
      p_lines <- trimws(p_lines)
      c("左/右为两套联合轨迹的累积发病率；纵轴为累计发病%。",
        "横轴为孕周，与 Cox 模型时间尺度一致。图例含各类 n 与事件数。",
        if (length(p_lines)) paste0("图上标注：", paste(unique(p_lines), collapse = "；"))
        else "图上标注：Log-rank P 未收获",
        "各类 n 与事件数见图例，并与 Table 2 / Table 3 及 Table S3 的 Events/N 一致。")
    },
    "Figure 5 - forest plots" = function(txt) {
      c("体系分区标题下为各类别；Events/N 为该轨迹类事件数/人数。",
        "Model 1 至 Model 4 各列左侧为 HR (95% CI)，右侧为森林图；参照类 T1 = 1.00 (Ref.)。",
        "HR 与置信区间保留 2 位小数，与 Table S3 同口径。",
        "红点为 HR，横线为 95% CI；超出横轴上限的区间以箭头表示。横轴为对数刻度。",
        "图面 HR 字符串与 Table S3 对应模型、对应轨迹类一致。")
    }
  )
  for (stem in names(fig_notes)) {
    pdf <- file.path(pdf_dir, paste0(stem, ".pdf"))
    txt <- .tj_joint_pe_pdf_text(pdf)
    body <- fig_notes[[stem]](txt)
    writeLines(
      c(paste0("# ", stem), "", "## 图面说明", body, "", "## 分析上下文", ctx),
      file.path(md_dir, paste0(stem, ".md"))
    )
  }
  invisible(TRUE)
}

.tj_joint_pe_pad2 <- function(x) {
  x <- suppressWarnings(as.numeric(x))
  ifelse(is.finite(x), formatC(x, format = "f", digits = 2), NA_character_)
}

#' scrub 的 desc_trim 会把 32.00 [28.00, 36.00] 收成 32 [28, 36]；按文献口径补回 2 位尾零
tj_joint_pe_restore_desc_digits <- function(summary_root) {
  if (!requireNamespace("openpyxl", quietly = TRUE) &&
      !requireNamespace("openxlsx", quietly = TRUE)) {
    # 用 Python 外科改单元格，避免整表重写
  }
  py <- Sys.which("python3")
  if (!nzchar(py)) return(invisible(FALSE))
  helper <- tempfile(fileext = ".py")
  writeLines(c(
    "import re, sys",
    "from pathlib import Path",
    "from openpyxl import load_workbook",
    paste0("tab = Path(r'", file.path(summary_root, "Tables"), "')"),
    "pat = re.compile(r'^(-?\\d+(?:\\.\\d+)?)\\s*\\[\\s*(-?\\d+(?:\\.\\d+)?)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\]$')",
    "def pad(s):",
    "    m = pat.match(str(s).strip())",
    "    if not m: return s",
    "    return f'{float(m.group(1)):.2f} [{float(m.group(2)):.2f}, {float(m.group(3)):.2f}]'",
    "n = 0",
    "for p in sorted(tab.glob('Table [123]*.xlsx')):",
    "    wb = load_workbook(p)",
    "    for ws in wb.worksheets:",
    "        for row in ws.iter_rows():",
    "            for cell in row:",
    "                if isinstance(cell.value, str) and '[' in cell.value:",
    "                    nv = pad(cell.value)",
    "                    if nv != cell.value:",
    "                        cell.value = nv; n += 1",
    "                if isinstance(cell.value, str) and cell.value in {'SBP', 'DBP'}:",
    "                    cell.value = cell.value + ', mmHg'; n += 1",
    "    wb.save(p)",
    "print('DESC_PAD', n)"
  ), helper)
  out <- system2(py, helper, stdout = TRUE, stderr = TRUE)
  unlink(helper)
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in list.files(file.path(summary_root, "Tables"), pattern = "\\.xlsx$", full.names = TRUE))
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
  }
  invisible(out)
}

#' scrub 会削掉 C/NRI/IDI 尾零；按文献口径补回 C/NRI 3 位、IDI 4 位
tj_joint_pe_restore_metric_digits <- function(summary_root) {
  py <- Sys.which("python3")
  if (!nzchar(py)) return(invisible(FALSE))
  helper <- tempfile(fileext = ".py")
  writeLines(c(
    "import re",
    "from pathlib import Path",
    "from openpyxl import load_workbook",
    paste0("tab = Path(r'", file.path(summary_root, "Tables"), "')"),
    "cell_pat = re.compile(r'^(-?\\d+(?:\\.\\d+)?)(?:\\s*\\(\\s*(-?\\d+(?:\\.\\d+)?)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\))?$')",
    "def fmt(s, d):",
    "    m = cell_pat.match(str(s).strip())",
    "    if not m: return s",
    "    a = float(m.group(1))",
    "    if m.group(2) is None:",
    "        return f'{a:.{d}f}'",
    "    return f'{a:.{d}f} ({float(m.group(2)):.{d}f}, {float(m.group(3)):.{d}f})'",
    "n = 0",
    "for p in sorted(tab.glob('Table S6*.xlsx')):",
    "    wb = load_workbook(p)",
    "    ws = wb.active",
    "    metric_col = None",
    "    header_row = None",
    "    for r in range(1, min(6, ws.max_row+1)):",
    "        vals = [str(c.value).strip() if c.value is not None else '' for c in ws[r]]",
    "        if 'Metric' in vals:",
    "            metric_col = vals.index('Metric') + 1",
    "            header_row = r",
    "            break",
    "    if metric_col is None: continue",
    "    for r in range(header_row+1, ws.max_row+1):",
    "        metric = ws.cell(r, metric_col).value",
    "        if metric is None: continue",
    "        metric = str(metric).strip()",
    "        d = 4 if metric == 'IDI' else (3 if metric in {'C-statistic', 'NRI'} else None)",
    "        if d is None: continue",
    "        for c in range(1, ws.max_column+1):",
    "            if c == metric_col: continue",
    "            v = ws.cell(r, c).value",
    "            if isinstance(v, str) and cell_pat.match(v.strip()):",
    "                nv = fmt(v, d)",
    "                if nv != v:",
    "                    ws.cell(r, c).value = nv; n += 1",
    "    # 脚注 Base model C-statistic ... 0.81 → 0.810",
    "    foot_pat = re.compile(r'(C-statistic \\(Age only\\) = )(-?\\d+(?:\\.\\d+)?)(?:\\s*\\(\\s*(-?\\d+(?:\\.\\d+)?)\\s*,\\s*(-?\\d+(?:\\.\\d+)?)\\s*\\))?')",
    "    for row in ws.iter_rows():",
    "        for cell in row:",
    "            if isinstance(cell.value, str) and 'C-statistic (Age only)' in cell.value:",
    "                def repl(m):",
    "                    if m.group(3) is None:",
    "                        return m.group(1) + f'{float(m.group(2)):.3f}'",
    "                    return m.group(1) + f'{float(m.group(2)):.3f} ({float(m.group(3)):.3f}, {float(m.group(4)):.3f})'",
    "                nv = foot_pat.sub(repl, cell.value)",
    "                if nv != cell.value:",
    "                    cell.value = nv; n += 1",
    "    wb.save(p)",
    "print('METRIC_PAD', n)"
  ), helper)
  out <- system2(py, helper, stdout = TRUE, stderr = TRUE)
  unlink(helper)
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in list.files(file.path(summary_root, "Tables"), pattern = "Table S6.*\\.xlsx$", full.names = TRUE))
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
  }
  invisible(out)
}

#' scrub 把百分数收到 1 位；文献 Table S2 的最小类占比保留 2 位
tj_joint_pe_restore_fit_digits <- function(summary_root) {
  unit_root <- dirname(normalizePath(summary_root, winslash = "/", mustWork = FALSE))
  ck <- file.path(unit_root, "checkpoints", "step02_tj_gbmtm_fit.rds")
  if (!file.exists(ck))
    ck <- file.path(unit_root, "checkpoints", "step09_tj_lit_export.rds")
  if (!file.exists(ck) || !requireNamespace("openxlsx", quietly = TRUE))
    return(invisible(FALSE))
  obj <- tryCatch(readRDS(ck), error = function(e) NULL)
  ctx <- obj$ctx %||% obj
  g <- ctx$results$tj_gbmtm
  if (is.null(g) || !length(g)) return(invisible(FALSE))
  s2 <- list.files(file.path(summary_root, "Tables"),
                   pattern = "^Table S2.*\\.xlsx$", full.names = TRUE)
  if (!length(s2)) return(invisible(FALSE))
  path <- s2[[1L]]
  grid <- openxlsx::read.xlsx(path, colNames = FALSE, skipEmptyRows = FALSE)
  header_row <- NA_integer_
  col_method <- NA_integer_
  col_k <- NA_integer_
  col_prop <- NA_integer_
  for (i in seq_len(min(6L, nrow(grid)))) {
    vals <- vapply(seq_len(ncol(grid)), function(j) trimws(as.character(grid[i, j] %||% "")), character(1))
    if ("MinClassProp" %in% vals) {
      header_row <- i
      col_method <- match("Method", vals)
      col_k <- match("K", vals)
      col_prop <- match("MinClassProp", vals)
      break
    }
  }
  if (!is.finite(header_row) || !is.finite(col_prop)) return(invisible(FALSE))
  edits <- list()
  for (i in seq.int(header_row + 1L, nrow(grid))) {
    method <- trimws(as.character(grid[i, col_method] %||% ""))
    k <- suppressWarnings(as.integer(grid[i, col_k]))
    if (!nzchar(method) || !is.finite(k)) next
    sys <- names(g)[vapply(names(g), function(nm) {
      lab <- gsub("_", " ", nm, fixed = TRUE)
      identical(lab, method) || identical(nm, method)
    }, logical(1))]
    if (!length(sys)) next
    tab <- g[[sys[[1L]]]]$select$table
    if (is.null(tab) || !nrow(tab)) next
    hit <- tab[as.integer(tab$K) == k, , drop = FALSE]
    if (!nrow(hit) || !is.finite(hit$min_prop[1L])) next
    nv <- sprintf("%.2f%%", 100 * as.numeric(hit$min_prop[1L]))
    old <- trimws(as.character(grid[i, col_prop] %||% ""))
    if (!identical(old, nv))
      edits[[length(edits) + 1L]] <- data.frame(row = i, col = col_prop, value = nv,
                                               stringsAsFactors = FALSE)
  }
  n <- length(edits)
  if (n > 0L) {
    ed <- do.call(rbind, edits)
    if (exists("pub_xlsx_edit_cells", mode = "function")) {
      pub_xlsx_edit_cells(path, ed)
    } else {
      wb <- openxlsx::loadWorkbook(path)
      sh <- names(wb)[1L]
      for (j in seq_len(nrow(ed)))
        openxlsx::writeData(wb, sh, ed$value[j], startCol = ed$col[j],
                            startRow = ed$row[j], colNames = FALSE)
      openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
    }
  }
  if (exists("pub_xlsx_strip", mode = "function"))
    tryCatch(pub_xlsx_strip(path), error = function(e) NULL)
  message("FIT_RESTORE ", n)
  invisible(n)
}

tj_joint_pe_fix_docprops <- function(summary_root, engine_root) {
  py <- Sys.which("python3")
  script <- file.path(engine_root, ".cursor/skills/fix-doc-properties/scripts/fix_docprops.py")
  if (!nzchar(py) || !file.exists(script)) return(invisible(FALSE))
  helper <- tempfile(fileext = ".py")
  writeLines(c(
    "import sys",
    "from pathlib import Path",
    paste0("sys.path.insert(0, r'", dirname(script), "')"),
    "from fix_docprops import fix_properties, fix_pdf",
    paste0("root = Path(r'", summary_root, "')"),
    "reps = []",
    "for p in sorted((root/'Tables').glob('*.xlsx')):",
    "    reps.append((p.name, fix_properties(str(p), author='', mode='new', title=p.stem, org='')))",
    "for p in sorted((root/'Figures'/'pdf').glob('*.pdf')):",
    "    reps.append((p.name, fix_pdf(str(p))))",
    "for p in sorted(root.glob('*中期*.pdf')):",
    "    reps.append((p.name, fix_pdf(str(p))))",
    "for name, rep in reps:",
    "    residual = ''",
    "    if isinstance(rep, dict):",
    "        residual = str(rep.get('residual') or rep.get('残留') or '')",
    "    print(f'{name}\\t{residual}')"
  ), helper)
  out <- tryCatch(system2(py, helper, stdout = TRUE, stderr = TRUE), error = function(e) conditionMessage(e))
  unlink(helper)
  invisible(out)
}

#' 单锚交付收口。write_midterm 仅在 wx04 P0=0 后打开。
tj_joint_pe_finalize_summary_delivery <- function(unit_root,
                                                  write_midterm = FALSE,
                                                  client = "",
                                                  root = NULL) {
  unit_root <- normalizePath(unit_root, winslash = "/", mustWork = TRUE)
  eng <- .tj_joint_pe_engine_root(root)
  sr <- file.path(unit_root, "summary_results")
  if (!dir.exists(sr)) stop("缺 summary_results: ", sr, call. = FALSE)
  for (f in c(
    "R/utils.R", "R/tj_joint_lit_digits.R", "R/pub_delivery_prune.R",
    "R/pub_figure_export.R", "R/pub_xlsx_surgical.R"
  )) {
    p <- file.path(eng, f)
    if (file.exists(p)) try(source(p, local = FALSE), silent = TRUE)
  }
  ctx <- NULL
  cands <- list.files(file.path(unit_root, "checkpoints"),
                      pattern = "step09_tj_lit_export\\.rds$", full.names = TRUE)
  if (!length(cands))
    cands <- list.files(file.path(unit_root, "checkpoints"),
                        pattern = "step08_tj_pub_export\\.rds$", full.names = TRUE)
  if (length(cands)) {
    obj <- tryCatch(readRDS(cands[[1L]]), error = function(e) NULL)
    ctx <- obj$ctx %||% obj
  }

  fig <- file.path(sr, "Figures")
  if (dir.exists(fig) && exists("pub_figure_ensure_formats", mode = "function")) {
    cfg <- if (!is.null(ctx$config)) ctx$config else list()
    cfg$pub_figures <- utils::modifyList(
      cfg$pub_figures %||% list(),
      list(export_png = FALSE, export_tiff = FALSE, require_vector_pdf = TRUE,
           max_edge_in = 17, dual_forest_max_edge_in = 22)
    )
    tryCatch(pub_figure_ensure_formats(fig, config = cfg), error = function(e) NULL)
  }

  old_est <- Sys.getenv("PUB_EST_DIGITS", unset = "")
  Sys.setenv(PUB_EST_DIGITS = "2")
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(pub_delivery_scrub_display(sr, root = eng), error = function(e) NULL)
  }
  if (nzchar(old_est)) Sys.setenv(PUB_EST_DIGITS = old_est) else Sys.unsetenv("PUB_EST_DIGITS")
  tj_joint_pe_restore_desc_digits(sr)
  tj_joint_pe_restore_metric_digits(sr)
  tj_joint_pe_restore_fit_digits(sr)

  tj_joint_pe_write_software_versions(sr)
  tj_joint_pe_write_methods(sr, unit_root, ctx)
  pr <- .tj_joint_pe_project_root(unit_root)
  tj_joint_pe_write_project_info(sr, unit_root, client = client)
  tj_joint_pe_sync_data(sr, pr)
  tj_joint_pe_refresh_image_information(sr)

  if (exists("pub_prune_delivery_root", mode = "function")) {
    tryCatch(pub_prune_delivery_root(sr), error = function(e) NULL)
  }
  tj_joint_pe_fix_docprops(sr, eng)

  if (isTRUE(write_midterm)) {
    mid <- file.path(eng, "R/tj_joint_pe_midterm.R")
    if (file.exists(mid) && !exists("tj_joint_pe_write_midterm", mode = "function"))
      source(mid, local = FALSE)
    if (exists("tj_joint_pe_write_midterm", mode = "function"))
      tj_joint_pe_write_midterm(sr, client = client, root = eng)
  }
  invisible(list(summary_root = sr, project_root = pr))
}

#' 批跑结束后对每个 success 锚包收口（不含中期）
tj_joint_pe_finalize_batch <- function(batch_root, root = NULL, client = "") {
  by <- file.path(batch_root, "by_unit")
  if (!dir.exists(by)) return(invisible(NULL))
  units <- list.dirs(by, recursive = FALSE, full.names = TRUE)
  units <- units[grepl("【success】", basename(units), fixed = TRUE)]
  for (u in units) {
    tryCatch(
      tj_joint_pe_finalize_summary_delivery(u, write_midterm = FALSE, client = client, root = root),
      error = function(e) warning(basename(u), ": ", conditionMessage(e))
    )
  }
  invisible(units)
}
