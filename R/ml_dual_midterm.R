###############################################################################
#  ml_dual_midterm.R — 双库 ML 指标 summary_results 自动出中期（NB004）
#
#  挂点：ml_finalize_index_summary_results 末尾（默认开；
#        config$ml_batch$write_midterm=FALSE 或 MEDICAL_BLOCKS_AUTO_MIDTERM=0 可关）
#  产出：summary_results/<客户>老师中期分析结果.pdf（白名单内，不进 reports/）
###############################################################################

#' 是否自动写中期 PDF
ml_dual_midterm_enabled <- function(config = NULL) {
  env <- Sys.getenv("MEDICAL_BLOCKS_AUTO_MIDTERM", unset = "")
  if (identical(env, "0") || identical(tolower(env), "false")) return(FALSE)
  bc <- config$ml_batch %||% list()
  if (!is.null(bc$write_midterm)) return(isTRUE(bc$write_midterm))
  pub <- config$pub %||% list()
  if (!is.null(pub$write_midterm)) return(isTRUE(pub$write_midterm))
  TRUE
}

.ml_dual_midterm_pick <- function(pats, pool) {
  for (p in pats) {
    hit <- pool[grepl(p, pool, ignore.case = TRUE, perl = TRUE)]
    if (length(hit)) return(hit[[1L]])
  }
  NA_character_
}

.ml_dual_midterm_db_name <- function(x) {
  x <- as.character(x %||% "")[1L]
  if (!nzchar(x) || is.na(x)) return("")
  x
}

#' 中期封面数据集名：优先 dual_db 主/次库展示名，禁止 CHARLS 课题落到默认 KNHANES。
.ml_dual_midterm_datasets <- function(cfg = list()) {
  cfg <- cfg %||% list()
  dual <- cfg$dual_db %||% list()
  dbs <- cfg$databases %||% list()
  proj <- cfg$project %||% list()
  db1 <- .ml_dual_midterm_db_name(
    (dual$primary %||% list())$name %||%
      dbs$primary %||%
      cfg$primary_db %||%
      proj$primary_name %||%
      cfg$primary_name %||%
      "NHANES"
  )
  db2 <- .ml_dual_midterm_db_name(
    (dual$secondary %||% list())$name %||%
      dbs$secondary %||%
      cfg$secondary_db %||%
      proj$secondary_name %||%
      cfg$secondary_name %||%
      ""
  )
  nms <- unique(c(db1, db2))
  nms <- nms[nzchar(nms)]
  if (!length(nms)) nms <- "NHANES"
  paste(nms, collapse = "、")
}

.ml_dual_midterm_formula <- function(index_name) {
  ix <- as.character(index_name)[1L]
  known <- c(
    PHR = "PHR = 血小板计数 / HDL 胆固醇",
    HbA1c_HDL_C = "HbA1c/HDL-C = HbA1c（%）/ HDL（mg/dL）",
    WWI = "WWI = 腰围(cm) / √体重(kg)",
    RFM = "男性 RFM = 64 − 20×(身高/腰围)；女性 RFM = 76 − 20×(身高/腰围)（身高与腰围同单位）",
    BRI = "BRI = 364.2 − 365.5 × √(1 − (腰围/(2π)/(0.5×身高))²)（腰围、身高同单位）",
    Conicity = "Conicity = (腰围/100) / (0.109 × √(体重/(身高/100)))（腰围 cm、身高 cm、体重 kg；Valdez 1991）",
    ePWV = "MBP = DBP + 0.4×(SBP−DBP)；ePWV = 9.587 − 0.402×Age + 0.00456×Age² − 0.00002621×Age²×MBP + 0.003176×Age×MBP − 0.01832×MBP（m/s）"
  )
  if (ix %in% names(known)) return(unname(known[[ix]]))
  sprintf("%s（见 Methods_statistical_analysis.md 与复合指标公式库）",
          gsub("_", "/", ix, fixed = TRUE))
}

