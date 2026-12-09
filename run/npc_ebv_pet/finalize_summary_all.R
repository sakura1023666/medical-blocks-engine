#!/usr/bin/env Rscript
# NPC summary（all）引擎级收口：scrub 禁下划线 + Times + A1 同步 + 白名单 prune
# 用法:
#   Rscript run/npc_ebv_pet/finalize_summary_all.R
#   Rscript run/npc_ebv_pet/finalize_summary_all.R --dir "/mnt/g/.../summary（all）"
#
# 小数位：全项目走 config$pub_digits / pub_digits_consistency（OR/HR/CI=3；AUC=3；P 固定 3 或 nejm）
# 展示：pub_no_underscore_display + pub_times_new_roman
# 交付白名单：Figures / Tables / Methods_statistical_analysis.md / Methods_software_versions.txt /
#              *中期*.pdf / 项目信息.md / Data/（自课题根 DATA|data|34 提取同步）

args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) default else args[[i + 1L]]
}

eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
Sys.setenv(MEDICAL_BLOCKS_ROOT = eng)
for (f in c(
  "R/utils.R", "R/pub_delivery_prune.R", "R/pub_software_versions.R",
  "R/pub_figure_export.R", "R/pub_xlsx_surgical.R", "R/npc_ebv_pet_pub.R"
)) {
  p <- file.path(eng, f)
  if (file.exists(p)) tryCatch(source(p, local = FALSE), error = function(e) NULL)
}

all_root <- .get(
  "--dir",
  "/mnt/g/02block_result/53_NPC/ml_40395549/summary（all）"
)
all_root <- normalizePath(all_root, winslash = "/", mustWork = TRUE)

ws <- paste0(all_root, "_delivery_workspace")
dir.create(ws, FALSE, TRUE)
mid_info <- file.path(ws, "项目信息-中期.md")
writeLines(
  c(
    "客户: 马晶鑫",
    "暴露指标: EBV DNA × PET/CT 联合指标；ML 全变量选特征",
    "结局: OS / PFS（联合另含 DM / DM+D / LR）",
    "研究人群: 鼻咽癌患者（分析集 Cohort B N=391，除外 IVB/M1）",
    "数据集: 自有数据",
    "分析方法: 联合 Ridge Cox / OOF IPCW-AUC；ML 六模型生存预测；Age 省略敏感性",
    "类型: 中期分析结果",
    "报告标题: EBV DNA与PET/CT联合及机器学习对鼻咽癌预后的分析",
    "标题副题: 无",
    "分析日期: ",
    "指标计算公式: T0 score = LOD-relative EBV DNA coding；PET 体积代谢指标 log2(1+x)",
    "表格路径: Tables",
    "图片路径: Figures"
  ),
  mid_info,
  useBytes = TRUE
)

if (exists("pub_delivery_scrub_display", mode = "function")) {
  tryCatch(pub_delivery_scrub_display(all_root, root = eng), error = function(e) warning(e))
}
if (exists("pub_delivery_force_tables_times", mode = "function")) {
  tryCatch(pub_delivery_force_tables_times(all_root), error = function(e) NULL)
}
tabs <- file.path(all_root, "Tables")
if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function") && dir.exists(tabs)) {
  tryCatch(pub_sync_xlsx_a1_titles_to_filenames(tabs), error = function(e) warning(e))
}
fig <- file.path(all_root, "Figures")
if (exists("pub_figure_ensure_formats", mode = "function") && dir.exists(fig)) {
  tryCatch(
    pub_figure_ensure_formats(
      fig,
      config = list(pub_figures = list(
        export_png = FALSE, export_tiff = FALSE, dpi = 600L,
        require_vector_pdf = TRUE, max_edge_in = 16
      ))
    ),
    error = function(e) NULL
  )
}

soft_cfg <- list(
  project = list(study_type = "npc_ebv_pet_ml_all"),
  software_versions = list(
    extra_pkgs = c(
      "survival", "glmnet", "cmprsk", "ggplot2", "patchwork", "openxlsx",
      "dplyr", "scales", "timeROC", "mice", "xgboost", "randomForestSRC",
      "rms", "pROC", "forestploter", "shapviz", "gbm", "CoxBoost"
    ),
    include_python = FALSE,
    exclude_pkgs = c("mediation", "Boruta", "tableone", "jstable", "Hmisc", "survminer")
  )
)
if (exists("pub_write_software_versions", mode = "function")) {
  pub_write_software_versions(
    index_root = all_root,
    project_root = dirname(all_root),
    config = soft_cfg
  )
}

# Data/ + 项目信息.md（课题根 DATA|data；项目信息优先 34/课题根）
if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  tryCatch(
    pub_delivery_ensure_project_assets(all_root, project_root = dirname(all_root)),
    error = function(e) warning("project assets: ", conditionMessage(e))
  )
}

# 小数位/禁下划线/Times 再 scrub 一次（防中期或外科改表后回退）
if (exists("pub_delivery_scrub_display", mode = "function")) {
  tryCatch(pub_delivery_scrub_display(all_root, root = eng), error = function(e) warning(e))
}

if (exists("pub_prune_delivery_root", mode = "function")) {
  pub_prune_delivery_root(all_root, dry_run = FALSE)
}

cat("FINALIZE_OK ", all_root, "\n", sep = "")
cat("NOTE: Nature Layer D + midterm PDF are Agent steps after STRUCT_OK; ",
    "re-run Aiya-NB004 midterm then prune again if midterm refreshed.\n", sep = "")
invisible(TRUE)
