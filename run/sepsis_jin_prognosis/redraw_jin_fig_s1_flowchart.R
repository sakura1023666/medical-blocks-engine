#!/usr/bin/env Rscript
###############################################################################
# HHR×SOFA Figure S1 dual-panel flowchart（quartile 与 Table1/Table2 硬对齐）
# 版式铁律（2026-12-15）：
#   - Exclude 框垂直居中于「上一主框底边」与「下一主框顶边」间隙（禁贴上框/重叠）
#   - 箭头端点贴齐框边（禁悬空缺口）
###############################################################################
suppressPackageStartupMessages({
  library(grid)
})

args <- commandArgs(trailingOnly = TRUE)
.opt <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) return(default)
  args[[i + 1L]]
}

project <- .opt("--project", "")
out_dir <- .opt("--out-dir", "")
eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")

tryCatch(source(file.path(eng, "R/utils.R"), local = FALSE), error = function(e) NULL)
ff <- tryCatch({
  if (exists("resolve_plot_font_family", mode = "function")) resolve_plot_font_family() else "Liberation Serif"
}, error = function(e) "Liberation Serif")

## 发表锁定人数（与 Table1 四分位一致；Combined = Q1/Q4 × SOFA≥5，SOFA 缺失按 Low）
## 2026-12-16 自 D04_dabiao / D04_dabiao_eICU 重算，保证 G1+G2=Q1、G3+G4=Q4
specs <- list(
  MIMIC = list(
    panel = "A", n0 = 20450L, n_an = 20432L,
    q = c(Q1 = 5108L, Q2 = 5087L, Q3 = 5125L, Q4 = 5112L),
    g = list(LL = 2390L, LH = 2718L, HL = 1820L, HH = 3292L)
  ),
  eICU = list(
    panel = "B", n0 = 5626L, n_an = 5581L,
    q = c(Q1 = 1394L, Q2 = 1395L, Q3 = 1394L, Q4 = 1398L),
    g = list(LL = 285L, LH = 1109L, HL = 274L, HH = 1124L)
  )
)

