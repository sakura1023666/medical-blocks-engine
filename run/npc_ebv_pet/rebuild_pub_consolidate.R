#!/usr/bin/env Rscript
# 期刊投稿版：拼合主文图 + 精简附表 + 三线表美化
# 源数字来自 summary（new）最新 Tables / 工作簿重算；不强制对齐报告标题值。
suppressPackageStartupMessages({
  library(openxlsx); library(ggplot2); library(patchwork); library(scales)
  library(survival); library(cmprsk); library(dplyr)
})

args <- commandArgs(trailingOnly = TRUE)
.get_arg <- function(flag, default = NULL) {
  i <- match(flag, args); if (is.na(i) || i >= length(args)) default else args[[i + 1L]]
}
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
source(file.path(root, "R/npc_ebv_pet_joint_analysis.R"))
if (file.exists(file.path(root, "R/utils.R"))) {
  tryCatch(source(file.path(root, "R/utils.R"), local = FALSE), error = function(e) NULL)
}

out_root <- Sys.getenv("NPC_CONSOLIDATE_OUT", unset = "")
if (!nzchar(out_root)) out_root <- .get_arg("--out", "/mnt/g/02block_result/53_NPC/ml_40395549/summary（new）")
arch_tbl <- file.path(out_root, "_archive_pre_pub_20261118", "Tables")
# 联合表源：默认同 out；summary（all）重导时用 --src-tables / 环境变量
src_tbl_arg <- Sys.getenv("NPC_CONSOLIDATE_SRC_TABLES", unset = "")
if (!nzchar(src_tbl_arg)) src_tbl_arg <- .get_arg("--src-tables", NULL)
src_tbl <- if (!is.null(src_tbl_arg) && nzchar(src_tbl_arg) && dir.exists(src_tbl_arg)) {
  src_tbl_arg
} else if (dir.exists(arch_tbl)) {
  arch_tbl
} else {
  file.path(out_root, "Tables")
}
workbook <- Sys.getenv("NPC_CONSOLIDATE_WORKBOOK", unset = "")
if (!nzchar(workbook)) {
  workbook <- .get_arg("--workbook", "/mnt/g/02block_result/53_NPC/ml_40395549/DATA/鼻咽癌EBV_PETCT数据表(1).xlsx")
}
# summary（all）文件名编号：Fig2–6 / S1–S3（与 build_summary_all 重命名对齐）
delivery_numbering <- identical(Sys.getenv("NPC_CONSOLIDATE_DELIVERY", unset = "0"), "1") ||
  "--delivery-numbering" %in% args ||
  identical(tolower(.get_arg("--delivery-numbering", "false")), "true")
wipe_tables <- !("--keep-tables" %in% args) && !delivery_numbering

fd <- file.path(out_root, "Figures", "pdf")
mddir <- file.path(out_root, "Figures", "image_information")
td <- file.path(out_root, "Tables")
dir.create(fd, FALSE, TRUE); dir.create(mddir, FALSE, TRUE); dir.create(td, FALSE, TRUE)

# wipe current delivery figs/tables (archived already)；delivery 模式只重画联合图，不碰 Tables
unlink(list.files(fd, full.names = TRUE))
unlink(list.files(mddir, full.names = TRUE))
if (isTRUE(wipe_tables)) {
  unlink(list.files(td, pattern = "\\.xlsx$", full.names = TRUE))
}

font <- if (exists("resolve_plot_font_family", mode = "function")) {
  resolve_plot_font_family("Times New Roman")
} else "Liberation Serif"
# cairo 对 "Times New Roman" 常走 Type0/Identity-H 且 sub=NO → 刻度空心方块；强制可子集化 Liberation
if (!nzchar(font) || grepl("^Times$|Noto|CJK", font, ignore.case = TRUE)) {
  font <- "Liberation Serif"
}

# ---- Journal theme ----
pal <- list(
  blue = "#1F4E79", blue2 = "#2E75B6", blue3 = "#5B9BD5",
  red = "#C00000", green = "#548235", grey = "#595959",
  fill = c("#1F4E79", "#2E75B6", "#5B9BD5", "#9DC3E6", "#C00000", "#548235", "#833C0C")
)
theme_pub <- function(base = 10) {
  theme_classic(base_family = font, base_size = base) %+replace%
    theme(
      plot.title = element_text(face = "bold", size = base + 1, hjust = 0, margin = margin(b = 4)),
      plot.subtitle = element_text(size = base - 1, color = pal$grey, hjust = 0, margin = margin(b = 6)),
      axis.title = element_text(size = base),
      axis.text = element_text(size = base - 1, color = "black"),
      legend.title = element_blank(),
      legend.position = "bottom",
      legend.text = element_text(size = base - 1),
      strip.background = element_blank(),
      strip.text = element_text(face = "bold", size = base),
      plot.margin = margin(6, 8, 4, 6),
      axis.line = element_line(linewidth = 0.4, color = "black"),
      axis.ticks = element_line(linewidth = 0.3)
    )
}
theme_set(theme_pub())

save_pdf <- function(path, plot, w = 7.2, h = 5.0) {
  if (file.exists(path)) unlink(path)
  opened <- FALSE
  # 优先 Liberation Serif（子集化）；禁止硬编码 Times New Roman → CID 乱码刻度
  if (isTRUE(capabilities("cairo"))) {
    opened <- tryCatch({
      grDevices::cairo_pdf(path, width = w, height = h, family = font); TRUE
    }, error = function(e) FALSE)
    if (!isTRUE(opened)) {
      opened <- tryCatch({
        grDevices::cairo_pdf(path, width = w, height = h, family = "Liberation Serif"); TRUE
      }, error = function(e) FALSE)
    }
  }
  if (!isTRUE(opened)) grDevices::pdf(path, width = w, height = h, family = font, useDingbats = FALSE)
  on.exit(grDevices::dev.off(), add = TRUE)
  print(plot)
}

# 交付编号：consolidate 内部 Fig1–6/S1–S2 → summary（all） Fig2–6/S1–S3
.fig_title <- function(joint_n, label) {
  if (!isTRUE(delivery_numbering)) {
    if (is.character(joint_n) && startsWith(joint_n, "S")) {
      return(paste0("Figure ", joint_n, ". ", label))
    }
    return(paste0("Figure ", joint_n, ". ", label))
  }
  map <- c(
    "1" = "2", "2" = "3", "3" = "4", "4" = "5", "5" = "6", "6" = "S1",
    "S1" = "S2", "S2" = "S3"
  )
  key <- as.character(joint_n)
  del <- if (key %in% names(map)) unname(map[[key]]) else key
  paste0("Figure ", del, ". ", label)
}
write_md <- function(stem, face, ctx) {
  writeLines(c(paste0("# ", stem), "", "## 图面说明", face, "", "## 分析上下文", ctx),
             file.path(mddir, paste0(stem, ".md")), useBytes = TRUE)
}

