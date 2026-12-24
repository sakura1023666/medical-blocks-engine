###############################################################################
# cmm_charls_ingest — CHARLS CMM 正式字面链入库、年龄门控、纳排图
# register_block: "cmm_charls_ingest"
# pipeline: shared 第一步
#
# config$cmm_metsir_fi = list(
#   enable = TRUE,
#   pool_csv = "...",
#   baseline_csv = "...",
#   landmark_csv = "...",
#   drop_missing_age = TRUE,
#   min_age = 18L
# )
#
# 读：正式 CSV；写：ctx$data$cleaned / imputed，checkpoints 下 cmm_*.rds
# 年龄：剔缺失与 Age<18；保留 CHARLS 配偶 18-44。不改旧 01 ingest。
###############################################################################

block_cmm_charls_ingest <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  if (file.exists(file.path(root, "R/utils.R"))) {
    source(file.path(root, "R/utils.R"), local = FALSE)
  }
  source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  if (file.exists(file.path(root, "R/attrition_log.R"))) {
    source(file.path(root, "R/attrition_log.R"), local = FALSE)
  }
  cfg <- ctx$config$cmm_metsir_fi %||% list()
  if (!isTRUE(cfg$enable %||% FALSE)) {
    cli::cli_alert_info("cmm_charls_ingest: enable=FALSE，跳过")
    ctx$results$cmm_charls_ingest <- list(skipped = TRUE)
    return(ctx)
  }
  if (exists("cmm_set_profile", mode = "function")) cmm_set_profile(ctx$config)
  pool <- cmm_harmonize(cmm_read_csv(cfg$pool_csv))
  base0 <- cmm_harmonize(cmm_read_csv(cfg$baseline_csv))
  land0 <- cmm_harmonize(cmm_read_csv(cfg$landmark_csv))
  gb <- cmm_age_gate(base0)
  gl <- cmm_age_gate(land0)
  base <- gb$data
  land <- gl$data
  multi <- exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$multi_index)
  if (isTRUE(multi)) {
    n_qc_base <- sum(!is.finite(base$FI_w1))
    n_qc_land <- sum(!is.finite(land$FI_w1) | !is.finite(land$FI_w3) | !is.finite(land$cum_FI))
    base <- base[is.finite(base$FI_w1), , drop = FALSE]
    land <- land[is.finite(land$FI_w1) & is.finite(land$FI_w3) & is.finite(land$cum_FI), , drop = FALSE]
  } else {
    n_qc_base <- sum(!is.finite(base$METS_IR_w1) | !is.finite(base$FI_w1))
    n_qc_land <- sum(!is.finite(land$METS_IR_w1) | !is.finite(land$METS_IR_w3) |
                       !is.finite(land$FI_w1) | !is.finite(land$FI_w3) |
                       !is.finite(land$cum_METS_IR_FI))
    base <- base[is.finite(base$METS_IR_w1) & is.finite(base$FI_w1), , drop = FALSE]
    land <- land[is.finite(land$METS_IR_w1) & is.finite(land$METS_IR_w3) &
                   is.finite(land$FI_w1) & is.finite(land$FI_w3) &
                   is.finite(land$cum_METS_IR_FI), , drop = FALSE]
  }
  ctx$data$raw <- base0
  ctx$data$cleaned <- base
  ctx$data$imputed <- base
  ctx$results$cmm_pool <- pool
  ctx$results$cmm_baseline <- base
  ctx$results$cmm_landmark <- land
  ctx$results$cmm_age_gate <- list(baseline = gb[c("n_miss", "n_lt18", "n_in", "n_out")],
                                  landmark = gl[c("n_miss", "n_lt18", "n_in", "n_out")])

  out_root <- ctx$config$study_batch$output_base %||% ctx$config$project$output_dir %||% "."
  ck <- file.path(out_root, "checkpoints", "_shared", "cmm")
  dir.create(ck, recursive = TRUE, showWarnings = FALSE)
  saveRDS(pool, file.path(ck, "pool.rds"))
  saveRDS(base, file.path(ck, "baseline.rds"))
  saveRDS(land, file.path(ck, "landmark.rds"))

  n_pool <- nrow(pool)
  n_cmm_w1 <- sum(cmm_num(pool$flag_cmm_w1) %in% c(1, TRUE) | pool$flag_cmm_w1 %in% c("True", "TRUE"), na.rm = TRUE)
  htn <- exists("cmm_profile", mode = "function") && identical(cmm_profile()$outcome, "hypertension")
  fi_n <- if (exists("cmm_profile", mode = "function")) as.integer(cmm_profile()$fi_n_score) else 28L
  fi_miss <- if (exists("cmm_profile", mode = "function")) as.integer(cmm_profile()$fi_miss_max) else 5L
  out_short <- if (isTRUE(htn)) "hypertension" else "CMM"
  n_insuff <- sum(pool$flag_insuff_literal %in% c(TRUE, "True", "TRUE", 1), na.rm = TRUE)
  flag_true <- function(x) x %in% c(TRUE, "True", "TRUE", 1, "1")
  after_box1 <- !flag_true(pool$flag_cmm_w1) & !flag_true(pool$flag_insuff_literal)
  # FI 不足只计框 1 之后仍在池内的人；全池 287 含已在框 1 剔除者
  n_fi <- sum(after_box1 & flag_true(pool$flag_fi_insuff), na.rm = TRUE)
  n_base_raw <- nrow(base0)
  n_event <- sum(base$event_base == 1, na.rm = TRUE)
  base_an <- base[is.finite(base$time_base) & base$time_base > 0, , drop = FALSE]
  land_an <- land[is.finite(land$time_land) & land$time_land > 0, , drop = FALSE]
  n_miss_fu_base <- nrow(base) - nrow(base_an)
  n_miss_fu_land <- nrow(land) - nrow(land_an)
  n_land_event_an <- sum(land_an$event_land == 1, na.rm = TRUE)
  n_land_no_an <- sum(land_an$event_land != 1, na.rm = TRUE)

  n_after_box1 <- n_pool - n_cmm_w1 - n_insuff
  n_after_fi <- n_after_box1 - n_fi
  n_miss_metsir <- n_after_fi - n_base_raw
  mk_rows <- function(step, n, exclude, fork_left = NA, fork_right = NA,
                      fork_left_n = NA, fork_right_n = NA) {
    data.frame(
      step = step, n = n, source = "config", kind = "include",
      step_id = paste0("s", seq_along(step)),
      exclude_label = exclude,
      fork_left_label = fork_left, fork_left_n = fork_left_n,
      fork_right_label = fork_right, fork_right_n = fork_right_n,
      stringsAsFactors = FALSE
    )
  }
  rows_base <- mk_rows(
    step = c(
      "CHARLS Wave 1 pool",
      if (isTRUE(htn)) "After hypertension information screen" else "After CMM information screen",
      "After FI item screen",
      "Wave 1 baseline cohort",
      "Wave 1 analysis cohort"
    ),
    n = c(n_pool, n_after_box1, n_after_fi, nrow(base), nrow(base_an)),
    exclude = c(
      NA,
      sprintf("Prevalent %s or insufficient %s information (n = %d)", out_short, out_short, n_cmm_w1 + n_insuff),
      sprintf("Insufficient FI items: more than %d of %d items missing (n = %d)", fi_miss, fi_n, n_fi),
      if (isTRUE(multi)) sprintf(paste0(
        "Missing FI (n = %d); Missing age (n = %d); Age < 18 (n = %d)"
      ), n_miss_metsir, gb$n_miss, gb$n_lt18) else sprintf(paste0(
        "Missing METS-IR components (n = %d); Missing age (n = %d); ",
        "Age < 18 (n = %d); Implausible METS-IR inputs (n = %d)"
      ), n_miss_metsir, gb$n_miss, gb$n_lt18, n_qc_base),
      sprintf("Missing follow-up time (n = %d)", n_miss_fu_base)
    )
  )
  rows_land <- mk_rows(
    step = c(
      "Wave 1 baseline cohort",
      "Wave 3 landmark cohort",
      "Wave 3 landmark analysis cohort"
    ),
    n = c(nrow(base), nrow(land), nrow(land_an)),
    exclude = c(
      NA,
      sprintf(paste0(
        "No paired Wave 3 exposure or %s by Wave 3, landmark age gate, ",
        "or implausible paired inputs (n = %d; missing age %d; Age < 18 %d; QC %d)"
      ), out_short, nrow(base) - nrow(land), gl$n_miss, gl$n_lt18, n_qc_land),
      sprintf("Missing landmark follow-up time (n = %d)", n_miss_fu_land)
    ),
    fork_left = c(NA, NA, if (isTRUE(htn)) "No incident hypertension" else "No incident CMM"),
    fork_right = c(NA, NA, if (isTRUE(htn)) "Incident hypertension" else "Incident CMM"),
    fork_left_n = c(NA, NA, n_land_no_an),
    fork_right_n = c(NA, NA, n_land_event_an)
  )
  rows_base$Panel <- "A Wave 1 baseline cohort"
  rows_land$Panel <- "B Wave 3 landmark cohort"
  rows <- rbind(rows_base, rows_land)
  tab_dir <- file.path(out_root, "Tables")
  fig_dir <- file.path(out_root, "Figures")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(rows, file.path(tab_dir, "Flowchart_attrition.csv"), row.names = FALSE)
  fig1 <- file.path(fig_dir, "Figure 1. Participant selection.pdf")
  dual_src <- file.path(root, "R/dual_db_combine_figures.R")
  if (file.exists(dual_src) && !exists(".dual_db_compose_n_pdf_vector", mode = "function")) {
    try(source(dual_src, local = FALSE), silent = TRUE)
  }
  pub_src <- file.path(root, "R/pub_figure_export.R")
  if (file.exists(pub_src) && !exists("pub_figure_combine_ab_pdfs", mode = "function")) {
    try(source(pub_src, local = FALSE), silent = TRUE)
  }
  if (exists("cmm_draw_fig1", mode = "function")) {
    tryCatch(
      cmm_draw_fig1(rows, fig1),
      error = function(e) cli::cli_alert_warning("Fig1: {conditionMessage(e)}")
    )
  } else if (exists("attrition_draw_dual_panel_pdf", mode = "function")) {
    attrition_draw_dual_panel_pdf(
      list(Baseline = rows_base, Landmark = rows_land),
      dest = fig1,
      titles = c("Wave 1 baseline cohort", "Wave 3 landmark cohort"),
      font_family = "Times New Roman",
      panel_labels = c("A", "B")
    )
  }
  if (file.exists(fig1) && exists("cmm_scale_pdf_max_edge", mode = "function")) {
    cmm_scale_pdf_max_edge(fig1, max_in = 11)
  }
  ctx$results$cmm_charls_ingest <- list(
    n_pool = n_pool, n_baseline = nrow(base), n_landmark = nrow(land),
    n_event = n_event, fig1 = fig1
  )
  cli::cli_alert_success("CMM ingest: baseline {nrow(base)}, landmark {nrow(land)}")
  ctx
}

register_block("cmm_charls_ingest", block_cmm_charls_ingest, "CHARLS CMM 正式队列入库与纳排")
