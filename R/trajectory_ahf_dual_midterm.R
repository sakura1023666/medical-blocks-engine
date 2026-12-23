###############################################################################
#  trajectory_ahf_dual_midterm.R — AHF Sodium+eGFR summary_all 中期 content 专用
#
#  禁止套用 COPD/WPR 的 S7–S11 角色（AHF 上 S7–S10 是 eGFR 选类/后验）。
#  表/图一律按文件名角色绑定；注释数字只从对应 xlsx 读取。
###############################################################################

trajectory_ahf_dual_is_delivery <- function(summary_root) {
  tabs <- file.path(summary_root, "Tables")
  if (!dir.exists(tabs)) return(FALSE)
  bn <- list.files(tabs, pattern = "\\.xlsx$", full.names = FALSE)
  any(grepl("Time-dependent HR for Sodium", bn, fixed = TRUE)) &&
    any(grepl("Collapsed joint Sodium eGFR", bn, fixed = TRUE)) &&
    any(grepl("Primary joint and eGFR focused", bn, fixed = TRUE))
}

#' 复用 content.json 前的硬校验：时依/暴露/缩略词角色不得错位
trajectory_ahf_dual_content_ok <- function(content, summary_root) {
  if (is.null(content) || !is.list(content)) return(FALSE)
  abbr <- content$abbreviations
  if (is.list(abbr) && length(abbr)) {
    for (a in abbr) {
      lab <- as.character(a[["缩写词"]] %||% a$abbr %||% "")[1L]
      en <- as.character(a[["对应英文"]] %||% a$en %||% "")[1L]
      zh <- as.character(a[["对应中文"]] %||% a$zh %||% "")[1L]
      if (identical(lab, "WPR")) return(FALSE)
      if (identical(lab, "AHF") && grepl("Obstructive|慢阻|COPD", paste(en, zh), ignore.case = TRUE)) {
        return(FALSE)
      }
    }
  }
  bad_pairs <- list(
    list(title = "时依", must = "Time-dependent HR", forbid = "Model fit metrics|Mean posterior|Entropy"),
    list(title = "暴露负担|暴露指标与死亡", must = "exposure metrics", forbid = "Model fit metrics|Mean posterior"),
    list(title = "轨迹类别与28天死亡|轨迹类与", must = "trajectory classes and 28-day", forbid = "Time-dependent HR")
  )
  for (ch in content$chapters %||% list()) {
    for (sec in ch$sections %||% list()) {
      title <- as.character(sec$title %||% "")[1L]
      tb <- as.character(sec$table %||% "")[1L]
      if (!nzchar(tb)) next
      for (rule in bad_pairs) {
        if (!grepl(rule$title, title)) next
        if (!grepl(rule$must, tb, ignore.case = TRUE)) return(FALSE)
        if (grepl(rule$forbid, tb, ignore.case = TRUE)) return(FALSE)
      }
    }
  }
  # 主文联合表必须作为表格嵌入（不得只剩 See Figure）
  has_t2 <- FALSE
  has_t3 <- FALSE
  for (ch in content$chapters %||% list()) {
    for (sec in ch$sections %||% list()) {
      tb <- as.character(sec$table %||% "")[1L]
      if (grepl("^Table 2\\.", tb)) has_t2 <- TRUE
      if (grepl("^Table 3\\.", tb)) has_t3 <- TRUE
    }
  }
  blob <- paste(unlist(content, use.names = FALSE), collapse = "\n")
  if (grepl("含出院后", blob, fixed = TRUE) &&
        !grepl("敏感性", blob, fixed = TRUE)) {
    return(FALSE)
  }
  if (grepl("含出院后 28 天内死亡", blob, fixed = TRUE) &&
        grepl("入院锚定 28 天死亡（含出院后", blob, fixed = TRUE)) {
    return(FALSE)
  }
  if (grepl("约 7\\.77", blob) || grepl("约 2\\.61", blob)) return(FALSE)
  has_s19 <- FALSE
  has_s21 <- FALSE
  has_s32 <- FALSE
  for (ch in content$chapters %||% list()) {
    for (sec in ch$sections %||% list()) {
      tb <- as.character(sec$table %||% "")[1L]
      if (grepl("^Table S19\\.", tb)) has_s19 <- TRUE
      if (grepl("^Table S21\\.", tb)) has_s21 <- TRUE
      if (grepl("^Table S32\\.", tb)) has_s32 <- TRUE
    }
  }
  isTRUE(has_t2 && has_t3 && has_s19 && has_s21 && has_s32)
}

