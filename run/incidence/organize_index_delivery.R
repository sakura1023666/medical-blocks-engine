#!/usr/bin/env Rscript
# 发病双库指标交付收口：拼图（不动 Figure 1）→ summary_results
# 白名单：Figures / Tables / Methods / 软件版本 / 中期 / 项目信息 / Data
#
# Rscript run/incidence/organize_index_delivery.R \
#   --config /path/config_incidence_dual_batch.R --index OAScore_z

.parse_args <- function(args) {
  opts <- list(config = NULL, index = NULL)
  i <- 1L
  while (i <= length(args)) {
    a <- args[[i]]
    if (a == "--config" && i < length(args)) {
      opts$config <- args[[i + 1L]]; i <- i + 2L
    } else if (a == "--index" && i < length(args)) {
      opts$index <- args[[i + 1L]]; i <- i + 2L
    } else i <- i + 1L
  }
  if (is.null(opts$config) || !nzchar(opts$config)) stop("--config 必填", call. = FALSE)
  if (is.null(opts$index) || !nzchar(opts$index)) stop("--index 必填", call. = FALSE)
  opts
}

opts <- .parse_args(commandArgs(trailingOnly = TRUE))
engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(engine)) {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  script <- if (length(f)) sub("^--file=", "", f[[1L]]) else NA_character_
  engine <- if (!is.na(script)) {
    normalizePath(file.path(dirname(script), "..", ".."), winslash = "/")
  } else getwd()
}
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
setwd(engine)
study <- dirname(normalizePath(opts$config, winslash = "/", mustWork = TRUE))
if (basename(study) %in% c("Data", "data")) study <- dirname(study)

suppressPackageStartupMessages({
  source(file.path(engine, "R/utils.R"))
  source(file.path(engine, "R/dual_db_harmonize.R"))
  source(file.path(engine, "R/dual_db_combine_figures.R"))
  source(file.path(engine, "R/pub_figure_export.R"))
  source(file.path(engine, "R/incidence_dual_batch_runner.R"))
  source(file.path(engine, "R/ml_index_summary_results.R"))
  source(file.path(engine, "R/pub_delivery_prune.R"))
  source(file.path(engine, "R/pub_software_versions.R"))
})

env <- new.env(parent = globalenv())
source(opts$config, local = env)
config <- incidence_batch_patch_config_for_index(env$config, opts$index, root = engine)
.win_to_linux <- function(p) {
  p <- chartr("\\", "/", as.character(p %||% "")[1L])
  if (grepl("^[A-Za-z]:/", p)) {
    drive <- tolower(substr(p, 1L, 1L))
    p <- paste0("/mnt/", drive, substr(p, 3L, nchar(p)))
  }
  p
}
if (!is.null(config$incidence_batch)) {
  config$incidence_batch$output_base <- .win_to_linux(
    config$incidence_batch$output_base %||% study
  )
}
config$project$output_dir <- .win_to_linux(config$project$output_dir %||% study)
config$project$root <- engine
config$project$index_var <- opts$index
config$`_current_index` <- opts$index
config$dual_db$mirror_aggregate <- TRUE
if (is.null(config$pub_figures)) config$pub_figures <- list()
config$pub_figures$export_png <- FALSE
config$pub_figures$export_tiff <- FALSE
if (is.null(config$methods)) config$methods <- list()
if (!nzchar(as.character(config$methods$outcome_definition %||% "")[1L])) {
  config$methods$outcome_definition <- paste0(
    "The binary outcome was prevalent osteoarthritis versus no osteoarthritis ",
    "(OA / No OA) as coded in the source table. This was a cross-sectional contrast, ",
    "not a follow-up incidence analysis."
  )
}

index_root <- incidence_batch_find_index_output_dir(
  (config$incidence_batch %||% list())$output_base %||% study,
  opts$index, "by_index", config = config
)
cli::cli_alert_info("index_root={.file {index_root}}")
figs <- file.path(index_root, "Figures")
fig1 <- list.files(figs, pattern = "^Figure\\s+1\\.", full.names = TRUE)
fig1_md5 <- if (length(fig1)) tools::md5sum(fig1[[1L]]) else NA_character_

dual_db_combine_paired_figures(index_root, config, figures_dir = figs)
if (length(fig1) && file.exists(fig1[[1L]])) {
  md5b <- tools::md5sum(fig1[[1L]])
  if (!identical(unname(md5b), unname(fig1_md5))) {
    stop("Figure 1 被改动，已停止", call. = FALSE)
  }
  cli::cli_alert_success("Figure 1 未改动")
} else if (length(fig1)) {
  stop("Figure 1 丢失", call. = FALSE)
}