.rd_aliases <- c(
  "Table 2. Nested models 24-36 month IPCW-AUC across endpoints.xlsx" = "Table 2. Nested OOF IPCW-AUC across endpoints.xlsx",
  "Table 4. Adjusted HRs for EBV and PET markers across endpoints.xlsx" = "Table 4. Adjusted HRs for EBV and PET markers.xlsx",
  "Table 5. Landmark trajectory T2 incremental AUC.xlsx" = "Table 5. Landmark trajectory incremental AUC.xlsx",
  "Table S3. Temporal holdout DM AUC.xlsx" = "Table S2. Temporal holdout AUC.xlsx",
  "Table S4. Decision-curve net benefit DM 36-month.xlsx" = "Table S3. Decision-curve net benefit.xlsx",
  "Table S5. EBV PET RERI for distant metastasis.xlsx" = "Table S4. EBV PET quadrant and RERI.xlsx",
  "Table S5b. Quadrant counts authenticity note.xlsx" = "Table S4b. Quadrant counts authenticity note.xlsx",
  "Table S6. Sensitivity analyses AUC.xlsx" = "Table S5. Sensitivity analyses AUC.xlsx",
  "Table S9. Univariate Cox HR three endpoints.xlsx" = "Table S6. Univariable Cox HRs.xlsx",
  "Table S12. Competing-risk CIF absolute risks.xlsx" = "Table S8. Competing-risk CIF absolute risks.xlsx",
  "Table S16. Cohort A M0-M4 apparent AUC.xlsx" = "Table S10. Cohort A M0-M4 apparent AUC.xlsx",
  "Table S17. Partial Spearman EBV vs PET.xlsx" = "Table S11. Partial Spearman EBV vs PET.xlsx",
  "Table S18. Risk-score strata with locked cutoffs.xlsx" = "Table S12. Risk-score strata.xlsx",
  "Table S23. Biological relapse diagnostic performance.xlsx" = "Table S16. Biological relapse diagnostics.xlsx",
  "Table S29. Landmark T2 five-endpoint delta AUC.xlsx" = "Table S17. Landmark T2 incremental AUC.xlsx",
  "Table S31. Temporal holdout calibration.xlsx" = "Table S19. Temporal holdout calibration.xlsx",
  "Table S8. Apparent AUC cohort A and B.xlsx" = "Table S22. Apparent AUC cohorts A and B.xlsx"
)
rd <- function(f, startRow = 1L) {
  cands <- unique(c(f, unname(.rd_aliases[f]), names(.rd_aliases)[.rd_aliases == f]))
  cands <- cands[nzchar(cands) & !is.na(cands)]
  p <- NULL
  for (cand in cands) {
    pp <- file.path(src_tbl, cand)
    if (file.exists(pp)) { p <- pp; break }
  }
  if (is.null(p)) stop("Missing source table: ", f, " (tried: ", paste(cands, collapse = " | "), ")")
  x <- read.xlsx(p, startRow = startRow)
  if (ncol(x) > 1 && all(is.na(x[[1]]))) x <- x[, -1, drop = FALSE]
  # title / nested-title rows baked into body → promote first real header row
  if (nrow(x) >= 1) {
    hdr_tokens <- c("endpoint", "characteristic", "cohort", "stratum", "item", "metric",
                    "set", "scenario", "contrast", "model", "variable", "term",
                    "x", "y", "rho", "auc", "hr", "model family", "cause", "time")
    pick <- NA_integer_
    for (i in seq_len(min(6L, nrow(x)))) {
      row_cells <- tolower(trimws(as.character(unlist(x[i, , drop = TRUE]))))
      cell1 <- row_cells[[1]]
      if (cell1 %in% hdr_tokens || "endpoint" %in% row_cells || "variable" %in% row_cells) {
        pick <- i
        break
      }
    }
    if (is.finite(pick)) {
      hdr <- as.character(unlist(x[pick, , drop = FALSE]))
      x <- x[-seq_len(pick), , drop = FALSE]
      names(x) <- make.names(hdr, unique = TRUE)
    }
  }
  # Horizon mo → Horizon_mo（与下游 t2$Horizon_mo / s16$Horizon_mo 对齐）
  names(x) <- gsub("\\.+", "_", names(x))
  names(x) <- gsub("_+$", "", names(x))
  x
}
rd_s8 <- function() {
  f <- "Table S8. Apparent AUC cohort A and B.xlsx"
  cands <- unique(c(f, unname(.rd_aliases[f])))
  for (cand in cands) {
    pp <- file.path(src_tbl, cand)
    if (file.exists(pp)) return(read.xlsx(pp, startRow = 2))
  }
  stop("Missing S8/S22 apparent AUC table")
}

parse_hr <- function(s) {
  s <- as.character(s %||% "")[1L]
  if (!nzchar(s) || is.na(s)) return(c(hr = NA_real_, lo = NA_real_, hi = NA_real_))
  m <- regexec("([0-9.]+)\\s*\\(([0-9.]+),\\s*([0-9.]+)\\)", s)
  r <- tryCatch(regmatches(s, m)[[1]], error = function(e) character(0))
  if (length(r) < 4) return(c(hr = NA_real_, lo = NA_real_, hi = NA_real_))
  c(hr = as.numeric(r[2]), lo = as.numeric(r[3]), hi = as.numeric(r[4]))
}

write_booktabs <- function(df, path, title, footnotes = NULL) {
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    tryCatch({
      sci_xlsx_single_header_booktabs(
        filepath = path, title = title, df_body = df,
        footnotes = footnotes
      )
      return(invisible(TRUE))
    }, error = function(e) NULL)
  }
  wb <- createWorkbook(); addWorksheet(wb, "Table")
  writeData(wb, 1, title, 1, 1)
  writeData(wb, 1, df, 2, 1)
  addStyle(wb, 1, createStyle(fontName = "Times New Roman", fontSize = 12, textDecoration = "bold"), 1, 1)
  if (nrow(df) && ncol(df)) {
    addStyle(wb, 1, createStyle(fontName = "Times New Roman", fontSize = 10),
             rows = 2:(nrow(df) + 2), cols = 1:ncol(df), gridExpand = TRUE)
  }
  if (length(footnotes)) {
    r0 <- nrow(df) + 4L
    for (i in seq_along(footnotes)) writeData(wb, 1, footnotes[[i]], r0 + i - 1L, 1)
  }
  saveWorkbook(wb, path, overwrite = TRUE)
}

.message <- function(...) cat(sprintf(...), "\n", sep = "")

# ========================= data =========================
raw <- npc_ebv_pet_read_analysis_df(workbook)
dfA <- raw; dfB <- raw[as.integer(raw$include) == 1L, ]; rownames(dfB) <- NULL
lamA <- npc_ebv_pet_penalty_lambda("A")

t2 <- rd("Table 2. Nested models 24-36 month IPCW-AUC across endpoints.xlsx")
t3 <- rd("Table 3. Distant-metastasis paired delta AUC.xlsx")
t4 <- rd("Table 4. Adjusted HRs for EBV and PET markers across endpoints.xlsx")
t5 <- rd("Table 5. Landmark trajectory T2 incremental AUC.xlsx")
s3 <- rd("Table S3. Temporal holdout DM AUC.xlsx")
s4 <- rd("Table S4. Decision-curve net benefit DM 36-month.xlsx")
s5 <- rd("Table S5. EBV PET RERI for distant metastasis.xlsx")
s5b <- rd("Table S5b. Quadrant counts authenticity note.xlsx")
s6 <- rd("Table S6. Sensitivity analyses AUC.xlsx")
s9 <- rd("Table S9. Univariate Cox HR three endpoints.xlsx")
s12 <- rd("Table S12. Competing-risk CIF absolute risks.xlsx")
s16 <- rd("Table S16. Cohort A M0-M4 apparent AUC.xlsx")
s17 <- rd("Table S17. Partial Spearman EBV vs PET.xlsx")
s18 <- rd("Table S18. Risk-score strata with locked cutoffs.xlsx")
s23 <- rd("Table S23. Biological relapse diagnostic performance.xlsx")
s29 <- rd("Table S29. Landmark T2 five-endpoint delta AUC.xlsx")
s31 <- rd("Table S31. Temporal holdout calibration.xlsx")
s8 <- rd_s8()

# ========================= helper plots =========================
forest_from_hrdf <- function(d, title, subtitle = NULL, xlim = NULL) {
  d$lab <- factor(d$lab, levels = rev(unique(d$lab)))
  p <- ggplot(d, aes(hr, lab)) +
    geom_vline(xintercept = 1, linetype = 2, color = "grey55", linewidth = 0.35) +
    geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.18, orientation = "y",
                  color = pal$blue, linewidth = 0.45) +
    geom_point(size = 1.9, color = pal$blue) +
    scale_x_log10(breaks = c(0.25, 0.5, 1, 2, 4, 8)) +
    labs(title = title, subtitle = subtitle, x = "HR (95% CI)", y = NULL) +
    theme_pub(9)
  if (!is.null(xlim)) p <- p + coord_cartesian(xlim = xlim)
  p
}

# ========================= FIGURE 1: EBV coding =========================
# Rebuild compact coding figure from data
lod_vec <- as.character(dfB$lod)
if (!length(lod_vec) || all(is.na(lod_vec))) lod_vec <- as.character(dfB$lod_cat)
lod_tab <- as.data.frame(table(lod_vec, useNA = "no"), stringsAsFactors = FALSE)
names(lod_tab) <- c("LOD", "n")
lod_tab$n <- as.integer(lod_tab$n)
lod_tab <- lod_tab[order(-lod_tab$n), , drop = FALSE]
lod_tab$LOD <- factor(lod_tab$LOD, levels = lod_tab$LOD)
p1a <- ggplot(lod_tab, aes(LOD, n)) +
  geom_col(fill = pal$blue, width = 0.72) +
  geom_text(aes(label = n), vjust = -0.35, size = 2.8, family = font) +
  scale_y_continuous(expand = expansion(mult = c(0.02, 0.18))) +
  labs(title = "Recorded LOD counts", x = "LOD (copies/mL)", y = "Patients") +
  theme_pub(9) + theme(axis.text.x = element_text(angle = 30, hjust = 1))

# relative dose curves schematic: log10(1+v/LOD) vs absolute for LODs
v <- 10^seq(1, 6, length.out = 200)
lods <- sort(unique(as.numeric(as.character(dfB$lod))))
lods <- lods[is.finite(lods) & lods > 0]
if (!length(lods)) lods <- c(500, 1000, 5000)
curve_df <- do.call(rbind, lapply(lods, function(L) {
  data.frame(v = v, y = log10(1 + v / L), LOD = factor(L))
}))
p1b <- ggplot(curve_df, aes(v, y, color = LOD)) +
  geom_hline(yintercept = log10(2), linetype = 2, color = "grey50", linewidth = 0.35) +
  geom_line(linewidth = 0.55) +
  scale_x_log10(labels = label_number(scale_cut = cut_si(""))) +
  scale_color_manual(values = pal$fill[seq_along(lods)]) +
  labs(title = "Relative dose curves", x = "Absolute EBV DNA", y = "log10(1+v/LOD)") +
  theme_pub(9)