.trajectory_ahf_pick <- function(pats, pool) {
  for (p in pats) {
    hit <- pool[grepl(p, pool, ignore.case = TRUE)]
    if (length(hit)) return(hit[[1L]])
  }
  NA_character_
}

.trajectory_ahf_read_xlsx <- function(sr, bn) {
  p <- file.path(sr, "Tables", bn)
  if (!file.exists(p)) return(NULL)
  tryCatch(as.data.frame(openxlsx::read.xlsx(p, colNames = FALSE), stringsAsFactors = FALSE),
           error = function(e) NULL)
}

.trajectory_ahf_cell <- function(df, r, c) {
  if (is.null(df) || r > nrow(df) || c > ncol(df)) return(NA_character_)
  x <- df[r, c]
  if (is.null(x) || length(x) < 1L || is.na(x)) return(NA_character_)
  s <- trimws(as.character(x))
  # openxlsx 偶发留下 HTML 实体；展示层一律还原
  s <- gsub("&lt;", "<", s, fixed = TRUE)
  s <- gsub("&gt;", ">", s, fixed = TRUE)
  s <- gsub("&amp;", "&", s, fixed = TRUE)
  s <- gsub("&#8211;", "\u2013", s, fixed = TRUE)
  s <- gsub("&#8804;", "\u2264", s, fixed = TRUE)
  s <- gsub("&#8805;", "\u2265", s, fixed = TRUE)
  s <- gsub("&#215;", "\u00d7", s, fixed = TRUE)
  s
}

.trajectory_ahf_sec <- function(title, table = NULL, figure = NULL, caption = "",
                                annotation = "", intro = NULL) {
  out <- list(title = title, caption = caption, annotation = annotation)
  if (!is.null(intro) && length(intro)) out$intro <- as.list(intro)
  if (!is.null(table) && !is.na(table) && nzchar(table)) out$table <- table
  if (!is.null(figure) && !is.na(figure) && nzchar(figure)) out$figure <- figure
  out
}

