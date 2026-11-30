###############################################################################
#  dag_minimal_adjust — UV→VIF 之后的 DAG 收口：在 VIF-pass 上裁最小充分集，
#                       **强制保留 Age + Gender/Sex**，写出统一 Model1/Model2。
#
#  register_block: "dag_minimal_adjust"
#  典型流水线: univariate_* → multicollinearity_screen → dag_minimal_adjust →
#              glm_environment / qgcomp / BKMR / subgroup
#
#  # ── 配置 config$dag_minimal_adjust ───────────────────────────────────────
#  dag_minimal_adjust = list(
#    enable              = TRUE,
#    force_keep          = c("Age", "Gender"),
#    gender_aliases      = c("Gender", "Sex"),
#    input_from          = "vif_screen_pass",  # 或 Model2Factors
#    forbid_vars         = character(0),       # 对撞/中间变量黑名单
#    max_adjust          = NULL,               # 可选上限（含强制项）
#    export_table        = TRUE,
#    table_filename      = "Table_DAG_Minimal_Adjustment_Set.xlsx",
#    draw_schematic      = TRUE,               # 简易 DAG 示意图 PDF
#    fig_filename        = "Figure_S3_DAG_Adjustment.pdf"
#  ),
#
#  # ── 读写 ─────────────────────────────────────────────────────────────────
#  读: ctx$results$vif_screen_pass / Model2Factors；ctx$data$*
#  写: Model1Factors, Model2Factors, final_features, dag_adjustment_set
###############################################################################

.dag84_resolve_gender <- function(force_keep, gender_aliases, data_names) {
  aliases <- unique(c(as.character(gender_aliases %||% c("Gender", "Sex")), "Gender", "Sex"))
  hit <- intersect(aliases, data_names)
  out <- as.character(force_keep %||% c("Age", "Gender"))
  # 替换 Gender 占位为数据中真实列名
  if ("Gender" %in% out && !"Gender" %in% data_names && length(hit)) {
    out[out == "Gender"] <- hit[[1L]]
  }
  if ("Sex" %in% out && !"Sex" %in% data_names && length(hit)) {
    out[out == "Sex"] <- hit[[1L]]
  }
  unique(out)
}

.dag84_get_input <- function(ctx, input_from) {
  key <- as.character(input_from %||% "vif_screen_pass")[1L]
  cand <- ctx$results[[key]]
  if (is.null(cand) || !length(cand)) {
    cand <- ctx$results$vif_screen_pass %||%
      ctx$results$vif_screen_pass_weighted %||%
      ctx$results$Model2Factors %||%
      ctx$results$final_features
  }
  unique(as.character(cand %||% character(0)))
}

.dag84_draw_schematic <- function(path, force_keep, adjust_set, outcome_lab = "DN") {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  grDevices::pdf(path, width = 8, height = 5, useDingbats = FALSE)
  on.exit(grDevices::dev.off(), add = TRUE)
  old <- par(mar = c(1, 1, 3, 1))
  on.exit(par(old), add = TRUE)
  plot.new()
  title(main = "Minimal adjustment set (post UV\to VIF\to DAG)", cex.main = 1)
  # boxes
  rect(0.05, 0.55, 0.30, 0.85, border = "black")
  text(0.175, 0.70, "Exposures\n(VOC / sums)", cex = 0.9)
  rect(0.70, 0.55, 0.95, 0.85, border = "black")
  text(0.825, 0.70, paste0("Outcome\n", outcome_lab), cex = 0.9)
  arrows(0.30, 0.70, 0.70, 0.70, length = 0.1)
  rect(0.35, 0.15, 0.65, 0.45, border = "steelblue", lwd = 2)
  lab <- paste(c("Forced:", paste(force_keep, collapse = ", "),
                 "", "Adjust:", paste(adjust_set, collapse = ", ")),
               collapse = "\n")
  text(0.50, 0.30, lab, cex = 0.7)
  arrows(0.50, 0.45, 0.175, 0.55, length = 0.08, col = "steelblue")
  arrows(0.50, 0.45, 0.825, 0.55, length = 0.08, col = "steelblue")
  mtext("Exploratory schematic; not a formal dagitty identification proof",
        side = 1, line = -1, cex = 0.7, col = "gray40")
  invisible(NULL)
}

