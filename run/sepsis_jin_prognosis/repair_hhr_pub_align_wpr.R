#!/usr/bin/env Rscript
# HHR 发表对齐 WPR 表号 + Jin 图号；重拼双库 Nomogram/SHAP；同步 summary_results
suppressPackageStartupMessages({
  args <- commandArgs(trailingOnly = TRUE)
})
`%||%` <- function(a, b) if (is.null(a)) b else a

.root <- "/mnt/g/02block_result/36_sepsis/prediction_41194138"
.ix <- "HHR"
.index <- file.path(.root, "by_index", "\u3010success\u3011HHR")
.engine <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
.stopif <- function(ok, msg) if (!isTRUE(ok)) stop(msg, call. = FALSE)

.cp <- function(src, dst) {
  .stopif(file.exists(src), paste("missing:", src))
  dir.create(dirname(dst), recursive = TRUE, showWarnings = FALSE)
  ok <- file.copy(src, dst, overwrite = TRUE)
  .stopif(isTRUE(ok), paste("copy fail:", src, "->", dst))
  invisible(dst)
}

.safe_unlink <- function(paths) {
  for (p in paths) if (file.exists(p)) unlink(p)
  invisible(NULL)
}

.message <- function(...) cat(paste0(...), "\n", sep = "")

# ── 1) 各库 Tables 按 WPR 编号重排 ───────────────────────────────────────────
.wpr_table_plan <- function(db) {
  db <- as.character(db)[1L]
  root_db <- file.path(.index, db)
  tab <- file.path(root_db, "Tables")
  list(
    list(
      src = file.path(root_db, "step11_multivariate_prognosis/Tables",
                      sprintf("Table S5-%s. Multivariable Regression Analysis.xlsx", db)),
      dst = file.path(tab, sprintf("Table S5-%s. Multivariable Regression Analysis.xlsx", db))
    ),
    list(
      src = file.path(root_db, "step13_multicollinearity_final/Tables",
                      sprintf("Table S6-%s. Multicollinearity Analysis VIF final.xlsx", db)),
      dst = file.path(tab, sprintf("Table S6-%s. Multicollinearity Analysis VIF final.xlsx", db))
    ),
    list(
      src = file.path(tab, sprintf("Table S5-%s. Final multivariable model harmonized.xlsx", db)),
      dst = file.path(tab, sprintf("Table S7-%s. Final multivariable model harmonized.xlsx", db)),
      move = TRUE
    ),
    list(
      src = file.path(tab, sprintf("Table S6-%s. Associations of HHR with laboratory indicators.xlsx", db)),
      dst = file.path(tab, sprintf("Table S8-%s. Associations of HHR with laboratory indicators.xlsx", db)),
      move = TRUE
    ),
    list(
      src = file.path(tab, sprintf("Table S7-%s. Mediation analysis of HHR.xlsx", db)),
      dst = file.path(tab, sprintf("Table S9-%s. Mediation analysis of HHR.xlsx", db)),
      move = TRUE
    ),
    list(
      src = file.path(tab, sprintf("Table S8-%s. Baseline characteristics by HHR quartile.xlsx", db)),
      dst = file.path(tab, sprintf("Table S10-%s. Baseline characteristics by HHR quartile.xlsx", db)),
      move = TRUE
    ),
    list(
      src = file.path(tab, sprintf("Table S9-%s. Segmented Cox of HHR and Sepsis.xlsx", db)),
      dst = file.path(tab, sprintf("Table S11-%s. Segmented Cox of HHR and Sepsis.xlsx", db)),
      move = TRUE
    ),
    list(
      src = file.path(tab, sprintf("Table S10-%s. Sensitivity Analysis Cox Interaction.xlsx", db)),
      dst = file.path(tab, sprintf("Table S12-%s. Sensitivity Analysis Cox Interaction.xlsx", db)),
      move = TRUE
    )
  )
}