p1c <- ggplot(dfB, aes(x = t0_score)) +
  geom_histogram(bins = 28, fill = pal$blue2, color = "white", linewidth = 0.15) +
  labs(title = "Normalized T0 score", x = "T0 relative score", y = "Count") +
  theme_pub(9)

f1 <- (p1a | p1b | p1c) + plot_annotation(
  title = .fig_title("1", "EBV DNA LOD-relative coding"),
  theme = theme(plot.title = element_text(face = "bold", family = font, size = 12))
)
stem1 <- .fig_title("1", "EBV DNA LOD-relative coding")
save_pdf(file.path(fd, paste0(stem1, ".pdf")), f1, 10.5, 3.6)
write_md(stem1, "A LOD人数；B 相对化剂量曲线（虚线=达阈 log10(2)）；C T0归一分数分布。",
         "队列B N=391；病例级相对阈值编码。")

# ========================= FIGURE 2: correlation + trajectory overview =========================
# heatmap from S17 (partial) + simple traj counts if available
s17$rho <- as.numeric(s17$rho); s17$q <- as.numeric(s17$q)
# 禁止 "-0.00"：|rho|<0.005 显示 0.00
s17$lab <- ifelse(!is.finite(s17$rho), "",
                  ifelse(abs(s17$rho) < 0.005, "0.00", sprintf("%.2f", s17$rho)))
# 展示层禁下划线：轴标签走 display（t0_score → T0 score 等）
.disp_axis <- function(x) {
  x <- as.character(x)
  if (exists("pipeline_display_label", mode = "function")) {
    x <- vapply(x, function(z) pipeline_display_label(z), character(1L), USE.NAMES = FALSE)
  }
  x <- gsub("_", " ", x, fixed = TRUE)
  map <- c(
    "t0 score" = "T0 score", "t0 pos" = "T0+", "t2 score" = "T2 score",
    "t2 pos" = "T2+", "m score" = "M score", "mtvl" = "MTV", "mtv" = "MTV",
    "tlg" = "TLG", "ntr" = "NTR", "lnode" = "Lnode", "lmtv" = "MTV", "ltlg" = "TLG"
  )
  key <- tolower(trimws(x))
  ifelse(key %in% names(map), unname(map[key]), x)
}
if ("X" %in% names(s17)) s17$X <- .disp_axis(s17$X)
if ("Y" %in% names(s17)) s17$Y <- .disp_axis(s17$Y)
p2a <- ggplot(s17, aes(X, Y, fill = rho)) +
  geom_tile(color = "white", linewidth = 0.4) +
  geom_text(aes(label = lab), size = 2.6, family = font) +
  scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B", midpoint = 0,
                       name = "Partial rho") +
  labs(title = "Partial Spearman (EBV vs PET)", x = NULL, y = NULL) +
  theme_pub(9) + theme(axis.text.x = element_text(angle = 35, hjust = 1), legend.position = "right")

# trajectory composition from data（展示层一律英文，禁 CJK 字体进 PDF）
.tr_en <- function(x) {
  x <- as.character(x)
  out <- rep(NA_character_, length(x))
  out[x %in% c("低危", "低", "Low", "low")] <- "Low"
  out[x %in% c("中危", "中", "Mid", "mid", "Intermediate")] <- "Mid"
  out[x %in% c("高危", "高", "High", "high")] <- "High"
  out[is.na(out) & (!nzchar(x) | is.na(x))] <- "Unknown"
  out[is.na(out)] <- "Other"
  out
}
tr <- .tr_en(dfB$traj_risk)
tr_df <- as.data.frame(table(factor(tr, levels = c("Low", "Mid", "High", "Other", "Unknown"))),
                       stringsAsFactors = FALSE)
names(tr_df) <- c("Class", "n")
tr_df <- tr_df[tr_df$n > 0, , drop = FALSE]
tr_df$Class <- factor(tr_df$Class, levels = tr_df$Class[order(-tr_df$n)])
p2b <- ggplot(tr_df, aes(Class, n, fill = Class)) +
  geom_col(width = 0.72, show.legend = FALSE) +
  geom_text(aes(label = n), vjust = -0.35, size = 2.7, family = font) +
  scale_fill_manual(values = rep(pal$fill, length.out = nrow(tr_df))) +
  labs(title = "Trajectory risk tiers", x = NULL, y = "Patients") +
  theme_pub(9) + theme(axis.text.x = element_text(angle = 25, hjust = 1))

# KM by traj risk
d_km <- dfB
d_km$tr <- factor(tr, levels = c("Low", "Mid", "High"))
d_km <- d_km[!is.na(d_km$tr) & is.finite(d_km$pfs_time), ]
sf <- survfit(Surv(pfs_time, pfs_event) ~ tr, data = d_km)
km_df <- data.frame(time = sf$time, surv = sf$surv,
                    strata = factor(rep(gsub(".*=", "", names(sf$strata)), sf$strata),
                                   levels = c("Low", "Mid", "High")))
p2c <- ggplot(km_df, aes(time, surv, color = strata)) +
  geom_step(linewidth = 0.7) +
  coord_cartesian(xlim = c(0, 60), ylim = c(0.4, 1)) +
  scale_color_manual(values = c(Low = pal$blue3, Mid = pal$green, High = pal$red)) +
  labs(title = "PFS by trajectory tier", x = "Months", y = "PFS probability", color = NULL) +
  theme_pub(9)

f2 <- (p2a | p2b | p2c) + plot_annotation(
  title = .fig_title("2", "EBV-PET correlation and trajectory phenotype"),
  theme = theme(plot.title = element_text(face = "bold", family = font, size = 12))
)
stem2 <- .fig_title("2", "EBV-PET correlation and trajectory phenotype")
save_pdf(file.path(fd, paste0(stem2, ".pdf")), f2, 11.2, 3.8)
write_md(stem2, "A 偏Spearman；B 轨迹风险层构成；C 轨迹分层PFS KM（描述性）。",
         "队列B；轨迹含治疗期信息，不作独立预后结论。")

# ========================= FIGURE 3: association forests + HR matrix =========================
# Univariate from S9 (columns may be Endpoint/Variable/HR/lo/hi)
nm9 <- names(s9)
col_end <- nm9[grep("^End|^endpoint", nm9, ignore.case = TRUE)[1]]
col_var <- nm9[grep("^Var|^variable", nm9, ignore.case = TRUE)[1]]
col_hr <- nm9[grep("^HR$", nm9, ignore.case = TRUE)[1]]
col_lo <- nm9[grep("^lo$|lower|CI_lo", nm9, ignore.case = TRUE)[1]]
col_hi <- nm9[grep("^hi$|upper|CI_hi", nm9, ignore.case = TRUE)[1]]
uv_vars <- c("age", "Lnode", "Lmtv", "Ltlg", "t0_score", "t0_pos")
uv <- list()
for (i in seq_len(nrow(s9))) {
  v <- as.character(s9[[col_var]][i]); e <- as.character(s9[[col_end]][i])
  if (is.na(v) || is.na(e) || !nzchar(v) || !nzchar(e)) next
  if (!v %in% uv_vars || !e %in% c("OS", "PFS", "DM")) next
  hr <- suppressWarnings(as.numeric(s9[[col_hr]][i]))
  lo <- suppressWarnings(as.numeric(s9[[col_lo]][i]))
  hi <- suppressWarnings(as.numeric(s9[[col_hi]][i]))
  if (!is.finite(hr)) next
  uv[[length(uv) + 1]] <- data.frame(endpoint = e, variable = v, hr = hr, lo = lo, hi = hi, stringsAsFactors = FALSE)
}
uv <- do.call(rbind, uv)
if (is.null(uv) || !nrow(uv)) stop("Univariable forest empty after S9 parse")
labmap_uv <- c(age = "Age", Lnode = "Lnode", Lmtv = "MTV", Ltlg = "TLG",
               t0_score = "T0 score", t0_pos = "T0+")
uv$lab <- paste0(ifelse(is.na(labmap_uv[uv$variable]), uv$variable, labmap_uv[uv$variable]),
                 " | ", uv$endpoint)
p3a <- forest_from_hrdf(
  uv, "Univariable HR",
  if (isTRUE(delivery_numbering)) "Selected markers; Table S6" else "Selected markers; Table S9"
)