block_dag_minimal_adjust <- function(ctx, ...) {
  cfg <- ctx$config
  bl  <- cfg$dag_minimal_adjust %||% list()
  if (!isTRUE(bl$enable %||% TRUE)) {
    cli::cli_alert_info("dag_minimal_adjust: enable=FALSE，跳过。")
    return(ctx)
  }

  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$mapped %||% ctx$data$raw
  if (is.null(data)) stop("dag_minimal_adjust: 无数据", call. = FALSE)

  force_keep <- .dag84_resolve_gender(
    bl$force_keep %||% c("Age", "Gender"),
    bl$gender_aliases %||% c("Gender", "Sex"),
    names(data)
  )
  miss_force <- setdiff(force_keep, names(data))
  if (length(miss_force)) {
    stop("dag_minimal_adjust: 强制变量不在数据中: ",
         paste(miss_force, collapse = ", "), call. = FALSE)
  }

  input_vars <- .dag84_get_input(ctx, bl$input_from)
  # 去掉结局、ID、权重、暴露
  out_col <- cfg$data$outcome_column %||% "DN"
  id_col  <- cfg$data$id_column %||% "SEQN"
  drop_pat <- c(
    out_col, id_col, "Group", "new_Weight", "WTMEC2YR", "WTSVOC2Y", "WTSC2YR",
    "SDMVPSU", "SDMVSTRA", "Source_File", "cycle", "LBXATG", "LBXTPO",
    as.character(ctx$results$voc_columns %||% character(0)),
    as.character(ctx$results$parent_sum_columns %||% character(0)),
    as.character(cfg$analysis_exclusion$disease_vars %||% character(0)),
    as.character(cfg$incidence$index_exclude_vars %||% character(0))
  )
  forbid <- unique(c(as.character(bl$forbid_vars %||% character(0)), drop_pat))
  input_vars <- setdiff(unique(c(input_vars, force_keep)), forbid)
  input_vars <- intersect(input_vars, names(data))

  # 最小充分集：强制项 ∪ (VIF-pass ∩ 非 forbid)
  adjust_set <- unique(c(force_keep, input_vars))
  adjust_set <- intersect(adjust_set, names(data))
  max_n <- bl$max_adjust
  if (!is.null(max_n) && is.finite(as.numeric(max_n)[1L])) {
    max_n <- as.integer(max_n)[1L]
    if (length(adjust_set) > max_n) {
      rest <- setdiff(adjust_set, force_keep)
      adjust_set <- unique(c(force_keep, rest[seq_len(max(0L, max_n - length(force_keep)))]))
    }
  }

  Model1Factors <- force_keep
  Model2Factors <- adjust_set

  ctx$results$Model1Factors <- Model1Factors
  ctx$results$Model2Factors <- Model2Factors
  ctx$results$final_features <- Model2Factors
  ctx$results$dag_adjustment_set <- Model2Factors
  ctx$results$dag_force_keep <- force_keep

  if (exists("save_result", mode = "function")) {
    ctx <- save_result(ctx, "Model1Factors", Model1Factors, "Model1Factors.RData")
    ctx <- save_result(ctx, "Model2Factors", Model2Factors, "Model2Factors.RData")
    ctx <- save_result(ctx, "final_features", Model2Factors, "final_features.RData")
  }
  out_dir <- ctx$output_dir %||% "."
  tryCatch({
    writeLines(Model1Factors, file.path(out_dir, "Model1Factors.txt"))
    writeLines(Model2Factors, file.path(out_dir, "Model2Factors.txt"))
  }, error = function(e) NULL)

  tab <- data.frame(
    Role = c(rep("forced", length(force_keep)),
             rep("vif_pass_kept", length(setdiff(Model2Factors, force_keep)))),
    Variable = c(force_keep, setdiff(Model2Factors, force_keep)),
    stringsAsFactors = FALSE
  )
  ctx$results$dag_adjustment_table <- tab

  if (isTRUE(bl$export_table %||% TRUE)) {
    tab_dir <- ctx$output_dir_tables %||% file.path(out_dir, "Tables")
    dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
    fn <- bl$table_filename %||% "Table_DAG_Minimal_Adjustment_Set.xlsx"
    csv_path <- file.path(tab_dir, sub("\\.xlsx$", ".csv", fn))
    utils::write.csv(tab, csv_path, row.names = FALSE, fileEncoding = "UTF-8")
    if (exists("export_sci_table", mode = "function")) {
      tryCatch(
        export_sci_table(
          tab, ctx, filename = fn,
          title = "DAG minimal adjustment set after UV and VIF (Age+Gender forced)"
        ),
        error = function(e) NULL
      )
    }
  }

  if (isTRUE(bl$draw_schematic %||% TRUE)) {
    fig_dir <- ctx$output_dir_figures %||% file.path(out_dir, "Figures")
    dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
    fig_fn <- bl$fig_filename %||% "Figure_S3_DAG_Adjustment.pdf"
    tryCatch(
      .dag84_draw_schematic(
        file.path(fig_dir, fig_fn),
        force_keep, Model2Factors,
        outcome_lab = cfg$project$disease %||% out_col
      ),
      error = function(e) cli::cli_alert_warning("DAG 示意图失败: {e$message}")
    )
  }

  cli::cli_alert_success(
    "DAG 收口: Model1=[{paste(Model1Factors, collapse=', ')}]; Model2 n={length(Model2Factors)}: {paste(Model2Factors, collapse=', ')}"
  )
  ctx
}

register_block(
  "dag_minimal_adjust",
  block_dag_minimal_adjust,
  "UV→VIF 后 DAG 收口：强制 Age+Gender，写出统一 Model1/Model2/final_features"
)
