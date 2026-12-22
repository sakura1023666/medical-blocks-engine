###############################################################################
#  trajectory_fcimb_single_db_midterm.R
#  单库轨迹预后中期 content.json（按本交付 Table/Figure 角色取数，禁止套双库 COPD 角色）
###############################################################################

.tfcm_xlsx <- function(sr, bn) {
  if (is.null(bn) || is.na(bn) || !nzchar(bn)) return(NULL)
  p <- file.path(sr, "Tables", bn)
  if (!file.exists(p)) return(NULL)
  tryCatch(
    as.data.frame(openxlsx::read.xlsx(p, colNames = FALSE), stringsAsFactors = FALSE),
    error = function(e) NULL
  )
}

.tfcm_cell <- function(df, r, c) {
  if (is.null(df) || r > nrow(df) || c > ncol(df)) return("")
  x <- df[r, c]
  if (is.null(x) || length(x) < 1L || is.na(x)) return("")
  x <- trimws(as.character(x))
  x <- gsub("&lt;", "<", x, fixed = TRUE)
  x <- gsub("&gt;", ">", x, fixed = TRUE)
  x <- gsub("&amp;", "&", x, fixed = TRUE)
  x <- gsub("&#8225;", "‡", x, fixed = TRUE)
  x <- gsub("&#8804;", "≤", x, fixed = TRUE)
  x <- gsub("&#8805;", "≥", x, fixed = TRUE)
  x
}

.tfcm_find_row <- function(df, pat, col = 1L, fixed = FALSE) {
  if (is.null(df) || !nrow(df)) return(NA_integer_)
  hit <- if (isTRUE(fixed)) {
    grep(pat, as.character(df[[col]]), fixed = TRUE)
  } else {
    grep(pat, as.character(df[[col]]), ignore.case = TRUE)
  }
  if (!length(hit)) NA_integer_ else hit[[1L]]
}

.tfcm_pick <- function(pats, pool) {
  for (p in pats) {
    hit <- pool[grepl(p, pool, ignore.case = TRUE)]
    if (length(hit)) return(hit[[1L]])
  }
  NA_character_
}

.tfcm_n_from <- function(txt) {
  txt <- as.character(txt)[1L]
  m <- regmatches(txt, regexpr("(?i)(?:N|n)\\s*=\\s*[0-9][0-9,]*", txt, perl = TRUE))
  if (length(m) && nzchar(m[[1L]])) {
    d <- regmatches(m[[1L]], regexpr("[0-9][0-9,]*", m[[1L]]))
    if (length(d)) return(d[[1L]])
  }
  m2 <- regmatches(txt, gregexpr("[0-9][0-9,]*", txt))[[1L]]
  if (length(m2)) m2[[length(m2)]] else ""
}

.tfcm_sec <- function(title, table = NULL, figure = NULL, caption = "",
                      annotation = "", intro = NULL) {
  out <- list(title = title, caption = caption, annotation = annotation)
  if (!is.null(intro) && length(intro)) out$intro <- as.list(intro)
  if (!is.null(table) && !is.na(table) && nzchar(table)) out$table <- table
  if (!is.null(figure) && !is.na(figure) && nzchar(figure)) out$figure <- figure
  out
}