draw_one <- function(path, db, sp) {
  ## 加高画布：给组框三行字 + Exclude 间隙留足空间，禁挤到字叠边
  cairo_pdf(path, width = 8.6, height = 6.4, family = ff)
  on.exit(dev.off(), add = TRUE)
  grid.newpage()
  grid.text("Figure S1. The study flowchart",
            x = 0.5, y = 0.975, gp = gpar(fontsize = 12, fontface = "bold", fontfamily = ff))
  grid.text(sprintf("(%s. %s)", sp$panel, db),
            x = 0.5, y = 0.948, gp = gpar(fontsize = 10, col = "grey25", fontfamily = ff))

  fill_box <- "#F7F7F7"
  box <- function(x0, y0, x1, y1) {
    list(x0 = x0, y0 = y0, x1 = x1, y1 = y1,
         cx = (x0 + x1) / 2, cy = (y0 + y1) / 2,
         w = x1 - x0, h = y1 - y0)
  }
  rr <- function(b, lab, fs = 8, fill = fill_box) {
    grid.roundrect(
      x = unit(b$cx, "npc"), y = unit(b$cy, "npc"),
      width = unit(b$w, "npc"), height = unit(b$h, "npc"),
      r = unit(1.5, "pt"),
      gp = gpar(fill = fill, col = "black", lwd = 1.1)
    )
    grid.text(lab, x = unit(b$cx, "npc"), y = unit(b$cy, "npc"),
              gp = gpar(fontsize = fs, lineheight = 1.15, fontfamily = ff), just = "center")
  }
  ## 先框后箭；终点贴边外侧，尖不被填充盖住
  arr <- function(x0, y0, x1, y1) {
    grid.lines(
      x = unit(c(x0, x1), "npc"), y = unit(c(y0, y1), "npc"),
      arrow = arrow(type = "closed", length = unit(5.5, "pt"), angle = 18),
      gp = gpar(col = "#222222", fill = "#222222", lwd = 1.05)
    )
  }
  seg <- function(x0, y0, x1, y1) {
    grid.lines(
      x = unit(c(x0, x1), "npc"), y = unit(c(y0, y1), "npc"),
      gp = gpar(col = "#222222", lwd = 1.05)
    )
  }

  ## ---- 主列 + Exclude（间隙够高：Exclude 两行字完全落在框内）----
  cx <- 0.36
  mw <- 0.48
  top <- box(cx - mw / 2, 0.850, cx + mw / 2, 0.922)
  an <- box(cx - 0.18, 0.655, cx + 0.18, 0.715)
  gap <- top$y0 - an$y1
  ymid <- top$y0 - gap / 2
  ## 两行 7.5pt 约需 ≥0.065 npc；上下各留白
  eh <- min(0.072, gap * 0.50)
  eh <- max(0.062, eh)
  ex0 <- cx + mw / 2 + 0.040
  ex1 <- 0.98
  ex <- box(ex0, ymid - eh / 2, ex1, ymid + eh / 2)

  n_ex <- sp$n0 - sp$n_an
  rr(top, sprintf(
    "Adult patients with sepsis, aged >= 18 years, with ICU\nadmission were extracted from the %s database (N=%s)",
    db, format(sp$n0, big.mark = ",")
  ), fs = 8.0)
  rr(an, sprintf("Analysis cohort (N=%s)", format(sp$n_an, big.mark = ",")), fs = 9.0)
  rr(ex, sprintf(
    "Exclude: missing HHR components (Hematocrit or Hemoglobin)\n(n = %s)",
    format(n_ex, big.mark = ",")
  ), fs = 7.5)

  ## ---- 分叉标题 ----
  fork_y <- an$y0 - 0.025
  left_hdr <- box(0.07, 0.545, 0.41, 0.595)
  right_hdr <- box(0.51, 0.545, 0.91, 0.595)
  rr(left_hdr, "Patients categorized by HHR", fs = 8.0)
  rr(right_hdr, "Stratification by HHR and SOFA", fs = 8.0)

  ## 左：四分位短框（两行字）；右：Combined 加高带（三行字不溢出）
  ## 标题与 Combined 之间留出清晰短箭头空隙
  band_top <- right_hdr$y0 - 0.048
  band_bot <- 0.10
  xs <- c(0.095, 0.195, 0.295, 0.395)
  q_bar_y <- right_hdr$y0 - 0.018
  q_h <- 0.120
  q_y1 <- band_top
  q_y0 <- band_top - q_h
  q_half <- 0.040
  q_boxes <- lapply(seq_along(xs), function(i) {
    box(xs[i] - q_half, q_y0, xs[i] + q_half, q_y1)
  })
  for (i in seq_along(q_boxes)) {
    rr(q_boxes[[i]], sprintf(
      "Quartile %d\n(N=%s)", i, format(sp$q[[paste0("Q", i)]], big.mark = ",")
    ), fs = 7.5)
  }

  ## Combined：组框加高 + 行列留白，字完全落在框内
  g <- sp$g
  pad <- 0.024
  row_gap <- 0.032
  col_gap <- 0.025
  g_top <- band_top - pad
  g_bot <- band_bot + pad
  row_h <- (g_top - g_bot - row_gap) / 2
  gw <- (0.915 - 0.515 - col_gap) / 2
  g1 <- box(0.515, g_top - row_h, 0.515 + gw, g_top)
  g2 <- box(0.515 + gw + col_gap, g_top - row_h, 0.915, g_top)
  g3 <- box(0.515, g_bot, 0.515 + gw, g_bot + row_h)
  g4 <- box(0.515 + gw + col_gap, g_bot, 0.915, g_bot + row_h)
  comb_top <- band_top
  comb_bot <- band_bot
  comb_x0 <- 0.515 - pad
  comb_x1 <- 0.915 + pad
  grid.rect(
    x = unit((comb_x0 + comb_x1) / 2, "npc"),
    y = unit((comb_top + comb_bot) / 2, "npc"),
    width = unit(comb_x1 - comb_x0, "npc"),
    height = unit(comb_top - comb_bot, "npc"),
    gp = gpar(fill = NA, col = "black", lwd = 1.1)
  )
  rr(g1, sprintf("Group 1:\nLow HHR + Low SOFA\n(N=%s)", format(g$LL, big.mark = ",")), 7.2)
  rr(g2, sprintf("Group 2:\nLow HHR + High SOFA\n(N=%s)", format(g$LH, big.mark = ",")), 7.2)
  rr(g3, sprintf("Group 3:\nHigh HHR + Low SOFA\n(N=%s)", format(g$HL, big.mark = ",")), 7.2)
  rr(g4, sprintf("Group 4:\nHigh HHR + High SOFA\n(N=%s)", format(g$HH, big.mark = ",")), 7.2)

  ## 箭头最后画
  edge <- 0.002
  seg(cx, top$y0, cx, ymid)
  arr(cx, ymid, ex$x0 - edge, ymid)
  arr(cx, ymid, cx, an$y1 + edge)

  seg(cx, an$y0, cx, fork_y)
  seg(left_hdr$cx, fork_y, right_hdr$cx, fork_y)
  arr(left_hdr$cx, fork_y, left_hdr$cx, left_hdr$y1 + edge)
  arr(right_hdr$cx, fork_y, right_hdr$cx, right_hdr$y1 + edge)

  seg(left_hdr$cx, left_hdr$y0, left_hdr$cx, q_bar_y)
  seg(min(xs), q_bar_y, max(xs), q_bar_y)
  for (i in seq_along(xs)) {
    arr(xs[i], q_bar_y, xs[i], q_boxes[[i]]$y1 + edge)
  }
  arr(right_hdr$cx, right_hdr$y0, right_hdr$cx, comb_top + edge)

  grid.text(
    "SOFA cutoff = 5; Groups 1-4 = HHR Q1/Q4 \u00d7 SOFA (missing SOFA counted as Low); Q2\u2013Q3 excluded from Groups; G1+G2=Q1, G3+G4=Q4",
    x = 0.5, y = max(0.035, comb_bot - 0.045),
    gp = gpar(fontsize = 6.5, col = "grey35", fontfamily = ff)
  )
}

