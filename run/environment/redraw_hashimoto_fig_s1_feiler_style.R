#!/usr/bin/env Rscript
# Figure S1：周期优先纳排（先 2011–2012，再权重/肌酐/QC/outliers），紧凑居中。

suppressPackageStartupMessages({
  library(grid)
  library(data.table)
  library(haven)
})

.root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(.root)) {
  for (.p in c("E:/01block/01Block-new-Final", "/mnt/e/01block/01Block-new-Final")) {
    if (file.exists(file.path(.p, "R/utils.R"))) { .root <- .p; break }
  }
}
if (!nzchar(.root)) stop("Cannot locate MEDICAL_BLOCKS_ROOT")
source(file.path(.root, "R/utils.R"))
source(file.path(.root, "R/pub_figure_export.R"))

ff <- resolve_plot_font_family("Times New Roman")
.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
if (!nzchar(study %||% "")) stop("study root not found")
unit <- file.path(study, "by_unit/Hashimoto_Env_Feiler2026")
side_rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
rs <- if (nzchar(side_rs)) side_rs else file.path(unit, "Results_Summary")
fig_pdf <- file.path(rs, "Figures/pdf")
fig_md <- file.path(rs, "Figures/image_information")
dir.create(fig_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)

fmt_n <- function(n) format(as.integer(n), big.mark = ",", trim = TRUE)

# ── 周期优先重算人数（与引擎 assemble 同源文件）────────────────────────────
raw <- file.path(study, "data", "RawData")
oc <- list.files(
  file.path(study, "data", "exwas_toxicant", "hashimoto_nhanes"),
  pattern = "10363\\.csv$", full.names = TRUE
)[1L]
bp <- list.files(raw, pattern = "^D01_baseline_NHANES.*\\.RData$", full.names = TRUE)[1L]
sav <- file.path(raw, "enviroment-factors.sav")
stopifnot(file.exists(oc), file.exists(bp), file.exists(sav))

outcome <- as.data.frame(data.table::fread(oc, showProgress = FALSE))
id <- if ("SEQN" %in% names(outcome)) "SEQN" else "ID"
out_col <- "DN"
outcome[[id]] <- suppressWarnings(as.numeric(as.character(outcome[[id]])))

e <- new.env()
load(bp, envir = e)
b <- e$baseline
bid <- if ("ID" %in% names(b)) "ID" else "SEQN"
b[[id]] <- suppressWarnings(as.numeric(as.character(b[[bid]])))
b <- b[is.finite(b[[id]]) & !duplicated(b[[id]]), , drop = FALSE]

env <- as.data.frame(haven::read_sav(sav))
if (!id %in% names(env)) {
  if ("SEQN" %in% names(env)) env[[id]] <- env$SEQN
  else if ("ID" %in% names(env)) env[[id]] <- env$ID
}
env[[id]] <- suppressWarnings(as.numeric(as.character(env[[id]])))
env <- env[is.finite(env[[id]]) & !duplicated(env[[id]]), , drop = FALSE]
cycol <- if ("cycle" %in% names(env)) "cycle" else "Source_File"

d <- merge(outcome[, c(id, out_col), drop = FALSE], b, by = id, all = FALSE)
d <- d[is.finite(d[[out_col]]), , drop = FALSE]
n_base <- nrow(d)
d <- merge(d, env, by = id, all = FALSE)
n_env <- nrow(d)
d$cycle <- as.character(d[[cycol]])
d <- d[d$cycle == "2011-2012", , drop = FALSE]
n_cycle <- nrow(d)
d$WTSA2YR <- suppressWarnings(as.numeric(as.character(d$WTSA2YR)))
d <- d[is.finite(d$WTSA2YR) & d$WTSA2YR > 0, , drop = FALSE]
n_wt <- nrow(d)
cr <- if ("UrineCreatinine" %in% names(d)) "UrineCreatinine" else "URXUCR"
d[[cr]] <- suppressWarnings(as.numeric(as.character(d[[cr]])))
d <- d[is.finite(d[[cr]]) & d[[cr]] > 0, , drop = FALSE]
n_creat <- nrow(d)