for (db in c("MIMIC", "eICU")) {
  .message("== Tables ", db, " ==")
  plan <- .wpr_table_plan(db)
  ## 先处理 move：从高号到低号，避免覆盖；用临时名
  moves <- Filter(function(x) isTRUE(x$move), plan)
  copies <- Filter(function(x) !isTRUE(x$move), plan)
  tmp_map <- list()
  for (i in seq_along(moves)) {
    m <- moves[[i]]
    if (!file.exists(m$src)) {
      .message("skip missing move src: ", basename(m$src))
      next
    }
    tmp <- paste0(m$src, ".__tmp_renumber")
    file.rename(m$src, tmp)
    tmp_map[[length(tmp_map) + 1L]] <- list(tmp = tmp, dst = m$dst)
  }
  for (m in tmp_map) {
    .safe_unlink(m$dst)
    file.rename(m$tmp, m$dst)
    .message("moved -> ", basename(m$dst))
  }
  for (c1 in copies) {
    if (!file.exists(c1$src)) {
      .message("WARN missing copy src: ", c1$src)
      next
    }
    .cp(c1$src, c1$dst)
    .message("copied -> ", basename(c1$dst))
  }
}

# 清理错号残留（旧 S5 Final / S6 Assoc 等若仍在）
for (db in c("MIMIC", "eICU")) {
  tab <- file.path(.index, db, "Tables")
  stale <- c(
    sprintf("Table S5-%s. Final multivariable model harmonized.xlsx", db),
    sprintf("Table S6-%s. Associations of HHR with laboratory indicators.xlsx", db),
    sprintf("Table S6-%s. Baseline characteristics by HHR quartile.xlsx", db),
    sprintf("Table S7-%s. Segmented Cox of HHR and Sepsis.xlsx", db),
    sprintf("Table S7-%s. Mediation analysis of HHR.xlsx", db),
    sprintf("Table S8-%s. Baseline characteristics by HHR quartile.xlsx", db),
    sprintf("Table S9-%s. Segmented Cox of HHR and Sepsis.xlsx", db),
    sprintf("Table S10-%s. Sensitivity Analysis Cox Interaction.xlsx", db)
  )
  ## 仅删「目标号已存在」时的旧路径；上面 move 已改名，这些应已不在
  for (s in stale) {
    p <- file.path(tab, s)
    if (file.exists(p)) {
      .message("remove stale ", basename(p))
      unlink(p)
    }
  }
}

# ── 2) 重拼各库 Nomogram / SHAP，再双库拼图 ─────────────────────────────────
.py <- function(...) {
  args <- unlist(list(...), use.names = FALSE)
  ## 路径含空格/【】时必须整参 quoting，禁止 system2 拆词
  cmd <- paste(c("python3", shQuote(args, type = "cmd")), collapse = " ")
  st <- system(cmd, intern = TRUE)
  status <- attr(st, "status")
  if (!is.null(status) && !identical(as.integer(status), 0L)) {
    stop(paste(st, collapse = "\n"), call. = FALSE)
  }
  invisible(st)
}

.compose_db_nomogram <- function(db) {
  step <- file.path(.index, db, "step25_logistic_nomogram/step_logistic_nomogram")
  pa <- file.path(step, "nomogram_panel_A_hosp.pdf")
  pb <- file.path(step, "nomogram_panel_B_d30.pdf")
  pc <- file.path(step, "nomogram_panel_C_d365.pdf")
  out_step <- file.path(.index, db, "step25_logistic_nomogram/Figures",
                        "Figure. Nomogram for in-hospital, 30-day and 365-day mortality.pdf")
  out_fig <- file.path(.index, db, "Figures",
                       "Figure 2. Nomogram for in-hospital, 30-day and 365-day mortality.pdf")
  ## 单库也用三面板横排（compose 工具要求双库；这里用同库复制作占位不合适）
  ## 直接把已有 step 合并图拷到 Figures（真实列线图），双库拼图在下一步
  src_combo <- out_step
  if (!file.exists(src_combo) || file.info(src_combo)$size < 1000) {
    stop("missing nomogram combo for ", db)
  }
  .cp(src_combo, out_fig)
  .message("restored single-db nomogram: ", db)
}