#' 案例文献行：优先 config$case_literature_*，禁止把分析目录 PMID 冒充案例文献。
.ml_dual_midterm_case_literature_lines <- function(cfg = list()) {
  cfg <- cfg %||% list()
  proj <- cfg$project %||% list()
  study <- if (exists(".study", inherits = TRUE)) get(".study", inherits = TRUE) else list()
  pmid <- as.character(
    cfg$case_literature_pmid %||%
      proj$case_literature_pmid %||%
      study$case_literature_pmid %||%
      ""
  )[1L]
  doi <- as.character(
    cfg$case_literature_doi %||%
      proj$case_literature_doi %||%
      study$case_literature_doi %||%
      ""
  )[1L]
  title <- as.character(
    cfg$case_literature_title %||%
      proj$case_literature_title %||%
      study$case_literature_title %||%
      ""
  )[1L]
  note <- as.character(
    cfg$case_literature_note %||%
      proj$case_literature_note %||%
      study$case_literature_note %||%
      ""
  )[1L]
  if (!nzchar(pmid) && !nzchar(doi) && !nzchar(title)) return(character(0))
  out <- c("", "## 案例文献")
  bits <- character(0)
  if (nzchar(note)) bits <- c(bits, note)
  if (nzchar(pmid)) bits <- c(bits, paste0("PMID ", pmid))
  if (nzchar(doi)) bits <- c(bits, paste0("DOI ", doi))
  if (length(bits)) out <- c(out, paste0("- ", paste(bits, collapse = " / ")))
  if (nzchar(title)) out <- c(out, paste0("- ", title))
  out
}