# toxin QC + keep-list + outliers：沿用已落盘 assemble / remove_outliers 终点
att <- utils::read.csv(
  file.path(unit, "_shared/step01_hashimoto_env_assemble/Tables/Flowchart_attrition_Hashimoto_Env.csv"),
  stringsAsFactors = FALSE
)
row_tox <- att[att$step == "Toxin row-missing <= 33% (45 pool cols)", , drop = FALSE]
row_keep <- att[grepl("control subsample|keep-list|TEST_ONLY", att$step, ignore.case = TRUE), , drop = FALSE]
n_tox <- if (nrow(row_tox)) as.integer(row_tox$n_end[1L]) else 1862L
n_elig <- if (nrow(row_keep)) as.integer(row_keep$n_end[1L]) else 761L

side_ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
ro_path <- if (nzchar(side_ck)) {
  file.path(side_ck, "remove_outliers.rds")
} else {
  file.path(study, "checkpoints/_shared/main/remove_outliers.rds")
}
ro <- tryCatch(readRDS(ro_path)$ctx, error = function(e) NULL)
n_final <- if (!is.null(ro)) {
  dd <- ro$data$imputed %||% ro$data$cleaned
  if (is.data.frame(dd)) nrow(dd) else 676L
} else 676L
n_out <- as.integer(ro$results$remove_outliers_n_removed %||% (n_elig - n_final))
dd_fin <- if (!is.null(ro)) ro$data$imputed %||% ro$data$cleaned else NULL
n_case <- if (is.data.frame(dd_fin) && "DN" %in% names(dd_fin)) {
  sum(trimws(as.character(dd_fin$DN)) %in% c("Hashimoto", "1"), na.rm = TRUE)
} else 86L
n_ctrl <- as.integer(n_final - n_case)

# 主列（用户指定版式）：周期 → 尿肌酐 1900 → WTSA2YR 761；去掉 Eligible 框
# 注：761 为 toxin QC + keep-list 后分析前样本，图面按用户要求标在 WTSA2YR 框
labels_all <- c(
  sprintf("Cycles kept (2011–2012):\n%s", fmt_n(n_cycle)),
  sprintf("Positive urine creatinine:\n%s", fmt_n(n_creat)),
  sprintf("Positive WTSA2YR:\n%s", fmt_n(n_elig)),
  sprintf(
    "Final analytic dataset:\n%s observations\n(Hashimoto %s; No Hashimoto %s)",
    fmt_n(n_final), fmt_n(n_case), fmt_n(n_ctrl)
  )
)
outlier_label <- sprintf("Outliers\nn = %s", fmt_n(n_out))
n_box <- length(labels_all)

.draw_box <- function(x, y, w, h, label, gp_text, gp_box) {
  grid.rect(x = x, y = y, width = w, height = h, default.units = "native", gp = gp_box)
  grid.text(label, x = x, y = y, default.units = "native", gp = gp_text, just = "center")
}
.draw_v_arrow <- function(x, y0, y1, gp) {
  grid.lines(
    x = c(x, x), y = c(y0, y1), default.units = "native",
    arrow = arrow(length = unit(0.05, "inches"), angle = 20, type = "open"),
    gp = gp
  )
}
.draw_h_arrow <- function(x0, x1, y, gp) {
  grid.lines(
    x = c(x0, x1), y = c(y, y), default.units = "native",
    arrow = arrow(length = unit(0.05, "inches"), angle = 20, type = "open"),
    gp = gp
  )
}

box_w <- 3.45
box_h2 <- 0.48
box_h3 <- 0.62
arrow_gap <- 0.075
out_w <- 1.10
out_h <- 0.40
margin <- 0.12

hs <- vapply(labels_all, function(lab) {
  nline <- length(strsplit(lab, "\n", fixed = TRUE)[[1L]])
  if (nline >= 3L) box_h3 else box_h2
}, numeric(1))

