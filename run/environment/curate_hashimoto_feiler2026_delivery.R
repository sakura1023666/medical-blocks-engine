#!/usr/bin/env Rscript
# =============================================================================
# 按 Feiler Environ Res 2026 主文 + mmc1 编号，整理桥本 DN 交付目录。
# 严格白名单；杂图（RCS Fig7、FDR Fig12、错号 Fig5/6/8、重复 Fig4）移出交付根。
# 对照: docs/superpowers/specs/2026-11-30-hashimoto-env-feiler2026-fig-keymap.md
# =============================================================================

`%||%` <- function(a, b) if (is.null(a)) b else a

.root_cand <- c(
  Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = ""),
  "E:/01block/01Block-new-Final",
  "/mnt/e/01block/01Block-new-Final"
)
.root_cand <- unique(.root_cand[nzchar(.root_cand)])
root <- .root_cand[file.exists(file.path(.root_cand, "R/utils.R"))][1L]
if (!nzchar(root %||% "")) stop("Cannot locate MEDICAL_BLOCKS_ROOT")
.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
if (!nzchar(study %||% "")) stop("study root not found")
unit <- file.path(study, "by_unit/Hashimoto_Env_Feiler2026")
side_rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
rs <- if (nzchar(side_rs)) side_rs else file.path(unit, "Results_Summary")
message("curate root=", root, " rs=", rs)
fig_dir <- file.path(rs, "Figures/pdf")
md_dir <- file.path(rs, "Figures/image_information")
tab_dir <- file.path(rs, "Tables")
ws <- file.path(unit, "Results_Summary_delivery_workspace")
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
archive <- file.path(ws, paste0("messy_before_feiler_curate_", stamp))