# Multivariable key from Table4
.norm_names <- function(d) {
  nms <- tolower(gsub("[^A-Za-z0-9]+", "_", names(d)))
  nms <- gsub("^_|_$", "", nms)
  names(d) <- make.unique(nms)
  d
}
.norm_var <- function(v) {
  v <- tolower(trimws(as.character(v)))
  v <- gsub("[^a-z0-9]+", "_", v)
  v <- gsub("^_|_$", "", v)
  # aliases from display labels
  map <- c(
    "t" = "t_ord", "t_ord" = "t_ord", "t_category_ordinal" = "t_ord",
    "n" = "n_ord", "n_ord" = "n_ord", "n_category_ordinal" = "n_ord",
    "dx_year" = "dx_year", "diagnosis_year" = "dx_year",
    "t0" = "t0_score", "t0_score" = "t0_score", "t0_pos" = "t0_pos",
    "lnode" = "Lnode", "lmtv" = "Lmtv", "ltlg" = "Ltlg", "lntr" = "Lntr",
    "age" = "age", "male" = "male"
  )
  if (v %in% names(map)) unname(map[[v]]) else v
}
t4 <- .norm_names(t4)
# HR column may be hr_ci / hr
hr_col <- names(t4)[match(TRUE, names(t4) %in% c("hr_ci", "hr", "hr_95_ci"))]
if (is.na(hr_col)) hr_col <- names(t4)[grep("^hr", names(t4))[1]]
mv_vars <- c("age", "male", "t_ord", "n_ord", "Lnode", "Lmtv", "t0_pos", "t0_score")
mv <- list()
for (i in seq_len(nrow(t4))) {
  vv <- .norm_var(t4$variable[i])
  ee <- as.character(t4$endpoint[i])
  if (is.na(vv) || is.na(ee) || !vv %in% mv_vars) next
  if (!ee %in% c("OS", "PFS", "DM")) next
  h <- parse_hr(t4[[hr_col]][i]); if (!is.finite(h["hr"])) next
  mv[[length(mv) + 1]] <- data.frame(
    endpoint = factor(ee, levels = c("OS", "PFS", "DM")),
    variable = vv, hr = unname(h["hr"]), lo = unname(h["lo"]), hi = unname(h["hi"]),
    stringsAsFactors = FALSE
  )
}
mv <- do.call(rbind, mv)
if (is.null(mv) || !nrow(mv)) stop("Multivariable forest empty after Table 4 parse")
labmap <- c(age = "Age", male = "Male", t_ord = "T", n_ord = "N",
            Lnode = "Lnode", Lmtv = "MTV", t0_pos = "T0+", t0_score = "T0 score")
mv$varlab <- factor(labmap[mv$variable], levels = rev(unname(labmap[mv_vars])))
p3b <- ggplot(mv, aes(hr, varlab)) +
  geom_vline(xintercept = 1, linetype = 2, color = "grey55", linewidth = 0.35) +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.18, orientation = "y",
                color = pal$blue2, linewidth = 0.4) +
  geom_point(size = 1.6, color = pal$blue2) +
  facet_wrap(~endpoint, nrow = 1, scales = "free_x") +
  scale_x_log10() +
  labs(title = "Multivariable adjusted HR",
       subtitle = if (isTRUE(delivery_numbering)) "Table 3" else "Table 4",
       x = "HR (95% CI)", y = NULL) +
  theme_pub(9)

# HR matrix heatmap (log-HR) for Fig13 role
hm <- list()
for (i in seq_len(nrow(t4))) {
  h <- parse_hr(t4[[hr_col]][i]); if (!is.finite(h["hr"])) next
  hm[[length(hm) + 1]] <- data.frame(
    endpoint = as.character(t4$endpoint[i]), variable = .norm_var(t4$variable[i]),
    loghr = log(unname(h["hr"])), hr = unname(h["hr"]), stringsAsFactors = FALSE
  )
}
hm <- do.call(rbind, hm)
hm$endpoint <- factor(hm$endpoint, levels = c("OS", "PFS", "DM", "DM+D", "LR"))
keep_v <- c("age", "Lnode", "Lmtv", "Ltlg", "Lntr", "t0_pos", "t0_score")
labmap_hm <- c(age = "Age", Lnode = "Lnode", Lmtv = "MTV", Ltlg = "TLG",
               Lntr = "NTR", t0_pos = "T0+", t0_score = "T0 score")
hm <- hm[hm$variable %in% keep_v, ]
hm$varlab <- factor(labmap_hm[hm$variable], levels = rev(unname(labmap_hm[keep_v])))
p3c <- ggplot(hm, aes(endpoint, varlab, fill = loghr)) +
  geom_tile(color = "white", linewidth = 0.35) +
  geom_text(aes(label = sprintf("%.2f", hr)), size = 2.3, family = font) +
  scale_fill_gradient2(low = "#2166AC", mid = "white", high = "#B2182B", midpoint = 0,
                       name = "log HR") +
  labs(title = "Adjusted HR matrix",
       subtitle = if (isTRUE(delivery_numbering)) "Cell = HR; Table 3" else "Cell = HR; Table 4",
       x = NULL, y = NULL) +
  theme_pub(9) + theme(legend.position = "right")

f3 <- (p3a / p3b / p3c) + plot_layout(heights = c(1.1, 1.0, 0.95)) +
  plot_annotation(title = .fig_title("3", "Associations across endpoints"),
                  theme = theme(plot.title = element_text(face = "bold", family = font, size = 12)))
stem3 <- .fig_title("3", "Associations across endpoints")
save_pdf(file.path(fd, paste0(stem3, ".pdf")), f3, 8.8, 10.2)
write_md(stem3,
         if (isTRUE(delivery_numbering))
           "A 单因素森林（Table S6）；B 多变量三终点森林（Table 3）；C 调整HR矩阵（Table 3，单元格为HR）。"
         else
           "A 单因素森林（S9选变量）；B 多变量三终点森林（Table4）；C 调整HR矩阵（Table4，单元格为HR）。",
         "队列B；Lnode/MTV等为log2(1+x)尺度（见表注）。")

# ========================= FIGURE 4: discrimination (A + B) =========================
# Cohort A M0-M4 bars from S16
.safe_factor_col <- function(d, col, levels) {
  if (is.null(d) || !nrow(d)) return(d)
  if (!col %in% names(d)) stop("Missing column ", col, " in ", paste(names(d), collapse = ","))
  v <- as.character(d[[col]])
  bad <- is.na(v) | !nzchar(trimws(v)) | toupper(trimws(v)) %in% c("NA", "N/A", "NULL")
  d <- d[!bad, , drop = FALSE]
  if (!nrow(d)) return(d)
  v <- as.character(d[[col]])
  keep_lv <- intersect(levels, unique(v))
  if (!length(keep_lv)) keep_lv <- unique(v)
  d[[col]] <- factor(v, levels = keep_lv)
  d
}
.html_decode <- function(x) {
  x <- as.character(x)
  x <- gsub("&#8211;", "\u2013", x, fixed = TRUE)
  x <- gsub("&ndash;", "\u2013", x, fixed = TRUE)
  x <- gsub("&#8212;", "\u2014", x, fixed = TRUE)
  x <- gsub("&mdash;", "\u2014", x, fixed = TRUE)
  x <- gsub("&gt;", ">", x, fixed = TRUE)
  x <- gsub("&lt;", "<", x, fixed = TRUE)
  x <- gsub("&amp;", "&", x, fixed = TRUE)
  x <- gsub("&quot;", "\"", x, fixed = TRUE)
  x
}
s16$AUC <- as.numeric(s16$AUC)
s16_36 <- s16[!is.na(s16$Endpoint) & as.integer(s16$Horizon_mo) == 36, , drop = FALSE]
if (!nrow(s16_36)) stop("s16_36 empty after horizon filter")
s16_36 <- .safe_factor_col(s16_36, "Model", c("M0", "M1", "M2", "M3", "M4"))
s16_36 <- .safe_factor_col(s16_36, "Endpoint", c("OS", "PFS", "DM"))
ylim_a <- max(s16_36$AUC, na.rm = TRUE)
if (!is.finite(ylim_a)) ylim_a <- 0.9
p4a <- ggplot(s16_36, aes(Model, AUC, fill = Endpoint)) +
  geom_col(position = position_dodge(0.78), width = 0.72) +
  geom_text(aes(label = sprintf("%.2f", AUC)), position = position_dodge(0.78),
            vjust = -0.3, size = 2.2, family = font) +
  coord_cartesian(ylim = c(0.55, ylim_a + 0.08)) +
  scale_fill_manual(values = c(OS = pal$blue, PFS = pal$blue2, DM = pal$red)) +
  labs(title = "Cohort A apparent 36-mo AUC",
       subtitle = if (isTRUE(delivery_numbering))
         "Stage-based M0\u2013M4 (N=412); ridge penalty \u03bb=0.03"
       else "Stage-based M0-M4; lambda=0.03 (S16)",
       x = NULL, y = "IPCW-AUC") +
  theme_pub(9)

