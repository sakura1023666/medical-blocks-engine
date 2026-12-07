###############################################################################
#  SSD LPA / network / mediation 发表收口（引擎级）
#
#  挂点：run/ssd_lpa_network_mediation/finalize_ssd_summary_delivery.R
#  表/图 rebuild 脚本：R/ssd_lpa_network_mediation/
#  xlsx Excel 可打开清洗：R/pub_xlsx_tools/xlsx_sanitize_excel_openable.py
#  真平行 SEM 拟合：Blocks/20_mediation/20block_parallel_path_sem.R
#
#  每次跑完本课题 summary_results 必须：
#    1) 展示层禁下划线 + Times New Roman（pub_delivery_scrub_display）
#    2) 小数位对齐寄望文献 Ma 2026 Acta Psychologica（见 ssd_pub_digits）
#    3) 写 Methods_statistical_analysis.md + Methods_software_versions.txt（无日期戳）
#    4) pub_prune_delivery_root：根目录只留 Figures/Tables/Methods*/中期 PDF
###############################################################################

#' 寄望文献（Ma 2026 Acta Psychologica）发表数字口径
#'
#' 对标原文 Table 1–6：
#' - 百分比 / 描述：最多 2 位（如 41.36）；整数人数不写 .00
#' - OR / 效应量 / CI：固定 3 位（如 0.202）
#' - P：固定 3 位；极小写 <0.001（优于原文 0.000）
#' - AIC/BIC：2 位；Entropy / AUC / ACME：3 位
#' - 人数：默认不加千分位逗号（与门诊 n<1000 原文一致）
ssd_pub_digits <- function() {
  list(
    est = 3L,
    p = 3L,
    desc = 2L,
    cutoff = 3L,
    int_big_mark = FALSE,
    desc_trim = TRUE,
    p_style = "fixed"
  )
}

#' 应用 SSD 发表数字口径到全局 / config
ssd_apply_pub_digits <- function(config = NULL) {
  dig <- ssd_pub_digits()
  if (exists("pipeline_apply_pub_digits", mode = "function")) {
    if (is.null(config)) config <- list()
    config$pub_digits <- dig
    pipeline_apply_pub_digits(config)
  } else {
    options(
      medical_blocks.pub_digits.est = dig$est,
      medical_blocks.pub_digits.p = dig$p,
      medical_blocks.pub_digits.desc = dig$desc,
      medical_blocks.pub_digits.cutoff = dig$cutoff,
      medical_blocks.pub_digits.int_big_mark = dig$int_big_mark,
      medical_blocks.pub_digits.desc_trim = dig$desc_trim,
      medical_blocks.pub_digits.p_style = dig$p_style
    )
  }
  invisible(dig)
}

#' 写软件版本清单（不含生成日期，避免交付面日期漂移）
ssd_write_software_versions <- function(path) {
  pkgs <- c(
    "poLCA", "lavaan", "mediation", "bootnet", "qgraph", "pROC",
    "ggplot2", "openxlsx", "mice", "cli"
  )
  lines <- c(
    paste0("R: ", R.version$version.string),
    "",
    "Packages:"
  )
  for (p in pkgs) {
    lines <- c(lines, paste0(
      "  ", p, ": ",
      tryCatch(as.character(utils::packageVersion(p)), error = function(e) "NA")
    ))
  }
  lines <- c(
    lines,
    "",
    "Display / publication:",
    "  Tables font: Times New Roman (pub_delivery_scrub_display)",
    "  Figures font: Times / Liberation Serif (resolve_plot_font_family)",
    "  Digits: ssd_pub_digits() aligned with Ma 2026 Acta Psychologica"
  )
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(lines, path)
  invisible(path)
}