.compose_db_shap <- function(db) {
  step <- file.path(.index, db, "step26_shap_glm/step_shap_glm")
  bees <- file.path(step, paste0("shap_panel_", c("A_hosp", "B_d30", "C_d365"), "_beeswarm.pdf"))
  deps <- file.path(step, paste0("shap_panel_", c("A_hosp", "B_d30", "C_d365"), "_dependence.pdf"))
  .stopif(all(file.exists(bees)) && all(file.exists(deps)), paste("SHAP panels missing:", db))
  out <- file.path(.index, db, "Figures",
                   "Figure 3. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf")
  script <- file.path(.engine, "R/compose_jin_shap_fig3.py")
  args <- c(
    script,
    "--bee-a", bees[[1]], "--bee-b", bees[[2]], "--bee-c", bees[[3]],
    "--dep-a", deps[[1]], "--dep-b", deps[[2]], "--dep-c", deps[[3]],
    "--exposure", "HHR", "--color", "SOFA",
    "--db-label", db,
    "--out", out
  )
  .py(args)
  .cp(out, file.path(.index, db, "step26_shap_glm/Figures",
                     "Figure. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf"))
  .message("rebuilt SHAP Fig3: ", db)
}

for (db in c("MIMIC", "eICU")) {
  .compose_db_nomogram(db)
  .compose_db_shap(db)
}

# 双库 Nomogram 2×3
.nomo_py <- file.path(.engine, "R/dual_db_compose_nomogram_horizons.py")
.panels <- function(db) {
  step <- file.path(.index, db, "step25_logistic_nomogram/step_logistic_nomogram")
  c(
    file.path(step, "nomogram_panel_A_hosp.pdf"),
    file.path(step, "nomogram_panel_B_d30.pdf"),
    file.path(step, "nomogram_panel_C_d365.pdf")
  )
}
.out_nomo <- file.path(.index, "Figures",
                       "Figure 2. Nomogram for in-hospital, 30-day and 365-day mortality.pdf")
dir.create(dirname(.out_nomo), recursive = TRUE, showWarnings = FALSE)
.pm <- .panels("MIMIC")
.pe <- .panels("eICU")
.py(c(
  .nomo_py, "--layout", "grid", "--max-edge-in", "16",
  "--primary-a", .pm[[1]], "--primary-b", .pm[[2]], "--primary-c", .pm[[3]],
  "--secondary-a", .pe[[1]], "--secondary-b", .pe[[2]], "--secondary-c", .pe[[3]],
  "--primary-label", "MIMIC", "--secondary-label", "eICU",
  "--out", .out_nomo
))
.message("dual Nomogram -> ", .out_nomo)
.stopif(file.exists(.out_nomo) && file.info(.out_nomo)$size > 5000, "dual nomogram failed")

# 双库 SHAP：上下竖拼 MIMIC / eICU 的 Fig3（与 compose_jin_shap_fig3_dual_onepage 一致）
.shap_m <- file.path(.index, "MIMIC/Figures/Figure 3. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf")
.shap_e <- file.path(.index, "eICU/Figures/Figure 3. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf")
.out_shap <- file.path(.index, "Figures",
                       "Figure 3. SHAP summary and dependence in-hospital 30-day 365-day mortality.pdf")
.shap_dual_py <- file.path(.engine, "R/compose_jin_shap_fig3_dual_onepage.py")
.stopif(file.exists(.shap_dual_py), "missing compose_jin_shap_fig3_dual_onepage.py")
.py(c(
  .shap_dual_py,
  "--mimic", .shap_m,
  "--eicu", .shap_e,
  "--out", .out_shap,
  "--max-edge-in", "16"
))
.message("dual SHAP (stack) -> ", .out_shap)
.stopif(file.exists(.out_shap) && file.info(.out_shap)$size > 5000, "dual SHAP stack failed")

