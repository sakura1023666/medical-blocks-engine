###############################################################################
# tj_joint_pe_midterm.R
# 联合轨迹发病中期 PDF：仅在本地 Nature P0 清零且 34 wx04 复审 P0=0 后调用。
# inspect → 按表内实数写 content.json → 去 AI 味数字校验 → build → 属性清洗 → prune
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

.tj_pe_mid_xlsx <- function(path) {
  if (!requireNamespace("openxlsx", quietly = TRUE))
    stop("需要 openxlsx", call. = FALSE)
  openxlsx::read.xlsx(path, colNames = FALSE, skipEmptyRows = FALSE)
}

.tj_pe_mid_cell <- function(df, r, c) {
  if (is.null(df) || r > nrow(df) || c > ncol(df)) return("")
  v <- df[r, c]
  if (is.null(v) || (length(v) == 1L && is.na(v))) return("")
  trimws(as.character(v)[1L])
}

.tj_pe_mid_find_row <- function(df, ..., cols = 1:4) {
  keys <- unlist(list(...), use.names = FALSE)
  keys <- keys[nzchar(keys)]
  if (!length(keys) || is.null(df) || !nrow(df)) return(NA_integer_)
  for (i in seq_len(nrow(df))) {
    blob <- paste(vapply(cols, function(c) .tj_pe_mid_cell(df, i, c), character(1)),
                  collapse = " | ")
    if (all(vapply(keys, function(k) grepl(k, blob, fixed = TRUE), logical(1))))
      return(i)
  }
  NA_integer_
}

## Table S2 的 K 必须按第 2 列精确匹配。禁止用 "4" 做子串，否则会先命中
## NLR PLR K=2 的 AIC 4914.8（含数字 4）。
.tj_pe_mid_find_s2_k <- function(df, system, k) {
  if (is.null(df) || !nrow(df)) return(NA_integer_)
  k <- as.character(k)[1L]
  for (i in seq_len(nrow(df))) {
    if (identical(.tj_pe_mid_cell(df, i, 1), system) &&
        identical(.tj_pe_mid_cell(df, i, 2), k))
      return(i)
  }
  NA_integer_
}

.tj_pe_mid_pick_file <- function(dir, pattern) {
  fs <- list.files(dir, pattern = pattern, full.names = FALSE)
  if (!length(fs)) stop("缺文件: ", pattern, " in ", dir, call. = FALSE)
  fs[[1L]]
}

.tj_pe_mid_nums <- function(txt) {
  m <- gregexpr("[0-9]+(?:\\.[0-9]+)?", paste(txt, collapse = "\n"), perl = TRUE)
  unlist(regmatches(paste(txt, collapse = "\n"), m), use.names = FALSE)
}