# Cohort B OOF heatmap from Table2 @36（剔 NA Model/Endpoint 行，禁幽灵 NA 轴）
t2_36 <- t2[is.finite(as.integer(t2$Horizon_mo)) & as.integer(t2$Horizon_mo) == 36, , drop = FALSE]
t2_36$AUC <- as.numeric(t2_36$AUC)
t2_36 <- t2_36[
  !is.na(t2_36$Model) & !is.na(t2_36$Endpoint) &
    !is.na(t2_36$AUC) & is.finite(t2_36$AUC) &
    !toupper(trimws(as.character(t2_36$Model))) %in% c("NA", "N/A", "") &
    !toupper(trimws(as.character(t2_36$Endpoint))) %in% c("NA", "N/A", ""),
  ,
  drop = FALSE
]
t2_36 <- .safe_factor_col(t2_36, "Model", c("C", "E", "P2", "P6", "EP2", "EP6", "EP2X"))
t2_36 <- .safe_factor_col(t2_36, "Endpoint", c("OS", "PFS", "DM", "DM+D", "LR"))
if (!nrow(t2_36)) stop("t2_36 empty after NA drop")
p4b <- ggplot(t2_36, aes(Model, Endpoint, fill = AUC)) +
  geom_tile(color = "white", linewidth = 0.4) +
  geom_text(aes(label = sprintf("%.3f", AUC)), size = 2.5, family = font) +
  scale_fill_gradient(low = "#F7FBFF", high = "#08306B", name = "OOF AUC") +
  labs(title = "Cohort B OOF AUC heatmap",
       subtitle = if (isTRUE(delivery_numbering))
         "8\u00d75-fold OOF; ridge penalty \u03bb=5 (Table 2)"
       else "8x5-fold; lambda=5 (Table 2)",
       x = NULL, y = NULL) +
  theme_pub(9) + theme(legend.position = "right")

# DM paired gains
t3_36 <- t3[is.finite(as.integer(t3$Horizon_mo)) & as.integer(t3$Horizon_mo) == 36, , drop = FALSE]
if (!nrow(t3_36)) {
  t3_36 <- t3[is.finite(as.integer(t3$Horizon_mo)) & as.integer(t3$Horizon_mo) == 24, , drop = FALSE]
}
t3_36$Delta_AUC <- as.numeric(t3_36$Delta_AUC)
t3_36$CI_lo <- as.numeric(t3_36$CI_lo); t3_36$CI_hi <- as.numeric(t3_36$CI_hi)
t3_36$Contrast <- factor(as.character(t3_36$Contrast), levels = rev(unique(as.character(t3_36$Contrast))))
p4c <- ggplot(t3_36, aes(Delta_AUC, Contrast)) +
  geom_vline(xintercept = 0, linetype = 2, color = "grey55") +
  geom_errorbar(aes(xmin = CI_lo, xmax = CI_hi), width = 0.18, orientation = "y",
                color = pal$blue, linewidth = 0.45) +
  geom_point(size = 2, color = pal$blue) +
  labs(title = "DM paired Delta AUC",
       subtitle = if (isTRUE(delivery_numbering))
         "800 paired bootstrap (Table S7)"
       else "800 paired bootstrap (Table 3)",
       x = "Delta AUC (95% CI)", y = NULL) +
  theme_pub(9)

f4 <- (p4a | p4b) / p4c + plot_layout(heights = c(1.15, 0.85)) +
  plot_annotation(title = .fig_title("4", "Discrimination: cohort A apparent and cohort B OOF"),
                  theme = theme(plot.title = element_text(face = "bold", family = font, size = 12)))
stem4 <- .fig_title("4", "Discrimination cohort A and cohort B OOF")
save_pdf(file.path(fd, paste0(stem4, ".pdf")), f4, 10.8, 7.2)
write_md(stem4,
         if (isTRUE(delivery_numbering))
           "A 口径A M0-M4表观AUC（ridge \u03bb=0.03）；B 口径B七模型折外热图（Table 2）；C 远转配对Delta AUC（Table S7）。"
         else
           "A 口径A M0-M4表观AUC（S16）；B 口径B七模型折外热图（Table2）；C 远转配对Delta AUC（Table3）。",
         "A: N=412 ridge \u03bb=0.03；B: N=391 OOF 8\u00d75 ridge \u03bb=5。")

# ========================= FIGURE 5: stratification + landmark + holdout =========================
# Quadrant
dQ <- tryCatch(.npc_endpoint_df(dfB, "DM"), error = function(e) NULL)
if (!is.null(dQ)) {
  dQ$eh <- as.integer(dQ$ebv_high %in% 1L); dQ$ph <- as.integer(dQ$pet_high %in% 1L)
  evQ <- as.integer(dQ$cause == 1L)
  er <- aggregate(evQ ~ eh + ph, data = dQ, FUN = function(z) c(rate = mean(z), n = length(z)))
  er <- data.frame(eh = er$eh, ph = er$ph, rate = er$evQ[, 1], n = er$evQ[, 2])
} else {
  er <- data.frame(eh = c(0, 1, 0, 1), ph = c(0, 0, 1, 1), rate = NA, n = NA)
}
p5a <- ggplot(er, aes(factor(eh, labels = c("EBV low", "EBV high")),
                      factor(ph, labels = c("PET low", "PET high")), fill = rate)) +
  geom_tile(color = "white", linewidth = 0.7) +
  geom_text(aes(label = sprintf("%.1f%%\nn=%d", 100 * rate, n)), family = font, lineheight = 0.95, size = 3) +
  scale_fill_gradient(low = "#F7FBFF", high = "#08306B", name = "DM rate") +
  labs(title = "EBV x PET quadrants", subtitle = "PET high=TLG>65|NTR>0.64", x = NULL, y = NULL) +
  theme_pub(9) + theme(legend.position = "right")

# Risk score KM tertiles
bb <- dfB
z <- function(x) {
  x <- as.numeric(x); s <- sd(x, na.rm = TRUE)
  if (!is.finite(s) || s < 1e-12) rep(0, length(x)) else (x - mean(x, na.rm = TRUE)) / s
}
bb$age_z <- z(bb$age); bb$t0_z <- z(bb$t0_score); bb$Lmtv_z <- z(bb$Lmtv); bb$Lnode_z <- z(bb$Lnode)
fit6 <- coxph(Surv(pfs_time, pfs_event) ~ age_z + male + t_ord + n_ord + t0_z + Lmtv_z + Lnode_z, data = bb)
lp <- as.numeric(predict(fit6, newdata = bb, type = "lp"))
score <- 100 * (lp - min(lp, na.rm = TRUE)) / (max(lp, na.rm = TRUE) - min(lp, na.rm = TRUE))
bb$tert <- cut(score, breaks = c(-Inf, 45.9, 58.71, Inf), labels = c("Low", "Mid", "High"), right = FALSE)
km_one <- function(time, event, tert, ylab) {
  d <- data.frame(time = time, event = event, tert = tert)
  d <- d[is.finite(d$time) & !is.na(d$tert), ]
  sf <- survfit(Surv(time, event) ~ tert, data = d)
  data.frame(time = sf$time, surv = sf$surv,
             tert = factor(rep(gsub(".*=", "", names(sf$strata)), sf$strata),
                           levels = c("Low", "Mid", "High")),
             ylab = ylab)
}
dfs <- rbind(
  km_one(bb$os_time, bb$os_event, bb$tert, "OS"),
  km_one(bb$pfs_time, bb$pfs_event, bb$tert, "PFS"),
  km_one(bb$dm_time, as.integer(bb$dm_status == 1L), bb$tert, "DM")
)
p5b <- ggplot(dfs, aes(time, surv, color = tert)) +
  geom_step(linewidth = 0.65) +
  facet_wrap(~ylab, nrow = 1) +
  coord_cartesian(xlim = c(0, 60), ylim = c(0.4, 1)) +
  scale_color_manual(values = c(Low = pal$blue3, Mid = pal$green, High = pal$red)) +
  labs(title = "Risk-score tertile KM",
       subtitle = if (isTRUE(delivery_numbering)) "Cuts 45.9 / 58.71 (pre-specified)" else "Cuts 45.9 / 58.71 (S18)",
       x = "Months", y = "Event-free", color = NULL) +
  theme_pub(9)