# ── 3) 汇总 Tables：镜像两库 + Multi-horizon ────────────────────────────────
.agg_tab <- file.path(.index, "Tables")
dir.create(.agg_tab, recursive = TRUE, showWarnings = FALSE)
.want_tabs <- c(
  "Table 1-%s. Baseline characteristics of Sepsis.xlsx",
  "Table 2-%s. The Association Between HHR and Sepsis.xlsx",
  "Table S1-%s. Baseline characteristics before and after imputation.xlsx",
  "Table S2-%s. Normality test results for continuous variables.xlsx",
  "Table S3-%s. Univariate Regression Analysis.xlsx",
  "Table S4-%s. Multicollinearity Analysis VIF screen.xlsx",
  "Table S5-%s. Multivariable Regression Analysis.xlsx",
  "Table S6-%s. Multicollinearity Analysis VIF final.xlsx",
  "Table S7-%s. Final multivariable model harmonized.xlsx",
  "Table S8-%s. Associations of HHR with laboratory indicators.xlsx",
  "Table S9-%s. Mediation analysis of HHR.xlsx",
  "Table S10-%s. Baseline characteristics by HHR quartile.xlsx",
  "Table S11-%s. Segmented Cox of HHR and Sepsis.xlsx",
  "Table S12-%s. Sensitivity Analysis Cox Interaction.xlsx"
)
for (db in c("MIMIC", "eICU")) {
  for (pat in .want_tabs) {
    bn <- sprintf(pat, db)
    src <- file.path(.index, db, "Tables", bn)
    if (!file.exists(src)) {
      .message("WARN missing for aggregate: ", bn)
      next
    }
    .cp(src, file.path(.agg_tab, bn))
  }
}
.mh <- "Table. Multi-horizon Cox Index SOFA Q.xlsx"
if (file.exists(file.path(.index, "MIMIC/Tables", .mh))) {
  .cp(file.path(.index, "MIMIC/Tables", .mh), file.path(.agg_tab, .mh))
}

# 清掉汇总里错号/重复
.stale_agg <- list.files(.agg_tab, pattern = "\\.xlsx$", full.names = TRUE)
.keep <- basename(unlist(lapply(c("MIMIC", "eICU"), function(db) sprintf(.want_tabs, db))))
.keep <- c(.keep, .mh, "Flowchart_attrition_HHR_dual.csv")
for (f in .stale_agg) {
  if (!(basename(f) %in% .keep)) {
    .message("prune aggregate table: ", basename(f))
    unlink(f)
  }
}

# ── 4) 汇总 Figures：保留已有双栏拼图，覆盖 Fig2/3 ───────────────────────────
.agg_fig <- file.path(.index, "Figures")
.agg_pdf <- file.path(.agg_fig, "pdf")
dir.create(.agg_pdf, recursive = TRUE, showWarnings = FALSE)
.cp(.out_nomo, file.path(.agg_pdf, basename(.out_nomo)))
.cp(.out_shap, file.path(.agg_pdf, basename(.out_shap)))
.cp(.out_nomo, file.path(.agg_fig, basename(.out_nomo)))
.cp(.out_shap, file.path(.agg_fig, basename(.out_shap)))

# 其余 Jin 图：优先已有拼图；缺则从分库/step 回补并竖/横拼
.pair_py <- file.path(.engine, "R/dual_db_compose_pair_vector.py")
.ensure_dual <- function(out_bn, mimic_cands, eicu_cands, layout = "side") {
  out <- file.path(.agg_pdf, out_bn)
  if (file.exists(out) && file.info(out)$size > 3000) {
    .cp(out, file.path(.agg_fig, out_bn))
    return(invisible(TRUE))
  }
  find1 <- function(cands) {
    for (p in cands) if (file.exists(p) && file.info(p)$size > 1000) return(p)
    NA_character_
  }
  pm <- find1(mimic_cands)
  pe <- find1(eicu_cands)
  if (is.na(pm) || is.na(pe)) {
    .message("WARN cannot dual-compose: ", out_bn)
    return(invisible(FALSE))
  }
  if (file.exists(.pair_py)) {
    .py(c(.pair_py, "--a", pm, "--b", pe, "--out", out,
          "--layout", layout, "--label-a", "MIMIC", "--label-b", "eICU"))
  } else {
    ## 退化：先放 MIMIC
    .cp(pm, out)
  }
  .cp(out, file.path(.agg_fig, out_bn))
  .message("restored dual: ", out_bn)
  invisible(TRUE)
}

