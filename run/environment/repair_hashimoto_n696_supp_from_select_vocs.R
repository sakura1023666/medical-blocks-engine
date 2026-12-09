#!/usr/bin/env Rscript
# =============================================================================
#  KEEP_n696 补充图/表返工：只按当前 select_vocs（3 个）重算，禁止残留 URXUAC/AS5
#  与旧全毒物稿 / 错误 n=676 S2 脱钩。不 wipe 主文 Fig1–3 / 已修好的 Fig S1。
# =============================================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(corrplot)
  library(openxlsx)
})

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

.root_cand <- c(
  Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""),
  "E:/01block/01Block-new-Final",
  "/mnt/e/01block/01Block-new-Final"
)
.root_cand <- unique(.root_cand[nzchar(.root_cand)])
root <- .root_cand[file.exists(file.path(.root_cand, "R/utils.R"))][1L]
stopifnot(nzchar(root %||% ""))
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_figure_export.R"), local = FALSE)
source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)

.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
stopifnot(nzchar(study %||% ""))

side_ck <- Sys.getenv(
  "HASHIMOTO_SIDE_CKPT",
  unset = file.path(study, "checkpoints/_side_n696/main")
)
side_rs <- Sys.getenv(
  "HASHIMOTO_SIDE_RS",
  unset = file.path(
    study,
    "by_unit/Hashimoto_Env_Feiler2026/KEEP_n696_detect25_toxin35_20261207_1404/Results_Summary"
  )
)
stopifnot(dir.exists(side_ck), dir.exists(side_rs))

fig_dir <- file.path(side_rs, "Figures/pdf")
md_dir <- file.path(side_rs, "Figures/image_information")
tab_dir <- file.path(side_rs, "Tables")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

ff <- resolve_plot_font_family("Times New Roman")
fmt_n <- function(n) format(as.integer(n), big.mark = ",", trim = TRUE)
disp <- function(x) gsub("_", " ", as.character(x), fixed = TRUE)

read_ctx <- function(nm) {
  p <- file.path(side_ck, nm)
  if (!file.exists(p)) return(NULL)
  obj <- tryCatch(readRDS(p), error = function(e) NULL)
  if (is.null(obj)) return(NULL)
  if (!is.null(obj$ctx)) obj$ctx else obj
}

ro <- read_ctx("remove_outliers.rds")
stopifnot(!is.null(ro))
dat <- ro$data$imputed %||% ro$data$cleaned
stopifnot(is.data.frame(dat), nrow(dat) >= 50L)

voc <- unique(as.character(ro$results$select_vocs %||% character(0)))
voc <- intersect(voc, names(dat))
# 硬禁止已剔除/危险向残留
voc <- setdiff(voc, c("URXUAC", "URXUAS5"))
if (length(voc) < 2L) stop("select_vocs < 2 after hard-drop filter")
message("N=", nrow(dat), " select_vocs(", length(voc), ")=", paste(voc, collapse = ","))

ys <- trimws(as.character(dat$DN))
dat$.y <- as.integer(ys %in% c("Hashimoto", "1"))
dat$.w <- suppressWarnings(as.numeric(as.character(dat$new_Weight %||% dat$WTSA2YR)))

write_md <- function(stem, face_lines, ctx_lines) {
  dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
  # Windows 路径过长时缩短文件名（图题仍写完整 stem）
  bn <- paste0(stem, ".md")
  if (nchar(file.path(md_dir, bn)) > 240L) {
    bn <- paste0(substr(stem, 1L, 80L), ".md")
  }
  writeLines(
    c(
      paste0("# ", stem),
      "",
      "## 图面说明",
      "",
      face_lines,
      "",
      "## 分析上下文",
      "",
      "- 暴露 / 结局：环境毒物（尿肌酐校正）\u2192 Hashimoto",
      sprintf("- 样本量：n=%s（Hashimoto %s）",
              fmt_n(nrow(dat)), fmt_n(sum(dat$.y, na.rm = TRUE))),
      sprintf("- 入模毒物（%d）：%s", length(voc), paste(voc, collapse = ", ")),
      "- 对照文献补充材料：Feiler et al. Environ Res 2026 mmc1（Fig.S2=入模暴露相关热图）",
      ctx_lines
    ),
    file.path(md_dir, bn)
  )
}

