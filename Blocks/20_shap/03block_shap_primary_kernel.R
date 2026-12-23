###############################################################################
#  shap_primary_kernel — 小样本 / Python 训练矩阵：按主模型画 SHAP 四联并拼图
#
#  register_block: "shap_primary_kernel"
#  方法目录: Blocks/20_shap/（勿放到课题 scripts）
#
#  典型位置: 小样本 ML 训练（ml_python_results.csv）之后；主模型已锁定
#  config$shap = list(
#    enable = TRUE,
#    ml_model = "TabPFN",          # 必须 = 主模型；禁止主模型 TabPFN 却解释 RF
#    python_exe = "..."
#  )
#
#  树模型走 TreeSHAP；TabPFN 走置换重要性 + ExactExplainer。
#  字体: 00shap_pub_font.py（Times；禁止 DejaVu sans）
#  入口: run/ml_small_sample/redraw_shap_primary.R
###############################################################################

.shap_primary_engine_root <- function() {
  r <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (nzchar(r) && dir.exists(file.path(r, "Blocks"))) return(r)
  "/mnt/e/01block/01Block-new-Final"
}

shap_primary_kernel_run <- function(study_root,
                                    model,
                                    python_exe = NULL,
                                    data_csv = NULL,
                                    features_csv = NULL,
                                    out_pdf = NULL,
                                    out_md = NULL) {
  eng <- .shap_primary_engine_root()
  study_root <- normalizePath(study_root, winslash = "/", mustWork = TRUE)
  data_csv <- data_csv %||% file.path(study_root, "data_all_vars_complete.csv")
  features_csv <- features_csv %||% file.path(study_root, "ml_final_features.csv")
  panels <- file.path(study_root, "_shap_panels")
  py <- as.character(python_exe %||% Sys.getenv("MEDICAL_BLOCKS_PYTHON", unset = ""))[1L]
  if (!nzchar(py) || (!file.exists(py) && !nzchar(Sys.which(py)))) {
    py <- if (nzchar(Sys.which("python3"))) "python3" else "python"
  }
  panel_py <- file.path(eng, "Blocks/20_shap/scripts/shap_kernel_model_panels.py")
  stitch_py <- file.path(eng, "Blocks/20_shap/scripts/shap_stitch_abcd.py")
  cmd1 <- sprintf(
    "%s %s --data %s --features %s --model %s --out-panels %s",
    shQuote(py), shQuote(panel_py), shQuote(data_csv), shQuote(features_csv),
    shQuote(model), shQuote(panels)
  )
  st <- system(cmd1)
  if (!identical(as.integer(st), 0L)) {
    stop("shap_primary_kernel panels failed: ", st, call. = FALSE)
  }
  if (is.null(out_pdf)) {
    out_pdf <- file.path(study_root, "summary_results/Figures/pdf/Figure 4. SHAP.pdf")
  }
  cmd2 <- sprintf(
    "%s %s --panels %s --out %s --model %s%s",
    shQuote(Sys.which("python3")), shQuote(stitch_py), shQuote(panels),
    shQuote(out_pdf), shQuote(model),
    if (!is.null(out_md) && nzchar(out_md)) paste0(" --md ", shQuote(out_md)) else ""
  )
  ## stitch 用系统 python3（pymupdf）；面板用 torch python（shap/tabpfn）
  st2 <- system(cmd2)
  if (!identical(as.integer(st2), 0L)) {
    stop("shap_primary_kernel stitch failed: ", st2, call. = FALSE)
  }
  if (dir.exists(panels)) unlink(panels, recursive = TRUE)
  invisible(out_pdf)
}

if (exists("register_block", mode = "function")) {
  register_block(
    "shap_primary_kernel",
    function(ctx, ...) {
      cfg <- ctx$config
      sh <- cfg$shap %||% list()
      ms <- cfg$ml_small_sample %||% list()
      if (isFALSE(sh$enable) || isFALSE(ms$enable)) return(ctx)
      root <- ms$output_dir %||% cfg$project$output_dir
      model <- sh$ml_model %||% sh$model %||% ms$primary_model %||% "TabPFN"
      shap_primary_kernel_run(
        study_root = root,
        model = as.character(model)[1L],
        python_exe = ms$python_exe %||% sh$python_exe
      )
      ctx
    },
    description = "Primary-model SHAP 2x2 panels for small-sample ML"
  )
}