dir.create(archive, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_figure_export.R"), local = FALSE)

# ── Feiler 白名单（Hashimoto DN 改写题名）──────────────────────────────────
feiler_figs <- c(
  "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf",
  "Figure 2. qgcomp mixture and Hashimoto.pdf", # 原文 Fig.3（单结局顺延）
  "Figure 3. BKMR overall mixture and Hashimoto.pdf", # 原文 Fig.4
  "Figure S1. Participant flowchart.pdf",
  "Figure S2. Correlation among environmental toxicants.pdf",
  "Figure S3. DAG of toxicants, Hashimoto, and covariates.pdf",
  "Figure S4. Parent-sum arsenics speciated and Hashimoto.pdf",
  "Figure S5. Parent-sum metals and Hashimoto.pdf",
  "Figure S6. Parent-sum polycyclic aromatic hydrocarbons and Hashimoto.pdf",
  "Figure S7. Parent-sum volatile organic compound metabolites and Hashimoto.pdf",
  # S8: Feiler 第五类加和；本库仅 4 类 parent-sum → 不占位编造
  "Figure S9. qgcomp mixture stratified by sex.pdf",
  "Figure S10. qgcomp mixture stratified by race ethnicity.pdf",
  "Figure S11. BKMR single-predictor and dose-response (overall).pdf",
  "Figure S12. BKMR overall mixture stratified by sex.pdf",
  "Figure S13. BKMR single-predictor and dose-response stratified by sex.pdf",
  "Figure S15. BKMR overall mixture stratified by race ethnicity.pdf",
  "Figure S16. BKMR single-predictor and dose-response stratified by race ethnicity.pdf"
)
# 单结局：原 S14/S17（第二抗体位）不单独占号

feiler_tabs <- c(
  "Table 1. Baseline characteristics of participants by Hashimoto.xlsx",
  "Table S1. Distribution of environmental toxicants.xlsx",
  "Table S2. Individual toxicant associations with Hashimoto.xlsx",
  "Table S3. Correlation among environmental toxicants.xlsx",
  "Table S4. Parent-compound sum associations with Hashimoto.xlsx",
  "Table S5. qgcomp mixture associations with Hashimoto.xlsx",
  "Table S6. BKMR posterior inclusion probabilities.xlsx",
  "Table S7. BKMR convergence diagnostics.xlsx"
)

safe_copy <- function(src, dest) {
  if (!nzchar(src %||% "") || !file.exists(src)) return(FALSE)
  if (!file.exists(src) || file.info(src)$size < 500) return(FALSE)
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  file.copy(src, dest, overwrite = TRUE)
}

pick_largest <- function(paths) {
  paths <- paths[file.exists(paths)]
  if (!length(paths)) return(NA_character_)
  paths[which.max(file.info(paths)$size)]
}

find_one <- function(dir, pattern, recursive = TRUE) {
  hits <- list.files(dir, pattern = pattern, full.names = TRUE, recursive = recursive, ignore.case = TRUE)
  pick_largest(hits)
}

# 1) 归档现有交付杂物
for (d in c(fig_dir, md_dir, tab_dir)) {
  for (f in list.files(d, full.names = TRUE)) {
    if (grepl("^Methods_", basename(f))) next
    dest <- file.path(archive, basename(d), basename(f))
    dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
    file.rename(f, dest)
  }
}
message("Archived messy delivery → ", archive)

staging <- file.path(ws, paste0("staging_", stamp))
dir.create(file.path(staging, "pdf"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(staging, "tables"), recursive = TRUE, showWarnings = FALSE)

# 2) 从归档 + 引擎 step 目录收集源文件
arch_pdf <- file.path(archive, "pdf")
arch_tab <- file.path(archive, "Tables")
shared <- file.path(unit, "_shared")
tail_d <- file.path(unit, "_tail")

map_fig <- list(
  # main
  # 优先当前 Results_Summary 已重建的肌酐校正 Fig1；禁止用旧「Individual exposures」归档盖掉（常残留 (DN)/stratum omitted）
  `Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf` = c(
    file.path(fig_dir, "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf"),
    file.path(rs, "Figures/pdf/Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf"),
    find_one(unit, "Figure 1\\. Individual creatinine-adjusted toxicants and Hashimoto\\.pdf"),
    file.path(arch_pdf, "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf"),
    file.path(arch_pdf, "Figure 1. Individual exposures and Hashimoto.pdf"),
    find_one(unit, "Figure 1\\. Individual exposures and Hashimoto\\.pdf")
  ),
  `Figure 2. qgcomp mixture and Hashimoto.pdf` = c(
    file.path(arch_pdf, "Figure 2. qgcomp mixture and Hashimoto.pdf"),
    file.path(arch_pdf, "Figure 3. qgcomp mixture and Hashimoto.pdf")
  ),
  # 禁止优先抄 _shared 旧 BKMR 图（曾把 n=676 盖掉 n=1183 新导）
  `Figure 3. BKMR overall mixture and Hashimoto.pdf` = c(
    file.path(arch_pdf, "Figure 3. BKMR overall mixture and Hashimoto.pdf"),
    file.path(fig_dir, "Figure 3. BKMR overall mixture and Hashimoto.pdf"),
    file.path(arch_pdf, "Figure 4. BKMR overall mixture and Hashimoto.pdf"),
    file.path(shared, "step17_bkmr_analysis/Figures/Figure_BKMR_Overall.pdf"),
    file.path(shared, "step16_bkmr_analysis/Figures/Figure_BKMR_Overall.pdf")
  ),
  `Figure S1. Participant flowchart.pdf` = c(
    file.path(arch_pdf, "Figure S1. Participant flowchart.pdf"),
    find_one(tail_d, "Figure 1\\. Flowchart\\.pdf")
  ),
  `Figure S2. Correlation among environmental toxicants.pdf` = c(
    file.path(shared, "step19_voc_correlation/Figures/Figure_S2_VOC_Correlation.pdf"),
    file.path(shared, "step18_voc_correlation/Figures/Figure_S2_VOC_Correlation.pdf"),
    file.path(arch_pdf, "Figure S2. Correlation of Environmental Toxicants.pdf")
  ),
  `Figure S3. DAG of toxicants, Hashimoto, and covariates.pdf` = c(
    file.path(shared, "step10_dag_minimal_adjust/Figures/Figure_S3_DAG_Adjustment.pdf"),
    file.path(arch_pdf, "Figure S3. DAG Adjustment.pdf")
  ),
  `Figure S4. Parent-sum arsenics speciated and Hashimoto.pdf` = c(
    file.path(arch_pdf, "Figure S4. Parent sum Sum Arsenics Speciated and Hashimoto.pdf")
  ),
  `Figure S5. Parent-sum metals and Hashimoto.pdf` = c(
    file.path(arch_pdf, "Figure S5. Parent sum Sum Metals and Hashimoto.pdf")
  ),
  `Figure S6. Parent-sum polycyclic aromatic hydrocarbons and Hashimoto.pdf` = c(
    file.path(arch_pdf, "Figure S6. Parent sum Sum Polycyclic Aromatic Hydrocarbons and Hashimoto.pdf")
  ),
  `Figure S7. Parent-sum volatile organic compound metabolites and Hashimoto.pdf` = c(
    file.path(arch_pdf, "Figure S7. Parent sum Sum Volatile organic compound Metabolites and Hashimoto.pdf")
  ),
  `Figure S9. qgcomp mixture stratified by sex.pdf` = c(
    file.path(arch_pdf, "Figure S9. qgcomp mixture stratified by sex.pdf")
  ),
  `Figure S10. qgcomp mixture stratified by race ethnicity.pdf` = c(
    file.path(arch_pdf, "Figure S10. qgcomp mixture stratified by race ethnicity.pdf")
  )
)

# copy simple maps
copied <- character(0)
missing <- character(0)
for (nm in names(map_fig)) {
  src <- pick_largest(unlist(map_fig[[nm]]))
  dest <- file.path(fig_dir, nm)
  if (is.na(src) || !safe_copy(src, dest)) {
    missing <- c(missing, nm)
    message("MISSING FIG ", nm)
  } else {
    copied <- c(copied, nm)
    message("OK FIG ", nm, " <- ", basename(src))
  }
}

# S11: combine overall singvar + dose (Feiler S11 双面板角色)
s11_a <- pick_largest(c(
  file.path(shared, "step17_bkmr_analysis/Figures/Figure_BKMR_SingVar.pdf"),
  file.path(arch_pdf, "Figure S11. BKMR single-predictor risk estimates.pdf"),
  file.path(arch_pdf, "Figure 5. Association of individual Environmental Toxicants with Hashimoto.pdf")
))
s11_b <- pick_largest(c(
  file.path(shared, "step17_bkmr_analysis/Figures/Figure_BKMR_DoseResponse.pdf"),
  file.path(arch_pdf, "Figure S12. BKMR predictor-response functions.pdf"),
  file.path(arch_pdf, "Figure 6. Dose-response of individual Environmental Toxicants with Hashimoto.pdf")
))
s11_out <- file.path(fig_dir, "Figure S11. BKMR single-predictor and dose-response (overall).pdf")
if (!is.na(s11_a) && !is.na(s11_b) && nzchar(Sys.which("pdfunite"))) {
  system2("pdfunite", c(s11_a, s11_b, s11_out))
  if (file.exists(s11_out) && file.info(s11_out)$size > 1000) {
    pub_figure_normalize_pdf(s11_out, max_edge_in = 11, stack_pages = TRUE)
    copied <- c(copied, basename(s11_out))
    message("OK FIG S11 combined")
  }
} else if (!is.na(s11_a)) {
  safe_copy(s11_a, s11_out)
  copied <- c(copied, basename(s11_out))
} else {
  missing <- c(missing, basename(s11_out))
}

# S13: sex-stratified singvar + dose
s13_a <- pick_largest(c(
  file.path(arch_pdf, "Figure S14. BKMR single-predictor stratified by sex.pdf")
))
s13_b <- pick_largest(c(
  file.path(arch_pdf, "Figure S15. BKMR dose-response stratified by sex.pdf")
))
s13_out <- file.path(fig_dir, "Figure S13. BKMR single-predictor and dose-response stratified by sex.pdf")
if (!is.na(s13_a) && !is.na(s13_b) && nzchar(Sys.which("pdfunite"))) {
  system2("pdfunite", c(s13_a, s13_b, s13_out))
  if (file.exists(s13_out) && file.info(s13_out)$size > 1000) {
    pub_figure_normalize_pdf(s13_out, max_edge_in = 11, stack_pages = TRUE)
    copied <- c(copied, basename(s13_out))
    message("OK FIG S13 combined")
  }
} else if (!is.na(s13_a)) {
  safe_copy(s13_a, s13_out)
  copied <- c(copied, basename(s13_out))
} else {
  missing <- c(missing, basename(s13_out))
}

# S16: race-stratified singvar (+ dose if any)
s16_a <- pick_largest(c(
  file.path(arch_pdf, "Figure S17. BKMR single-predictor stratified by race ethnicity.pdf")
))
s16_out <- file.path(fig_dir, "Figure S16. BKMR single-predictor and dose-response stratified by race ethnicity.pdf")
if (!is.na(s16_a) && safe_copy(s16_a, s16_out)) {
  copied <- c(copied, basename(s16_out))
  message("OK FIG S16")
} else {
  missing <- c(missing, basename(s16_out))
}

# S12 / S15 overall stratified：原导出常缺；若归档无则记 missing（不编造）
for (nm in c(
  "Figure S12. BKMR overall mixture stratified by sex.pdf",
  "Figure S15. BKMR overall mixture stratified by race ethnicity.pdf"
)) {
  src <- file.path(arch_pdf, nm)
  # also old wrong names
  alt <- switch(
    nm,
    "Figure S12. BKMR overall mixture stratified by sex.pdf" =
      file.path(arch_pdf, "Figure S13. BKMR overall mixture stratified by sex.pdf"),
    "Figure S15. BKMR overall mixture stratified by race ethnicity.pdf" =
      file.path(arch_pdf, "Figure S16. BKMR overall mixture stratified by race ethnicity.pdf"),
    NA_character_
  )
  got <- pick_largest(c(src, alt))
  if (!is.na(got) && safe_copy(got, file.path(fig_dir, nm))) {
    copied <- c(copied, nm)
  } else {
    missing <- c(missing, nm)
    message("MISSING FIG ", nm, " (Feiler slot; stratified overall not recovered)")
  }
}

# 3) Tables
map_tab <- list(
  `Table 1. Baseline characteristics of participants by Hashimoto.xlsx` = c(
    file.path(arch_tab, "Table 1. Baseline characteristics of participants by Hashimoto.xlsx")
  ),
  `Table S1. Distribution of environmental toxicants.xlsx` = c(
    file.path(arch_tab, "Table S1. Distribution of Environmental Toxicants.xlsx")
  ),
  `Table S2. Individual toxicant associations with Hashimoto.xlsx` = c(
    file.path(arch_tab, "Table S2. Individual toxicant associations with Hashimoto.xlsx")
  ),
  `Table S3. Correlation among environmental toxicants.xlsx` = c(
    file.path(arch_tab, "Table S3. Correlation among Environmental Toxicants.xlsx"),
    find_one(shared, "Correlation.*\\.xlsx$")
  ),
  `Table S4. Parent-compound sum associations with Hashimoto.xlsx` = c(
    file.path(arch_tab, "Table S4. Parent-compound sum associations with Hashimoto.xlsx")
  ),
  `Table S5. qgcomp mixture associations with Hashimoto.xlsx` = c(
    file.path(arch_tab, "Table S5. qgcomp mixture associations with Hashimoto.xlsx")
  ),
  `Table S6. BKMR posterior inclusion probabilities.xlsx` = c(
    file.path(shared, "step17_bkmr_analysis/Tables/Table BKMR PIP.xlsx"),
    file.path(shared, "step16_bkmr_analysis/Tables/Table BKMR PIP.xlsx"),
    file.path(arch_tab, "Table S6. BKMR posterior inclusion probabilities.xlsx")
  ),
  `Table S7. BKMR convergence diagnostics.xlsx` = c(
    file.path(arch_tab, "Table S7. BKMR convergence diagnostics.xlsx")
  )
)

# rebuild Table S3 from checkpoint if missing
if (!any(file.exists(unlist(map_tab[["Table S3. Correlation among environmental toxicants.xlsx"]])))) {
  ck <- file.path(study, "checkpoints/_shared/main/voc_correlation.rds")
  if (file.exists(ck)) {
    obj <- readRDS(ck)
    ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
    cm <- ctx$results$voc_cor_matrix %||% ctx$results$correlation_matrix
    if (!is.null(cm)) {
      out_s3 <- file.path(tab_dir, "Table S3. Correlation among environmental toxicants.xlsx")
      openxlsx::write.xlsx(as.data.frame(cm), out_s3)
      message("REBUILT Table S3")
      map_tab[["Table S3. Correlation among environmental toxicants.xlsx"]] <- out_s3
    }
  }
}

for (nm in names(map_tab)) {
  src <- pick_largest(unlist(map_tab[[nm]]))
  dest <- file.path(tab_dir, nm)
  if (identical(normalizePath(src, mustWork = FALSE), normalizePath(dest, mustWork = FALSE))) {
    copied <- c(copied, nm)
    next
  }
  if (is.na(src) || !safe_copy(src, dest)) {
    missing <- c(missing, nm)
    message("MISSING TAB ", nm)
  } else {
    copied <- c(copied, nm)
    message("OK TAB ", nm)
  }
}

# keep internal csv for audit but outside whitelist note
internal_csv <- file.path(archive, "Tables", "_internal_Fig1_log2_OR_per_doubling.csv")
if (file.exists(internal_csv)) {
  dir.create(file.path(tab_dir, "_internal"), recursive = TRUE, showWarnings = FALSE)
  file.copy(internal_csv, file.path(tab_dir, "_internal", basename(internal_csv)), overwrite = TRUE)
}

# 4) image_information（仅白名单；客户面禁止写 Feiler / 参考 Feiler）
role_md <- list(
  "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto" =
    "单毒物 log2 倍增加权 logistic OR；Overall | Sex | Ethnicity。",
  "Figure 2. qgcomp mixture and Hashimoto" =
    "Quantile g-computation 混合物 MSM，单面板。",
  "Figure 3. BKMR overall mixture and Hashimoto" =
    "BKMR 总体混合物效应。",
  "Figure S1. Participant flowchart" = "纳排流程图。",
  "Figure S2. Correlation among environmental toxicants" = "入模毒物相关热图。",
  "Figure S3. DAG of toxicants, Hashimoto, and covariates" = "DAG。",
  "Figure S4. Parent-sum arsenics speciated and Hashimoto" = "砷类加和。",
  "Figure S5. Parent-sum metals and Hashimoto" = "金属加和。",
  "Figure S6. Parent-sum polycyclic aromatic hydrocarbons and Hashimoto" = "PAH 加和。",
  "Figure S7. Parent-sum volatile organic compound metabolites and Hashimoto" = "VOC 代谢物加和。",
  "Figure S9. qgcomp mixture stratified by sex" = "qgcomp 按性别分层。",
  "Figure S10. qgcomp mixture stratified by race ethnicity" = "qgcomp 按种族分层。",
  "Figure S11. BKMR single-predictor and dose-response (overall)" =
    "BKMR 单暴露风险 + 剂量反应（总体）。",
  "Figure S12. BKMR overall mixture stratified by sex" = "BKMR overall 按性别。",
  "Figure S13. BKMR single-predictor and dose-response stratified by sex" =
    "BKMR 单暴露/剂量反应按性别。",
  "Figure S15. BKMR overall mixture stratified by race ethnicity" = "BKMR overall 按种族。",
  "Figure S16. BKMR single-predictor and dose-response stratified by race ethnicity" =
    "BKMR 单暴露/剂量反应按种族。"
)

for (pdf in list.files(fig_dir, pattern = "\\.pdf$", full.names = TRUE)) {
  stem <- sub("\\.pdf$", "", basename(pdf))
  face <- role_md[[stem]] %||% paste0("交付图：", stem)
  writeLines(
    c(
      paste0("# ", stem),
      "",
      "## 图面说明",
      face,
      "",
      "## 分析上下文",
      "- 暴露 / 结局：环境毒物（尿肌酐校正）→ Hashimoto",
      "- 样本：TEST_ONLY 对照子样（非发表）",
      "- Grouping：见各图题",
      "- 数据库：NHANES 2011–2012；权重 new_Weight=WTSA2YR/C"
    ),
    file.path(md_dir, paste0(stem, ".md"))
  )
}

# 5) 根目录散落 Figure*.pdf 清理
for (f in list.files(file.path(rs, "Figures"), pattern = "^Figure.*\\.pdf$", full.names = TRUE)) {
  file.rename(f, file.path(archive, "Figures_root_flat", basename(f)))
}

# 6) manifest
have_fig <- basename(list.files(fig_dir, pattern = "\\.pdf$"))
have_tab <- basename(list.files(tab_dir, pattern = "\\.xlsx$"))
manifest <- rbind(
  data.frame(item = feiler_figs, type = "Figure",
             present = feiler_figs %in% have_fig, stringsAsFactors = FALSE),
  data.frame(item = feiler_tabs, type = "Table",
             present = feiler_tabs %in% have_tab, stringsAsFactors = FALSE)
)
# 标注故意省略（内部 README；不进客户交付根）
omit <- c(
  "Figure S8 (5th parent-sum class): only 4 parent-sum families available",
  "Figure S14 / S17: second-antibody slots merged into S13 / S16 for single outcome"
)
dir.create(file.path(archive, "curate_meta"), recursive = TRUE, showWarnings = FALSE)
utils::write.csv(manifest, file.path(archive, "curate_meta", "delivery_manifest.csv"), row.names = FALSE)
writeLines(
  c(
    "Hashimoto environment delivery (curated)",
    paste0("time: ", stamp),
    paste0("archive: ", archive),
    "",
    "Intentional omissions:",
    paste0("- ", omit),
    "",
    paste0("Present: ", sum(manifest$present), "/", nrow(manifest)),
    "",
    "Missing:",
    if (any(!manifest$present)) paste0("- ", manifest$item[!manifest$present]) else "- (none)"
  ),
  file.path(archive, "curate_meta", "delivery_README.txt")
)
# 若历史把 Feiler* 写进交付根，挪走
for (legacy in list.files(rs, pattern = "(?i)^Feiler", full.names = TRUE)) {
  file.rename(legacy, file.path(archive, "curate_meta", basename(legacy)))
}

# scrub underscores / times on tables
if (exists("pub_delivery_scrub_display", mode = "function")) {
  tryCatch(pub_delivery_scrub_display(rs), error = function(e) message("scrub: ", e$message))
}
tryCatch(
  pub_figure_ensure_formats(file.path(rs, "Figures"), config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE))),
  error = function(e) message("ensure_formats: ", e$message)
)

message("DONE curated → ", rs)
message("present ", sum(manifest$present), "/", nrow(manifest))
print(manifest[!manifest$present, , drop = FALSE])