#' 写统计分析 Methods（正文 + 补充编号；Common-Sense Model）
#'
#' P0 口径锁：主文两条认知中介（SSD-12/Whiteley-8）；GAD-7 仅补充；
#' 主估计=Table6 单中介 bootstrap；H3=S1 平行 bootstrap；S6=平行 SEM 敏感性；
#' DAS1–12 全入；n&lt;15 仅模型编码合并；CS 必须有表号、禁止空口 stable。
ssd_write_methods_md <- function(path,
                                 n_total = 699L,
                                 n_lca = 698L,
                                 best_k = 3L,
                                 entropy = NA_real_,
                                 cs_summary = NULL) {
  ent_txt <- if (is.finite(entropy)) sprintf(" (relative entropy ≈ %.3f)", entropy) else ""
  cs_txt <- if (!is.null(cs_summary) && nzchar(as.character(cs_summary)[1L])) {
    as.character(cs_summary)[1L]
  } else {
    "see Table S8 when available"
  }
  lines <- c(
    "# Statistical analysis",
    "",
    "## Study design and cohort",
    "",
    paste0(
      "This was a cross-sectional analysis of general-hospital outpatient questionnaire data ",
      "(N = ", format(n_total, big.mark = ","), " after cleaning). ",
      "The analytic goal was to evaluate whether the association between somatic symptom burden ",
      "(PHQ-15; SSS-8 in sensitivity analyses) and functional disability (WHO-DAS 12) is accounted for ",
      "by parallel mediators of illness-related cognitive representations (SSD-12 and Whiteley-8), ",
      "alongside latent class analysis (LCA) of WHO-DAS items and class-stratified psychological networks. ",
      "Estimates are associations under the stated models; causal language is avoided."
    ),
    "",
    "## Attrition and missingness",
    "",
    paste0(
      "Analytic file after cleaning: N = ", format(n_total, big.mark = ","), ". ",
      "LCA used complete cases on DAS1–DAS12 (n = ", format(n_lca, big.mark = ","), "). ",
      "Multivariable complete-case n varies with covariate missingness (e.g., income / SSD-diagnosis rows in Table 1). ",
      "AUTHOR_INPUT_NEEDED: original invited/returned counts and exclusion log before the cleaned N."
    ),
    "",
    "## Ethics",
    "",
    "AUTHOR_INPUT_NEEDED: ethics committee name, approval number, informed-consent procedure, and registration number if any.",
    "",
    "## Theoretical framing (Common-Sense Model)",
    "",
    paste0(
      "Analyses are interpreted under a Common-Sense / symptom-perception framework. ",
      "Primary cognitive paths are SSD-12 and Whiteley-8. GAD-7 indexes comorbid anxiety and is reported only as a ",
      "supplementary comorbidity mediation path (Figure S4); it is not treated as an illness-representation mediator in the CSM claim. ",
      "The scientific claim emphasizes whether either cognitive path dominates (SSD-12 vs Whiteley-8) and for whom ",
      "(class and moderator heterogeneity)."
    ),
    "",
    "## Measures and scoring",
    "",
    paste0(
      "Likert responses were mapped to numeric scores and summed: PHQ-15 (0–2), SSS-8 (0–4), ",
      "SSD-12 (0–4), Whiteley-8 (0–4), WHO-DAS 12 (0–4), PHQ-9 and GAD-7 (0–3). ",
      "All twelve WHO-DAS items (DAS1–DAS12) were present in the analytic file and entered LCA and domain summaries ",
      "(standard six-domain pairing, including DAS8 in Getting along and DAS9 in Life activities)."
    ),
    "",
    "## Latent class analysis",
    "",
    paste0(
      "Primary classification used polytomous latent class analysis (R package poLCA) on DAS1–DAS12 ",
      "(complete cases; n = ", format(n_lca, big.mark = ","), "), treating Likert responses as categorical indicators. ",
      "Candidate solutions K = 1–5 were fitted with multiple random starts. Model selection combined BIC ",
      "(lower better) with minimum class size (n ≥ 30; proportion ≥ 0.04) and rejection of degenerate solutions. ",
      "The selected solution was K = ", best_k, ent_txt, ". ",
      "Subsequent baseline, network, and stratified displays used this LCA membership."
    ),
    "",
    "## Psychological networks",
    "",
    paste0(
      "EBICglasso networks (qgraph; γ = 0.5) were estimated within each LCA class using seven scale totals ",
      "(PHQ-15, SSS-8, SSD-12, Whiteley-8, WHO-DAS, PHQ-9, GAD-7). Node centrality indices ",
      "(Betweenness, Closeness, Strength, Expected Influence) were computed as z-scores within class. ",
      "Case-drop bootstrap correlation stability (CS) for Strength is reported in Table S8 (", cs_txt, "). ",
      "We do not claim networks are 'stable' without citing these CS values."
    ),
    "",
    "## Parallel competing mediation (estimate hierarchy)",
    "",
    paste0(
      "Primary manuscript estimates (Table 6; Figure 4): for each cognitive mediator (SSD-12, Whiteley-8) separately, ",
      "nonparametric bootstrap product-of-coefficients Total / Direct / Indirect (percentile 95% CI; B = 2000), ",
      "adjusted for age, sex, education, marriage, income, and livingsite. ",
      "In regression coding, factor levels with n < 15 were collapsed; baseline Table 1 / Table 3 still display original levels for transparency. ",
      "H3 contrast ACME(SSD-12) − ACME(Whiteley-8) uses the parallel bootstrap scheme in Table S1 Panel A (same B). ",
      "Table S6 reports a different specification (parallel-path SEM with MLR / FIML / mice+Rubin) as sensitivity only; ",
      "numeric differences versus Table 6 are expected and must not be read as alternative primary estimates."
    ),
    "",
    "## Supplementary analyses",
    "",
    paste0(
      "Supplementary materials cover: WHO-DAS domains (Table S2); CFA/invariance/multi-group SEM (Table S3); ",
      "moderated mediation and stratified ACME (Table S4; Figure S3); ROC/DCA and visit burden (Table S5; Figure S2); ",
      "FIML/MI/FDR (Table S6); qualitative subtypes (Table S7); network CS (Table S8); ",
      "GAD-7 comorbidity path (Figure S4); SSS-8 exposure and competing/reverse models (Table S1). ",
      "Named instruments for alexithymia, catastrophizing, and childhood trauma were unavailable."
    ),
    "",
    "## Clinical threshold analyses",
    "",
    paste0(
      "ROC (pROC; finite thresholds for Youden) and DCA used WHO-DAS median-split as the binary label; ",
      "predictors SSD-12, Whiteley-8, PHQ-15, SSS-8. A shared Youden cut of 8.5 across predictors was re-verified ",
      "on the analytic sample and is coincidental (sensitivity/specificity differ); see Table S5 footnote."
    ),
    "",
    "## Missing data",
    "",
    "Primary analyses used complete cases. Supplementary sensitivity used lavaan FIML and mice (m = 5) with Rubin pooling for path-defined effects (Table S6).",
    "",
    "## Numerical reporting",
    "",
    paste0(
      "Display digits follow the index-style reporting of Ma et al. (2026, Acta Psychologica): ",
      "effect estimates and confidence intervals to three decimals; P values to three decimals ",
      "(values <0.001 reported as <0.001); descriptive percentages up to two decimals; ",
      "information criteria to two decimals; entropy/AUC/ACME/CS to three decimals. ",
      "Engine lock: ssd_pub_digits()."
    ),
    "",
    "## Software",
    "",
    paste0(
      "Analyses were run in ", R.version$version.string, ". ",
      "Key packages: poLCA, lavaan, mediation, bootnet, qgraph, pROC, ggplot2, openxlsx, mice. ",
      "See the accompanying software versions file."
    ),
    "",
    "## Main-text versus supplementary numbering",
    "",
    "Main text: Tables 1–6 and Figures 1–4. Supplementary: Tables S1–S8; Figures S1–S4.",
    ""
  )
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(lines, path)
  invisible(path)
}

