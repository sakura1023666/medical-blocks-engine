###############################################################################
# table3_class_subgroup_forests — Table3 Class 亚组 + Fig S2/S3 连续亚组森林
# register_block: "table3_class_subgroup_forests"
#
# 方法唯一实现（禁止本文件再写私有 n<30 隐层 / Never←Current）：
#   - Table3 wide：ckm_stroke_build_table3_subgroup()
#   - Fig S2 HR / Fig S3 OR：ckm_stroke_forest_free_stats()
#       · Smoke = Never/Current（current smoking；禁 Current→Ever）
#       · Drink = Never/Ever
#       · 全水平展示；不可估标 NE；层内剔常数协变量
#       · 图内标题 = 文件名图题；脚注完整句
#   - glyphs：kg/m²、≥、en-dash、95% CI
#
# 定稿拼装仍可经 run/cum_egdr_kmeans_ckm/rebuild_publication*.R
# 默认连续亚组 per 1 unit（scale=unit）；禁无据写 1-SD
###############################################################################

block_table3_class_subgroup_forests <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "Blocks/76_cum_egdr_kmeans_ckm_full/00common_ckm_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)

  bl <- ctx$config$cum_egdr_kmeans %||% list()
  idx <- as.character(ctx$config$incidence$index_var %||% "eGDR")[1L]
  ix_lab <- if (exists("pipeline_display_label", mode = "function")) {
    pipeline_display_label(idx)
  } else {
    gsub("_", " ", idx, fixed = TRUE)
  }
  data <- ctx$data$imputed %||% ctx$data$cleaned
  outcome <- ctx$config$data$outcome_column %||% "Stroke"
  if (is.null(data) || !outcome %in% names(data)) return(ctx)

  out_root <- ctx$config$project$output_dir %||% "Output"
  tab_dir <- file.path(out_root, "by_index", idx, "Tables")
  fig_dir <- file.path(out_root, "by_index", idx, "Figures")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  data <- ckm_stroke_add_futime(data)
  models <- ctx$results$ckm_model_sets %||%
    ckm_stroke_model_sets(bl, data, index_name = idx, outcome = outcome)
  cov3 <- as.character(models$Model3 %||% character(0))
  cmap <- ctx$results$ckm_class_map %||% ckm_stroke_class_map_paper()
  if (exists("ckm_stroke_attach_class_paper", mode = "function") &&
      "eGDR_Class" %in% names(data)) {
    data <- ckm_stroke_attach_class_paper(data, "eGDR_Class", cmap)
  }

  .ud <- if (exists("ckm_stroke_cont_unit_delta", mode = "function")) {
    ckm_stroke_cont_unit_delta(ix_lab)
  } else {
    1
  }
  cont_col <- if ("cum_eGDR" %in% names(data)) {
    "cum_eGDR"
  } else if (paste0("cum_", idx) %in% names(data)) {
    paste0("cum_", idx)
  } else {
    idx
  }
  # forest helper 约定列名 cum_eGDR；本指标累计列别名挂上
  if (!identical(cont_col, "cum_eGDR") && cont_col %in% names(data) &&
      !"cum_eGDR" %in% names(data)) {
    data$cum_eGDR <- data[[cont_col]]
  }

  sg_defs <- list(
    list(label = "Age, years", var = "Age_Group"),
    list(label = "Gender", var = "Gender"),
    list(label = "BMI, kg/m\u00b2", var = "BMI_Group"),
    list(label = "Current smoking", var = "Smoke_ne"),
    list(label = "Drink", var = "Drink_ne"),
    list(label = "Dyslipidemia", var = "Dyslipidemia"),
    list(label = "Diabetes", var = "Diabetes"),
    list(label = "Hypertension", var = "Hypertension")
  )
  if ("CKM_stage" %in% names(data) || "CKM_group" %in% names(data)) {
    sg_defs <- c(sg_defs, list(list(label = "CKM", var = "CKM_group")))
  }

  # ---- Table 3：Class logistic 亚组（发表 helper）----
  if ("eGDR_Class" %in% names(data) &&
      exists("ckm_stroke_build_table3_subgroup", mode = "function")) {
    t3b <- tryCatch(
      ckm_stroke_build_table3_subgroup(
        data, models, outcome = outcome, class_col = "eGDR_Class",
        cmap = cmap, sg_defs = sg_defs
      ),
      error = function(e) {
        cli::cli_alert_warning("Table3 helper: {e$message}")
        NULL
      }
    )
    if (!is.null(t3b) && is.data.frame(t3b$df) && nrow(t3b$df)) {
      t3_xlsx <- file.path(
        tab_dir, sprintf("Table 3. Subgroup analysis of %s change patterns.xlsx", ix_lab)
      )
      if (exists("export_sci_table", mode = "function")) {
        tryCatch(
          export_sci_table(
            t3b$df, t3_xlsx,
            title = sprintf(
              "Table 3. Subgroup analysis of %s change patterns and %s",
              ix_lab, outcome
            ),
            table_footnotes = c(
              paste0(
                "Adjusted for locked Model 3 covariates (",
                paste(cov3, collapse = ", "),
                ") except the stratification variable."
              ),
              "Table 3 interaction P is for k-means class contrasts. Figure S2/S3 interaction P is for continuous cumulative exposure and must not be read as the same test.",
              "Smoke levels are Never/Current (current smoking status), matching source coding.",
              "Levels with no estimable class contrast are omitted."
            ),
            excel_level_row_idx = t3b$excel_level_row_idx,
            excel_use_prepared = FALSE
          ),
          error = function(e) {
            utils::write.csv(
              t3b$df,
              file.path(tab_dir, "Table 3. Subgroup Class logistic.csv"),
              row.names = FALSE
            )
            cli::cli_alert_warning("Table3 xlsx fallback CSV: {e$message}")
          }
        )
      } else {
        utils::write.csv(
          t3b$df,
          file.path(tab_dir, "Table 3. Subgroup Class logistic.csv"),
          row.names = FALSE
        )
      }
    }
  }

  # ---- Fig S2 / S3：连续累计暴露亚组（发表 helper）----
  if ("cum_eGDR" %in% names(data) &&
      exists("ckm_stroke_forest_free_stats", mode = "function")) {
    model3_forest <- intersect(cov3, names(data))
    if (grepl("BMI|WHtR|WWI|AIP_BMI|BRI|ABSI", idx, ignore.case = TRUE)) {
      model3_forest <- setdiff(model3_forest, "BMI")
    }
    s2_pdf <- file.path(fig_dir, sprintf("Figure S2. Cumulative %s subgroup HR.pdf", ix_lab))
    s3_pdf <- file.path(fig_dir, sprintf("Figure S3. Cumulative %s subgroup OR.pdf", ix_lab))
    if (all(c("futime", "status") %in% names(data))) {
      tryCatch(
        {
          s2_rows <- ckm_stroke_forest_free_stats(
            data, "cum_eGDR", TRUE, s2_pdf,
            title = sprintf("Figure S2. Cumulative %s subgroup HR", ix_lab),
            outcome = outcome,
            expo_lab = paste("cumulative", ix_lab),
            index_lab = ix_lab,
            model3 = model3_forest,
            scale = "unit",
            unit_delta = .ud
          )
          utils::write.csv(
            s2_rows,
            file.path(tab_dir, "Figure_S2_forest_rows.csv"),
            row.names = FALSE
          )
        },
        error = function(e) cli::cli_alert_warning("Fig S2 forest: {e$message}")
      )
    }
    tryCatch(
      {
        s3_rows <- ckm_stroke_forest_free_stats(
          data, "cum_eGDR", FALSE, s3_pdf,
          title = sprintf("Figure S3. Cumulative %s subgroup OR", ix_lab),
          outcome = outcome,
          expo_lab = paste("cumulative", ix_lab),
          index_lab = ix_lab,
          model3 = model3_forest,
          scale = "unit",
          unit_delta = .ud
        )
        utils::write.csv(
          s3_rows,
          file.path(tab_dir, "Figure_S3_forest_rows.csv"),
          row.names = FALSE
        )
      },
      error = function(e) cli::cli_alert_warning("Fig S3 forest: {e$message}")
    )
  }

  ctx$results$table3_class_subgroup_forests <- list(
    ok = TRUE,
    index = idx,
    smoke_coding = "Never/Current",
    continuous_scale = "unit"
  )
  cli::cli_alert_success(
    "Table 3 / Fig S2 / Fig S3 via publication helpers ({ix_lab}; Smoke=Never/Current)"
  )
  ctx
}

register_block(
  "table3_class_subgroup_forests",
  block_table3_class_subgroup_forests,
  "Table3 Class与cum亚组森林"
)