# ── Figure S2 + Table S3：仅 select_vocs ─────────────────────────────────────
Z <- as.matrix(dat[, voc, drop = FALSE])
storage.mode(Z) <- "double"
# 与报告 Figure S2 口径一致：Pearson；完整病例 pairwise
cm <- stats::cor(Z, use = "pairwise.complete.obs", method = "pearson")
stopifnot(nrow(cm) == length(voc), ncol(cm) == length(voc))
# 禁止旧 4 变量残留
stopifnot(!any(c("URXUAC", "URXUAS5") %in% rownames(cm)))

s2_stem <- "Figure S2. Correlation among environmental toxicants"
s2_pdf <- file.path(fig_dir, paste0(s2_stem, ".pdf"))
col_pal <- grDevices::colorRampPalette(c("#B2182B", "#FFFFFF", "#2166AC"))(200)
pipeline_pdf_device(s2_pdf, width = 5.2, height = 5.2, family = ff)
corrplot::corrplot(
  cm,
  method = "color",
  type = "lower",
  addCoef.col = "black",
  number.cex = 0.95,
  tl.srt = 45,
  tl.col = "black",
  tl.cex = 0.95,
  cl.pos = "b",
  col = col_pal,
  diag = TRUE,
  mar = c(0, 0, 1, 0)
)
title(main = sprintf("Pearson correlation (n = %s; %d toxicants)", fmt_n(nrow(dat)), length(voc)),
      cex.main = 0.95, family = ff)
invisible(dev.off())
pub_figure_normalize_pdf(s2_pdf, max_edge_in = 11, stack_pages = TRUE)
message("wrote ", s2_pdf)

# Table S3
cm_df <- as.data.frame(cm)
cm_df <- cbind(Variable = rownames(cm_df), cm_df)
rownames(cm_df) <- NULL
s3_path <- file.path(tab_dir, "Table S3. Correlation among environmental toxicants.xlsx")
wb <- createWorkbook()
addWorksheet(wb, "Correlation")
writeData(wb, "Correlation", cm_df)
header_style <- createStyle(fontName = "Times New Roman", textDecoration = "bold")
body_style <- createStyle(fontName = "Times New Roman", numFmt = "0.000")
addStyle(wb, "Correlation", header_style, rows = 1, cols = seq_len(ncol(cm_df)), gridExpand = TRUE)
if (nrow(cm_df) > 0) {
  addStyle(
    wb, "Correlation", body_style,
    rows = 2:(nrow(cm_df) + 1L), cols = 2:ncol(cm_df), gridExpand = TRUE
  )
}
saveWorkbook(wb, s3_path, overwrite = TRUE)
message("wrote ", s3_path)

off <- cm[lower.tri(cm)]
pair_lines <- character(0)
for (i in seq_len(nrow(cm))) {
  for (j in seq_len(i)) {
    pair_lines <- c(
      pair_lines,
      sprintf("- %s vs %s = %.2f", rownames(cm)[i], colnames(cm)[j], cm[i, j])
    )
  }
}
write_md(
  s2_stem,
  c(
    sprintf("下三角 Pearson 相关热图；格内为相关系数；仅入模 %d 个毒物（禁止旧 URXUAC/URXUAS5）。", length(voc)),
    sprintf("非对角相关范围：%.2f \u2013 %.2f。", min(off), max(off)),
    "",
    "### 图上标注",
    pair_lines
  ),
  c(
    "- Grouping：Pearson correlation（lower triangle）",
    "- 数据库：NHANES 2011\u20132012"
  )
)

# ── Table S1：仅 3 个入模毒物分布 ─────────────────────────────────────────
s1_rows <- lapply(voc, function(v) {
  x <- suppressWarnings(as.numeric(as.character(dat[[v]])))
  x <- x[is.finite(x)]
  data.frame(
    Abbreviation = v,
    Exposure = disp(v),
    N = length(x),
    Median_IQR = sprintf(
      "%.3f (%.3f, %.3f)",
      stats::median(x),
      stats::quantile(x, 0.25),
      stats::quantile(x, 0.75)
    ),
    Mean_SD = sprintf("%.3f \u00b1 %.3f", mean(x), stats::sd(x)),
    stringsAsFactors = FALSE
  )
})
s1 <- do.call(rbind, s1_rows)
s1_path <- file.path(tab_dir, "Table S1. Distribution of environmental toxicants.xlsx")
wb1 <- createWorkbook()
addWorksheet(wb1, "Distribution")
writeData(wb1, "Distribution", s1)
addStyle(wb1, "Distribution", header_style, rows = 1, cols = seq_len(ncol(s1)), gridExpand = TRUE)
saveWorkbook(wb1, s1_path, overwrite = TRUE)
message("wrote ", s1_path, " rows=", nrow(s1))

