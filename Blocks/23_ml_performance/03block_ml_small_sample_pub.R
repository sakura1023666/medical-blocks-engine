###############################################################################
#  ml_small_sample_pub — 小样本 ML 训练/内验宽表 + 2x4 表现图
#
#  register_block: "ml_small_sample_pub"
#  方法目录: Blocks/23_ml_performance/（序号接 02block_performance_ml_combined_2x4）
#
#  读 ml_python_results.csv；模型集 = config$ml_small_sample$model_order
#  主模型 = primary_model 或 hold-out AUC 最高
#  脚本: scripts/ml_small_sample_rebuild_tables.py
#        python/ml_figure_combined_2x4.py（--models）
###############################################################################

.ml_ss_python_exe <- function(python_exe = NULL) {
  py <- as.character(python_exe %||% Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = ""))[1L]
  if (nzchar(py) && (file.exists(py) || nzchar(Sys.which(py)))) return(py)
  if (nzchar(Sys.which("python3"))) return("python3")
  "python"
}

ml_small_sample_pub_run <- function(study_root,
                                    tables_dir,
                                    figures_pdf,
                                    models,
                                    primary = "",
                                    bootstrap_B = 800L,
                                    features = "",
                                    python_exe = NULL,
                                    table_train = "Table 3. ML performance wide training.xlsx",
                                    table_val = "Table 4. ML performance wide internal validation.xlsx",
                                    fig_name = "Figure 3. ML performance combined 2x4.pdf",
                                    filter_csv = TRUE) {
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
  py <- .ml_ss_python_exe(python_exe)
  models_s <- paste(models, collapse = ",")
  tab_py <- file.path(eng, "Blocks/23_ml_performance/scripts/ml_small_sample_rebuild_tables.py")
  cmd <- sprintf(
    "%s %s --root %s --tables-dir %s --models %s --primary %s --bootstrap %d --features %s --table-train %s --table-val %s%s",
    shQuote(py), shQuote(tab_py), shQuote(study_root), shQuote(tables_dir),
    shQuote(models_s), shQuote(primary), as.integer(bootstrap_B),
    shQuote(features), shQuote(table_train), shQuote(table_val),
    if (isTRUE(filter_csv)) " --filter-csv" else ""
  )
  st <- system(cmd)
  if (!identical(as.integer(st), 0L)) stop("ml_small_sample tables failed", call. = FALSE)

  fig_py <- file.path(eng, "python/ml_figure_combined_2x4.py")
  fig_out <- file.path(figures_pdf, fig_name)
  dir.create(figures_pdf, recursive = TRUE, showWarnings = FALSE)
  cmd2 <- sprintf(
    "%s %s --root %s --out %s --bootstrap %d --models %s",
    shQuote(py), shQuote(fig_py), shQuote(study_root), shQuote(fig_out),
    as.integer(bootstrap_B), shQuote(models_s)
  )
  st2 <- system(cmd2)
  if (!identical(as.integer(st2), 0L)) warning("2x4 figure exit ", st2)
  invisible(TRUE)
}

if (exists("register_block", mode = "function")) {
  register_block(
    "ml_small_sample_pub",
    function(ctx, ...) {
      cfg <- ctx$config
      ms <- cfg$ml_small_sample %||% list()
      if (!isTRUE(ms$enable)) return(ctx)
      root <- ms$output_dir %||% cfg$project$output_dir
      models <- if (exists("ml_small_sample_published_models", mode = "function")) {
        ml_small_sample_published_models(cfg)
      } else {
        ms$model_order
      }
      feats <- ""
      fc <- file.path(root, "ml_final_features.csv")
      if (file.exists(fc)) {
        fx <- utils::read.csv(fc, stringsAsFactors = FALSE)
        feats <- paste(gsub("_", " ", fx[[1L]]), collapse = ", ")
      }
      ml_small_sample_pub_run(
        study_root = root,
        tables_dir = file.path(root, "summary_results", "Tables"),
        figures_pdf = file.path(root, "summary_results", "Figures", "pdf"),
        models = models,
        primary = as.character(ms$primary_model %||% "")[1L],
        bootstrap_B = as.integer(ms$bootstrap_B %||% 800L),
        features = feats,
        python_exe = ms$python_exe
      )
      ctx
    },
    description = "Small-sample ML performance tables and 2x4 figure"
  )
}