# T2 delta + trajectory delta
s29 <- .safe_factor_col(s29, "Endpoint", c("OS", "PFS", "DM", "DM+D", "LR"))
for (v in c("Delta_AUC", "CI_lo", "CI_hi")) {
  if (v %in% names(s29)) s29[[v]] <- as.numeric(s29[[v]])
}
# S17 列名可能是 AUC_plus_T2 / Delta_AUC
if (!"Delta_AUC" %in% names(s29)) {
  alt <- names(s29)[grep("Delta", names(s29), ignore.case = TRUE)][1]
  if (!is.na(alt)) s29$Delta_AUC <- as.numeric(s29[[alt]])
}
if (!"CI_lo" %in% names(s29)) {
  alt <- names(s29)[grep("CI_lo|CIlo|lo$", names(s29), ignore.case = TRUE)][1]
  if (!is.na(alt)) s29$CI_lo <- as.numeric(s29[[alt]])
}
if (!"CI_hi" %in% names(s29)) {
  alt <- names(s29)[grep("CI_hi|CIhi|hi$", names(s29), ignore.case = TRUE)][1]
  if (!is.na(alt)) s29$CI_hi <- as.numeric(s29[[alt]])
}
p5c <- ggplot(s29, aes(Endpoint, Delta_AUC)) +
  geom_hline(yintercept = 0, linetype = 2, color = "grey55") +
  geom_col(width = 0.65, fill = pal$blue2) +
  geom_errorbar(aes(ymin = CI_lo, ymax = CI_hi), width = 0.15, linewidth = 0.35) +
  labs(title = "+T2 Delta AUC (9-mo)",
       subtitle = if (isTRUE(delivery_numbering)) "Landmark T2 analysis" else "S29",
       y = "Delta AUC", x = NULL) +
  theme_pub(9)

t5$Landmark_mo <- suppressWarnings(as.integer(t5$Landmark_mo))
t5$Delta_AUC <- suppressWarnings(as.numeric(t5$Delta_AUC))
t5$CI_lo <- suppressWarnings(as.numeric(t5$CI_lo))
t5$CI_hi <- suppressWarnings(as.numeric(t5$CI_hi))
t5_plot <- t5[is.finite(t5$Landmark_mo) & is.finite(t5$Delta_AUC), , drop = FALSE]
t5_plot$Landmark_mo <- factor(t5_plot$Landmark_mo, levels = sort(unique(t5_plot$Landmark_mo)))
p5d <- ggplot(t5_plot, aes(Landmark_mo, Delta_AUC)) +
  geom_hline(yintercept = 0, linetype = 2, color = "grey55") +
  geom_col(width = 0.65, fill = pal$green) +
  geom_errorbar(aes(ymin = CI_lo, ymax = CI_hi), width = 0.15, linewidth = 0.35) +
  labs(title = "+Trajectory Delta AUC (DM)",
       subtitle = if (isTRUE(delivery_numbering)) "Landmark trajectory analysis" else "Table 5",
       y = "Delta AUC", x = "Landmark (mo)") +
  theme_pub(9)

# Holdout AUC DM + calibration
s3$AUC <- as.numeric(s3$AUC)
s3_dm <- s3[s3$Endpoint == "DM", ]
s3_dm$Model <- factor(s3_dm$Model, levels = c("C", "E", "P2", "EP2"))
p5e <- ggplot(s3_dm, aes(Model, AUC)) +
  geom_col(width = 0.65, fill = pal$blue) +
  geom_text(aes(label = sprintf("%.3f", AUC)), vjust = -0.35, size = 2.5, family = font) +
  coord_cartesian(ylim = c(0.5, max(s3_dm$AUC) + 0.1)) +
  labs(title = "Holdout DM AUC",
       subtitle = if (isTRUE(delivery_numbering)) "Table S2" else "S3",
       y = "AUC", x = NULL) +
  theme_pub(9)

s31$Predicted_pct <- as.numeric(s31$Predicted_pct)
s31$Observed_pct <- as.numeric(s31$Observed_pct)
s31$label <- gsub("Holdout ", "", as.character(s31$Set))
mx <- max(c(s31$Predicted_pct, s31$Observed_pct), na.rm = TRUE) * 1.2
p5f <- ggplot(s31, aes(Predicted_pct, Observed_pct, label = label)) +
  geom_abline(slope = 1, intercept = 0, linetype = 2, color = "grey55") +
  geom_point(size = 2.3, color = pal$blue) +
  geom_text(vjust = -0.55, size = 2.2, family = font) +
  coord_equal(xlim = c(0, mx), ylim = c(0, mx)) +
  labs(title = "Holdout calibration",
       subtitle = if (isTRUE(delivery_numbering)) "Table S9 EP2 36-mo DM" else "S31 EP2 36-mo DM",
       x = "Predicted (%)", y = "Observed (%)") +
  theme_pub(9)

f5 <- (p5a | p5b) / (p5c | p5d | p5e | p5f) +
  plot_layout(heights = c(1.05, 1)) +
  plot_annotation(title = .fig_title("5", "Stratification, landmark increments, and temporal holdout"),
                  theme = theme(plot.title = element_text(face = "bold", family = font, size = 12)))
stem5 <- .fig_title("5", "Stratification landmark and temporal holdout")
save_pdf(file.path(fd, paste0(stem5, ".pdf")), f5, 12.5, 8.0)
write_md(stem5,
         "A 四象限远转粗率；B 风险分三分位KM；C +T2增量；D 轨迹增量；E 年代留出DM AUC；F 留出校准。",
         if (isTRUE(delivery_numbering))
           "交付编号对齐：E→Table S2；F→Table S9；人数为真实重算。"
         else
           "同源 S5/S18/S29/Table5/S3/S31；人数为真实重算。")

# ========================= FIGURE 6: clinical utility bundle =========================
# Bio metrics
s23$Metric <- as.character(s23[[1]]); s23$Value <- as.character(s23[[2]])
getv <- function(key) {
  i <- grep(key, s23$Metric, ignore.case = TRUE)[1]
  if (is.na(i)) return(NA_real_)
  suppressWarnings(as.numeric(s23$Value[i]))
}
bio <- data.frame(
  Metric = factor(c("Sensitivity", "Specificity", "PPV", "NPV"),
                  levels = c("Sensitivity", "Specificity", "PPV", "NPV")),
  Value = c(getv("^Sensitivity"), getv("^Specificity"), getv("^PPV"), getv("^NPV"))
)
p6a <- ggplot(bio, aes(Metric, Value)) +
  geom_col(width = 0.62, fill = pal$blue2) +
  geom_text(aes(label = sprintf("%.3f", Value)), vjust = -0.35, size = 2.6, family = font) +
  coord_cartesian(ylim = c(0, 1.08)) +
  labs(title = "Biological relapse diagnostics",
       subtitle = if (isTRUE(delivery_numbering))
         "Apparent metrics (Table S32)"
       else "S23 date rules",
       y = "Proportion", x = NULL) +
  theme_pub(9)

# Sensitivity AUC（解码 HTML 实体；禁图面 &#8211; / &gt;）
s6$AUC <- as.numeric(s6$AUC)
sc_col <- if ("Scenario" %in% names(s6)) "Scenario" else names(s6)[1]
s6$Scenario <- .html_decode(s6[[sc_col]])
s6$Scenario <- gsub("III\u2013IVA only|III-IVA only", "III\u2013IVA only", s6$Scenario)
s6$Scenario <- gsub("Exclude TLG discrepancy >5%", "Exclude TLG discrepancy >5%", s6$Scenario)
s6 <- s6[!is.na(s6$AUC) & is.finite(s6$AUC) & nzchar(s6$Scenario), , drop = FALSE]
s6$Scenario <- factor(s6$Scenario, levels = rev(unique(s6$Scenario)))
p6b <- ggplot(s6, aes(AUC, Scenario)) +
  geom_col(width = 0.72, fill = pal$blue3) +
  geom_text(aes(label = sprintf("%.3f", AUC)), hjust = -0.08, size = 2.3, family = font) +
  coord_cartesian(xlim = c(0.55, max(s6$AUC, na.rm = TRUE) + 0.12)) +
  labs(title = "Sensitivity analyses (OOF AUC)",
       subtitle = if (isTRUE(delivery_numbering)) "Table S5" else "S6",
       x = "AUC", y = NULL) +
  theme_pub(8.5)

# Two-cohort boundary: A apparent / B apparent / B OOF
b_oof <- t2[as.integer(t2$Horizon_mo) == 36 & t2$Endpoint %in% c("OS", "PFS", "DM") &
              t2$Model %in% c("C", "EP2"), c("Endpoint", "Model", "AUC")]