# ── 父系加和：在 n=696 上重算 Age+Sex 加权 OR → Table S4 + Figure S4–S7 ─────
parent_vars <- grep("^Sum_", names(dat), value = TRUE)
parent_vars <- parent_vars[vapply(parent_vars, function(pv) {
  x <- suppressWarnings(as.numeric(as.character(dat[[pv]])))
  sum(is.finite(x)) >= 50L
}, logical(1))]
message("parent_sum vars usable: ", paste(parent_vars, collapse = ", "))

ps_rows <- list()
if (length(parent_vars) && requireNamespace("survey", quietly = TRUE)) {
  for (pv in parent_vars) {
    x <- suppressWarnings(as.numeric(as.character(dat[[pv]])))
    z <- as.numeric(scale(log2(pmax(x, .Machine$double.xmin))))
    dd <- data.frame(
      y = dat$.y, z = z, w = dat$.w,
      psu = suppressWarnings(as.numeric(as.character(dat$SDMVPSU))),
      strata = suppressWarnings(as.numeric(as.character(dat$SDMVSTRA))),
      age = suppressWarnings(as.numeric(as.character(dat$Age))),
      sex = dat$Gender,
      stringsAsFactors = FALSE
    )
    dd <- dd[is.finite(dd$y) & is.finite(dd$z) & is.finite(dd$w) & dd$w > 0, , drop = FALSE]
    if (nrow(dd) < 50L) next
    des <- tryCatch(
      survey::svydesign(ids = ~psu, strata = ~strata, weights = ~w, data = dd, nest = TRUE),
      error = function(e) NULL
    )
    if (is.null(des)) next
    fit <- tryCatch(
      survey::svyglm(y ~ z + age + sex, design = des, family = quasibinomial()),
      error = function(e) NULL
    )
    if (is.null(fit)) next
    co <- coef(summary(fit))
    if (!"z" %in% rownames(co)) next
    b <- co["z", 1]; se <- co["z", 2]; p <- co["z", 4]
    ps_rows[[length(ps_rows) + 1L]] <- data.frame(
      Exposure = disp(pv),
      OR = exp(b),
      `CI low` = exp(b - 1.96 * se),
      `CI high` = exp(b + 1.96 * se),
      P = p,
      check.names = FALSE,
      stringsAsFactors = FALSE
    )
  }
}
ps_tab <- if (length(ps_rows)) do.call(rbind, ps_rows) else NULL

# 清掉旧父系图（错误/空壳）
old_ps <- list.files(fig_dir, pattern = "^Figure S[4-8]\\.", full.names = TRUE)
if (length(old_ps)) unlink(old_ps)
old_ps_md <- list.files(md_dir, pattern = "^Figure S[4-8]\\.", full.names = TRUE)
if (length(old_ps_md)) unlink(old_ps_md)

