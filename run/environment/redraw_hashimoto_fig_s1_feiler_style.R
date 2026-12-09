#!/usr/bin/env Rscript
# Figure S1：周期优先纳排；必须单独画出 Toxin row-missing ≤33%（禁止并进 WTSA2YR 框）。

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

`%||%` <- function(a, b) if (is.null(a)) b else a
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
tab_dir <- file.path(rs, "Tables")
dir.create(fig_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

fmt_n <- function(n) format(as.integer(n), big.mark = ",", trim = TRUE)

# ── 周期优先：从 2011–2012 总人数起（DEMO/baseline → 疾病 → 基线合并 → 暴露）──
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
if (!"cycle" %in% names(outcome) && "Source_File" %in% names(outcome)) {
  outcome$cycle <- as.character(outcome$Source_File)
}
outcome$cycle <- as.character(outcome$cycle)

e <- new.env()
load(bp, envir = e)
b <- e$baseline
bid <- if ("ID" %in% names(b)) "ID" else "SEQN"
b[[id]] <- suppressWarnings(as.numeric(as.character(b[[bid]])))
b <- b[is.finite(b[[id]]) & !duplicated(b[[id]]), , drop = FALSE]
b_cycol <- if ("Source_File" %in% names(b)) "Source_File" else if ("cycle" %in% names(b)) "cycle" else NA_character_
if (!nzchar(b_cycol %||% "")) stop("baseline missing Source_File/cycle")
b$cycle <- as.character(b[[b_cycol]])

env <- as.data.frame(haven::read_sav(sav))
if (!id %in% names(env)) {
  if ("SEQN" %in% names(env)) env[[id]] <- env$SEQN
  else if ("ID" %in% names(env)) env[[id]] <- env$ID
}
env[[id]] <- suppressWarnings(as.numeric(as.character(env[[id]])))
env <- env[is.finite(env[[id]]) & !duplicated(env[[id]]), , drop = FALSE]
cycol <- if ("cycle" %in% names(env)) "cycle" else "Source_File"
env$cycle <- as.character(env[[cycol]])

# 1) 2011–2012 总人数 = DEMO/baseline 该周期行数（官方考察样本）
b11 <- b[b$cycle == "2011-2012", , drop = FALSE]
n_nhanes11 <- as.integer(nrow(b11))

# 2) 疾病人数：该周期结局 CSV 中 DN 可判
o11 <- outcome[outcome$cycle == "2011-2012" & is.finite(outcome[[out_col]]), , drop = FALSE]
n_disease <- as.integer(nrow(o11))
n_disease_case <- as.integer(sum(trimws(as.character(o11[[out_col]])) %in% c("1", "Hashimoto"), na.rm = TRUE))
n_disease_ctrl <- as.integer(n_disease - n_disease_case)
n_disease_excl <- as.integer(n_nhanes11 - n_disease)

# 3) 合并基线（疾病 ∩ 2011–2012 baseline）
d_base <- merge(
  o11[, c(id, out_col), drop = FALSE],
  b11,
  by = id, all = FALSE
)
n_linked_base <- as.integer(nrow(d_base))
n_base_excl <- as.integer(n_disease - n_linked_base)

# 4) 合并环境暴露表（仍不先筛权重/肌酐）
env11 <- env[env$cycle == "2011-2012", , drop = FALSE]
d_cycle <- merge(d_base, env11, by = id, all = FALSE, suffixes = c("", ".env"))
n_cycle <- as.integer(nrow(d_cycle))
n_env_excl <- as.integer(n_linked_base - n_cycle)
# 兼容旧变量名（md 脚注）
n_base <- n_linked_base
n_env <- n_cycle
cr <- if ("UrineCreatinine" %in% names(d_cycle)) "UrineCreatinine" else "URXUCR"

# ── 优先 SIDE/主检查点 assemble 纳排表（含 toxin row-missing）────────────
side_ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
ck_cands <- c(
  if (nzchar(side_ck)) side_ck else character(0),
  file.path(study, "checkpoints/_shared/main")
)
att <- NULL
ro <- NULL
ax_voc <- NULL
for (ck in ck_cands) {
  ro_path <- file.path(ck, "remove_outliers.rds")
  as_path <- file.path(ck, "hashimoto_env_assemble.rds")
  if (is.null(ro) && file.exists(ro_path)) {
    ro <- tryCatch(readRDS(ro_path)$ctx, error = function(e) NULL)
  }
  # 优先长表 attrition_flowchart_rows（与 assemble 逐步一致）
  if (is.null(att) && !is.null(ro) && is.data.frame(ro$results$attrition_flowchart_rows)) {
    att <- as.data.frame(ro$results$attrition_flowchart_rows, stringsAsFactors = FALSE)
  }
  if (is.null(att) && !is.null(ro) && is.data.frame(ro$results$attrition)) {
    att <- as.data.frame(ro$results$attrition, stringsAsFactors = FALSE)
  }
  if (file.exists(as_path)) {
    ax <- tryCatch(readRDS(as_path)$ctx, error = function(e) NULL)
    if (!is.null(ax)) {
      if (is.null(ax_voc) && length(ax$results$voc_columns %||% character(0))) {
        ax_voc <- as.character(ax$results$voc_columns)
      }
      if (is.null(att) && is.data.frame(ax$results$attrition_flowchart_rows)) {
        att <- as.data.frame(ax$results$attrition_flowchart_rows, stringsAsFactors = FALSE)
      } else if (is.null(att) && is.data.frame(ax$results$attrition)) {
        att <- as.data.frame(ax$results$attrition, stringsAsFactors = FALSE)
      }
    }
  }
  if (!is.null(att) && !is.null(ro)) break
}
csv_att <- file.path(unit, "_shared/step01_hashimoto_env_assemble/Tables/Flowchart_attrition_Hashimoto_Env.csv")
# 宽表 log.label / log.n / log.meta.n_excluded[.k] → 长表；SIDE 有表时禁止用 _shared CSV 顶替
.normalize_att <- function(att) {
  if (is.null(att) || !nrow(att)) return(NULL)
  if (all(c("step", "n_end") %in% names(att))) {
    return(as.data.frame(att, stringsAsFactors = FALSE))
  }
  # 单行宽表（assemble 挂到 remove_outliers 常见）
  if (nrow(att) == 1L && any(grepl("^log\\.label", names(att)))) {
    labs <- grep("^log\\.label(\\.\\d+)?$", names(att), value = TRUE)
    rows <- list()
    for (lb in labs) {
      sfx <- sub("^log\\.label", "", lb)
      n_nm <- paste0("log.n", sfx)
      ex_nm <- paste0("log.meta.n_excluded", sfx)
      el_nm <- paste0("log.meta.exclude_label", sfx)
      lab <- as.character(att[[lb]][1L])
      if (!nzchar(lab %||% "")) next
      n_end <- suppressWarnings(as.integer(att[[n_nm]][1L]))
      n_ex <- if (ex_nm %in% names(att)) suppressWarnings(as.integer(att[[ex_nm]][1L])) else NA_integer_
      ex_lab <- if (el_nm %in% names(att)) as.character(att[[el_nm]][1L]) else ""
      rows[[length(rows) + 1L]] <- data.frame(
        step = lab,
        n_end = n_end,
        n_excluded = n_ex,
        exclude_label = ex_lab,
        stringsAsFactors = FALSE
      )
    }
    if (length(rows)) return(do.call(rbind, rows))
  }
  if ("label" %in% names(att) && "n" %in% names(att)) {
    out <- data.frame(
      step = as.character(att$label),
      n_end = suppressWarnings(as.integer(att$n)),
      n_excluded = if ("n_excluded" %in% names(att)) suppressWarnings(as.integer(att$n_excluded)) else NA_integer_,
      exclude_label = if ("exclude_label" %in% names(att)) as.character(att$exclude_label) else "",
      stringsAsFactors = FALSE
    )
    return(out)
  }
  NULL
}
att_n <- .normalize_att(att)
if (!is.null(att_n)) att <- att_n
if (is.null(att) && !nzchar(side_ck) && file.exists(csv_att)) {
  att <- .normalize_att(utils::read.csv(csv_att, stringsAsFactors = FALSE))
}
if (is.null(att)) stop("No attrition table for Figure S1 (SIDE/main checkpoint required)")
message("Figure S1 attrition source n_steps=", nrow(att),
        " SIDE=", if (nzchar(side_ck)) side_ck else "(main/default)")

.pick_att <- function(att, pattern) {
  if (is.null(att) || !nrow(att)) return(NULL)
  hit <- att[grepl(pattern, att$step, ignore.case = TRUE), , drop = FALSE]
  if (!nrow(hit)) return(NULL)
  hit[1L, , drop = FALSE]
}
.att_n_end <- function(row) {
  if (is.null(row)) return(NA_integer_)
  suppressWarnings(as.integer(row$n_end[1L]))
}
.att_n_excl <- function(row) {
  if (is.null(row)) return(NA_integer_)
  suppressWarnings(as.integer(row$n_excluded[1L]))
}
.att_label <- function(row, fallback) {
  if (is.null(row)) return(fallback)
  lab <- as.character(row$step[1L])
  if (!nzchar(lab)) fallback else lab
}

row_cycle <- .pick_att(att, "Cycles kept")
row_creat <- .pick_att(att, "urine creatinine|UrineCreatinine")
row_wt <- .pick_att(att, "WTSA2YR")
row_tox <- .pick_att(att, "Toxin row-missing|row-missing\\s*<=\\s*33")
row_keep <- .pick_att(att, "control subsample|keep-list|TEST_ONLY")

# 图面主列顺序（用户指定）并按该顺序在周期队列上重算人数：
# 1 周期 → 2 毒物行缺失≤33% → 3 权重 WTSA2YR → 4 肌酐 →（可选 TEST keep）→ Final
# 禁止把「周期前已筛过权重/肌酐」的旧 n 原样贴到 toxin 后，导致三框同数。
n_cycle_fig <- as.integer(n_cycle)

tox_pool <- ax_voc
if (is.null(tox_pool) || !length(tox_pool)) {
  tox_pool <- grep("^URX|^Sum_As", names(d_cycle), value = TRUE)
  tox_pool <- setdiff(
    tox_pool,
    c("URXUCR", "URXUcrea", "URXCREAT", "URXUMA", "URXU_SG", "URXHEM", "URXPHE",
      "URXUAC", "URXUAS5")
  )
}
tox_pool <- intersect(unique(as.character(tox_pool)), names(d_cycle))
if (length(tox_pool) < 2L) stop("toxin pool <2 for Figure S1 row-missing step")

miss_mat <- vapply(
  tox_pool,
  function(nm) !is.finite(suppressWarnings(as.numeric(as.character(d_cycle[[nm]])))),
  logical(nrow(d_cycle))
)
if (is.null(dim(miss_mat))) {
  miss_mat <- matrix(miss_mat, nrow = nrow(d_cycle), ncol = length(tox_pool))
}
row_miss <- rowMeans(miss_mat)
d_tox <- d_cycle[is.finite(row_miss) & row_miss <= (1 / 3), , drop = FALSE]
n_tox <- as.integer(nrow(d_tox))
n_tox_excl <- as.integer(n_cycle_fig - n_tox)
tox_step_lab <- sprintf("Toxin row-missing <= 33%% (%d pool cols)", length(tox_pool))
tox_box_lab <- sprintf("Toxin row-missing \u2264 33%%:\n%s", fmt_n(n_tox))

d_tox$WTSA2YR <- suppressWarnings(as.numeric(as.character(d_tox$WTSA2YR)))
d_wt <- d_tox[is.finite(d_tox$WTSA2YR) & d_tox$WTSA2YR > 0, , drop = FALSE]
n_wt_fig <- as.integer(nrow(d_wt))
n_wt_excl <- as.integer(n_tox - n_wt_fig)

d_wt[[cr]] <- suppressWarnings(as.numeric(as.character(d_wt[[cr]])))
d_creat <- d_wt[is.finite(d_wt[[cr]]) & d_wt[[cr]] > 0, , drop = FALSE]
n_creat_fig <- as.integer(nrow(d_creat))
n_creat_excl <- as.integer(n_wt_fig - n_creat_fig)

n_keep <- .att_n_end(row_keep)
has_test_keep_raw <- is.finite(n_keep) && !is.null(row_keep)
keep_excl <- if (has_test_keep_raw) .att_n_excl(row_keep) else NA_integer_
if (has_test_keep_raw && !is.finite(keep_excl)) {
  keep_excl <- max(0L, as.integer(n_creat_fig - n_keep))
}
if (!is.finite(keep_excl)) keep_excl <- 0L
# 用户指定：TEST 剔除并入疾病步排除；图上不单独画 TEST_ONLY 行
has_test_keep <- FALSE
n_disease_excl_fig <- as.integer(n_disease_excl + keep_excl)
n_disease_fig <- as.integer(n_nhanes11 - n_disease_excl_fig)
n_disease_case_fig <- as.integer(n_disease_case)
n_disease_ctrl_fig <- as.integer(n_disease_fig - n_disease_case_fig)
# 后续框同步减去已并入的 keep_excl，避免人数倒挂
n_tox_fig <- as.integer(n_tox - keep_excl)
n_wt_fig2 <- as.integer(n_wt_fig - keep_excl)
n_creat_fig2 <- as.integer(n_creat_fig - keep_excl)
tox_box_lab <- sprintf("Toxin row-missing \u2264 33%%:\n%s", fmt_n(n_tox_fig))

n_final <- if (!is.null(ro)) {
  dd <- ro$data$imputed %||% ro$data$cleaned
  if (is.data.frame(dd)) nrow(dd) else NA_integer_
} else NA_integer_
if (!is.finite(n_final)) {
  n_final <- as.integer(n_creat_fig2)
}

dd_fin <- if (!is.null(ro)) ro$data$imputed %||% ro$data$cleaned else NULL
n_case <- if (is.data.frame(dd_fin) && "DN" %in% names(dd_fin)) {
  sum(trimws(as.character(dd_fin$DN)) %in% c("Hashimoto", "1"), na.rm = TRUE)
} else NA_integer_
if (!is.finite(n_case)) n_case <- NA_integer_
n_ctrl <- as.integer(n_final - n_case)

n_pre_final <- as.integer(n_creat_fig2)
n_out_reported <- suppressWarnings(as.integer(ro$results$remove_outliers_n_removed %||% NA_integer_))
n_out <- if (is.finite(n_pre_final) && is.finite(n_final)) {
  max(0L, as.integer(n_pre_final - n_final))
} else if (is.finite(n_out_reported)) {
  n_out_reported
} else {
  0L
}

# 图面只画「人数会变」的步骤；排除=0 的合并/权重步并入上一框文案，避免假空框。
# CSV 仍保留全链审计（含 excl=0 / TEST 审计行）。
stopifnot(
  identical(n_disease, n_linked_base),
  identical(n_linked_base, n_cycle_fig),
  n_base_excl == 0L,
  n_env_excl == 0L,
  n_disease_fig > 0L,
  n_tox_fig > 0L,
  n_creat_fig2 > 0L
)
show_wt_box <- is.finite(n_wt_excl) && n_wt_excl > 0L

labels_all <- c(
  sprintf("NHANES 2011\u20132012 participants:\n%s", fmt_n(n_nhanes11)),
  sprintf(
    "Disease status available\n(+ baseline & environment linked):\n%s\n(Hashimoto %s; No Hashimoto %s)",
    fmt_n(n_disease_fig), fmt_n(n_disease_case_fig), fmt_n(n_disease_ctrl_fig)
  ),
  tox_box_lab
)
if (show_wt_box) {
  labels_all <- c(labels_all, sprintf("Positive WTSA2YR:\n%s", fmt_n(n_wt_fig2)))
}
labels_all <- c(
  labels_all,
  sprintf("Positive urine creatinine:\n%s", fmt_n(n_creat_fig2))
)

md_steps <- c(
  sprintf(
    "- 1. NHANES 2011\u20132012 participants (DEMO/baseline) \u2192 n=%s",
    fmt_n(n_nhanes11)
  ),
  sprintf(
    "- 2. Disease status available（图面已并入 TEST 对照剔除 %s）\u2192 n=%s（Hashimoto %s; No Hashimoto %s；排除 %s = 抗体不可判 %s + TEST 对照剔除 %s）",
    fmt_n(keep_excl),
    fmt_n(n_disease_fig), fmt_n(n_disease_case_fig), fmt_n(n_disease_ctrl_fig),
    fmt_n(n_disease_excl_fig), fmt_n(n_disease_excl), fmt_n(keep_excl)
  ),
  sprintf(
    "- 2b. Linked baseline + environment（图上并入第 2 框）：原始可判 n=%s；排除均为 0",
    fmt_n(n_disease)
  ),
  sprintf(
    "- 3. %s \u2192 n=%s（排除 %s；相对第 2 框）",
    tox_step_lab, fmt_n(n_tox_fig), fmt_n(n_tox_excl)
  ),
  sprintf(
    "- 4. Positive WTSA2YR \u2192 n=%s（排除 %s%s）",
    fmt_n(n_wt_fig2), fmt_n(n_wt_excl),
    if (show_wt_box) "" else "；图上省略空框"
  ),
  sprintf(
    "- 5. Positive urine creatinine \u2192 n=%s（排除 %s）",
    fmt_n(n_creat_fig2), fmt_n(n_creat_excl)
  ),
  sprintf(
    "- 注：TEST_ONLY 行已从图面删除；其剔除 %s 人已计入第 2 框排除数。",
    fmt_n(keep_excl)
  )
)

labels_all <- c(
  labels_all,
  sprintf(
    "Final analytic dataset:\n%s observations\n(Hashimoto %s; No Hashimoto %s)",
    fmt_n(n_final),
    if (is.finite(n_case)) fmt_n(n_case) else "NA",
    if (is.finite(n_ctrl)) fmt_n(n_ctrl) else "NA"
  )
)
md_steps <- c(
  md_steps,
  sprintf(
    "- 6. Outliers / IQR trim \u2192 Final n=%s（排除 %s）",
    fmt_n(n_final), fmt_n(n_out)
  ),
  sprintf(
    "- 终末：Hashimoto %s；No Hashimoto %s。",
    if (is.finite(n_case)) fmt_n(n_case) else "NA",
    if (is.finite(n_ctrl)) fmt_n(n_ctrl) else "NA"
  )
)

outlier_label <- sprintf("Outliers\nn = %s", fmt_n(n_out))
n_box <- length(labels_all)

# 落盘可核 CSV：图面口径 + 审计行（TEST 仅审计、不上图）
csv_out <- data.frame(
  step = c(
    "NHANES 2011-2012 participants",
    "Disease status available (TEST fold-in)",
    "Linked baseline covariates",
    "Linked environment exposures",
    tox_step_lab,
    "Positive WTSA2YR",
    "Positive urine creatinine",
    "TEST_ONLY control subsample (folded into disease; not on figure)",
    "Final analytic dataset"
  ),
  n_end = c(
    n_nhanes11, n_disease_fig, n_linked_base, n_cycle_fig,
    n_tox_fig, n_wt_fig2, n_creat_fig2,
    n_keep,
    n_final
  ),
  n_excluded = c(
    NA_integer_,
    n_disease_excl_fig,
    n_base_excl,
    n_env_excl,
    n_tox_excl,
    n_wt_excl,
    n_creat_excl,
    keep_excl,
    n_out
  ),
  exclude_label = c(
    "",
    sprintf(
      "Antibody not assessable (%s) + TEST control subsample (%s)",
      fmt_n(n_disease_excl), fmt_n(keep_excl)
    ),
    "No baseline link",
    "No environment-factors link",
    "Toxin missing > 33%",
    "Missing or non-positive WTSA2YR",
    "Missing or non-positive urine creatinine",
    "Folded into disease-status exclude; not drawn",
    "Outliers / extreme trim"
  ),
  on_figure = c(
    TRUE,
    TRUE,
    FALSE,
    FALSE,
    TRUE,
    show_wt_box,
    TRUE,
    FALSE,
    TRUE
  ),
  stringsAsFactors = FALSE
)
utils::write.csv(
  csv_out,
  file.path(tab_dir, "Flowchart_attrition_FigureS1.csv"),
  row.names = FALSE
)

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

box_w <- 3.55
box_h2 <- 0.48
box_h3 <- 0.62
box_h4 <- 0.78
arrow_gap <- 0.07
out_w <- 1.10
out_h <- 0.40
margin <- 0.12

hs <- vapply(labels_all, function(lab) {
  nline <- length(strsplit(lab, "\n", fixed = TRUE)[[1L]])
  if (nline >= 4L) box_h4 else if (nline >= 3L) box_h3 else box_h2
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
  "竖向逐步纳排。图面只保留人数变化的步骤；TEST 对照剔除已并入疾病步排除，不单独出框。",
  "",
  "### 图上标注（逐步）",
  md_steps,
  "",
  "## 分析上下文",
  "",
  "- 暴露 / 结局：环境毒物（尿肌酐校正）\u2192 Hashimoto",
  sprintf("- 样本量：终末 n=%s；起点 NHANES 2011\u20132012 n=%s", fmt_n(n_final), fmt_n(n_nhanes11)),
  "- Grouping：attrition（图面：NHANES total \u2192 disease(+TEST fold) \u2192 toxin \u2192 creatinine \u2192 final）",
  sprintf("- Toxin row-missing pool cols = %d（与 assemble voc_columns 对齐）", length(tox_pool)),
  sprintf(
    "- 排除为 0 且未单独出框：baseline link excl=%s；environment link excl=%s；WTSA2YR excl=%s",
    fmt_n(n_base_excl), fmt_n(n_env_excl), fmt_n(n_wt_excl)
  ),
  sprintf(
    "- TEST_ONLY 已从图删除：剔除 %s 并入疾病步排除（%s + %s = %s）",
    fmt_n(keep_excl), fmt_n(n_disease_excl), fmt_n(keep_excl), fmt_n(n_disease_excl_fig)
  ),
  "- 数据库：NHANES 2011\u20132012；权重 new Weight = WTSA2YR / C"
)
writeLines(md[!is.na(md)], file.path(fig_md, "Figure S1. Participant flowchart.md"))
message("wrote image_information + Flowchart_attrition_FigureS1.csv")