b_oof$Cohort <- "B OOF"
a_app <- s8[s8$Cohort == "A" & s8$Endpoint %in% c("OS", "PFS", "DM") & s8$Model %in% c("C", "EP2"), ]
a_app$Cohort <- "A apparent"; a_app$AUC <- as.numeric(a_app$AUC)
b_app <- s8[s8$Cohort == "B" & s8$Endpoint %in% c("OS", "PFS", "DM") & s8$Model %in% c("C", "EP2"), ]
b_app$Cohort <- "B apparent"; b_app$AUC <- as.numeric(b_app$AUC)
bnd <- rbind(
  a_app[, c("Cohort", "Endpoint", "Model", "AUC")],
  b_app[, c("Cohort", "Endpoint", "Model", "AUC")],
  data.frame(Cohort = b_oof$Cohort, Endpoint = b_oof$Endpoint, Model = b_oof$Model,
             AUC = as.numeric(b_oof$AUC))
)
bnd$Cohort <- factor(bnd$Cohort, levels = c("A apparent", "B apparent", "B OOF"))
bnd <- .safe_factor_col(bnd, "Endpoint", c("OS", "PFS", "DM"))
bnd <- .safe_factor_col(bnd, "Model", c("C", "EP2"))
# 标签放柱内，避免 0.78/0.79 叠压；副题写明 apparent≠Table2
p6c <- ggplot(bnd, aes(Endpoint, AUC, fill = Model)) +
  geom_col(position = position_dodge(0.78), width = 0.72) +
  facet_wrap(~Cohort, nrow = 1) +
  geom_text(aes(label = sprintf("%.2f", AUC)), position = position_dodge(0.78),
            vjust = 1.35, size = 1.85, family = font, color = "white") +
  coord_cartesian(ylim = c(0.55, max(as.numeric(bnd$AUC), na.rm = TRUE) + 0.06)) +
  scale_fill_manual(values = c(C = "grey65", EP2 = pal$blue)) +
  labs(title = "Two-cohort discrimination boundary",
       subtitle = if (isTRUE(delivery_numbering))
         "A/B apparent (cohort AUC); B OOF only from Table 2"
       else "A/B apparent from S8; B OOF from latest Table 2",
       x = NULL, y = "36-mo AUC") +
  theme_pub(9)

# DCA optional small - sample net benefit at thresholds if columns exist
p6d <- NULL
if (all(c("threshold", "net_benefit") %in% tolower(names(s4))) || ncol(s4) >= 3) {
  nm <- names(s4)
  thr <- s4[[grep("thr|Thresh", nm, ignore.case = TRUE)[1]]]
  nb <- s4[[grep("net|benefit|NB", nm, ignore.case = TRUE)[1]]]
  mod <- s4[[grep("Model|Strategy|model", nm, ignore.case = TRUE)[1]]]
  dca <- data.frame(threshold = as.numeric(thr), net_benefit = as.numeric(nb),
                    model = as.character(mod))
  dca <- dca[is.finite(dca$threshold) & is.finite(dca$net_benefit), ]
  dca <- dca[dca$model %in% c("C", "E", "P2", "EP2", "Treat all", "Treat none"), ]
  if (nrow(dca)) {
    p6d <- ggplot(dca, aes(threshold, net_benefit, color = model)) +
      geom_line(linewidth = 0.55) +
      coord_cartesian(xlim = c(0.05, 0.30)) +
      labs(title = "Decision curve (DM 36-mo)",
           subtitle = if (isTRUE(delivery_numbering)) "Table S8 / S3" else "S4",
           x = "Threshold", y = "Net benefit") +
      theme_pub(9)
  }
}
if (is.null(p6d)) {
  f6 <- (p6a | p6c) / p6b + plot_layout(heights = c(1, 1.2))
} else {
  f6 <- (p6a | p6d | p6c) / p6b + plot_layout(heights = c(1, 1.15))
}
f6 <- f6 + plot_annotation(
  title = .fig_title("6", if (isTRUE(delivery_numbering))
    "Joint clinical utility, sensitivity, and cohort boundary"
  else "Clinical utility, sensitivity, and cohort boundary"),
  theme = theme(plot.title = element_text(face = "bold", family = font, size = 12)))
stem6 <- .fig_title("6", if (isTRUE(delivery_numbering))
  "Joint clinical utility sensitivity and cohort boundary"
else "Clinical utility sensitivity and cohort boundary")
save_pdf(file.path(fd, paste0(stem6, ".pdf")), f6, 12.0, 8.2)
write_md(stem6,
         if (isTRUE(delivery_numbering))
           "A 生物学复发诊断指标；B 敏感性折外AUC（Table S5）；C 两口径判别边界（Table 2）；若有则含DCA（Table S8/S3）。"
         else
           "A 生物学复发诊断指标（S23）；B 敏感性折外AUC（S6）；C 两口径判别边界（S8+最新Table2 OOF）；若有则含DCA（S4）。",
         "主结论以口径B折外为准。")

# ========================= FIGURE S1: CIF =========================
s12$CIF <- as.numeric(s12$CIF)
s12$Time_mo <- as.numeric(s12$Time_mo)
s12$Cause <- factor(s12$Cause, levels = c("primary", "competing"),
                    labels = c("Primary event", "Competing death"))
pS1 <- ggplot(s12[s12$Endpoint %in% c("DM", "LR"), ],
              aes(Time_mo, CIF, color = Cause, linetype = Endpoint)) +
  geom_line(linewidth = 0.75) +
  geom_point(size = 1.5) +
  scale_color_manual(values = c("Primary event" = pal$red, "Competing death" = pal$blue)) +
  scale_y_continuous(labels = percent_format(accuracy = 1)) +
  labs(title = .fig_title("S1", "Competing-risk cumulative incidence"),
       subtitle = if (isTRUE(delivery_numbering))
         "Absolute CIF (competing-risk analysis; DM/LR)"
       else "Absolute CIF from Table S12",
       x = "Months since diagnosis", y = "Cumulative incidence") +
  theme_pub(10) + theme(legend.position = "bottom")
stemS1 <- .fig_title("S1", "Competing-risk cumulative incidence")
save_pdf(file.path(fd, paste0(stemS1, ".pdf")), pS1, 7.2, 4.6)
write_md(stemS1,
         if (isTRUE(delivery_numbering))
           "DM/LR 原发事件与竞争死亡 CIF。交付 Table S4 为 EBV\u00d7PET 四象限/RERI，非本图数字源；本图为竞争风险累积发生率曲线。"
         else
           "DM/LR 的原发事件与竞争死亡 CIF 曲线，数字同源最新 Table S12。",
         "队列B；cmprsk 累积发生率。")

# ========================= FIGURE S2: holdout multi-endpoint detail =========================
s3 <- .safe_factor_col(s3, "Endpoint", c("OS", "PFS", "DM", "DM+D", "LR"))
s3 <- .safe_factor_col(s3, "Model", c("C", "E", "P2", "EP2"))
pS2 <- ggplot(s3, aes(Model, as.numeric(AUC), fill = Endpoint)) +
  geom_col(position = position_dodge(0.78), width = 0.72) +
  labs(title = .fig_title("S2", "Temporal-holdout AUC by endpoint"),
       subtitle = if (isTRUE(delivery_numbering))
         "Train <=2022 / test 2023-2025 (Table S2)"
       else "Train <=2022 / test 2023-2025 (S3)",
       x = NULL, y = "IPCW-AUC") +
  theme_pub(10)
stemS2 <- .fig_title("S2", "Temporal-holdout AUC by endpoint")
save_pdf(file.path(fd, paste0(stemS2, ".pdf")), pS2, 8.5, 4.4)
write_md(stemS2,
         if (isTRUE(delivery_numbering))
           "年代留出五终点×四模型AUC全貌（Table S2）。主文 Figure 6 已展示DM子集与校准。"
         else
           "年代留出五终点×四模型AUC全貌（S3）。主文Figure5已展示DM子集与校准。",
         "N train = 215; N test = 176.")

.message("Figures written: %d", length(list.files(fd, "\\.pdf$")))

if (isTRUE(delivery_numbering)) {
  .message("delivery-numbering: skip table rewrite (figures only)")
  quit(save = "no", status = 0)
}

# ========================= TABLES (booktabs, curated) =========================
# Main tables
# Table1 - read archived carefully
t1_raw <- tryCatch(read.xlsx(file.path(src_tbl, "Table 1. Baseline characteristics of cohort B.xlsx"),
                             startRow = 1), error = function(e) NULL)
# Prefer last two columns as Characteristic / Overall if malformed
if (!is.null(t1_raw)) {
  if (ncol(t1_raw) >= 3 && (is.na(names(t1_raw)[1]) || grepl("Table", names(t1_raw)[1]))) {
    # find rows with Characteristic-like
    cn <- names(t1_raw)
    # try startRow=3 style
    t1b <- tryCatch(read.xlsx(file.path(src_tbl, "Table 1. Baseline characteristics of cohort B.xlsx"),
                              startRow = 3), error = function(e) NULL)
    if (!is.null(t1b) && ncol(t1b) >= 2) {
      names(t1b)[1:2] <- c("Characteristic", "Overall")
      t1_out <- t1b[, 1:min(3, ncol(t1b)), drop = FALSE]
    } else {
      t1_out <- t1_raw
    }
  } else t1_out <- t1_raw
  write_booktabs(t1_out, file.path(td, "Table 1. Baseline characteristics of cohort B.xlsx"),
                 "Table 1. Baseline characteristics of cohort B (N=391)",
                 footnotes = list("Values are median (IQR) or n (%). Analytic cohort B: include==1."))
}

write_booktabs(t2, file.path(td, "Table 2. Nested OOF IPCW-AUC across endpoints.xlsx"),
               "Table 2. Nested models: 24- and 36-month OOF IPCW-AUC across five endpoints",
               footnotes = list("Cohort B N=391; ridge lambda=5; Breslow ties; repeated 8x5-fold OOF.",
                                "Models: C/E/P2/P6/EP2/EP6/EP2X."))