## 非交付表先挪走，finalize 只同步留下的 xlsx；结束后移回，分析目录不丢文件
tab <- file.path(index_root, "Tables")
hold <- file.path(index_root, "_not_in_summary")
dir.create(hold, showWarnings = FALSE, recursive = TRUE)
xlsx <- list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)
drop <- xlsx[grepl("UnknownDB|Table_Subgroup", basename(xlsx), ignore.case = TRUE)]
if (length(drop)) {
  file.copy(drop, file.path(hold, basename(drop)), overwrite = TRUE)
  unlink(drop)
  cli::cli_alert_info("暂移非交付表 {length(drop)} 张")
}

## NHANES 不加权敏感性：Table 4/5 → S10/S11（主文已有 Table 1/2）
ren_one <- function(src_pat, dst_bn) {
  hit <- list.files(tab, pattern = src_pat, full.names = TRUE)
  if (!length(hit)) return(invisible(NULL))
  dst <- file.path(tab, dst_bn)
  if (!file.rename(hit[[1L]], dst)) file.copy(hit[[1L]], dst, overwrite = TRUE)
  if (!identical(hit[[1L]], dst) && file.exists(hit[[1L]])) unlink(hit[[1L]])
  cli::cli_alert_info("重命名 {basename(hit[[1L]])} → {dst_bn}")
}
ren_one(
  "^Table 4-NHANES\\.",
  "Table S10-NHANES. Unweighted baseline characteristics of Osteoarthritis.xlsx"
)
ren_one(
  "^Table 5-NHANES\\.",
  "Table S11-NHANES. Unweighted logistic regression of OAScore and Osteoarthritis.xlsx"
)
s1 <- list.files(tab, pattern = "^Table S1-.*multiple imputation", full.names = TRUE)
for (f in s1) {
  nb <- gsub("multiple imputation", "imputation", basename(f), fixed = TRUE)
  dst <- file.path(tab, nb)
  if (!identical(f, dst)) {
    if (!file.rename(f, dst)) file.copy(f, dst, overwrite = TRUE)
    if (file.exists(f) && !identical(f, dst)) unlink(f)
  }
}

info <- file.path(study, "项目信息.md")
if (!file.exists(info)) {
  writeLines(c(
    "客户: 姜蓉",
    "暴露指标: OAScore z",
    "结局: 骨关节炎",
    "研究人群: NHANES 与 HRS 参与者",
    "数据集: NHANES、HRS",
    "分析方法: 横断面 logistic",
    "类型: 中期分析结果",
    "标题副题: 横断面相关性分析",
    "报告标题: OAScore z 与骨关节炎的横断面相关性分析",
    "指标计算公式: 源表中的预计算 OAScore z（本分析未重算得分，配置未记录代数公式）"
  ), info, useBytes = TRUE)
}

on.exit({
  back <- list.files(hold, pattern = "\\.xlsx$", full.names = TRUE)
  if (length(back)) {
    file.copy(back, file.path(tab, basename(back)), overwrite = TRUE)
  }
}, add = TRUE)

## 发病关联：禁止 ML 图 curate 删箱线/ROC；脚本侧再强制拼齐补充图
config$omit_figure_s2 <- FALSE
config$omit_figure_s1 <- FALSE
sum_root <- ml_finalize_index_summary_results(index_root, config = config)

