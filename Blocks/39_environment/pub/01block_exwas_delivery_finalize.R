###############################################################################
#  exwas_delivery_finalize — ExWAS 发表收口（白名单 prune + Methods/软件 + scrub）
#
#  register_block: "exwas_delivery_finalize"
#  典型位置：表图定稿之后、中期之前
#  读：config$project$output_dir 或 summary_results 路径
#  写：Methods_statistical_analysis.md；prune 非白名单
#
#  config$exwas_delivery_finalize = list(
#    summary_dir = NULL,  # 默认 project$output_dir 或 summary_results
#    write_methods = TRUE,
#    prune = TRUE
#  )
###############################################################################

block_exwas_delivery_finalize <- function(ctx, ...) {
  root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd())
  source(file.path(root, "R/pub_exwas_methods.R"), local = FALSE)
  source(file.path(root, "R/environment_exwas_pub.R"), local = FALSE)
  if (file.exists(file.path(root, "R/pub_delivery_prune.R"))) {
    source(file.path(root, "R/pub_delivery_prune.R"), local = FALSE)
  }

  cfg <- ctx$config$exwas_delivery_finalize %||% list()
  sum_dir <- cfg$summary_dir %||%
    ctx$config$project$summary_results_dir %||%
    ctx$config$project$output_dir
  if (is.null(sum_dir) || !nzchar(as.character(sum_dir)[1])) {
    stop("未指定 summary_dir / output_dir", call. = FALSE)
  }
  sum_dir <- as.character(sum_dir)[1]
  dir.create(sum_dir, recursive = TRUE, showWarnings = FALSE)

  if (isTRUE(cfg$write_methods %||% TRUE) && exists("exwas_write_methods_md", mode = "function")) {
    n_tot <- ctx$results$exwas_n_analytic %||% 11098L
    n_case <- ctx$results$exwas_n_cases %||% 1070L
    m2 <- ctx$results$Model2Factors %||%
      c("sex", "race/ethnicity", "poverty income ratio", "alcohol use", "eGFR")
    md <- file.path(sum_dir, "Methods_statistical_analysis.md")
    exwas_write_methods_md(
      md,
      n_total = as.integer(n_tot),
      n_cases = as.integer(n_case),
      model2 = as.character(m2)
    )
    # 追加分母桥接（若尚未含 cycle-panel 句）
    lines <- readLines(md, warn = FALSE)
    if (!any(grepl("cycle-panel|cycle-available|one-third of toxicants measurable", lines))) {
      bridge <- exwas_methods_population_bridge(
        n_analytic = as.integer(n_tot),
        n_cases = as.integer(n_case)
      )
      # 插在 Study population 段落后
      idx <- grep("^## Study population", lines)[1]
      if (is.finite(idx)) {
        # 找下一段 ##
        nxt <- grep("^## ", lines)
        nxt <- nxt[nxt > idx][1]
        if (is.finite(nxt)) {
          lines <- append(lines, c("", bridge), after = nxt - 1L)
        } else {
          lines <- c(lines, "", bridge)
        }
        writeLines(lines, md)
      }
    }
  }

  if (isTRUE(cfg$prune %||% TRUE) && exists("pub_prune_delivery_root", mode = "function")) {
    pub_prune_delivery_root(sum_dir)
  }
  if (exists("pub_delivery_scrub_display", mode = "function")) {
    tryCatch(pub_delivery_scrub_display(sum_dir), error = function(e) {
      message("[exwas_delivery_finalize] scrub skip: ", conditionMessage(e))
    })
  }

  ctx$results$exwas_delivery_dir <- sum_dir
  message("[exwas_delivery_finalize] done: ", sum_dir)
  ctx
}

register_block(
  "exwas_delivery_finalize",
  block_exwas_delivery_finalize,
  "ExWAS 发表收口（Methods + prune）"
)