write_booktabs(t3, file.path(td, "Table 3. Distant-metastasis paired delta AUC.xlsx"),
               "Table 3. Distant-metastasis paired Delta AUC (bootstrap)",
               footnotes = list("800 paired patient bootstraps on fixed OOF LPs; IPCW weights re-estimated."))
# Clean Table4 scale label for display
t4c <- t4
t4c$Scale <- ifelse(t4c$variable %in% c("Lnode", "Lmtv", "Ltlg", "Lntr"),
                    "per +1 on log2(1+x)",
                    ifelse(t4c$variable == "t0_score", "per +1 relative score unit",
                           as.character(t4c$Scale)))
write_booktabs(t4c, file.path(td, "Table 4. Adjusted HRs for EBV and PET markers.xlsx"),
               "Table 4. Adjusted hazard ratios for clinical, EBV and PET markers",
               footnotes = list("Unpenalized Cox; cohort B. Nodal SUVmax and PET volumes on log2(1+x)."))
write_booktabs(t5, file.path(td, "Table 5. Landmark trajectory incremental AUC.xlsx"),
               "Table 5. Landmark trajectory-tier incremental AUC for distant metastasis",
               footnotes = list("Reference: Age+Sex+T+N+T0+MTV+Lnode+IC; + mid/high trajectory.",
                                "1000 paired bootstraps; IPCW weights re-estimated."))

# Supplementary curated set
supp_copy <- list(
  c("Table S1. EBV DNA coding dictionary.xlsx", "Table S1. EBV DNA coding dictionary.xlsx"),
  c("Table S3. Temporal holdout DM AUC.xlsx", "Table S2. Temporal holdout AUC.xlsx"),
  c("Table S4. Decision-curve net benefit DM 36-month.xlsx", "Table S3. Decision-curve net benefit.xlsx"),
  c("Table S5. EBV PET RERI for distant metastasis.xlsx", "Table S4. EBV PET quadrant and RERI.xlsx"),
  c("Table S5b. Quadrant counts authenticity note.xlsx", "Table S4b. Quadrant counts authenticity note.xlsx"),
  c("Table S6. Sensitivity analyses AUC.xlsx", "Table S5. Sensitivity analyses AUC.xlsx"),
  c("Table S9. Univariate Cox HR three endpoints.xlsx", "Table S6. Univariable Cox HRs.xlsx"),
  c("Table S11. Nested likelihood-ratio tests.xlsx", "Table S7. Nested likelihood-ratio tests.xlsx"),
  c("Table S12. Competing-risk CIF absolute risks.xlsx", "Table S8. Competing-risk CIF absolute risks.xlsx"),
  c("Table S13. Cause-specific vs Fine-Gray HRs for DM.xlsx", "Table S9. Cause-specific vs Fine-Gray HRs.xlsx"),
  c("Table S16. Cohort A M0-M4 apparent AUC.xlsx", "Table S10. Cohort A M0-M4 apparent AUC.xlsx"),
  c("Table S17. Partial Spearman EBV vs PET.xlsx", "Table S11. Partial Spearman EBV vs PET.xlsx"),
  c("Table S18. Risk-score strata with locked cutoffs.xlsx", "Table S12. Risk-score strata.xlsx"),
  c("Table S19. Bootstrap optimism-corrected Harrell C-index.xlsx", "Table S13. Optimism-corrected C-index.xlsx"),
  c("Table S21. Parsimonious 6-parameter joint model HRs.xlsx", "Table S14. Parsimonious 6-parameter HRs.xlsx"),
  c("Table S22. IC double interaction T1xMTV and T1xLnode.xlsx", "Table S15. IC T1 interaction contrast.xlsx"),
  c("Table S23. Biological relapse diagnostic performance.xlsx", "Table S16. Biological relapse diagnostics.xlsx"),
  c("Table S29. Landmark T2 five-endpoint delta AUC.xlsx", "Table S17. Landmark T2 incremental AUC.xlsx"),
  c("Table S30. Landmark IC model family U UP2 IUX.xlsx", "Table S18. Landmark IC model family.xlsx"),
  c("Table S31. Temporal holdout calibration.xlsx", "Table S19. Temporal holdout calibration.xlsx"),
  c("Table S32. IC leave-one-out T1-positive PFS cases.xlsx", "Table S20. IC leave-one-out.xlsx"),
  c("Table S34. Temporal holdout multi-endpoint delta AUC.xlsx", "Table S21. Holdout multi-endpoint delta AUC.xlsx"),
  c("Table S8. Apparent AUC cohort A and B.xlsx", "Table S22. Apparent AUC cohorts A and B.xlsx")
)

for (pr in supp_copy) {
  src <- file.path(src_tbl, pr[1])
  if (!file.exists(src)) next
  df <- tryCatch({
    if (grepl("S8\\. Apparent", pr[1])) read.xlsx(src, startRow = 2) else {
      x <- read.xlsx(src); if (ncol(x) > 1 && all(is.na(x[[1]]))) x <- x[, -1, drop = FALSE]; x
    }
  }, error = function(e) NULL)
  if (is.null(df)) next
  title <- sub("\\.xlsx$", "", pr[2])
  title <- gsub("^Table ", "Table ", title)
  write_booktabs(df, file.path(td, pr[2]), title)
}

# NUMBERING / LAYOUT
layout <- c(
  "# Publication layout (consolidated)",
  "",
  "## Main figures (6 + 2 supplements)",
  "| New | Role | Source panels / tables |",
  "|---|---|---|",
  "| Figure 1 | EBV LOD-relative coding | former Fig1 |",
  "| Figure 2 | Correlation + trajectory phenotype/KM | former Fig2-4 |",
  "| Figure 3 | UV/MV associations + HR matrix | former Fig5-6,11-13; Tables S9/4 |",
  "| Figure 4 | Cohort A apparent + Cohort B OOF + Delta AUC | former Fig7-10,S2; Tables S16/2/3 |",
  "| Figure 5 | Quadrant, risk KM, landmark, holdout | former Fig14-17; S5/S18/S29/T5/S3/S31 |",
  "| Figure 6 | Bio relapse, sensitivity, cohort boundary (+DCA) | former Fig18-20,S3; S23/S6/S8/T2/S4 |",
  "| Figure S1 | Competing-risk CIF | former Fig S1; Table S12 -> S8 |",
  "| Figure S2 | Holdout AUC full grid | former Fig17-A detail; Table S3 -> S2 |",
  "",
  "## Main tables (5)",
  "Table 1 baseline; Table 2 nested OOF AUC; Table 3 paired Delta AUC; Table 4 adjusted HRs; Table 5 landmark trajectory.",
  "",
  "## Supplementary tables (renumbered S1-S22)",
  "See Tables/ filenames. Extra legacy sheets archived in `_archive_pre_pub_20261118/Tables/`.",
  "",
  "## Notes",
  "- Implementation: R (not Python).",
  "- Seven-model OOF grid retained (C/E/P2/P6/EP2/EP6/EP2X).",
  "- Digits are authenticity-first (not forced to report headlines)."
)
writeLines(layout, file.path(out_root, "PUBLICATION_LAYOUT.md"), useBytes = TRUE)

writeLines(c(
  "# Numbering",
  "Main Figures 1-6 + S1-S2; Main Tables 1-5; Supplementary Tables S1-S6 (multi-sheet).",
  "Legacy 23-figure / 41-table dump archived in `_archive_pre_pub_20261118/`."
), file.path(out_root, "NUMBERING_AND_ROLE.md"), useBytes = TRUE)

# 引擎级发表收口：默认只收口本目录 out_root（summary（new）），
# 禁止再覆盖课题旧 ML 的 summary_results。
pub_src <- file.path(root, "R/npc_ebv_pet_pub.R")
if (file.exists(pub_src)) {
  source(pub_src, local = FALSE)
  fin <- tryCatch(
    npc_ebv_pet_finalize_summary_delivery(
      draft_root = out_root,
      summary_root = out_root,
      project_root = dirname(out_root),
      rewrite_methods = TRUE,
      prune = TRUE,
      sync_draft = FALSE
    ),
    error = function(e) {
      message("finalize warning: ", conditionMessage(e))
      NULL
    }
  )
  if (!is.null(fin)) {
    .message("FINALIZE delivery=%s methods=%s software=%s",
             fin$summary, isTRUE(fin$methods), isTRUE(fin$software))
  }
} else {
  writeLines(
    c("# Statistical analysis", "", "See run/npc_ebv_pet/finalize_summary_delivery.R"),
    file.path(out_root, "Methods_statistical_analysis.md"),
    useBytes = TRUE
  )
}

.message("DONE. pdf=%d tables=%d", length(list.files(fd, "\\.pdf$")), length(list.files(td, "\\.xlsx$")))
.message("Layout: %s", file.path(out_root, "PUBLICATION_LAYOUT.md"))