.ensure_dual(
  "Figure 1. RCS of HHR by SOFA and mortality horizon in Sepsis.pdf",
  c(
    file.path(.index, "MIMIC/Figures/Figure 1-MIMIC. RCS of HHR by SOFA and mortality horizon in Sepsis.pdf"),
    file.path(.index, "MIMIC/Figures/pdf/Figure 2-MIMIC. RCS of HHR by SOFA and mortality horizon in Sepsis.pdf")
  ),
  c(
    file.path(.index, "eICU/Figures/Figure 1-eICU. RCS of HHR by SOFA and mortality horizon in Sepsis.pdf"),
    file.path(.index, "eICU/Figures/pdf/Figure 2-eICU. RCS of HHR by SOFA and mortality horizon in Sepsis.pdf")
  ),
  layout = "stack"
)
.ensure_dual(
  "Figure S1. Inclusion exclusion flowchart.pdf",
  c(
    file.path(.index, "MIMIC/Figures/Figure S1-MIMIC. Inclusion exclusion flowchart.pdf"),
    file.path(.index, "MIMIC/Figures/Figure 1. Flowchart.pdf"),
    file.path(.index, "MIMIC/Figures/pdf/Figure 1. Flowchart.pdf")
  ),
  c(
    file.path(.index, "eICU/Figures/Figure S1-eICU. Inclusion exclusion flowchart.pdf"),
    file.path(.index, "eICU/Figures/Figure 1. Flowchart.pdf"),
    file.path(.index, "eICU/Figures/pdf/Figure 1. Flowchart.pdf")
  ),
  layout = "side"
)
.ensure_dual(
  "Figure S2. Kaplan-Meier curves of HHR Index SOFA Q and 28-day mortality in Sepsis.pdf",
  c(
    file.path(.index, "MIMIC/Figures/Figure S2-MIMIC. Kaplan-Meier curves of HHR Index SOFA Q and 28-day mortality in Sepsis.pdf"),
    file.path(.index, "MIMIC/step19_km_strata/Figures/Figure 3-MIMIC. Kaplan-Meier curves of HHR Index SOFA Q and 28-day mortality in Sepsis.pdf")
  ),
  c(
    file.path(.index, "eICU/Figures/Figure S2-eICU. Kaplan-Meier curves of HHR Index SOFA Q and 28-day mortality in Sepsis.pdf"),
    file.path(.index, "eICU/step19_km_strata/Figures/Figure 3-eICU. Kaplan-Meier curves of HHR Index SOFA Q and 28-day mortality in Sepsis.pdf")
  ),
  layout = "side"
)
.ensure_dual(
  "Figure S3. Calibration bootstrap in-hospital mortality.pdf",
  c(
    file.path(.index, "MIMIC/Figures/Figure S3. Calibration bootstrap in-hospital mortality.pdf"),
    file.path(.index, "MIMIC/step25_logistic_nomogram/Figures/Figure. Calibration bootstrap in-hospital mortality.pdf")
  ),
  c(
    file.path(.index, "eICU/Figures/Figure S3. Calibration bootstrap in-hospital mortality.pdf"),
    file.path(.index, "eICU/step25_logistic_nomogram/Figures/Figure. Calibration bootstrap in-hospital mortality.pdf")
  ),
  layout = "side"
)
.ensure_dual(
  "Figure S4. Subgroup Forest analyses of HHR.pdf",
  c(
    file.path(.index, "MIMIC/Figures/Figure S4-MIMIC. Subgroup Forest analyses of HHR.pdf"),
    file.path(.index, "MIMIC/Figures/pdf/Figure 5-MIMIC. Subgroup Forest analyses of HHR.pdf")
  ),
  c(
    file.path(.index, "eICU/Figures/Figure S4-eICU. Subgroup Forest analyses of HHR.pdf"),
    file.path(.index, "eICU/Figures/pdf/Figure 5-eICU. Subgroup Forest analyses of HHR.pdf")
  ),
  layout = "side"
)

# Fig4：Jin 版式 PH 中介（A+B/C/D bootstrap）；已生成则覆盖旧路径图
.fig4_jin <- file.path(.agg_fig, "Figure 4. Mediation analysis of HHR via PH.pdf")
.fig4_deliv <- "Figure 4. Mediation path diagram of HHR and In-hospital all-cause mortality.pdf"
if (file.exists(.fig4_jin) && file.info(.fig4_jin)$size > 5000) {
  .cp(.fig4_jin, file.path(.agg_pdf, .fig4_deliv))
  .cp(.fig4_jin, file.path(.agg_fig, .fig4_deliv))
  .cp(.fig4_jin, file.path(.agg_pdf, basename(.fig4_jin)))
  .message("Fig4 Jin PH mediation synced")
} else {
  .message("WARN missing Jin Fig4 PH; keep any existing path diagram")
}