#' SSD 交付 P0 一致性门控（主文中介数 / DAS 注记 / 主口径脚注）
ssd_pub_p0_gate <- function(summary_root) {
  summary_root <- normalizePath(summary_root, winslash = "/", mustWork = TRUE)
  tab <- file.path(summary_root, "Tables")
  fails <- character(0)
  t6 <- file.path(tab, "Table 6. Mediating effect analysis.xlsx")
  if (file.exists(t6)) {
    d6 <- tryCatch(openxlsx::read.xlsx(t6, colNames = TRUE, startRow = 2), error = function(e) NULL)
    if (!is.null(d6) && "Mediator" %in% names(d6)) {
      meds <- unique(na.omit(as.character(d6$Mediator)))
      meds <- meds[nzchar(meds) & !grepl("^Exposure|^Covariate|^Effect |^Primary|^GAD", meds, ignore.case = TRUE)]
      bad <- meds[grepl("GAD", meds, ignore.case = TRUE)]
      if (length(bad)) fails <- c(fails, paste0("Table6 still has GAD mediator: ", paste(bad, collapse = ",")))
    }
  }
  s2 <- file.path(tab, "Table S2. WHO-DAS domains and class gloss.xlsx")
  if (file.exists(s2)) {
    # scan all cells for forbidden 'absent' claim
    raw <- tryCatch(openxlsx::read.xlsx(s2, colNames = FALSE), error = function(e) NULL)
    if (!is.null(raw)) {
      txt <- paste(unlist(raw), collapse = " ")
      if (grepl("DAS8/DAS9 absent|DAS8 and DAS9 were unavailable", txt, ignore.case = TRUE)) {
        fails <- c(fails, "Table S2 still claims DAS8/DAS9 absent")
      }
    }
  }
  meth <- file.path(summary_root, "Methods_statistical_analysis.md")
  if (file.exists(meth)) {
    m <- paste(readLines(meth, warn = FALSE), collapse = "\n")
    if (!grepl("estimate hierarchy|Primary manuscript estimates", m, ignore.case = TRUE)) {
      fails <- c(fails, "Methods missing estimate hierarchy (Table6 primary / S1 H3 / S6 sensitivity)")
    }
    if (grepl("networks were stable", m, ignore.case = TRUE) && !grepl("Table S8", m)) {
      fails <- c(fails, "Methods claims network stability without Table S8")
    }
    if (!grepl("AUTHOR_INPUT_NEEDED: ethics", m, ignore.case = TRUE)) {
      fails <- c(fails, "Methods missing ethics AUTHOR_INPUT_NEEDED placeholder")
    }
  }
  fig4 <- file.path(summary_root, "Figures", "pdf", "Figure 4. Mediation path diagram.pdf")
  if (file.exists(fig4)) {
    t4 <- character(0)
    if (nzchar(Sys.which("pdftotext"))) {
      t4 <- tryCatch(
        system2("pdftotext", c("-layout", fig4, "-"), stdout = TRUE, stderr = FALSE),
        error = function(e) character(0)
      )
    }
    if (!length(t4) || !any(nzchar(t4))) {
      # Type3/custom fonts: fall back to PyMuPDF via temp script
      pyf <- tempfile(fileext = ".py")
      writeLines(c(
        "import fitz, sys",
        paste0("d=fitz.open(sys.argv[1])"),
        "print('\\n'.join(p.get_text() for p in d))"
      ), pyf)
      t4 <- tryCatch(
        system2("python3", c(pyf, fig4), stdout = TRUE, stderr = FALSE),
        error = function(e) character(0)
      )
      unlink(pyf)
    }
    if (any(grepl("GAD-7", paste(t4, collapse = "\n"), fixed = TRUE))) {
      fails <- c(fails, "Figure 4 PDF still contains GAD-7 (should be Figure S4 only)")
    }
  }
  list(ok = !length(fails), fails = fails)
}

