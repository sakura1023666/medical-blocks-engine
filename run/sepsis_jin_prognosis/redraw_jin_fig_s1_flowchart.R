#!/usr/bin/env Rscript
###############################################################################
# HHR×SOFA Figure S1 dual-panel flowchart（quartile 与 Table1/Table2 硬对齐）
# 禁止残留 tertile / T1/T3 文案（Nature P0）。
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

project <- .opt("--project")
index <- .opt("--index", "HHR")
eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
if (!nzchar(project) || !dir.exists(project)) stop("--project required", call. = FALSE)

ix <- file.path(project, "by_index", paste0("【success】", index))
sr <- file.path(ix, "summary_results")
out_pdf <- file.path(sr, "Figures", "pdf")
out_info <- file.path(sr, "Figures", "image_information")
dir.create(out_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(out_info, recursive = TRUE, showWarnings = FALSE)

tryCatch(source(file.path(eng, "R/utils.R"), local = FALSE), error = function(e) NULL)
ff <- tryCatch({
  if (exists("resolve_plot_font_family", mode = "function")) resolve_plot_font_family() else "Liberation Serif"
}, error = function(e) "Liberation Serif")

.combined_ns <- function(path) {
  load(path)
  d <- object
  br <- quantile(d$HHR, probs = c(0, 0.25, 0.5, 0.75, 1), na.rm = TRUE, type = 7)
  q <- as.integer(cut(d$HHR, breaks = br, include.lowest = TRUE, labels = FALSE))
  sofa_hi <- as.integer(d$SOFA >= 5)
  g <- ifelse(q == 1L & sofa_hi == 0L, "LL",
       ifelse(q == 1L & sofa_hi == 1L, "LH",
       ifelse(q == 4L & sofa_hi == 0L, "HL",
       ifelse(q == 4L & sofa_hi == 1L, "HH", NA_character_))))
  tab <- table(factor(g, levels = c("LL", "LH", "HL", "HH")))
  as.list(setNames(as.integer(tab), names(tab)))
}

## Table 1 锁定分位人数（字符串级对齐发表表）
specs <- list(
  MIMIC = list(
    panel = "A", n0 = 20450L, n_an = 20432L,
    q = c(Q1 = 5108L, Q2 = 5087L, Q3 = 5125L, Q4 = 5112L),
    g = .combined_ns(file.path(ix, "MIMIC/step06_imputation/D01_AfterMI_Data.RData"))
  ),
  eICU = list(
    panel = "B", n0 = 5626L, n_an = 5581L,
    q = c(Q1 = 1394L, Q2 = 1395L, Q3 = 1394L, Q4 = 1398L),
    g = .combined_ns(file.path(ix, "eICU/step06_imputation/D01_AfterMI_Data.RData"))
  )
)

draw_one <- function(path, db, sp) {
  cairo_pdf(path, width = 8.4, height = 6.6, family = ff)
  on.exit(dev.off(), add = TRUE)
  grid.newpage()
  grid.text("Figure S1. The study flowchart",
            x = 0.5, y = 0.975, gp = gpar(fontsize = 12, fontface = "bold", fontfamily = ff))
  grid.text(sprintf("(%s. %s)", sp$panel, db),
            x = 0.5, y = 0.948, gp = gpar(fontsize = 10, col = "grey25", fontfamily = ff))

  fill_box <- "#F7F7F7"
  rr <- function(x, y, w, h, lab, fs = 8) {
    grid.roundrect(
      x = unit(x, "npc"), y = unit(y, "npc"),
      width = unit(w, "npc"), height = unit(h, "npc"),
      r = unit(1.5, "pt"),
      gp = gpar(fill = fill_box, col = "black", lwd = 1.05)
    )
    grid.text(lab, x = unit(x, "npc"), y = unit(y, "npc"),
              gp = gpar(fontsize = fs, lineheight = 1.08, fontfamily = ff), just = "center")
  }
  vline <- function(x, y0, y1, arrow = TRUE) {
    grid.lines(
      x = unit(c(x, x), "npc"), y = unit(c(y0, y1), "npc"),
      gp = gpar(lwd = 1.05),
      arrow = if (arrow) arrow(length = unit(4.5, "pt"), type = "closed") else NULL
    )
  }
  hline <- function(x0, x1, y, arrow = TRUE) {
    grid.lines(
      x = unit(c(x0, x1), "npc"), y = unit(c(y, y), "npc"),
      gp = gpar(lwd = 1.05),
      arrow = if (arrow) arrow(length = unit(4.5, "pt"), type = "closed") else NULL
    )
  }

  cx <- 0.48
  n_ex <- sp$n0 - sp$n_an
  rr(cx, 0.86, 0.58, 0.10, sprintf(
    "Adult patients with sepsis, aged >= 18 years, with ICU\nadmission were extracted from the %s database (N=%s)",
    db, format(sp$n0, big.mark = ",")
  ), fs = 7.8)

  vline(cx, 0.81, 0.74, arrow = FALSE)
  hline(cx, 0.74, 0.775)
  rr(0.88, 0.775, 0.22, 0.11, sprintf(
    "Excluding patients with\nmissing HHR components\n(Hematocrit or Hemoglobin)\n(N=%s)",
    format(n_ex, big.mark = ",")
  ), fs = 6.8)
  vline(cx, 0.74, 0.66)

  rr(cx, 0.62, 0.34, 0.07, sprintf("Analysis cohort (N=%s)", format(sp$n_an, big.mark = ",")), fs = 8.5)

  vline(cx, 0.585, 0.545, arrow = FALSE)
  hline(0.24, 0.72, 0.545, arrow = FALSE)
  vline(0.24, 0.545, 0.505)
  vline(0.72, 0.545, 0.505)

  rr(0.24, 0.47, 0.28, 0.055, "Patients categorized by HHR", fs = 7.5)
  rr(0.72, 0.47, 0.34, 0.055, "Stratification by HHR and SOFA", fs = 7.5)

  xs <- c(0.09, 0.19, 0.29, 0.39)
  hline(min(xs), max(xs), 0.435, arrow = FALSE)
  for (i in seq_along(xs)) {
    vline(xs[i], 0.435, 0.395)
    rr(xs[i], 0.30, 0.092, 0.13,
       sprintf("Quartile %d\n(N=%s)", i, format(sp$q[[paste0("Q", i)]], big.mark = ",")),
       fs = 6.6)
  }

  vline(0.72, 0.442, 0.40)
  grid.rect(
    x = unit(0.72, "npc"), y = unit(0.22, "npc"),
    width = unit(0.40, "npc"), height = unit(0.30, "npc"),
    gp = gpar(fill = NA, col = "black", lwd = 1.1)
  )
  g <- sp$g
  rr(0.60, 0.30, 0.165, 0.095, sprintf("Group 1:\nLow HHR + Low SOFA\n(N=%s)", format(g$LL, big.mark = ",")), 6.2)
  rr(0.84, 0.30, 0.165, 0.095, sprintf("Group 2:\nLow HHR + High SOFA\n(N=%s)", format(g$LH, big.mark = ",")), 6.2)
  rr(0.60, 0.15, 0.165, 0.095, sprintf("Group 3:\nHigh HHR + Low SOFA\n(N=%s)", format(g$HL, big.mark = ",")), 6.2)
  rr(0.84, 0.15, 0.165, 0.095, sprintf("Group 4:\nHigh HHR + High SOFA\n(N=%s)", format(g$HH, big.mark = ",")), 6.2)

  grid.text(
    "SOFA cutoff = 5; Groups 1-4 use quartile extremes of HHR (Q1/Q4) \u00d7 SOFA; middle quartiles excluded from Groups",
    x = 0.5, y = 0.025, gp = gpar(fontsize = 6.5, col = "grey35", fontfamily = ff)
  )
}

tmpdir <- tempfile("hhr_s1_")
dir.create(tmpdir)
parts <- character(0)
for (db in names(specs)) {
  p <- file.path(tmpdir, paste0("s1_", db, ".pdf"))
  draw_one(p, db, specs[[db]])
  parts <- c(parts, p)
  message("drew ", db, " -> ", p)
}

## stack vertically with PyMuPDF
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
cmd <- paste(
  shQuote(py), shQuote(pyscript),
  shQuote(parts[1]), shQuote(parts[2]), shQuote(dst)
)
status <- system(cmd)
if (!identical(as.integer(status), 0L)) stop("stack S1 failed", call. = FALSE)

## also mirror to index Figures/pdf if present
for (alt in c(file.path(ix, "Figures/pdf"), file.path(ix, "Figures"))) {
  if (dir.exists(alt)) {
    file.copy(dst, file.path(alt, basename(dst)), overwrite = TRUE)
  }
}

md <- c(
  "# Figure S1. Inclusion exclusion flowchart",
  "",
  "## 图面说明",
  "双库纳排流程拼图（上 MIMIC / 下 eICU）。主列：脓毒症成人 ICU 提取 → 剔除 HHR 成分缺失 → 分析队列。",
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