if (is.data.frame(ps_tab) && nrow(ps_tab)) {
  s4_path <- file.path(tab_dir, "Table S4. Parent-compound sum associations with Hashimoto.xlsx")
  wb4 <- createWorkbook()
  addWorksheet(wb4, "ParentSum")
  writeData(wb4, "ParentSum", ps_tab)
  addStyle(wb4, "ParentSum", header_style, rows = 1, cols = seq_len(ncol(ps_tab)), gridExpand = TRUE)
  saveWorkbook(wb4, s4_path, overwrite = TRUE)
  message("wrote ", s4_path)

  # Feiler mmc1 键：S4–S8 为父系/组合加和；本库 4 类 → S4–S7（无第 5 类不编造）
  .norm_key <- function(expo) {
    # 必须先 tolower，再剥非字母；否则 [^a-z] 会把大写 S/A 整段删掉
    e <- tolower(as.character(expo))
    gsub("[^a-z0-9]+", "", e)
  }
  .parent_s_no <- function(expo) {
    e <- .norm_key(expo)
    if (grepl("arsenic|sumas", e)) return(4L)
    if (grepl("metal", e)) return(5L)
    if (grepl("pah|polycyclic|aromatic", e)) return(6L)
    if (grepl("voc|volatile", e)) return(7L)
    NA_integer_
  }
  # 去重同义 Sum As / Sum Arsenics
  ps_tab$.key <- vapply(as.character(ps_tab$Exposure), function(x) {
    e <- .norm_key(x)
    if (grepl("arsenic|sumas", e)) "arsenic" else if (grepl("metal", e)) "metal" else if (grepl("pah|polycyclic|aromatic", e)) "pah" else if (grepl("voc|volatile", e)) "voc" else e
  }, character(1))
  ps_tab <- ps_tab[!duplicated(ps_tab$.key), , drop = FALSE]
  ps_tab$.key <- NULL

  # 先清掉误写的 S8（mmc1 第 5 类本库没有，禁止占位）
  unlink(list.files(fig_dir, pattern = "^Figure S8\\.", full.names = TRUE), force = TRUE)
  unlink(list.files(md_dir, pattern = "^Figure S8\\.", full.names = TRUE), force = TRUE)

  seen_s <- integer(0)
  for (i in seq_len(nrow(ps_tab))) {
    one <- ps_tab[i, , drop = FALSE]
    expo <- as.character(one$Exposure[[1L]])
    s_no <- .parent_s_no(expo)
    if (!is.finite(s_no) || s_no %in% seen_s) {
      message("SKIP parent-sum row (no/dup Feiler slot): ", expo)
      next
    }
    seen_s <- c(seen_s, s_no)
    stem_file <- switch(
      as.character(s_no),
      "4" = "Figure S4. Parent-sum arsenics speciated and Hashimoto",
      "5" = "Figure S5. Parent-sum metals and Hashimoto",
      "6" = "Figure S6. Parent-sum polycyclic aromatic hydrocarbons and Hashimoto",
      "7" = "Figure S7. Parent-sum volatile organic compound metabolites and Hashimoto",
      NA_character_
    )
    if (!nzchar(stem_file %||% "")) next
    p <- ggplot(one, aes(x = OR, y = Exposure)) +
      geom_vline(xintercept = 1, linetype = 2, color = "grey40") +
      geom_errorbar(
        aes(xmin = `CI low`, xmax = `CI high`),
        orientation = "y", width = 0.15, linewidth = 0.6
      ) +
      geom_point(size = 2.8, color = "#D7191C") +
      scale_x_log10() +
      labs(
        title = paste0("Parent-sum association with Hashimoto (n = ", fmt_n(nrow(dat)), ")"),
        x = "OR (95% CI), Age + Sex", y = NULL
      ) +
      theme_bw(base_family = ff) +
      theme(
        plot.title = element_text(size = 10),
        axis.text = element_text(size = 9)
      )
    outp <- file.path(fig_dir, paste0(stem_file, ".pdf"))
    dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
    pipeline_ggsave_pdf(outp, p, width = 6.5, height = 2.6, family = ff)
    pub_figure_normalize_pdf(outp, max_edge_in = 11, stack_pages = TRUE)
    # md 用短 stem，避免 G: 路径+长文件名打不开
    md_stem <- sprintf("Figure S%d. Parent-sum and Hashimoto", s_no)
    write_md(
      md_stem,
      c(
        sprintf("文件：%s", basename(outp)),
        sprintf("父系加和 %s \u2192 Hashimoto；调查加权 logistic，调整 Age + Sex。", expo),
        sprintf(
          "OR = %.3f (%.3f\u2013%.3f), P = %s。",
          one$OR, one$`CI low`, one$`CI high`,
          if (one$P < 0.001) "<0.001" else sprintf("%.3f", one$P)
        )
      ),
      c(
        "- Grouping：parent-sum continuous (log2 per SD)",
        "- 对应 Feiler mmc1 Figure S4–S8 父系/组合加和槽（本库 4 类）",
        "- 注：父系加和为补充分析，主文入模为 3 个个体毒物"
      )
    )
    message("wrote ", outp)
  }
} else {
  message("WARN: no parent-sum associations recomputed; removed stale S4–S8 files")
  unlink(file.path(tab_dir, "Table S4. Parent-compound sum associations with Hashimoto.xlsx"), force = TRUE)
}