#' 单库 fcimb 中期：主图 1–4 + 附表索引 + 附图 S 嵌入
trajectory_fcimb_single_db_midterm_content <- function(
    summary_root,
    index_lab = "FIB4",
    ng = 2L,
    formula_lines = NULL,
    covars = NULL,
    database = "MIMIC-IV",
    pop = NULL) {
  sr <- as.character(summary_root)[1L]
  ix <- as.character(index_lab %||% "FIB4")[1L]
  ix_disp <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(ix)
  } else {
    gsub("_", " ", ix, fixed = TRUE)
  }
  if (identical(toupper(ix), "FIB4")) ix_disp <- "FIB4"
  ng_i <- as.integer(ng)[1L]
  if (!is.finite(ng_i) || ng_i < 2L) ng_i <- 2L
  if (is.null(formula_lines) || !length(formula_lines)) {
    formula_lines <- if (identical(toupper(ix), "FIB4")) {
      "FIB-4 = (Age [years] × AST [U/L]) / (Platelet count [×10⁹/L] × √ALT [U/L])"
    } else {
      sprintf("%s（见 Methods）", ix_disp)
    }
  }
  if (!length(covars)) {
    s4_try <- list.files(file.path(sr, "Tables"), pattern = "^Table S4\\.", full.names = TRUE)
    if (length(s4_try)) {
      df4 <- .tfcm_xlsx(sr, basename(s4_try[[1L]]))
      blob <- paste(unlist(df4), collapse = " ")
      m <- regmatches(blob, regexpr("Adjusted covariates[^=]*=\\s*[^.] +", blob, perl = TRUE))
      # fallback: take the Model2 list after the last colon on the covariate footnote
      hit <- grep("Adjusted covariates", unlist(df4), value = TRUE)
      if (length(hit)) {
        tail <- sub("^.*:\\s*", "", hit[[1L]])
        tail <- sub("[.。]\\s*$", "", tail)
        covars <- trimws(unlist(strsplit(tail, ",")))
        covars <- covars[nzchar(covars)]
      }
    }
  }
  if (length(covars)) {
    covars <- gsub("_", " ", as.character(covars), fixed = TRUE)
    covars <- unique(covars[nzchar(covars)])
  }
  cov_txt <- if (length(covars)) paste(covars, collapse = "、") else "见 Methods 与 Table S4 脚注"
  pop_txt <- if (!is.null(pop) && nzchar(as.character(pop)[1L])) {
    as.character(pop)[1L]
  } else {
    sprintf("ICU 患者（%s）", database)
  }

  tabs <- list.files(file.path(sr, "Tables"), pattern = "\\.xlsx$", full.names = FALSE)
  pdf_dir <- file.path(sr, "Figures", "pdf")
  figs <- if (dir.exists(pdf_dir)) {
    list.files(pdf_dir, pattern = "\\.pdf$", full.names = FALSE)
  } else {
    list.files(file.path(sr, "Figures"), pattern = "\\.pdf$", full.names = FALSE)
  }

  t1 <- .tfcm_pick("^Table 1\\.", tabs)
  s1 <- .tfcm_pick("^Table S1\\.", tabs)
  s2 <- .tfcm_pick("^Table S2\\.", tabs)
  s3 <- .tfcm_pick("^Table S3\\.", tabs)
  s4 <- .tfcm_pick("^Table S4\\.", tabs)
  s5 <- .tfcm_pick("^Table S5\\.", tabs)
  s6 <- .tfcm_pick("^Table S6\\.", tabs)
  f1 <- .tfcm_pick("^Figure 1\\.", figs)
  f2 <- .tfcm_pick("^Figure 2\\.", figs)
  f3 <- .tfcm_pick("^Figure 3\\.", figs)
  f4 <- .tfcm_pick("^Figure 4\\.", figs)
  fs1 <- .tfcm_pick("^Figure S1\\.", figs)
  fs2 <- .tfcm_pick("^Figure S2\\.", figs)
  fs3 <- .tfcm_pick("^Figure S3\\.", figs)
  fs4 <- .tfcm_pick("^Figure S4\\.", figs)
  fs5 <- .tfcm_pick("^Figure S5\\.", figs)
  fs6 <- .tfcm_pick("^Figure S6\\.", figs)

  t1df <- .tfcm_xlsx(sr, t1)
  s1df <- .tfcm_xlsx(sr, s1)
  s2df <- .tfcm_xlsx(sr, s2)
  s3df <- .tfcm_xlsx(sr, s3)
  s4df <- .tfcm_xlsx(sr, s4)
  s5df <- .tfcm_xlsx(sr, s5)
  s6df <- .tfcm_xlsx(sr, s6)

  n_all <- .tfcm_n_from(.tfcm_cell(t1df, 2L, 2L))
  n_c1 <- .tfcm_n_from(.tfcm_cell(t1df, 2L, 3L))
  n_c2 <- .tfcm_n_from(.tfcm_cell(t1df, 2L, 4L))
  r_age <- .tfcm_find_row(t1df, "^Age")
  r_fib <- .tfcm_find_row(t1df, ix_disp, fixed = TRUE)
  if (is.na(r_fib)) r_fib <- .tfcm_find_row(t1df, "^FIB")
  r_mort_h <- .tfcm_find_row(t1df, "28-day mortality")
  r_mort_yes <- if (!is.na(r_mort_h) && r_mort_h + 2L <= nrow(t1df)) r_mort_h + 2L else NA_integer_
  age_all <- if (!is.na(r_age)) .tfcm_cell(t1df, r_age, 2L) else ""
  age_c1 <- if (!is.na(r_age)) .tfcm_cell(t1df, r_age, 3L) else ""
  age_c2 <- if (!is.na(r_age)) .tfcm_cell(t1df, r_age, 4L) else ""
  age_p <- if (!is.na(r_age)) .tfcm_cell(t1df, r_age, 5L) else ""
  fib_all <- if (!is.na(r_fib)) .tfcm_cell(t1df, r_fib, 2L) else ""
  fib_c1 <- if (!is.na(r_fib)) .tfcm_cell(t1df, r_fib, 3L) else ""
  fib_c2 <- if (!is.na(r_fib)) .tfcm_cell(t1df, r_fib, 4L) else ""
  fib_p <- if (!is.na(r_fib)) .tfcm_cell(t1df, r_fib, 5L) else ""
  mort_all <- if (!is.na(r_mort_yes)) .tfcm_cell(t1df, r_mort_yes, 2L) else ""
  mort_c1 <- if (!is.na(r_mort_yes)) .tfcm_cell(t1df, r_mort_yes, 3L) else ""
  mort_c2 <- if (!is.na(r_mort_yes)) .tfcm_cell(t1df, r_mort_yes, 4L) else ""
  mort_p <- if (!is.na(r_mort_h)) .tfcm_cell(t1df, r_mort_h, 5L) else ""

  n_ex <- .tfcm_n_from(.tfcm_cell(s1df, 2L, 2L))
  n_in <- .tfcm_n_from(.tfcm_cell(s1df, 2L, 3L))
  r_s1_fib <- .tfcm_find_row(s1df, ix_disp, fixed = TRUE)
  if (is.na(r_s1_fib)) r_s1_fib <- .tfcm_find_row(s1df, "^FIB")
  s1_fib_in <- if (!is.na(r_s1_fib)) .tfcm_cell(s1df, r_s1_fib, 3L) else ""

  r_s2 <- NA_integer_
  if (!is.null(s2df)) {
    hit <- which(suppressWarnings(as.integer(.tfcm_cell_col(s2df, 1L))) == ng_i)
    if (length(hit)) r_s2 <- hit[[1L]]
  }
  s2_ll <- if (!is.na(r_s2)) .tfcm_cell(s2df, r_s2, 2L) else ""
  s2_bic <- if (!is.na(r_s2)) .tfcm_cell(s2df, r_s2, 3L) else ""
  s2_ent <- if (!is.na(r_s2)) .tfcm_cell(s2df, r_s2, 4L) else ""
  s2_p1 <- if (!is.na(r_s2)) .tfcm_cell(s2df, r_s2, 5L) else ""
  s2_p2 <- if (!is.na(r_s2)) .tfcm_cell(s2df, r_s2, 6L) else ""

  r_s3 <- NA_integer_
  if (!is.null(s3df)) {
    hit <- which(suppressWarnings(as.integer(.tfcm_cell_col(s3df, 1L))) == ng_i)
    if (length(hit)) r_s3 <- hit[[1L]]
  }
  s3_c1 <- if (!is.na(r_s3)) .tfcm_cell(s3df, r_s3, 2L) else ""
  s3_c2 <- if (!is.na(r_s3)) .tfcm_cell(s3df, r_s3, 3L) else ""

  r_s4_c2 <- .tfcm_find_row(s4df, "^Class 2")
  s4_early <- if (!is.na(r_s4_c2)) .tfcm_cell(s4df, r_s4_c2, 2L) else ""
  s4_late <- if (!is.na(r_s4_c2)) .tfcm_cell(s4df, r_s4_c2, 3L) else ""

  s5_cont <- if (!is.null(s5df) && nrow(s5df) >= 3L) .tfcm_cell(s5df, 3L, 4L) else ""
  s5_low <- if (!is.null(s5df) && nrow(s5df) >= 4L) .tfcm_cell(s5df, 4L, 4L) else ""
  s5_high <- if (!is.null(s5df) && nrow(s5df) >= 5L) .tfcm_cell(s5df, 5L, 4L) else ""
  s5_lowp <- if (!is.null(s5df) && nrow(s5df) >= 6L) .tfcm_cell(s5df, 6L, 4L) else ""
  s5_highp <- if (!is.null(s5df) && nrow(s5df) >= 7L) .tfcm_cell(s5df, 7L, 4L) else ""
  s5_lowb <- if (!is.null(s5df) && nrow(s5df) >= 8L) .tfcm_cell(s5df, 8L, 4L) else ""
  s5_highb <- if (!is.null(s5df) && nrow(s5df) >= 9L) .tfcm_cell(s5df, 9L, 4L) else ""
  s5_cut_lo <- if (!is.null(s5df) && nrow(s5df) >= 4L) .tfcm_cell(s5df, 4L, 3L) else ""
  s5_cut_hi <- if (!is.null(s5df) && nrow(s5df) >= 5L) .tfcm_cell(s5df, 5L, 3L) else ""

  r_s6_c2 <- .tfcm_find_row(s6df, "^Class 2")
  s6_hr <- if (!is.na(r_s6_c2)) .tfcm_cell(s6df, r_s6_c2, 2L) else ""

  cut_day <- ""
  if (!is.null(s4df)) {
    foot <- paste(unlist(s4df), collapse = " ")
    mcut <- regmatches(foot, regexpr("cut locked at [0-9]+", foot, ignore.case = TRUE))
    if (length(mcut)) {
      cut_day <- sub(".* ", "", mcut[[1L]])
    } else {
      late <- .tfcm_cell(s4df, 3L, 3L)
      m2 <- regmatches(late, regexpr("[0-9]+", late))
      if (length(m2)) cut_day <- m2[[1L]]
    }
  }
  if (!nzchar(cut_day)) cut_day <- "12"

  body <- list()
  if (!is.na(t1) && nzchar(t1)) {
    body[[length(body) + 1L]] <- .tfcm_sec(
      "基线特征",
      table = t1,
      caption = "分析集按轨迹类的基线特征",
      intro = sprintf("分析集 %s 例，按 JLCM 潜类对照基线。", n_all),
      annotation = paste0(
        "分析集 ", n_all, " 例，Class 1 为 ", n_c1, " 例、Class 2 为 ", n_c2, " 例。",
        "年龄中位数（四分位距）总体 ", age_all, "，Class 1 ", age_c1, "，Class 2 ", age_c2,
        "，类间 P", if (grepl("^<|>", age_p)) age_p else paste0("=", age_p), "。",
        ix_disp, " 总体 ", fib_all, "，Class 1 ", fib_c1, "，Class 2 ", fib_c2,
        "，P", if (grepl("^<|>", fib_p)) fib_p else paste0("=", fib_p), "。",
        "28 天死亡总体 ", mort_all, "，Class 1 ", mort_c1, "，Class 2 ", mort_c2,
        "，P", if (grepl("^<|>", mort_p)) mort_p else paste0("=", mort_p), "。"
      )
    )
  }
  if (!is.na(f1) && nzchar(f1)) {
    body[[length(body) + 1L]] <- .tfcm_sec(
      "轨迹类别",
      figure = f1,
      caption = sprintf("%s 潜类别均值轨迹", ix_disp),
      intro = sprintf("图给出分析集 %s 的 JLCM 类别均值轨迹。", ix_disp),
      annotation = sprintf(
        "主分析锁定 %d 类。Class 1 为 %s 例，Class 2 为 %s 例。曲线为各类拟合均值，纵轴为 %s。选类指标见补充选类表。",
        ng_i, n_c1, n_c2, ix_disp
      )
    )
  }
  if (!is.na(f2) && nzchar(f2)) {
    body[[length(body) + 1L]] <- .tfcm_sec(
      "生存曲线",
      figure = f2,
      caption = "按轨迹类别的分段 Kaplan–Meier 曲线",
      intro = sprintf("生存曲线按入院锚定 28 天死亡绘制，分段切点为第 %s 天。", cut_day),
      annotation = sprintf(
        "Class 2 相对 Class 1 的生存更低。切点第 %s 天与分段 Cox 表一致。分段时依 HR 见补充时依表，全随访因特异 HR 见类别–死亡表。",
        cut_day
      )
    )
  }
  if (!is.na(f3) && nzchar(f3)) {
    body[[length(body) + 1L]] <- .tfcm_sec(
      "动态预测",
      figure = f3,
      caption = "landmark 动态预测",
      intro = "动态预测使用拟合后的联合潜类模型，在预设 landmark 日给出条件死亡风险。",
      annotation = paste0(
        "面板对应 landmark 日。左侧为各类历史轨迹，右侧为预测死亡风险。",
        "动态模型与动静态判别附图中的动态曲线为同一套联合模型预测，静态对照只出现在该附图。"
      )
    )
  }
  if (!is.na(f4) && nzchar(f4)) {
    body[[length(body) + 1L]] <- .tfcm_sec(
      "时变关联",
      figure = f4,
      caption = "PAMM 时变风险比",
      intro = "主文最后一张图为分段指数可加混合模型的时变关联。",
      annotation = paste0(
        "四面板分别给出连续暴露、landmark 分层、时间效应与暴露水平分层的风险比，纵轴为入院锚定 28 天死亡的 HR。",
        "对应数值见表 S5：连续效应 ", s5_cont, "；低阈值 ", s5_low, "；高阈值 ", s5_high, "。"
      )
    )
  }

  supp <- list()
  if (!is.na(fs1) && nzchar(fs1)) {
    supp[[length(supp) + 1L]] <- .tfcm_sec(
      "纳排流程",
      figure = fs1,
      caption = "研究对象纳排流程",
      intro = "纳排以轨迹可分析为界，底部分叉为 28 天死亡与存活。",
      annotation = paste0(
        "排除 ", n_ex, " 例后纳入 ", n_in, " 例，与表 1 分析集一致。",
        "纳入组 28 天死亡 ", mort_all, "。排除组与纳入组基线对照见表 S1。",
        if (nzchar(s1_fib_in)) paste0("纳入组 ", ix_disp, " 为 ", s1_fib_in, "。") else ""
      )
    )
  }
  if (!is.na(fs2) && nzchar(fs2)) {
    supp[[length(supp) + 1L]] <- .tfcm_sec(
      "动静态预测判别",
      figure = fs2,
      caption = "动态与静态预测判别比较",
      intro = "附图比较纳入纵向信息后的动态判别与静态对照。",
      annotation = paste0(
        "动态曲线来自联合潜类模型的 landmark 预测，静态对照为 Weibull。",
        "横轴从首个可估 landmark 起画。曲线上的时间依赖 AUC 与配对比较 P 以图面标注为准。"
      )
    )
  }
  if (!is.na(fs3) && nzchar(fs3)) {
    supp[[length(supp) + 1L]] <- .tfcm_sec(
      "PAMM 时变对数风险面",
      figure = fs3,
      caption = "住院日与暴露的对数风险面",
      intro = "对数风险面补充主文 PAMM 四面板的连续结构。",
      annotation = paste0(
        "横轴为住院日，纵轴为 ", ix_disp, "，颜色为 Log(HR)。",
        "该面与表 S5 的连续及阈值效应同属 PAMM 分析，阈值锁定为 ", s5_cut_lo, " 与 ", s5_cut_hi, "。"
      )
    )
  }
  if (!is.na(fs4) && nzchar(fs4)) {
    supp[[length(supp) + 1L]] <- .tfcm_sec(
      "敏感性轨迹",
      figure = fs4,
      caption = "完整随访定义下的敏感性轨迹",
      intro = "敏感性结局改为 28 天完整随访死亡后重估轨迹。",
      annotation = "类别形态用于核对主分析轨迹是否稳健。主分析类人数见表 1，敏感性图例人数以图面为准。"
    )
  }
  if (!is.na(fs5) && nzchar(fs5)) {
    supp[[length(supp) + 1L]] <- .tfcm_sec(
      "敏感性动态预测",
      figure = fs5,
      caption = "完整随访定义下的 landmark 动态预测",
      intro = "同一完整随访结局下重做 landmark 动态预测。",
      annotation = "面板仍为预设 landmark 日，用于对照主文动态预测的条件风险分化方向。"
    )
  }
  if (!is.na(fs6) && nzchar(fs6)) {
    supp[[length(supp) + 1L]] <- .tfcm_sec(
      "敏感性时变关联",
      figure = fs6,
      caption = "完整随访定义下的 PAMM 时变关联",
      intro = "完整随访结局下的 PAMM 四面板。",
      annotation = paste0(
        "用于核对高、低暴露负担方向是否与主分析表 S5 一致。主分析高阈值 HR 为 ", s5_high, "。"
      )
    )
  }

  index_items <- list()
  .add_ix <- function(bn, note) {
    if (!is.na(bn) && nzchar(bn)) {
      index_items[[length(index_items) + 1L]] <<- list(
        编号 = sub("\\..*$", "", bn),
        类型 = "附表",
        内容说明 = note
      )
    }
  }
  .add_ix(s1, paste0("纳入 ", n_in, " 例与排除 ", n_ex, " 例的基线对照及 SMD"))
  .add_ix(s2, paste0(
    "JLCM 选类：主分析 ng=", ng_i, "，BIC=", s2_bic, "，Entropy=", s2_ent,
    "，类占比 ", s2_p1, "% / ", s2_p2, "%"
  ))
  .add_ix(s3, paste0("主分析 ng=", ng_i, " 的平均后验概率 ", s3_c1, " / ", s3_c2))
  .add_ix(s4, paste0(
    "分段 Cox，切点第 ", cut_day, " 天；Class 2 早段 ", s4_early, "，晚段 ", s4_late
  ))
  .add_ix(s5, paste0(
    "PAMM 暴露指标：连续 ", s5_cont, "；低阈值 ", s5_low, "；高阈值 ", s5_high,
    "；低比例 ", s5_lowp, "；高比例 ", s5_highp, "；低负担 ", s5_lowb, "；高负担 ", s5_highb
  ))
  .add_ix(s6, paste0("轨迹类与 28 天死亡因特异 Cox，Class 2 HR ", s6_hr, "（参照 Class 1）"))

  if (length(index_items)) {
    supp[[length(supp) + 1L]] <- list(
      title = "附表清单",
      intro = list("附表完整内容见交付 Tables；附图已全部嵌入上文。"),
      index_items = index_items,
      caption = "附表清单"
    )
  }

  concl <- list(
    sprintf(
      "%s 中，%s 纵向轨迹按代码选类规则锁定 %d 类：在收敛且类数不少于 2、Entropy 不低于 0.3、且各类均不少于 5%% 的解中取最低 BIC。ng=%d 的 BIC 为 %s，Entropy 为 %s，类占比 %s%% 与 %s%%。",
      pop_txt, ix_disp, ng_i, ng_i, s2_bic, s2_ent, s2_p1, s2_p2
    ),
    sprintf(
      "Class 2 的 28 天死亡为 %s，Class 1 为 %s。分段 Cox 中 Class 2 早段 HR 为 %s，晚段为 %s；因特异 Cox 中 Class 2 HR 为 %s。",
      mort_c2, mort_c1, s4_early, s4_late, s6_hr
    ),
    sprintf(
      "PAMM 连续效应 HR 为 %s，高阈值 HR 为 %s。低阈值与低比例行在准完全分离时用 Firth 估计并加注 ‡；低负担行为 %s。",
      s5_cont, s5_high, s5_lowb
    ),
    "结果为观察性关联。Cox 表基于多重插补后的第 1 套完成数据，未做 Rubin 合并。本交付为单库分析，未做外库外验。"
  )

  abbr <- list(
    list(缩写词 = "JLCM", 对应英文 = "Joint Latent Class Mixed model", 对应中文 = "联合潜类别混合模型", 单位 = ""),
    list(缩写词 = "PAMM", 对应英文 = "Piece-wise exponential Additive Mixed Model", 对应中文 = "分段指数可加混合模型", 单位 = ""),
    list(缩写词 = "HR", 对应英文 = "Hazard Ratio", 对应中文 = "风险比", 单位 = ""),
    list(缩写词 = "CI", 对应英文 = "Confidence Interval", 对应中文 = "置信区间", 单位 = ""),
    list(缩写词 = "BIC", 对应英文 = "Bayesian Information Criterion", 对应中文 = "贝叶斯信息准则", 单位 = ""),
    list(缩写词 = "AUC", 对应英文 = "Area Under the Curve", 对应中文 = "曲线下面积", 单位 = ""),
    list(缩写词 = "SMD", 对应英文 = "Standardized Mean Difference", 对应中文 = "标准化均数差", 单位 = ""),
    list(缩写词 = "MIMIC", 对应英文 = "Medical Information Mart for Intensive Care", 对应中文 = "重症监护医学信息集市", 单位 = ""),
    list(缩写词 = "NE", 对应英文 = "Not Estimable", 对应中文 = "不可估计", 单位 = ""),
    list(缩写词 = "AST", 对应英文 = "Aspartate Aminotransferase", 对应中文 = "天冬氨酸转氨酶", 单位 = "U/L"),
    list(缩写词 = "ALT", 对应英文 = "Alanine Aminotransferase", 对应中文 = "丙氨酸转氨酶", 单位 = "U/L"),
    list(缩写词 = "RDW", 对应英文 = "Red Cell Distribution Width", 对应中文 = "红细胞分布宽度", 单位 = "%"),
    list(缩写词 = "WBC", 对应英文 = "White Blood Cell", 对应中文 = "白细胞计数", 单位 = "K/uL"),
    list(缩写词 = "RBC", 对应英文 = "Red Blood Cell", 对应中文 = "红细胞计数", 单位 = "m/uL"),
    list(缩写词 = "LD", 对应英文 = "Lactate Dehydrogenase", 对应中文 = "乳酸脱氢酶", 单位 = "IU/L"),
    list(缩写词 = "ABPM", 对应英文 = "Mean Arterial Blood Pressure", 对应中文 = "平均动脉压", 单位 = "mmHg")
  )
  if (grepl("胰腺炎|pancreat", pop_txt, ignore.case = TRUE)) {
    abbr <- c(
      list(list(缩写词 = "AP", 对应英文 = "Acute Pancreatitis", 对应中文 = "急性胰腺炎", 单位 = "")),
      abbr
    )
  }
  if (identical(toupper(ix), "FIB4") || grepl("FIB", ix_disp, ignore.case = TRUE)) {
    abbr <- c(
      abbr,
      list(list(缩写词 = "FIB4", 对应英文 = "Fibrosis-4 index", 对应中文 = "纤维化 4 指数", 单位 = ""))
    )
  }

  chapters <- list(
    list(
      title = "研究背景与方法摘要",
      intro = list(
        sprintf(
          "本研究在 %s 中，评估 %s 纵向轨迹类别与入院锚定 28 天死亡的关联。",
          pop_txt, ix_disp
        ),
        sprintf(
          "轨迹用联合潜类别混合模型，主分析锁定 %d 类。类别与死亡的关联用分段 Cox、landmark 动态预测与 PAMM。调整集为 %s。暴露计算公式中的年龄、AST、ALT 与血小板不进入调整模型。计算公式为：",
          ng_i, cov_txt
        )
      ),
      formula = as.list(formula_lines)
    ),
    list(title = "主要结果", sections = body),
    list(title = "主要结论", intro = concl)
  )
  if (length(supp)) {
    chapters[[length(chapters) + 1L]] <- list(title = "补充分析", sections = supp)
  }

  list(
    exclude_figures = list(),
    abbreviations = abbr,
    chapters = chapters
  )
}

.tfcm_cell_col <- function(df, col) {
  if (is.null(df) || col > ncol(df)) return(character(0))
  vapply(seq_len(nrow(df)), function(i) .tfcm_cell(df, i, col), character(1))
}