## 输出目录
if (nzchar(out_dir)) {
  out_pdf <- file.path(out_dir, "pdf")
  out_info <- file.path(out_dir, "image_information")
} else if (nzchar(project) && dir.exists(project)) {
  ix <- file.path(project, "by_index", "【success】HHR")
  sr <- file.path(ix, "summary_results")
  out_pdf <- file.path(sr, "Figures", "pdf")
  out_info <- file.path(sr, "Figures", "image_information")
} else {
  stop("Provide --out-dir or --project with by_index/【success】HHR", call. = FALSE)
}
dir.create(out_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(out_info, recursive = TRUE, showWarnings = FALSE)

tmpdir <- tempfile("hhr_s1_")
dir.create(tmpdir)
parts <- character(0)
for (db in names(specs)) {
  p <- file.path(tmpdir, paste0("s1_", db, ".pdf"))
  draw_one(p, db, specs[[db]])
  parts <- c(parts, p)
  message("drew ", db, " -> ", p)
}

py <- Sys.which("python3")
dst <- file.path(out_pdf, "Figure S1. Inclusion exclusion flowchart.pdf")
pyscript <- file.path(tmpdir, "stack_s1.py")
writeLines(c(
  "import fitz, sys",
  "paths = sys.argv[1:3]; out = sys.argv[3]",
  "docs = [fitz.open(p) for p in paths]",
  "pages = [d[0] for d in docs]",
  "w = max(p.rect.width for p in pages)",
  "h = sum(p.rect.height for p in pages)",
  "out_doc = fitz.open()",
  "page = out_doc.new_page(width=w, height=h)",
  "y = 0.0",
  "for p in pages:",
  "    r = fitz.Rect(0, y, p.rect.width, y + p.rect.height)",
  "    page.show_pdf_page(r, p.parent, 0)",
  "    y += p.rect.height",
  "out_doc.save(out)",
  "out_doc.close()",
  "print('STACKED', out)"
), pyscript)
status <- system(paste(shQuote(py), shQuote(pyscript), shQuote(parts[1]), shQuote(parts[2]), shQuote(dst)))
if (!identical(as.integer(status), 0L)) stop("stack S1 failed", call. = FALSE)

md <- c(
  "# Figure S1. Inclusion exclusion flowchart",
  "",
  "## 图面说明",
  "双库纳排流程拼图（上 MIMIC / 下 eICU）。主列：脓毒症成人 ICU 提取 → 剔除 HHR 成分缺失 → 分析队列。",
  "Exclude 框垂直居中于两主框间隙；箭头端点贴齐框边（CONSORT）。",
  "底部分叉：左侧 HHR 四分位人数（与 Table 1 一致）；右侧为 Q1/Q4 × SOFA（切点 5）四组 Combined 人数（中间四分位不入 Combined）。",
  "",
  "### MIMIC",
  sprintf("- 提取 N=%s；剔除 HHR 缺失 N=%s；分析队列 N=%s",
          format(specs$MIMIC$n0, big.mark = ","),
          format(specs$MIMIC$n0 - specs$MIMIC$n_an, big.mark = ","),
          format(specs$MIMIC$n_an, big.mark = ",")),
  sprintf("- Quartile 1–4：%s", paste(format(unname(specs$MIMIC$q), big.mark = ","), collapse = " / ")),
  sprintf("- Combined Groups 1–4：%s / %s / %s / %s",
          format(specs$MIMIC$g$LL, big.mark = ","), format(specs$MIMIC$g$LH, big.mark = ","),
          format(specs$MIMIC$g$HL, big.mark = ","), format(specs$MIMIC$g$HH, big.mark = ",")),
  "",
  "### eICU",
  sprintf("- 提取 N=%s；剔除 HHR 缺失 N=%s；分析队列 N=%s",
          format(specs$eICU$n0, big.mark = ","),
          format(specs$eICU$n0 - specs$eICU$n_an, big.mark = ","),
          format(specs$eICU$n_an, big.mark = ",")),
  sprintf("- Quartile 1–4：%s", paste(format(unname(specs$eICU$q), big.mark = ","), collapse = " / ")),
  sprintf("- Combined Groups 1–4：%s / %s / %s / %s",
          format(specs$eICU$g$LL, big.mark = ","), format(specs$eICU$g$LH, big.mark = ","),
          format(specs$eICU$g$HL, big.mark = ","), format(specs$eICU$g$HH, big.mark = ",")),
  "",
  "## 分析上下文",
  "- 暴露: HHR",
  "- 结局: 院内 / 30 天 / 365 天全因死亡",
  sprintf("- 样本量: MIMIC=%s; eICU=%s",
          format(specs$MIMIC$n_an, big.mark = ","),
          format(specs$eICU$n_an, big.mark = ",")),
  "- Grouping: HHR quartile（主分析）; Combined = Q1/Q4 × SOFA dichotomized at 5",
  "- 数据库: MIMIC, eICU",
  "- 是否拼图: 是"
)
writeLines(md, file.path(out_info, "Figure S1. Inclusion exclusion flowchart.md"), useBytes = TRUE)
message("DONE ", dst)
invisible(TRUE)