#' SSD summary_results 发表收口（scrub → Methods → versions → prune）
#'
#' @param summary_root summary_results 绝对路径
#' @param engine_root Medical Blocks 仓库根
#' @param midterm_pdf 可选：已生成的中期 PDF 路径（复制进 summary_root）
#' @param run_struct_qc 是否调用结构 QC CLI（报告写入同级 workspace，不进交付根）
ssd_finalize_summary_delivery <- function(summary_root,
                                          engine_root = NULL,
                                          midterm_pdf = NULL,
                                          run_struct_qc = TRUE,
                                          n_total = 699L,
                                          n_lca = 698L,
                                          entropy = 0.873,
                                          cs_summary = NULL) {
  summary_root <- normalizePath(as.character(summary_root)[1L], winslash = "/", mustWork = TRUE)
  eng <- as.character(engine_root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""))[1L]
  if (!nzchar(eng)) eng <- getwd()
  for (f in c(
    "R/utils.R", "R/pub_figure_export.R", "R/pub_delivery_prune.R",
    "R/pub_xlsx_surgical.R", "R/pub_xlsx_force_times.R"
  )) {
    p <- file.path(eng, f)
    if (file.exists(p)) tryCatch(source(p, local = FALSE), error = function(e) NULL)
  }
  ssd_apply_pub_digits()

  # scrub underscores + Times + three-line
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(
      pub_delivery_scrub_display(summary_root, root = eng),
      error = function(e) warning("pub_delivery_scrub_display: ", conditionMessage(e))
    )
  }

  # HTML entity cleanup in xlsx / md (arrows, dashes).
  # NEVER unescape &lt;/&gt; into raw < > — that breaks OOXML sharedStrings / sheet XML.
  .scrub_entities <- function(txt) {
    txt <- gsub("&#8594;", " to ", txt, fixed = TRUE)
    txt <- gsub("&#8211;", "-", txt, fixed = TRUE)
    txt <- gsub("&#20840;&#38754;&#21463;&#25439;&#21462;&#21521;", "pervasive high disability", txt, fixed = TRUE)
    txt
  }
  tab <- file.path(summary_root, "Tables")
  if (dir.exists(tab) && exists("pub_xlsx_edit_cells", mode = "function")) {
    for (xf in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)) {
      a1 <- tryCatch(
        as.character(openxlsx::read.xlsx(xf, colNames = FALSE, rows = 1, cols = 1)[1, 1]),
        error = function(e) NA_character_
      )
      if (!is.na(a1) && grepl("&#|&lt;|&gt;", a1)) {
        tryCatch(
          pub_xlsx_edit_cells(xf, data.frame(row = 1L, col = 1L, value = .scrub_entities(a1), stringsAsFactors = FALSE)),
          error = function(e) NULL
        )
      }
    }
  }
  md_dir <- file.path(summary_root, "Figures", "image_information")
  if (dir.exists(md_dir)) {
    for (mf in list.files(md_dir, pattern = "\\.md$", full.names = TRUE)) {
      lines <- readLines(mf, warn = FALSE)
      lines2 <- vapply(lines, .scrub_entities, character(1), USE.NAMES = FALSE)
      lines2 <- gsub("centrality_auto", "centrality auto", lines2, fixed = TRUE)
      lines2 <- gsub("_", " ", lines2, fixed = FALSE) # last-resort display scrub in md only if leftover programming tokens
      # undo over-scrub of markdown headers? only replace known bad tokens above; revert blanket _
      # safer: only known tokens
      lines2 <- readLines(mf, warn = FALSE)
      lines2 <- vapply(lines2, .scrub_entities, character(1), USE.NAMES = FALSE)
      lines2 <- gsub("centrality_auto", "centrality auto", lines2, fixed = TRUE)
      writeLines(lines2, mf)
    }
  }

  # Methods + software versions (no date stamp)
  ssd_write_methods_md(
    file.path(summary_root, "Methods_statistical_analysis.md"),
    n_total = n_total,
    n_lca = n_lca,
    entropy = entropy,
    cs_summary = cs_summary
  )
  ssd_write_software_versions(file.path(summary_root, "Methods_software_versions.txt"))

  gate <- ssd_pub_p0_gate(summary_root)
  if (!isTRUE(gate$ok)) {
    stop("ssd_pub_p0_gate FAIL:\n- ", paste(gate$fails, collapse = "\n- "), call. = FALSE)
  }

  # ensure figure formats
  if (exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(
      pub_figure_ensure_formats(file.path(summary_root, "Figures"), config = list(
        pub_figures = list(export_png = FALSE, export_tiff = FALSE)
      )),
      error = function(e) NULL
    )
  }

  # optional midterm copy-in (skip if already in summary_root)
  if (!is.null(midterm_pdf) && file.exists(midterm_pdf)) {
    dest_mt <- file.path(summary_root, basename(midterm_pdf))
    if (!identical(normalizePath(midterm_pdf, winslash = "/", mustWork = FALSE),
                   normalizePath(dest_mt, winslash = "/", mustWork = FALSE))) {
      file.copy(midterm_pdf, dest_mt, overwrite = TRUE)
    }
  }

  # structural QC → archive dir (not delivery root)
  if (isTRUE(run_struct_qc)) {
    qc <- file.path(eng, "run/pub/run_pub_qc_after_project.R")
    if (file.exists(qc)) {
      ws <- paste0(summary_root, "_delivery_workspace")
      dir.create(ws, recursive = TRUE, showWarnings = FALSE)
      out <- tryCatch(
        system2("Rscript", c(qc, "--project", summary_root), stdout = TRUE, stderr = TRUE),
        error = function(e) conditionMessage(e)
      )
      writeLines(as.character(out), file.path(ws, "pub_qc_stdout.txt"))
    }
  }

  # prune whitelist
  if (exists("pub_prune_delivery_root", mode = "function")) {
    tryCatch(
      pub_prune_delivery_root(summary_root),
      error = function(e) warning("pub_prune_delivery_root: ", conditionMessage(e))
    )
  }

  invisible(summary_root)
}