# ── 分层 qgcomp / BKMR：从 SIDE 检查点重导（若有），否则删错误旧图 ─────────
# 这些图必须对应当前 3 毒物混合物；旧归档图直接删掉后按检查点重画。
qg_stale <- c(
  "Figure S9. qgcomp mixture stratified by sex.pdf",
  "Figure S10. qgcomp mixture stratified by race ethnicity.pdf"
)
bk_stale <- c(
  "Figure S16. BKMR single-predictor and dose-response stratified by race ethnicity.pdf"
)
# 先移除错误旧稿
unlink(file.path(fig_dir, c(qg_stale, bk_stale)), force = TRUE)
unlink(file.path(md_dir, sub("\\.pdf$", ".md", c(qg_stale, bk_stale))), force = TRUE)

qg <- read_ctx("qgcomp_boot_feiler_fig2.rds")
# 若检查点含分层图路径则拷贝；否则写占位说明 md（不交空壳 PDF）
.copy_if <- function(src_pat, dest_bn, stem, face) {
  # 只从 SIDE n696 检查点取；禁止从旧全毒物 Results_Summary / archive 回填错图
  hits <- list.files(side_ck, pattern = src_pat, recursive = TRUE, full.names = TRUE)
  hits <- hits[file.exists(hits)]
  if (!length(hits)) {
    unlink(file.path(fig_dir, dest_bn), force = TRUE)
    short_stem <- sub("\\.pdf$", "", dest_bn)
    # 缩短：Figure S9 / S10 / S16
    short_stem <- sub("\\. .*$", "", short_stem)
    write_md(
      short_stem,
      c(
        face,
        "本轮 SIDE n696 检查点无对应分层 PDF；已删除错误旧稿，不交全毒物残留图。",
        "需按入模 3 毒物重跑分层 qgcomp/BKMR 后再补（对齐 Feiler mmc1 S9–S17）。"
      ),
      "- Grouping：mixture"
    )
    message("SKIP missing ", dest_bn)
    return(invisible(FALSE))
  }
  hits <- hits[order(file.mtime(hits), decreasing = TRUE)]
  file.copy(hits[[1L]], file.path(fig_dir, dest_bn), overwrite = TRUE)
  pub_figure_normalize_pdf(file.path(fig_dir, dest_bn), max_edge_in = 11, stack_pages = TRUE)
  write_md(stem, face, sprintf("- 源：%s", basename(hits[[1L]])))
  message("COPY ", dest_bn, " <- ", hits[[1L]])
  invisible(TRUE)
}

# 尝试从 Results_Summary_lane / shared 找按 3 VOC 画的分层图（文件名含 qgcomp/BKMR）
.copy_if(
  "qgcomp.*sex|Figure S9|stratified by sex",
  "Figure S9. qgcomp mixture stratified by sex.pdf",
  "Figure S9. qgcomp mixture stratified by sex",
  "qgcomp 混合物按性别分层（须与入模 3 毒物一致）。"
)
.copy_if(
  "qgcomp.*race|Figure S10|stratified by race",
  "Figure S10. qgcomp mixture stratified by race ethnicity.pdf",
  "Figure S10. qgcomp mixture stratified by race ethnicity",
  "qgcomp 混合物按种族分层（须与入模 3 毒物一致）。"
)
.copy_if(
  "BKMR.*race|Figure S16|single-predictor.*race",
  "Figure S16. BKMR single-predictor and dose-response stratified by race ethnicity.pdf",
  "Figure S16. BKMR single-predictor and dose-response stratified by race ethnicity",
  "BKMR 单毒物/剂量反应按种族分层（须与入模 3 毒物一致）。"
)

# ── Figure S3 DAG：从 SIDE 拷贝或保留短说明 ────────────────────────────────
dag_hits <- list.files(
  file.path(study, "by_unit/Hashimoto_Env_Feiler2026"),
  pattern = "DAG.*\\.pdf$", recursive = TRUE, full.names = TRUE
)
dag_out <- file.path(fig_dir, "Figure S3. DAG of toxicants, Hashimoto, and covariates.pdf")
if (length(dag_hits)) {
  file.copy(dag_hits[[1L]], dag_out, overwrite = TRUE)
  pub_figure_normalize_pdf(dag_out, max_edge_in = 11, stack_pages = TRUE)
}
write_md(
  "Figure S3. DAG of toxicants, Hashimoto, and covariates",
  "暴露–桥本–协变量 DAG（最小充分调整集）。",
  "- Grouping：DAG"
)

message("DONE repair n696 supp; S2 vars=", paste(voc, collapse = ","), " n=", nrow(dat))
