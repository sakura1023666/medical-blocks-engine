###############################################################################
#  ml_small_sample_supp — 小样本 ML 补充表（超参 / Log-Loss / DeLong / NRI-IDI）
#
#  register_block: "ml_small_sample_supp"
#  方法目录: Blocks/24_ml_supplementary/
#  模型集必须与 ml_small_sample_pub / Table 3–4 相同
#  Log-Loss / NRI / 超参: scripts/ml_small_sample_rebuild_supp.py
#  DeLong: R/ml_small_sample_delong.R → pROC::roc.test(method = "delong")
#  禁止 bootstrap ΔAUC P 冒充 DeLong
###############################################################################

.ml_ss_python_exe_supp <- function(python_exe = NULL) {
  py <- as.character(python_exe %||% Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = ""))[1L]
  if (nzchar(py) && (file.exists(py) || nzchar(Sys.which(py)))) return(py)
  if (nzchar(Sys.which("python3"))) return("python3")
  "python"
}

ml_small_sample_supp_run <- function(study_root,
                                     tables_dir,
                                     models,
                                     features = "",
                                     python_exe = NULL,
                                     logloss = "Table S7. Log-Loss.xlsx",
                                     delong_train = "Table S8. DeLong tests (training set).xlsx",
                                     delong_val = "Table S9. DeLong tests (validation set).xlsx",
                                     nri_train = "Table S10. NRI and IDI (training set).xlsx",
                                     nri_val = "Table S11. NRI and IDI (validation set).xlsx",
                                     hyper = "Table S6. Hyperparameters for machine learning models.xlsx") {
  eng <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
  py <- .ml_ss_python_exe_supp(python_exe)
  script <- file.path(eng, "Blocks/24_ml_supplementary/scripts/ml_small_sample_rebuild_supp.py")
  cmd <- sprintf(
    paste(
      "%s %s --root %s --tables-dir %s --models %s --features %s",
      "--logloss %s --nri-train %s --nri-val %s --hyper %s"
    ),
    shQuote(py), shQuote(script), shQuote(study_root), shQuote(tables_dir),
    shQuote(paste(models, collapse = ",")), shQuote(features),
    shQuote(logloss), shQuote(nri_train), shQuote(nri_val), shQuote(hyper)
  )
  st <- system(cmd)
  if (!identical(as.integer(st), 0L)) stop("ml_small_sample supp failed", call. = FALSE)

  delong_r <- file.path(eng, "R/ml_small_sample_delong.R")
  if (file.exists(delong_r)) source(delong_r, local = FALSE)
  csv <- file.path(study_root, "ml_python_results.csv")
  if (nzchar(delong_train)) {
    ml_small_sample_write_delong_xlsx(
      csv, models, "oof",
      file.path(tables_dir, delong_train),
      sub("\\.xlsx$", "", delong_train),
      "Training out-of-fold."
    )
  }
  if (nzchar(delong_val)) {
    ml_small_sample_write_delong_xlsx(
      csv, models, "val",
      file.path(tables_dir, delong_val),
      sub("\\.xlsx$", "", delong_val),
      "Hold-out validation set."
    )
  }
  invisible(TRUE)
}

if (exists("register_block", mode = "function")) {
  register_block(
    "ml_small_sample_supp",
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
      ml_small_sample_supp_run(
        study_root = root,
        tables_dir = file.path(root, "summary_results", "Tables"),
        models = models,
        python_exe = ms$python_exe
      )
      ctx
    },
    description = "Small-sample ML supplementary tables"
  )
}