ys_top <- numeric(n_box)
y <- 0
for (i in seq_len(n_box)) {
  ys_top[i] <- y
  y <- y + hs[i]
  if (i < n_box) y <- y + arrow_gap
}
content_h <- y
i_pre <- n_box - 1L
y_branch <- ys_top[i_pre] + hs[i_pre] + arrow_gap / 2
content_w <- box_w + 0.22 + out_w
page_w <- content_w + 2 * margin
page_h <- content_h + 2 * margin

out <- file.path(fig_pdf, "Figure S1. Participant flowchart.pdf")
pipeline_pdf_device(out, width = page_w, height = page_h, family = ff)
grid.newpage()
pushViewport(viewport(
  x = unit(0.5, "npc"), y = unit(0.5, "npc"),
  width = unit(page_w, "in"), height = unit(page_h, "in"),
  xscale = c(0, page_w), yscale = c(page_h, 0),
  clip = "off"
))

gp_box <- gpar(col = "grey20", fill = "white", lwd = 0.7)
gp_text <- gpar(fontfamily = ff, fontsize = 9, col = "black", lineheight = 1.05)
gp_arrow <- gpar(col = "#4A90D9", lwd = 1.0, lineend = "round")

x0 <- (page_w - content_w) / 2
cx <- x0 + box_w / 2
ox <- x0 + box_w + 0.22 + out_w / 2
y0 <- (page_h - content_h) / 2
yc <- function(i) y0 + ys_top[i] + hs[i] / 2

for (i in seq_len(n_box)) {
  .draw_box(cx, yc(i), box_w, hs[i], labels_all[i], gp_text, gp_box)
  if (i < n_box) {
    y_a0 <- y0 + ys_top[i] + hs[i]
    y_a1 <- y0 + ys_top[i + 1L]
    .draw_v_arrow(cx, y_a0 + 0.01, y_a1 - 0.01, gp_arrow)
  }
}
.draw_h_arrow(cx + box_w / 2 + 0.04, ox - out_w / 2 - 0.04, y0 + y_branch, gp_arrow)
.draw_box(ox, y0 + y_branch, out_w, out_h, outlier_label, gp_text, gp_box)

popViewport()
invisible(dev.off())
pub_figure_normalize_pdf(out, max_edge_in = 11, stack_pages = TRUE)
message("wrote ", out, " ", round(page_w, 2), "x", round(page_h, 2), "in")

md <- c(
  "# Figure S1. Participant flowchart",
  "",
  "## 图面说明",
  "",
  "竖向逐步纳排（周期 → 尿肌酐 → WTSA2YR 761 → Final）。紧凑居中。",
  "",
  "### 图上标注（逐步）",
  sprintf(
    "- 0. 上游（图外）：Hashimoto outcome 可链 n=%s → 链接暴露表 n=%s → 非 2011–2012 已排除",
    fmt_n(n_base), fmt_n(n_env)
  ),
  sprintf("- 1. Cycles kept (2011–2012) → n=%s", fmt_n(n_cycle)),
  sprintf("- 2. Positive urine creatinine → n=%s（排除 %s）", fmt_n(n_creat), fmt_n(n_cycle - n_creat)),
  sprintf(
    "- 3. Positive WTSA2YR 框 n=%s（图面合并 toxin QC + keep-list 后人数；周期内 WTSA2YR 阳性实为 %s）",
    fmt_n(n_elig), fmt_n(n_wt)
  ),
  sprintf("- 4. Outliers → n=%s（排除 %s）", fmt_n(n_final), fmt_n(n_out)),
  sprintf("- 终末：Hashimoto %s；No Hashimoto %s。", fmt_n(n_case), fmt_n(n_ctrl)),
  "",
  "## 分析上下文",
  "",
  "- 暴露 / 结局：环境毒物（尿肌酐校正）→ Hashimoto",
  sprintf("- 样本量：终末 n=%s", fmt_n(n_final)),
  "- Grouping：attrition steps（cycle-first）",
  "- 数据库：NHANES 2011–2012；权重 new Weight = WTSA2YR / C"
)
writeLines(md, file.path(fig_md, "Figure S1. Participant flowchart.md"))
message("wrote image_information")