## 从各库 Figures 补齐箱线 / ROC / 中介（若 finalize 仍缺）；亚组错号 Figure 5 → Figure 3
.pdf_dir <- file.path(sum_root, "Figures", "pdf")
dir.create(.pdf_dir, recursive = TRUE, showWarnings = FALSE)
.src_fig <- function(db, pattern) {
  hits <- list.files(
    file.path(index_root, db, "Figures"),
    pattern = pattern, full.names = TRUE, ignore.case = TRUE
  )
  if (length(hits)) hits[[1L]] else NA_character_
}
.compose_or_copy <- function(nh, hrs, dest, layout = "side") {
  if (!nzchar(nh) || !file.exists(nh)) return(invisible(FALSE))
  if (nzchar(hrs) && file.exists(hrs) &&
      exists(".dual_db_compose_pair_pdf", mode = "function")) {
    tryCatch(
      .dual_db_compose_pair_pdf(
        nh, hrs, dest, layout = layout,
        label_a = "A. NHANES", label_b = "B. HRS"
      ),
      error = function(e) {
        file.copy(nh, dest, overwrite = TRUE)
        dest
      }
    )
  } else {
    file.copy(nh, dest, overwrite = TRUE)
  }
  invisible(file.exists(dest))
}
## 亚组：始终从各库原图矢量左右重拼（禁止沿用被压扁/错号的 Figure 5）
## 禁止对森林图做 force_times 改写（会擦掉 CI 点、压坏版面；OAScore 2026-12）
.fig5 <- list.files(.pdf_dir, pattern = "^Figure\\s*5\\.?\\s*Subgroup", full.names = TRUE)
if (length(.fig5)) unlink(.fig5)
.fig3_dest <- file.path(
  .pdf_dir, "Figure 3. Subgroup forest analyses of OAScore z (Quartile).pdf"
)
.nh_sg <- .src_fig("NHANES", "Figure 3-.*Subgroup|Weighted Subgroup")
.hrs_sg <- .src_fig("HRS", "Figure 3-.*Subgroup|Subgroup Forest")
if (nzchar(.nh_sg) && nzchar(.hrs_sg) &&
    exists(".dual_db_compose_pair_pdf", mode = "function")) {
  tryCatch(
    .dual_db_compose_pair_pdf(
      .nh_sg, .hrs_sg, .fig3_dest,
      layout = "side",
      label_a = "A. NHANES", label_b = "B. HRS"
    ),
    error = function(e) cli::cli_alert_warning("亚组重拼失败: {e$message}")
  )
}
## S1/S2：始终从各库原图重拼，再放大纵轴标题（禁残留被压扁的轴标）
.s1_dest <- file.path(.pdf_dir, "Figure S1. Boxplot of OAScore z by disease group.pdf")
.s2_dest <- file.path(.pdf_dir, "Figure S2. ROC curve for OAScore z.pdf")
.compose_or_copy(
  .src_fig("NHANES", "Boxplot"),
  .src_fig("HRS", "Boxplot"),
  .s1_dest
)
.compose_or_copy(
  .src_fig("NHANES", "ROC"),
  .src_fig("HRS", "ROC"),
  .s2_dest
)
.axis_py <- file.path(engine, "python", "pub_pdf_enlarge_axis_titles.py")
if (file.exists(.axis_py) && nzchar(Sys.which("python3"))) {
  for (.ax in c(.s1_dest, .s2_dest)) {
    if (!file.exists(.ax)) next
    tryCatch(
      system2(
        Sys.which("python3"),
        c(
          .axis_py, "--pdf", .ax,
          "--min-pt", "14", "--h-min-pt", "11",
          "--titles", "OAScore z,Sensitivity"
        ),
        stdout = TRUE, stderr = TRUE
      ),
      error = function(e) NULL
    )
  }
}
## 本课题交付不保留中介 / 实验室关联（图+表同撤；OAScore 2026-12 用户确认）
.med_drop <- unique(c(
  list.files(
    .pdf_dir,
    pattern = "path[[:space:]]*diagram|Mediation[[:space:]]*path|mediation",
    full.names = TRUE, ignore.case = TRUE
  ),
  list.files(
    file.path(sum_root, "Figures", "image_information"),
    pattern = "path[[:space:]]*diagram|Mediation[[:space:]]*path|mediation",
    full.names = TRUE, ignore.case = TRUE
  ),
  list.files(
    file.path(sum_root, "Tables"),
    pattern = "mediation|laboratory indicators|associations?.+laboratory",
    full.names = TRUE, ignore.case = TRUE
  )
))
if (length(.med_drop)) {
  unlink(.med_drop)
  cli::cli_alert_info("已撤出中介/实验室关联交付物 {length(.med_drop)} 个")
}
## 撤表后压连续 S 号（S10/S11 → S7/S8）并同步表内标题
if (exists("incidence_batch_compact_supp_s_numbers", mode = "function")) {
  tryCatch(
    incidence_batch_compact_supp_s_numbers(file.path(sum_root, "Tables"), cfg = list()),
    error = function(e) cli::cli_alert_warning("附表压号失败: {e$message}")
  )
}
if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
  tryCatch(
    pub_sync_xlsx_a1_titles_to_filenames(file.path(sum_root, "Tables")),
    error = function(e) NULL
  )
}
if (exists("pub_delivery_scrub_display", mode = "function")) {
  pub_delivery_scrub_display(sum_root, root = engine)
}
if (exists("pub_prune_delivery_root", mode = "function")) {
  pub_prune_delivery_root(sum_root)
}
cli::cli_alert_success("summary_results={.file {sum_root}}")
cat(sum_root, "\n")