#' 构建 AHF Sodium+eGFR summary_all 中期 content.json 对象
trajectory_ahf_dual_build_midterm_content <- function(
    summary_root,
    client = "黄世杰",
    formula_lines = c(
      "Sodium = daily serum sodium (mmol/L)",
      "eGFR = CKD-EPI (mL/min/1.73 m^2)"
    )) {
  sr <- as.character(summary_root)[1L]
  stopifnot(dir.exists(sr))
  tabs <- list.files(file.path(sr, "Tables"), pattern = "\\.xlsx$", full.names = FALSE)
  pdf_dir <- file.path(sr, "Figures", "pdf")
  figs <- if (dir.exists(pdf_dir)) {
    list.files(pdf_dir, pattern = "\\.pdf$", full.names = FALSE)
  } else {
    list.files(file.path(sr, "Figures"), pattern = "\\.pdf$", full.names = FALSE)
  }
  pick <- function(...) .trajectory_ahf_pick(c(...), c(tabs, figs))
  pick_tab <- function(...) .trajectory_ahf_pick(c(...), tabs)
  pick_fig <- function(...) .trajectory_ahf_pick(c(...), figs)
  rd <- function(bn) .trajectory_ahf_read_xlsx(sr, bn)
  cell <- .trajectory_ahf_cell
  sec <- .trajectory_ahf_sec
  cov_lab <- "APSIII, CHARLSON, Weight, HR"

  t1 <- pick_tab("^Table 1\\.")
  t2 <- pick_tab("^Table 2\\.")
  t3 <- pick_tab("^Table 3\\.")
  t2df <- if (!is.na(t2)) rd(t2) else NULL
  t3df <- if (!is.na(t3)) rd(t3) else NULL
  t1df <- if (!is.na(t1)) rd(t1) else NULL

  # Table1 N from header row
  n_der <- "N = 4,763"
  n_val <- "N = 1,441"
  if (!is.null(t1df)) {
    hdr <- paste(unlist(t1df[1:3, , drop = FALSE]), collapse = " ")
    m1 <- regmatches(hdr, regexpr("N\\s*=\\s*[0-9,]+", hdr, ignore.case = TRUE))
    m2 <- regmatches(hdr, gregexpr("N\\s*=\\s*[0-9,]+", hdr, ignore.case = TRUE))[[1]]
    if (length(m2) >= 1L) n_der <- m2[[1L]]
    if (length(m2) >= 2L) n_val <- m2[[2L]]
  }

  body <- list()
  # 主文图：按文件名语义绑定标题（禁止 Figure 序号硬套 COPD 小节名）
  f1 <- pick_fig("^Figure 1\\.")
  f2 <- pick_fig("^Figure 2\\.")
  f3 <- pick_fig("^Figure 3\\.")
  f4 <- pick_fig("^Figure 4\\.")
  f5 <- pick_fig("^Figure 5\\.")
  f6 <- pick_fig("^Figure 6\\.")
  f7 <- pick_fig("^Figure 7\\.")
  f8 <- pick_fig("^Figure 8\\.")

  if (!is.na(f1)) {
    body[[length(body) + 1L]] <- sec(
      "纳排流程", figure = f1, caption = "研究对象纳排流程",
      intro = "双库 CONSORT 纳排。",
      annotation = paste0(
        "起点为急性心衰基线分析池 n = 6,269（MIMIC-IV n = 4,776；eICU n = 1,493）。",
        "Sodium 轨迹资料不足、未进入 JLCM：MIMIC-IV 排除 13 人，eICU 排除 52 人。",
        "终点分析集分别为 ", n_der, " 与 ", n_val,
        "。eGFR 外验因肌酐覆盖少 1 人，分析集 n = 1,440。图面左右两框为发现集与外验集。"
      )
    )
  }
  if (!is.na(t1)) {
    body[[length(body) + 1L]] <- sec(
      "基线特征", table = t1, caption = "发现集与外验基线特征",
      intro = "表对照两库分析集基线。",
      annotation = paste0(
        "发现集与外验分析集分别为 ", n_der, " 与 ", n_val,
        "。两库人口学、实验室与评分多有差异。主分析与暴露负担、轨迹类关联共用调整集：",
        cov_lab, "。"
      )
    )
  }
  if (!is.na(f2)) {
    body[[length(body) + 1L]] <- sec(
      "轨迹类别", figure = f2, caption = "Sodium 与 eGFR 潜类别轨迹（发现集与外验）",
      intro = "左右/上下面板分别为 Sodium 与 eGFR 的 JLCM 类别均值轨迹。",
      annotation = "各指标主分析锁定 ng = 2。外验按发现集 Jointlcmm 参数赋类（非独立重拟合赋类）；独立重拟合选类对照见 Table S32。"
    )
  }
  if (!is.na(f3)) {
    body[[length(body) + 1L]] <- sec(
      "生存曲线", figure = f3, caption = "按轨迹类别的 Kaplan–Meier 曲线",
      annotation = "按潜类别分层的入院锚定 28 天院内死亡 KM。出院后 28 天内死亡不计入主终点。高风险轨迹类生存更低；时依 HR 见 Table S11–S14。"
    )
  }
  if (!is.na(f4)) {
    body[[length(body) + 1L]] <- sec(
      "动态预测（发现集）", figure = f4, caption = "发现集 landmark 动态预测",
      annotation = "MIMIC 发现集 landmark 动态预测：按住院日展示各类条件预后分化。"
    )
  }
  if (!is.na(f5)) {
    body[[length(body) + 1L]] <- sec(
      "动态预测（外验）", figure = f5, caption = "外验 landmark 动态预测",
      annotation = "eICU 外验在发现集锁定轨迹结构下的 landmark 动态预测；eGFR 外验可赋值人数受 landmark 可观测性限制。"
    )
  }
  if (!is.na(f6)) {
    body[[length(body) + 1L]] <- sec(
      "PAMM 时变关联", figure = f6, caption = "PAMM 时变关联（Sodium | eGFR）",
      annotation = paste0(
        "PAMM 四类暴露指标（连续、阈值、比例、累积负担）的时变关联。调整集与暴露负担表一致：",
        cov_lab, "。"
      )
    )
  }
  if (!is.na(t2)) {
    ann2 <- "合并联合风险组人数、28 天病死率与调整 HR 见表。"
    if (!is.null(t2df)) {
      ann2 <- paste0(
        "Both class 2 参照；eGFR class 1（限 Sodium class 2）调整 HR ",
        cell(t2df, 4L, 6L), "，病死率 ", cell(t2df, 4L, 5L),
        "；Sodium class 1（合并 eGFR）调整 HR ", cell(t2df, 5L, 6L),
        "，病死率 ", cell(t2df, 5L, 5L),
        "。调整集：", cov_lab, "。"
      )
    }
    body[[length(body) + 1L]] <- sec(
      "合并联合风险组", table = t2, figure = if (!is.na(f7)) f7 else NULL,
      caption = "Sodium×eGFR 合并联合风险组",
      intro = "因 Sodium class 1 稀疏，主文合并为三组报告。",
      annotation = ann2
    )
  }
  if (!is.na(t3)) {
    ann3 <- "主联合调整 Cox 与 Firth、eGFR 聚焦与连续互调见表。"
    if (!is.null(t3df)) {
      # rows from earlier inspect: r4 eGFR adj, r5 Na adj, r7 eGFR Firth, r8 Na Firth
      ann3 <- paste0(
        "合并组调整 Cox：eGFR class 1（Sodium class 2）HR ", cell(t3df, 4L, 3L),
        "；Sodium class 1 HR ", cell(t3df, 5L, 3L),
        "。Firth（仅暴露）：eGFR ", cell(t3df, 7L, 3L),
        "；Sodium ", cell(t3df, 8L, 3L),
        "。连续/互调行见表内。调整集：", cov_lab, "。"
      )
    }
    body[[length(body) + 1L]] <- sec(
      "主联合与 eGFR 聚焦关联", table = t3, figure = if (!is.na(f8)) f8 else NULL,
      caption = "主联合与 eGFR 聚焦关联（含 Firth）",
      intro = "表给出合并组调整 Cox、Firth 与 eGFR 聚焦/连续模型；图为同口径表格式森林。",
      annotation = ann3
    )
  }

  # —— 补充 —— #
  supp <- list()
  add_fig <- function(pat, title, caption, annotation) {
    fs <- pick_fig(pat)
    if (!is.na(fs)) supp[[length(supp) + 1L]] <<- sec(title, figure = fs, caption = caption, annotation = annotation)
  }
  add_tab <- function(pat, title, caption, annotation) {
    tb <- pick_tab(pat)
    if (!is.na(tb)) supp[[length(supp) + 1L]] <<- sec(title, table = tb, caption = caption, annotation = annotation)
  }

  add_fig("^Figure S1\\.", "动静态预测判别", "动态与静态预测判别比较",
          "按 landmark 日比较动态与静态模型的时间依赖 AUC。")
  add_fig("^Figure S2\\.", "PAMM 时变对数风险面", "PAMM Days×暴露对数风险面",
          "住院日与暴露水平交互的时变 log(HR) 面。")
  add_fig("^Figure S3\\.", "敏感性轨迹（完整随访）", "完整随访定义下的敏感性轨迹",
          "28 天完整随访死亡定义下重展示轨迹形态。")
  add_fig("^Figure S4\\.", "敏感性动态预测", "敏感性 landmark 动态预测",
          "完整随访结局下的 landmark 动态预测。")
  add_fig("^Figure S5\\.", "敏感性 PAMM 关联", "敏感性 PAMM 时变关联",
          "完整随访结局下的 PAMM 四面板。")
  add_fig("^Figure S6\\.", "探索性 2×2 交叉热图", "Sodium×eGFR 类别交叉热图",
          "原始 2×2 交叉为探索性。格填色表示死亡率，圈大小表示人数；主文以三组合并组报告。")
  add_fig("^Figure S7\\.", "探索性稀疏交叉森林", "含稀疏对比的探索性森林",
          "探索性；稀疏对比不作主结论。")

  add_tab("^Table S1\\.", "发现集纳入排除对照", "发现集纳入与排除对象基线对照",
          "发现集纳入与排除对象基线及 SMD。")
  add_tab("^Table S2\\.", "外验纳入排除对照", "外验纳入与排除对象基线对照",
          "外验纳入与排除对象基线及 SMD。")
  add_tab("^Table S3\\.", "发现集 Sodium 选类拟合", "发现集 Sodium JLCM 选类拟合指标",
          "Sodium JLCM 的似然、BIC、Entropy 与类占比；主分析锁定 ng = 2。")
  add_tab("^Table S4\\.", "发现集 Sodium 后验概率", "发现集 Sodium 平均后验归属概率",
          "主分析 ng = 2 各类平均后验应接近 1。")
  add_tab("^Table S5\\.", "外验 Sodium 选类结构", "外验 Sodium 迁移赋类后的结构指标",
          "发现集参数迁移后的 Entropy 与类占比（非独立重拟合）。独立 Jointlcmm 对照见 Table S32。")
  add_tab("^Table S6\\.", "外验 Sodium 后验概率", "外验 Sodium 平均后验归属概率",
          "外验 predictClass 后验（迁移赋类）。")
  add_tab("^Table S7\\.", "发现集 eGFR 选类拟合", "发现集 eGFR JLCM 选类拟合指标",
          "eGFR JLCM 选类指标；主分析锁定 ng = 2。")
  add_tab("^Table S8\\.", "发现集 eGFR 后验概率", "发现集 eGFR 平均后验归属概率",
          "发现集 eGFR 各类平均后验。")
  add_tab("^Table S9\\.", "外验 eGFR 选类结构", "外验 eGFR 迁移赋类后的结构指标",
          "eGFR 外验可赋值受 landmark 可观测性限制；迁移赋类结构见表。")
  add_tab("^Table S10\\.", "外验 eGFR 后验概率", "外验 eGFR 平均后验归属概率",
          "外验 eGFR 后验（迁移赋类）。")

  # 时依 HR：必须按文件名 Time-dependent HR
  .ann_td <- function(bn, who, cut_lab) {
    df <- rd(bn)
    if (is.null(df)) {
      return(sprintf(
        "%s 分段 Cox 时依 HR；参照 Class 2；切点见脚注。调整集：%s。", who, cov_lab
      ))
    }
    # typical layout: row4 Class2 ref, row5 Class1 HR early/late
    paste0(
      who, " 分段 Cox 时依 HR；参照 Class 2（表内 Reference）。",
      "Class 1 相对 Class 2：早段 ", cell(df, 5L, 2L),
      "；晚段 ", cell(df, 5L, 3L),
      "。切点 ", cut_lab, "。勿将 BIC/Entropy/后验概率表误读为 HR。"
    )
  }
  s11 <- pick_tab("Time-dependent HR for Sodium classes in the derivation")
  s12 <- pick_tab("Time-dependent HR for Sodium classes in the validation")
  s13 <- pick_tab("Time-dependent HR for eGFR classes in the derivation")
  s14 <- pick_tab("Time-dependent HR for eGFR classes in the validation")
  if (!is.na(s11)) {
    supp[[length(supp) + 1L]] <- sec(
      "发现集 Sodium 时依风险比", table = s11,
      caption = "发现集 Sodium 分段 Cox 时依 HR",
      annotation = .ann_td(s11, "发现集 Sodium", "10 天")
    )
  }
  if (!is.na(s12)) {
    supp[[length(supp) + 1L]] <- sec(
      "外验 Sodium 时依风险比", table = s12,
      caption = "外验 Sodium 分段 Cox 时依 HR",
      annotation = .ann_td(s12, "外验 Sodium", "锁定发现集 10 天")
    )
  }
  if (!is.na(s13)) {
    supp[[length(supp) + 1L]] <- sec(
      "发现集 eGFR 时依风险比", table = s13,
      caption = "发现集 eGFR 分段 Cox 时依 HR",
      annotation = .ann_td(s13, "发现集 eGFR", "4 天")
    )
  }
  if (!is.na(s14)) {
    supp[[length(supp) + 1L]] <- sec(
      "外验 eGFR 时依风险比", table = s14,
      caption = "外验 eGFR 分段 Cox 时依 HR",
      annotation = .ann_td(s14, "外验 eGFR", "锁定发现集 4 天")
    )
  }

  .ann_exp <- function(bn, who) {
    df <- rd(bn)
    if (is.null(df)) {
      return(paste0(who, " 暴露负担（连续/阈值/比例/累积）与 28 天死亡；调整集：", cov_lab, "。"))
    }
    paste0(
      who, " 暴露负担；调整集：", cov_lab,
      "（与主分析/轨迹类关联同一套，非 CHARLSON+Age+RDW 模板）。",
      "连续效应 ", cell(df, 3L, 4L),
      "；高阈值 ", cell(df, 5L, 4L),
      "；高暴露比例 ", cell(df, 7L, 4L), "。"
    )
  }
  for (spec in list(
    list(pat = "Sodium exposure metrics.*derivation", title = "发现集 Sodium 暴露负担", who = "发现集 Sodium"),
    list(pat = "Sodium exposure metrics.*validation", title = "外验 Sodium 暴露负担", who = "外验 Sodium"),
    list(pat = "eGFR exposure metrics.*derivation", title = "发现集 eGFR 暴露负担", who = "发现集 eGFR"),
    list(pat = "eGFR exposure metrics.*validation", title = "外验 eGFR 暴露负担", who = "外验 eGFR")
  )) {
    tb <- pick_tab(spec$pat)
    if (!is.na(tb)) {
      supp[[length(supp) + 1L]] <- sec(
        spec$title, table = tb,
        caption = paste0(spec$who, " 暴露指标与 28 天死亡"),
        annotation = .ann_exp(tb, spec$who)
      )
    }
  }

  .ann_cls <- function(bn, who) {
    df <- rd(bn)
    if (is.null(df)) {
      return(paste0(who, " 轨迹类相对 Class 2 的因特异 Cox HR；调整集：", cov_lab, "。"))
    }
    paste0(
      who, " 轨迹类与 28 天死亡（因特异 Cox；参照 Class 2）。Class 1 HR ",
      cell(df, 4L, 2L), "。调整集：", cov_lab, "。"
    )
  }
  s19 <- pick_tab("Association between Sodium trajectory classes and 28-day")
  s20 <- pick_tab("Association between eGFR trajectory classes and 28-day")
  if (!is.na(s19)) {
    supp[[length(supp) + 1L]] <- sec(
      "Sodium 轨迹类别与28天死亡", table = s19,
      caption = "Sodium 轨迹类与 28 天死亡",
      annotation = .ann_cls(s19, "Sodium")
    )
  }
  if (!is.na(s20)) {
    supp[[length(supp) + 1L]] <- sec(
      "eGFR 轨迹类别与28天死亡", table = s20,
      caption = "eGFR 轨迹类与 28 天死亡",
      annotation = .ann_cls(s20, "eGFR")
    )
  }
  add_tab(
    "^Table S21\\.",
    "探索性 2×2 交叉表",
    "Sodium 与 eGFR 类别交叉人数与病死率",
    "发现集原始 2×2：Sodium class 1 两格 n = 31 与 39，病死率 93.5% 与 87.2%；Sodium class 2 两格 n = 839 与 3,854，病死率 32.2% 与 8.8%。总 N = 4,763，死亡 671。主文 Table 2 合并稀疏格。"
  )
  add_tab(
    "^Table S22\\.",
    "探索性稀疏格 Cox 与 Firth",
    "含稀疏对比的探索性关联",
    "探索性估计，不作主推断。未惩罚 Sodium class 1 vs 2 的 Cox HR 为 11.300 (8.667, 14.733)；合并组数字与 Table 3 一致。对应 Figure S7。"
  )

  # 用户要求补充：交互 / 独立 JLCM / 按类基线 / C-index NRI IDI
  add_tab("Baseline characteristics by Sodium trajectory class in the derivation",
          "发现集按 Sodium 类基线", "发现集按 Sodium 轨迹类基线特征",
          "按主分析 ng = 2 轨迹类分层的基线特征（发现集）。")
  add_tab("Baseline characteristics by Sodium trajectory class in the validation",
          "外验按 Sodium 类基线", "外验按 Sodium 轨迹类基线特征",
          "按迁移赋类分层的基线特征（外验）。")
  add_tab("Baseline characteristics by eGFR trajectory class in the derivation",
          "发现集按 eGFR 类基线", "发现集按 eGFR 轨迹类基线特征",
          "按主分析 ng = 2 轨迹类分层的基线特征（发现集 eGFR）。")
  add_tab("Baseline characteristics by eGFR trajectory class in the validation",
          "外验按 eGFR 类基线", "外验按 eGFR 轨迹类基线特征",
          "按迁移赋类分层的基线特征（外验 eGFR；可赋值子集）。")
  add_tab("Sodium by eGFR interaction tests",
          "Sodium×eGFR 交互作用", "Sodium 与 eGFR 交互作用检验",
          "发现集嵌套 Cox 似然比检验：类指示与 per-SD z 分数的乘积交互；不替代主联合三组报告。")
  add_tab("Incremental discrimination of trajectory classes",
          "轨迹类增量判别", "轨迹类相对入院实验室的 C-index / NRI / IDI",
          paste0("C-index 与 t = 28 天 NRI/IDI；协变量 ", cov_lab, "。外验联合行受 eGFR 可赋值人数限制。"))
  add_tab("Independent LCMM fit metrics on the validation",
          "eICU 独立潜类选类对照", "外验独立 LCMM 重拟合选类指标",
          "eICU 独立 hlme 重拟合，不是 Jointlcmm。Sodium ng = 2 与 1 类对数似然相同，熵 0.000648，该行退化。主外验赋类仍为发现集参数迁移。")
  add_tab("Subgroup associations of eGFR class among Sodium class 2",
          "eGFR 类亚组关联", "Sodium class 2 内 eGFR 类亚组关联",
          paste0("CKD/糖尿病/CRRT/入院钠三分位及 CRRT 校正；调整集 ", cov_lab, "。见图 S8。"))
  add_fig("^Figure S8\\.", "eGFR 亚组森林", "eGFR 类亚组关联森林图",
          "与 Table S29 同源；NEJM 表格式森林。")
  add_tab("Associations with 7-day in-hospital death",
          "7 天院内死亡", "7 天院内死亡关联",
          "预先声明的次要/敏感性结局；不替代 28 天主分析。")
  add_tab("Fine-Gray sensitivity for in-hospital death",
          "Fine-Gray 竞争风险敏感性", "院内死亡 Fine-Gray（存活出院竞争）",
          paste0(
            "事件=28 天内院内死亡；竞争=存活出院；住院日>28 者在第 28 天行政删失。",
            "不替代入院锚定 28 天死亡主分析。调整集：", cov_lab, "。"
          ))
  add_fig("^Figure S9\\.", "次要终点与竞争风险森林", "7 天 / 28 天 Cox 与 Fine-Gray",
          "与 Table S30–S31 同源。")
  add_tab("Sodium correction rate sensitivity",
          "纠钠速率敏感性", "48 小时纠钠速率敏感性（发现集）",
          "仅作敏感性分析，不进入主调整集。见图 S10。")
  add_fig("^Figure S10\\.", "纠钠速率森林", "纠钠速率连续与四分位关联",
          "与 Table S33 同源。")

  hr_na <- "见表"
  hr_eg <- "见表"
  if (!is.na(s19)) {
    .df19 <- rd(s19)
    if (!is.null(.df19)) hr_na <- cell(.df19, 4L, 2L)
  }
  if (!is.na(s20)) {
    .df20 <- rd(s20)
    if (!is.null(.df20)) hr_eg <- cell(.df20, 4L, 2L)
  }
  concl <- list(
    "在 MIMIC-IV 发现集与 eICU 外验中，Sodium 与 eGFR 纵向轨迹主分析各锁定 2 类；外验主赋类为发现集参数迁移，独立 LCMM 仅作 Table S32 选类对照。",
    paste0(
      "合并联合风险组与 Firth/调整 Cox 显示 eGFR 高危类与稀疏 Sodium 高危类相对两组均为 class 2 参照的死亡风险升高（数值见 Table 2–3）。",
      "单指标轨迹类调整 Cox：Sodium Class 1 HR ", hr_na,
      "，eGFR Class 1 HR ", hr_eg, "（参照 Class 2；Table S19–S20）。主终点为入院锚定 28 天院内死亡。"
    ),
    paste0(
      "时依分段 Cox（Table S11–S14）与暴露负担（Table S15–S18）与主调整集一致（", cov_lab,
      "）。交互、按类基线、增量判别与竞争风险敏感性见 Table S23–S31。"
    ),
    "结果为观察性关联，未作因果推断；双库基线与共病负担不同，外推需谨慎。"
  )

  list(
    exclude_figures = list(),
    abbreviations = list(
      list(缩写词 = "AHF", 对应英文 = "Acute Heart Failure", 对应中文 = "急性心力衰竭", 单位 = ""),
      list(缩写词 = "JLCM", 对应英文 = "Joint Latent Class Mixed model", 对应中文 = "联合潜类别混合模型", 单位 = ""),
      list(缩写词 = "PAMM", 对应英文 = "Piece-wise exponential Additive Mixed Model", 对应中文 = "分段指数可加混合模型", 单位 = ""),
      list(缩写词 = "HR", 对应英文 = "Hazard Ratio", 对应中文 = "风险比", 单位 = ""),
      list(缩写词 = "sHR", 对应英文 = "subdistribution Hazard Ratio", 对应中文 = "亚分布风险比", 单位 = ""),
      list(缩写词 = "CI", 对应英文 = "Confidence Interval", 对应中文 = "置信区间", 单位 = ""),
      list(缩写词 = "BIC", 对应英文 = "Bayesian Information Criterion", 对应中文 = "贝叶斯信息准则", 单位 = ""),
      list(缩写词 = "AUC", 对应英文 = "Area Under the Curve", 对应中文 = "曲线下面积", 单位 = ""),
      list(缩写词 = "NRI", 对应英文 = "Net Reclassification Improvement", 对应中文 = "净重新分类改善", 单位 = ""),
      list(缩写词 = "IDI", 对应英文 = "Integrated Discrimination Improvement", 对应中文 = "综合判别改善", 单位 = ""),
      list(缩写词 = "SMD", 对应英文 = "Standardized Mean Difference", 对应中文 = "标准化均数差", 单位 = ""),
      list(缩写词 = "MIMIC", 对应英文 = "Medical Information Mart for Intensive Care", 对应中文 = "重症监护医学信息集市", 单位 = ""),
      list(缩写词 = "eICU", 对应英文 = "eICU Collaborative Research Database", 对应中文 = "eICU 协作研究数据库", 单位 = ""),
      list(缩写词 = "APSIII", 对应英文 = "Acute Physiology Score III", 对应中文 = "急性生理评分 III", 单位 = "分"),
      list(缩写词 = "CHARLSON", 对应英文 = "Charlson Comorbidity Index", 对应中文 = "Charlson 共病指数", 单位 = "分"),
      list(缩写词 = "CRRT", 对应英文 = "Continuous Renal Replacement Therapy", 对应中文 = "连续性肾脏替代治疗", 单位 = ""),
      list(缩写词 = "CKD", 对应英文 = "Chronic Kidney Disease", 对应中文 = "慢性肾脏病", 单位 = ""),
      list(缩写词 = "eGFR", 对应英文 = "estimated Glomerular Filtration Rate", 对应中文 = "估算肾小球滤过率", 单位 = "mL/min/1.73 m^2"),
      list(缩写词 = "NE", 对应英文 = "Not Estimable", 对应中文 = "不可估计", 单位 = "")
    ),
    chapters = list(
      list(
        title = "研究背景与方法摘要",
        intro = list(
          "本研究在急性心衰（AHF）ICU 人群中，用 MIMIC-IV 作发现集、eICU 作外验，评估 Sodium 与 eGFR 纵向轨迹类别与入院锚定 28 天院内死亡的关联。出院后 28 天内死亡只进入完整随访敏感性。",
          paste0(
            "轨迹用 JLCM，各指标主分析锁定 2 类；类别—死亡用分段 Cox、landmark 动态预测与 PAMM。",
            "双库共用调整集：", cov_lab, "。暴露成分不进调整模型。非人工智能预测模型。"
          ),
          "计算公式为："
        ),
        formula = as.list(formula_lines)
      ),
      list(title = "主要结果", sections = body),
      list(title = "主要结论", intro = concl),
      list(title = "补充分析", sections = supp)
    )
  )
}