#' 写项目信息 + 最小 content.json + 调 NB004 build → summary_results 中期 PDF
ml_dual_write_midterm_report <- function(summary_root,
                                         config = NULL,
                                         index_name = NULL,
                                         client = NULL,
                                         no_date = TRUE,
                                         outcome_lab = NULL,
                                         datasets = NULL,
                                         formula_txt = NULL) {
  sr <- as.character(summary_root)[1L]
  stopifnot(dir.exists(sr))
  cfg <- config %||% list()
  proj <- cfg$project %||% list()
  if (is.null(client) || !nzchar(as.character(client)[1L])) {
    client <- as.character(
      proj$client %||% proj$customer %||% proj$老师 %||%
        cfg$client %||% cfg$midterm_client %||% "客户"
    )[1L]
  }
  client <- as.character(client)[1L]
  if (!nzchar(client)) client <- "客户"

  if (is.null(index_name) || !nzchar(as.character(index_name)[1L])) {
    index_name <- basename(dirname(sr))
    index_name <- sub("^\u3010success\u3011", "", index_name)
    index_name <- sub("^【success】", "", index_name)
  }
  ix_raw <- as.character(index_name)[1L]
  ix_lab <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(ix_raw)
  } else {
    gsub("_", " ", ix_raw, fixed = TRUE)
  }

  if (is.null(outcome_lab) || !nzchar(as.character(outcome_lab)[1L])) {
    outcome_lab <- as.character(
      proj$disease %||% cfg$disease %||%
        (cfg$outcome %||% list())$label %||% "结局"
    )[1L]
  }
  outcome_lab <- as.character(outcome_lab)[1L]

  if (is.null(datasets) || !nzchar(as.character(datasets)[1L])) {
    datasets <- .ml_dual_midterm_datasets(cfg)
  }
  datasets <- as.character(datasets)[1L]

  if (is.null(formula_txt) || !nzchar(as.character(formula_txt)[1L])) {
    formula_txt <- .ml_dual_midterm_formula(ix_raw)
  }
  formula_txt <- as.character(formula_txt)[1L]

  report_title <- sprintf(
    "%s与%s的横断面关联与机器学习预测分析", ix_lab, outcome_lab
  )
  methods_lab <- "调查加权/普通 logistic、RCS、亚组森林、机器学习与 SHAP"

  info_lines <- c(
    sprintf("客户: %s", client),
    sprintf("暴露指标: %s", ix_lab),
    sprintf("结局: %s", outcome_lab),
    sprintf("报告标题: %s", report_title),
    "标题副题: 无",
    "研究人群: 成年参与者（双库）",
    sprintf("分析方法: %s", methods_lab),
    sprintf("数据集: %s", datasets),
    "类型: 中期分析结果",
    sprintf("指标计算公式: %s", formula_txt),
    if (isTRUE(no_date)) "分析日期: 无" else NULL,
    if (isTRUE(no_date)) "日期: 无" else NULL,
    .ml_dual_midterm_case_literature_lines(cfg),
    ""
  )
  info_body <- paste(enc2utf8(as.character(info_lines)), collapse = "\n")
  if (!grepl("\n$", info_body)) info_body <- paste0(info_body, "\n")
  writeBin(charToRaw(info_body), file.path(sr, "项目信息-中期.md"))
  writeBin(charToRaw(info_body), file.path(sr, "项目信息.md"))

  tabs <- list.files(file.path(sr, "Tables"), pattern = "\\.xlsx$", full.names = FALSE)
  pdf_dir <- file.path(sr, "Figures", "pdf")
  figs <- if (dir.exists(pdf_dir)) {
    list.files(pdf_dir, pattern = "\\.pdf$", full.names = FALSE)
  } else {
    list.files(file.path(sr, "Figures"), pattern = "\\.pdf$", full.names = FALSE)
  }
  if (!length(tabs) || !length(figs)) {
    warning("ml_dual_write_midterm_report: Tables 或 Figures 为空，跳过中期: ", sr)
    return(invisible(list(ok = FALSE, reason = "empty_assets")))
  }

  .tab <- function(...) {
    hit <- .ml_dual_midterm_pick(c(...), tabs)
    if (is.na(hit)) NA_character_ else file.path("Tables", hit)
  }
  .fig <- function(...) {
    hit <- .ml_dual_midterm_pick(c(...), figs)
    if (is.na(hit)) NA_character_ else file.path("Figures/pdf", hit)
  }

  t1a <- .tab("^Table 1-.*NHANES", "^Table 1\\.")
  ## 外验基线：旧稿 Table 1-CHARLS；唯一顺延后为 Table 2-CHARLS。禁止用裸 "^Table 2-" 兜底。
  t1b <- .tab(
    "^Table [0-9]+-.*(KNHANES|CHARLS|eICU|MIMIC).*[Bb]aseline",
    "^Table 1-.*(KNHANES|CHARLS|eICU|MIMIC)"
  )
  t2a <- .tab("^Table [0-9]+-.*NHANES.*[Ll]ogistic", "^Table 2-.*NHANES", "^Table 2\\.")
  ## 外验 logistic 只认带 Logistic 的次库表；无该表时整节省略，禁止把 Table 2 基线塞进「外验库关联」。
  t2b <- .tab(
    "^Table [0-9]+-.*(KNHANES|CHARLS|eICU|MIMIC).*[Ll]ogistic"
  )
  ## ACAG / ml_dual_dev_ext：Fig2=LASSO，Fig3–6=三集 ML，Fig7=SHAP，Fig8=亚组（无 RCS）
  sch <- as.character(
    cfg$ml_batch$pub_figure_scheme %||% cfg$pub_figure_scheme %||% ""
  )[1L]
  dev_ext <- identical(sch, "ml_dual_dev_ext")
  f1 <- .fig("^Figure 1\\.")
  f_lasso <- .fig("Feature selection|Figure 2\\..*LASSO")
  f_rcs <- .fig("RCS of|RCS plot|Weighted RCS")
  f_roc <- .fig("ML ROC training internal and external")
  f_cal <- .fig("ML calibration training internal and external")
  f_met <- .fig("ML metrics training internal and external")
  f_dca <- .fig("ML DCA training internal and external")
  f_shap <- .fig("SHAP")
  f_sg <- .fig("Subgroup Forest|Subgroup analyses")
  f2 <- if (isTRUE(dev_ext)) f_lasso else if (!is.na(f_rcs)) f_rcs else f_lasso
  f3 <- if (isTRUE(dev_ext)) f_roc else .fig("^Figure 3\\.")
  f4 <- if (isTRUE(dev_ext)) f_cal else .fig("^Figure 4\\.")
  f5 <- if (isTRUE(dev_ext)) f_met else .fig("^Figure 5\\.")
  f6 <- if (isTRUE(dev_ext)) f_dca else .fig("^Figure 6\\.")
  f7 <- if (isTRUE(dev_ext)) f_shap else NA_character_
  f8 <- if (isTRUE(dev_ext)) f_sg else NA_character_
  fs1 <- .fig("^Figure S1\\.")

  sec <- function(title, table = NULL, figure = NULL, caption = "", annotation = "", intro = NULL) {
    out <- list(title = title, caption = caption, annotation = annotation)
    if (!is.null(intro)) out$intro <- intro
    if (!is.null(table) && !is.na(table)) out$table <- table
    if (!is.null(figure) && !is.na(figure)) out$figure <- figure
    out
  }

  chapters <- list(
    list(
      title = "研究背景与方法摘要",
      intro = list(
        sprintf(
          "本分析在 %s 中评估 %s 与%s的横断面关联，并报告机器学习预测结果。数字以交付 Tables/Figures 为准。",
          datasets, ix_lab, outcome_lab
        ),
        "主关联为分位 logistic；NHANES 侧调查加权时按 Methods 与表脚注。计算公式为："
      ),
      formula = formula_txt
    )
  )

  body <- list()
  used_figs <- character(0)
  .add_fig <- function(title, figure, caption, annotation) {
    if (is.na(figure) || !nzchar(figure)) return(invisible(NULL))
    body[[length(body) + 1L]] <<- sec(
      title, figure = figure, caption = caption, annotation = annotation
    )
    used_figs <<- c(used_figs, basename(figure))
  }
  if (!is.na(f1)) {
    .add_fig(
      "纳排流程", f1, "研究对象纳排流程",
      "双库纳排见图面 Exclude 与终步人数；须与 Table 1 总体 N 对齐。"
    )
  }
  if (!is.na(t1a)) {
    body[[length(body) + 1L]] <- sec(
      "主库基线", table = t1a, caption = "主库基线特征",
      annotation = "按结局分层；加权表脚注口径以表内为准。"
    )
  }
  if (!is.na(t1b) && !identical(t1b, t1a)) {
    body[[length(body) + 1L]] <- sec(
      "外验库基线", table = t1b, caption = "外验库基线特征",
      annotation = "与主库同一变量集口径（Gate A）。"
    )
  }
  if (!is.na(t2a)) {
    body[[length(body) + 1L]] <- sec(
      "主库关联", table = t2a, caption = "主库 logistic 关联",
      annotation = "报告 Model 2 最高 vs 最低分位 OR（95%CI）与趋势 P；连续项见表内。"
    )
  }
  if (!is.na(t2b) && !identical(t2b, t2a)) {
    body[[length(body) + 1L]] <- sec(
      "外验库关联", table = t2b, caption = "外验库 logistic 关联",
      annotation = "与主库同 Model 结构；方向与显著性见表内。"
    )
  }
  if (isTRUE(dev_ext)) {
    .add_fig(
      "特征选择 LASSO", f2, "LASSO 特征选择",
      "开发集 LASSO 路径/系数；超参见补充表。"
    )
    .add_fig(
      "机器学习 ROC", f3, "训练 / 内验 / 外验 ROC",
      "三集横排；AUC 读图面，勿与关联 OR 混读。"
    )
    .add_fig(
      "校准曲线", f4, "训练 / 内验 / 外验校准",
      "三集校准曲线；截距/斜率以图面与补充表为准。"
    )
    .add_fig(
      "性能指标", f5, "训练 / 内验 / 外验性能指标",
      "三集指标条形图；与训练/内验/外验表现表对照。"
    )
    .add_fig(
      "决策曲线", f6, "训练 / 内验 / 外验决策曲线",
      "三集 DCA；净获益读图面。"
    )
    .add_fig(
      "SHAP", f7, "SHAP 解释",
      "图题标明被解释算法；特征贡献以图面为准。"
    )
    .add_fig(
      "亚组森林", f8, "亚组森林图",
      "双库拼图；最高 vs 最低分位；交互 P 见图面。"
    )
  } else {
    if (!is.na(f2)) {
      .add_fig(
        if (!is.na(f_rcs) && identical(f2, f_rcs)) "RCS" else "特征选择",
        f2,
        if (!is.na(f_rcs) && identical(f2, f_rcs)) "限制性立方样条" else "特征选择",
        "图面数字以 PDF 为准。"
      )
    }
    if (!is.na(f_sg)) {
      .add_fig("亚组森林", f_sg, "亚组森林图",
               "双库拼图；最高 vs 最低分位；交互 P 见图面。")
    }
    if (!is.na(f3)) {
      .add_fig("机器学习表现", f3, "机器学习综合表现",
               "分库面板；AUC 等读图面数字，勿与关联 OR 混读。")
    }
    if (!is.na(f_shap)) {
      .add_fig("SHAP", f_shap, "SHAP 解释",
               "图题标明被解释算法；特征贡献以图面为准。")
    } else if (!is.na(f4)) {
      .add_fig("SHAP", f4, "SHAP 解释",
               "图题标明被解释算法；特征贡献以图面为准。")
    }
    if (!is.na(fs1)) {
      .add_fig("LASSO", fs1, "LASSO 路径", "特征筛选路径；超参见补充表。")
    }
  }
  ## NB004：Figures/pdf 下每一张都必须被 content.json 引用
  leftover <- setdiff(figs, used_figs)
  if (length(leftover)) {
    for (bn in sort(leftover)) {
      .add_fig(
        sub("\\.pdf$", "", bn, ignore.case = TRUE),
        file.path("Figures/pdf", bn),
        sub("\\.pdf$", "", bn, ignore.case = TRUE),
        "补充图；数字以图面为准。"
      )
    }
  }
  if (length(body)) {
    chapters[[length(chapters) + 1L]] <- list(title = "主要结果", sections = body)
  }
  chapters[[length(chapters) + 1L]] <- list(
    title = "主要结论",
    intro = list(
      {
        logi_hit <- tabs[grepl("Logistic regression|Association Between|Joint association", tabs, ignore.case = TRUE)]
        logi_no <- if (length(logi_hit)) {
          sub("\\..*$", "", logi_hit[[1L]])
        } else {
          "the association table"
        }
        sprintf("关联推断以 %s Model 2 为准；机器学习见图面 AUC/校准。暴露为 %s，结局为 %s。", logi_no, ix_lab, outcome_lab)
      },
      "本报告为中期分析结果，完整脚注与 Methods 见交付目录。"
    )
  )
  # 未嵌入的附图一律已进 body；附表只列清单
  s_tabs <- tabs[grepl("^Table S", tabs, ignore.case = TRUE)]
  if (length(s_tabs)) {
    items <- lapply(seq_along(s_tabs), function(i) {
      list(
        编号 = sub("\\..*$", "", s_tabs[[i]]),
        类型 = "附表",
        内容说明 = s_tabs[[i]]
      )
    })
    chapters[[length(chapters) + 1L]] <- list(
      title = "补充材料",
      sections = list(list(
        title = "附表清单",
        intro = "附表完整内容见交付 Tables/；附图已嵌入上文。",
        index_items = items,
        caption = "附表清单"
      ))
    )
  }

  content <- list(
    exclude_figures = list(),
    abbreviations = list(
      list(缩写词 = "OR", 对应英文 = "Odds Ratio", 对应中文 = "比值比", 单位 = ""),
      list(缩写词 = "CI", 对应英文 = "Confidence Interval", 对应中文 = "置信区间", 单位 = ""),
      list(缩写词 = "AUC", 对应英文 = "Area Under the ROC Curve", 对应中文 = "曲线下面积", 单位 = ""),
      list(缩写词 = "RCS", 对应英文 = "Restricted Cubic Spline", 对应中文 = "限制性立方样条", 单位 = ""),
      list(缩写词 = "SHAP", 对应英文 = "SHapley Additive exPlanations", 对应中文 = "Shapley 加性解释", 单位 = ""),
      list(缩写词 = "MI", 对应英文 = "Multiple Imputation", 对应中文 = "多重插补", 单位 = "")
    ),
    chapters = chapters
  )
  cj <- file.path(sr, "content.json")
  jsonlite::write_json(content, cj, auto_unbox = TRUE, pretty = TRUE)

  eng <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "."),
    ".cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py"
  )
  if (!file.exists(eng)) {
    eng <- "/mnt/e/01block/01Block-new-Final/.cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py"
  }
  if (!file.exists(eng)) {
    warning("ml_dual midterm engine missing: ", eng)
    return(invisible(list(ok = FALSE, reason = "no_engine")))
  }
  launcher <- file.path(
    Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "."),
    "python", "ckm_midterm_build.py"
  )
  if (!file.exists(launcher)) {
    launcher <- "/mnt/e/01block/01Block-new-Final/python/ckm_midterm_build.py"
  }
  out_pdf <- file.path(sr, paste0(client, "老师中期分析结果.pdf"))
  old_mid <- list.files(sr, pattern = "\u4e2d\u671f.*\\.pdf$", full.names = TRUE, ignore.case = TRUE)
  if (length(old_mid)) unlink(old_mid, force = TRUE)

  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  .run <- function(mode) {
    old <- Sys.getenv(c(
      "CKM_MIDTERM_ENGINE", "CKM_MIDTERM_PROJECT",
      "CKM_MIDTERM_CONTENT", "CKM_MIDTERM_OUT"
    ), unset = NA_character_)
    on.exit({
      for (nm in names(old)) {
        if (is.na(old[[nm]])) Sys.unsetenv(nm) else do.call(Sys.setenv, setNames(list(old[[nm]]), nm))
      }
    }, add = TRUE)
    Sys.setenv(
      CKM_MIDTERM_ENGINE = eng,
      CKM_MIDTERM_PROJECT = sr,
      CKM_MIDTERM_CONTENT = cj,
      CKM_MIDTERM_OUT = out_pdf
    )
    system2(py, c(launcher, mode), stdout = TRUE, stderr = TRUE)
  }
  try(.run("inspect"), silent = TRUE)
  st <- .run("build")
  ok <- file.exists(out_pdf)
  if (requireNamespace("cli", quietly = TRUE)) {
    if (ok) cli::cli_alert_success("ML 中期 PDF -> {out_pdf}")
    else cli::cli_alert_warning("ML 中期失败: {paste(utils::tail(st, 12), collapse = ' | ')}")
  }
  invisible(list(ok = ok, pdf = out_pdf, log = st))
}