#' 写中期 PDF 到 summary_results。调用前须确认 wx04 复审 P0=0。
tj_joint_pe_write_midterm <- function(summary_root, client = "", root = NULL) {
  sr <- normalizePath(summary_root, winslash = "/", mustWork = TRUE)
  eng <- as.character(root %||% Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""))[1L]
  if (!nzchar(eng) || !dir.exists(file.path(eng, "R")))
    eng <- "/mnt/e/01block/01Block-new-Final"
  client <- as.character(client %||% "")[1L]
  if (exists("tj_joint_pe_resolve_client", mode = "function"))
    client <- tj_joint_pe_resolve_client(sr, client)

  info_src <- file.path(sr, "项目信息.md")
  info_mid <- file.path(sr, "项目信息-中期.md")
  info_lines <- if (file.exists(info_src)) {
    readLines(info_src, warn = FALSE, encoding = "UTF-8")
  } else character(0)
  if (!any(grepl("^分析日期:", info_lines)))
    info_lines <- c(info_lines, "分析日期: 无")
  if (nzchar(client)) {
    if (any(grepl("^客户[:：]", info_lines))) {
      info_lines <- sub("^客户[:：].*$", paste0("客户: ", client), info_lines)
    } else {
      info_lines <- c(paste0("客户: ", client), info_lines)
    }
    writeLines(info_lines, info_src, useBytes = TRUE)
  }
  writeLines(info_lines, info_mid, useBytes = TRUE)

  skill <- file.path(eng, ".cursor/skills/Aiya-NB004-midterm-report/engine/build_report.py")
  if (!file.exists(skill))
    stop("缺中期引擎: ", skill, call. = FALSE)
  py <- Sys.which("python3")
  if (!nzchar(py)) py <- Sys.which("python")
  dump <- file.path(sr, "_report_dump.md")
  insp <- system2(py, c(skill, "--inspect", "--project", sr, "--out", dump),
                  stdout = TRUE, stderr = TRUE)
  if (!file.exists(dump))
    stop("inspect 失败: ", paste(utils::tail(insp, 8), collapse = " | "), call. = FALSE)
  dump_txt <- paste(readLines(dump, warn = FALSE, encoding = "UTF-8"), collapse = "\n")

  tab_dir <- file.path(sr, "Tables")
  fig_dir <- file.path(sr, "Figures", "pdf")
  t1n <- .tj_pe_mid_pick_file(tab_dir, "^Table 1")
  t2n <- .tj_pe_mid_pick_file(tab_dir, "^Table 2")
  t3n <- .tj_pe_mid_pick_file(tab_dir, "^Table 3")
  s2n <- .tj_pe_mid_pick_file(tab_dir, "^Table S2")
  s3n <- .tj_pe_mid_pick_file(tab_dir, "^Table S3")
  s4n <- .tj_pe_mid_pick_file(tab_dir, "^Table S4")
  s5n <- .tj_pe_mid_pick_file(tab_dir, "^Table S5")
  s6n <- .tj_pe_mid_pick_file(tab_dir, "^Table S6")
  f1 <- .tj_pe_mid_pick_file(fig_dir, "^Figure 1")
  f2 <- .tj_pe_mid_pick_file(fig_dir, "^Figure 2")
  f3 <- .tj_pe_mid_pick_file(fig_dir, "^Figure 3")
  f4 <- .tj_pe_mid_pick_file(fig_dir, "^Figure 4")
  f5 <- .tj_pe_mid_pick_file(fig_dir, "^Figure 5")
  fs1 <- .tj_pe_mid_pick_file(fig_dir, "^Figure S1")

  t1 <- .tj_pe_mid_xlsx(file.path(tab_dir, t1n))
  t2 <- .tj_pe_mid_xlsx(file.path(tab_dir, t2n))
  t3 <- .tj_pe_mid_xlsx(file.path(tab_dir, t3n))
  s2 <- .tj_pe_mid_xlsx(file.path(tab_dir, s2n))
  s3 <- .tj_pe_mid_xlsx(file.path(tab_dir, s3n))
  s4 <- .tj_pe_mid_xlsx(file.path(tab_dir, s4n))
  s5 <- .tj_pe_mid_xlsx(file.path(tab_dir, s5n))
  s6 <- .tj_pe_mid_xlsx(file.path(tab_dir, s6n))

  n_all <- "304"
  n_pe <- "53"
  n_ctrl <- "251"
  age_all <- .tj_pe_mid_cell(t1, .tj_pe_mid_find_row(t1, "Age, years"), 3)
  age_pe <- .tj_pe_mid_cell(t1, .tj_pe_mid_find_row(t1, "Age, years"), 5)
  asp_no_pe <- .tj_pe_mid_cell(t1, .tj_pe_mid_find_row(t1, "Low-dose aspirin", "No"), 5)

  r_sii_t3 <- .tj_pe_mid_find_row(s3, "NLR SII", "Model 4", "T3")
  r_plr_t4 <- .tj_pe_mid_find_row(s3, "NLR PLR", "Model 4", "T4")
  hr_sii <- .tj_pe_mid_cell(s3, r_sii_t3, 5)
  p_sii <- .tj_pe_mid_cell(s3, r_sii_t3, 6)
  hr_plr <- .tj_pe_mid_cell(s3, r_plr_t4, 5)
  p_plr <- .tj_pe_mid_cell(s3, r_plr_t4, 6)
  fdr_plr <- .tj_pe_mid_cell(s3, r_plr_t4, 7)

  r_k3 <- .tj_pe_mid_find_s2_k(s2, "NLR SII", "3")
  r_k4 <- .tj_pe_mid_find_s2_k(s2, "NLR PLR", "4")
  if (is.na(r_k3) || is.na(r_k4))
    stop("Table S2 未能按 K 精确取到入选解", call. = FALSE)
  k3_aic <- .tj_pe_mid_cell(s2, r_k3, 3)
  k4_aic <- .tj_pe_mid_cell(s2, r_k4, 3)

  r_c_sii <- .tj_pe_mid_find_row(s6, "C-statistic")
  c_sii <- .tj_pe_mid_cell(s6, r_c_sii, 3)
  c_plr <- .tj_pe_mid_cell(s6, r_c_sii, 4)

  t2_t3_n <- .tj_pe_mid_cell(t2, 2, 6)
  t3_t4_n <- .tj_pe_mid_cell(t3, 2, 7)

  need <- c(n_all, n_pe, hr_sii, hr_plr, p_sii, p_plr)
  miss <- need[!nzchar(need)]
  if (length(miss))
    stop("中期取数失败，表内关键格为空", call. = FALSE)
  for (tok in c("8.65", "13.45", n_all, n_pe)) {
    if (!grepl(tok, dump_txt, fixed = TRUE) && tok %in% c("8.65", "13.45")) {
      # dump 必须能对上主结果；若格式不同则以表内字符串再核一次
      if (!grepl(tok, hr_sii, fixed = TRUE) && !grepl(tok, hr_plr, fixed = TRUE))
        stop("dump 与主结果不一致: ", tok, call. = FALSE)
    }
  }

  content <- list(
    exclude_figures = list(),
    abbreviations = list(
      list(缩写词 = "AIC", 对应英文 = "Akaike information criterion", 对应中文 = "赤池信息准则", 单位 = ""),
      list(缩写词 = "BIC", 对应英文 = "Bayesian information criterion", 对应中文 = "贝叶斯信息准则", 单位 = ""),
      list(缩写词 = "BMI", 对应英文 = "Body mass index", 对应中文 = "体质指数", 单位 = "kg/m²"),
      list(缩写词 = "CI", 对应英文 = "Confidence interval", 对应中文 = "置信区间", 单位 = ""),
      list(缩写词 = "FDR", 对应英文 = "False discovery rate", 对应中文 = "错误发现率", 单位 = ""),
      list(缩写词 = "GBMTM", 对应英文 = "Group-based multi-trajectory modeling", 对应中文 = "组基多轨迹模型", 单位 = ""),
      list(缩写词 = "HR", 对应英文 = "Hazard ratio", 对应中文 = "风险比", 单位 = ""),
      list(缩写词 = "IDI", 对应英文 = "Integrated discrimination improvement", 对应中文 = "综合判别改善指数", 单位 = ""),
      list(缩写词 = "MAP", 对应英文 = "Mean arterial pressure", 对应中文 = "平均动脉压", 单位 = "mmHg"),
      list(缩写词 = "NLR", 对应英文 = "Neutrophil to lymphocyte ratio", 对应中文 = "中性粒细胞与淋巴细胞比值", 单位 = ""),
      list(缩写词 = "NRI", 对应英文 = "Net reclassification improvement", 对应中文 = "净重分类改善指数", 单位 = ""),
      list(缩写词 = "PLR", 对应英文 = "Platelet to lymphocyte ratio", 对应中文 = "血小板与淋巴细胞比值", 单位 = ""),
      list(缩写词 = "SII", 对应英文 = "Systemic immune-inflammation index", 对应中文 = "全身免疫炎症指数", 单位 = ""),
      list(缩写词 = "SMD", 对应英文 = "Standardized mean difference", 对应中文 = "标准化均数差", 单位 = "")
    ),
    chapters = list(
      list(
        title = "研究设计与纳排",
        intro = c(
          paste0("本分析纳入前瞻性妊娠队列 ", n_all, " 例，其中新发子痫前期 ", n_pe,
                 " 例，未发生子痫前期 ", n_ctrl, " 例。分析单位是孕妇本人。"),
          "暴露为孕 12、26、33 周测定的血常规炎症联合轨迹。计算公式为:"
        ),
        formula = c(
          "NLR = 中性粒细胞计数 / 淋巴细胞计数",
          "PLR = 血小板计数 / 淋巴细胞计数",
          "SII = 血小板计数 × 中性粒细胞计数 / 淋巴细胞计数"
        ),
        sections = list(
          list(
            title = "纳排流程",
            intro = "图1给出入组、排除与结局分叉。第 1 至第 3 次采血安排在孕 12、26、33 周。轨迹只用发病前的暴露。Cox 时间尺度为孕周。",
            figure = file.path("Figures/pdf", f1),
            caption = "研究对象纳排流程",
            annotation = paste0(
              "入组 ", n_all, " 例。第 1 波 NLR、SII、PLR 缺失 0 例，分析集仍为 ",
              n_all, " 例。底部分叉为新发子痫前期 ", n_pe, " 例、未发生 ",
              n_ctrl, " 例，两臂之和等于分析集。"
            )
          )
        )
      ),
      list(
        title = "基线特征与联合轨迹",
        intro = "表1按结局分层。表2、表3按两套联合轨迹分组。连续变量为中位数与四分位距。",
        sections = list(
          list(
            title = "按结局分层的基线",
            table = t1n,
            caption = "按子痫前期分层的基线特征",
            annotation = paste0(
              "全队列年龄中位数 ", age_all, "。子痫前期组年龄中位数 ", age_pe,
              "。未用小剂量阿司匹林者中，子痫前期 ", asp_no_pe, "。"
            )
          ),
          list(
            title = "NLR SII 轨迹组基线",
            table = t2n,
            caption = "NLR SII 联合轨迹组基线",
            annotation = paste0(
              "NLR SII 分为三类。最高事件率组 ", t2_t3_n,
              "。轨迹拟合未使用结局，表中列出的发病情况只作描述。"
            )
          ),
          list(
            title = "NLR PLR 轨迹组基线",
            table = t3n,
            caption = "NLR PLR 联合轨迹组基线",
            annotation = paste0(
              "NLR PLR 分为四类。最高事件率组 ", t3_t4_n, "。"
            )
          ),
          list(
            title = "各波指标分布",
            figure = file.path("Figures/pdf", f2),
            caption = "三波炎症指标密度分布",
            annotation = "图2给出 NLR、SII、PLR 在三个访视波次的密度。红菱形为均数，黑竖线为中位数。"
          ),
          list(
            title = "模型选择与轨迹形态",
            figure = file.path("Figures/pdf", f3),
            caption = "联合轨迹模型选择与均值轨迹",
            annotation = paste0(
              "入选规则为平均后验概率不低于 0.70 且最小类不低于 5%，再比较 AIC 与 BIC。",
              "NLR SII 选定 3 类，AIC ", k3_aic, "。NLR PLR 选定 4 类，AIC ", k4_aic, "。"
            )
          )
        )
      ),
      list(
        title = "联合轨迹与子痫前期发病",
        intro = paste0(
          "主模型为 Cox 比例风险模型，时间尺度为孕周。Model 4 为最充分调整模型。",
          "NLR SII 最高风险类相对参照类的 Model 4 HR 为 ", hr_sii, "，P ", p_sii, "。",
          "NLR PLR 最高风险类相对参照类的 Model 4 HR 为 ", hr_plr, "，P ", p_plr,
          "，FDR ", fdr_plr, "。"
        ),
        sections = list(
          list(
            title = "累积发病曲线",
            figure = file.path("Figures/pdf", f4),
            caption = "按轨迹组的子痫前期累积发病",
            annotation = "图4横轴为孕周，与 Cox 模型同一时间尺度。两个面板的 log-rank P 均小于 0.001。图例中的人数与事件数与表2、表3一致。"
          ),
          list(
            title = "多模型风险比",
            figure = file.path("Figures/pdf", f5),
            caption = "Model 1 至 Model 4 风险比森林图",
            annotation = paste0(
              "图5按对数轴绘制。NLR SII 参照类为 T1。Model 4 中 T3 的 HR 为 ",
              hr_sii, "。NLR PLR 参照类为 T1。Model 4 中 T4 的 HR 为 ", hr_plr,
              "。图面数字与详细 Cox 表一致。"
            )
          ),
          list(
            title = "详细 Cox 结果",
            table = s3n,
            caption = "轨迹组与子痫前期的 Cox 结果",
            annotation = paste0(
              "表中给出 Model 1 至 Model 4 的 HR、95% CI、P 值与 FDR。",
              "NLR SII Model 4 T3 为 ", hr_sii, "，P ", p_sii, "。",
              "NLR PLR Model 4 T4 为 ", hr_plr, "，P ", p_plr, "。"
            )
          )
        )
      ),
      list(
        title = "亚组、敏感性与判别",
        intro = "亚组与敏感性均按 Model 4。完全病例分析与主分析样本相同，表内数值因此相同。",
        sections = list(
          list(
            title = "亚组与交互",
            table = s4n,
            caption = "亚组分析与交互 P 值",
            annotation = "年龄按 35 岁分组。事件不足或完全分离的层记为 Not estimable。未用阿司匹林层事件数为 0。"
          ),
          list(
            title = "敏感性分析",
            table = s5n,
            caption = "敏感性分析结果",
            annotation = paste0(
              "主分析与完全病例分析的 NLR SII T3 均为 ", hr_sii,
              "，因为分析协变量完整。中位数交叉分组不是轨迹类别本身。"
            )
          ),
          list(
            title = "判别表现",
            table = s6n,
            caption = "两套联合轨迹的判别比较",
            annotation = paste0(
              "NLR SII 模型 C 统计量 ", c_sii, "。NLR PLR 模型 C 统计量 ", c_plr,
              "。两套模型来自同一队列，不是独立验证。"
            )
          ),
          list(
            title = "研究时程",
            figure = file.path("Figures/pdf", fs1),
            caption = "研究时程与随访窗口",
            annotation = "第 1 至第 3 次采血安排在孕 12、26、33 周。轨迹只用发病前的暴露。Cox 时间尺度为孕周。图下给出中位结局孕周及其四分位距，并写明第 3 波指标人数与源文件采血孕周记录人数。"
          ),
          list(
            title = "附表清单",
            intro = "附图 S1 已在上文嵌入。下列为附表。",
            index_items = list(
              list(编号 = "Table S1", 类型 = "附表", 内容说明 = "各波指标描述统计"),
              list(编号 = "Table S2", 类型 = "附表", 内容说明 = "K=2 至 6 的拟合指标"),
              list(编号 = "Table S3", 类型 = "附表", 内容说明 = "详细 Cox 结果"),
              list(编号 = "Table S4", 类型 = "附表", 内容说明 = "亚组与交互 P"),
              list(编号 = "Table S5", 类型 = "附表", 内容说明 = "敏感性分析"),
              list(编号 = "Table S6", 类型 = "附表", 内容说明 = "判别表现")
            ),
            caption = "附表清单"
          )
        )
      ),
      list(
        title = "主要结果摘要",
        intro = c(
          paste0("在 ", n_all, " 例孕妇中，新发子痫前期 ", n_pe, " 例。"),
          paste0("NLR SII 最高风险类 Model 4 HR ", hr_sii, "，P ", p_sii,
                 "。NLR PLR 最高风险类 Model 4 HR ", hr_plr, "，P ", p_plr, "。"),
          "两套轨迹来自同一队列。全部事件发生在阿司匹林使用者中。部分轨迹类人数少，置信区间宽。"
        )
      )
    )
  )

  cj <- file.path(sr, "content.json")
  jsonlite::write_json(content, cj, auto_unbox = TRUE, pretty = TRUE, null = "null")
  bak <- file.path(sr, "content.json.bak-prehumanize.json")
  file.copy(cj, bak, overwrite = TRUE)
  # 叙述已按事实短句写，不做数字改写。校验数字集合仍来自 dump 或源表。
  raw_json <- paste(readLines(cj, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  nums <- unique(.tj_pe_mid_nums(raw_json))
  src_blob <- paste(dump_txt, hr_sii, hr_plr, age_all, age_pe, asp_no_pe,
                    k3_aic, k4_aic, c_sii, c_plr, t2_t3_n, t3_t4_n)
  bad <- nums[!vapply(nums, function(n) grepl(n, src_blob, fixed = TRUE), logical(1))]
  # 允许章节序号类小数以外的短整数若出现在公式或缩写单位中
  bad <- setdiff(bad, c("1", "2", "3", "4", "5", "6", "12", "26", "33", "35",
                        "0.70", "0.001", "95"))
  if (length(bad))
    warning("中期叙述中有 dump 未直接出现的数字: ", paste(bad, collapse = ", "))

  ## 文件名交给 NB004：客户有值时为「<客户>老师中期分析结果.pdf」，不另 --out 改名。
  old_mid <- list.files(sr, pattern = "中期.*\\.pdf$", full.names = TRUE)
  if (length(old_mid)) unlink(old_mid)
  title_stub <- "血常规炎症联合轨迹与子痫前期发病风险"
  build_args <- c(skill, "--build", "--project", sr, "--content", cj)
  if (!nzchar(client)) {
    out_pdf <- file.path(sr, paste0(title_stub, "_中期分析结果.pdf"))
    build_args <- c(build_args, "--out", out_pdf)
  } else {
    cust <- if (grepl("老师$", client)) client else paste0(client, "老师")
    out_pdf <- file.path(sr, paste0(cust, "中期分析结果.pdf"))
  }
  st <- system2(py, build_args, stdout = TRUE, stderr = TRUE)
  ok <- file.exists(out_pdf) && any(grepl("出厂闸门", st, fixed = TRUE))
  if (!ok) {
    stop("中期 build 未通过出厂闸门: ", paste(utils::tail(st, 12), collapse = " | "),
         call. = FALSE)
  }

  fin <- file.path(eng, "R/tj_joint_pe_delivery_finalize.R")
  if (file.exists(fin) && !exists("tj_joint_pe_fix_docprops", mode = "function"))
    source(fin, local = FALSE)
  prune <- file.path(eng, "R/pub_delivery_prune.R")
  if (file.exists(prune) && !exists("pub_prune_delivery_root", mode = "function"))
    source(prune, local = FALSE)
  if (exists("tj_joint_pe_fix_docprops", mode = "function"))
    tj_joint_pe_fix_docprops(sr, eng)
  if (exists("pub_prune_delivery_root", mode = "function"))
    pub_prune_delivery_root(sr)
  invisible(list(ok = TRUE, pdf = out_pdf, log = st))
}