.other_figs <- c(
  "Figure 1. RCS of HHR by SOFA and mortality horizon in Sepsis.pdf",
  .fig4_deliv,
  "Figure 4. Mediation analysis of HHR via PH.pdf",
  "Figure S1. Inclusion exclusion flowchart.pdf",
  "Figure S2. Kaplan-Meier curves of HHR Index SOFA Q and 28-day mortality in Sepsis.pdf",
  "Figure S3. Calibration bootstrap in-hospital mortality.pdf",
  "Figure S4. Subgroup Forest analyses of HHR.pdf"
)
for (bn in .other_figs) {
  src <- file.path(.agg_pdf, bn)
  if (!file.exists(src)) src <- file.path(.agg_fig, bn)
  if (file.exists(src)) {
    .cp(src, file.path(.agg_pdf, bn))
  } else {
    .message("WARN missing figure: ", bn)
  }
}
# 清掉错误主文名（Flowchart 不得占 Figure 1）
.bad_fig1 <- file.path(.agg_pdf, "Figure 1. Flowchart.pdf")
if (file.exists(.bad_fig1)) {
  .message("remove misplaced ", basename(.bad_fig1))
  unlink(.bad_fig1)
  unlink(file.path(.agg_fig, "Figure 1. Flowchart.pdf"))
}
.bad_fig5 <- file.path(.agg_pdf, "Figure 5. Subgroup Forest analyses of HHR.pdf")
if (file.exists(.bad_fig5) && file.exists(file.path(.agg_pdf, "Figure S4. Subgroup Forest analyses of HHR.pdf"))) {
  unlink(.bad_fig5)
  unlink(file.path(.agg_fig, "Figure 5. Subgroup Forest analyses of HHR.pdf"))
}

# export_pub_figures / image_information
source(file.path(.engine, "R/pub_figure_export.R"), local = TRUE)
if (exists("pub_figure_ensure_formats", mode = "function")) {
  pub_figure_ensure_formats(.agg_fig, config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE)))
}

# ── 5) sync summary_results ─────────────────────────────────────────────────
.sum <- file.path(.index, "summary_results")
dir.create(file.path(.sum, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(.sum, "Figures/pdf"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(.sum, "Figures/image_information"), recursive = TRUE, showWarnings = FALSE)

# wipe stale summary tables then copy
unlink(list.files(file.path(.sum, "Tables"), full.names = TRUE))
file.copy(list.files(.agg_tab, full.names = TRUE), file.path(.sum, "Tables"), overwrite = TRUE)
unlink(list.files(file.path(.sum, "Figures/pdf"), full.names = TRUE))
file.copy(list.files(.agg_pdf, full.names = TRUE), file.path(.sum, "Figures/pdf"), overwrite = TRUE)
.md_src <- file.path(.agg_fig, "image_information")
if (dir.exists(.md_src)) {
  unlink(list.files(file.path(.sum, "Figures/image_information"), full.names = TRUE))
  file.copy(list.files(.md_src, full.names = TRUE), file.path(.sum, "Figures/image_information"), overwrite = TRUE)
}

# A1 sync if available
if (file.exists(file.path(.engine, "R/pub_xlsx_surgical.R"))) {
  source(file.path(.engine, "R/pub_xlsx_surgical.R"), local = TRUE)
  if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    tryCatch(
      pub_sync_xlsx_a1_titles_to_filenames(file.path(.sum, "Tables")),
      error = function(e) message("A1 sync: ", e$message)
    )
  }
}

.message("DONE HHR pub repair")
.message("Tables: ", length(list.files(file.path(.sum, "Tables"), pattern = "\\.xlsx$")))
.message("Figures: ", paste(list.files(file.path(.sum, "Figures/pdf")), collapse = " | "))
