###############################################################################
#  hashimoto_env_assemble — 桥本 DN × 环境暴露：合并 baseline + 结局 CSV +
#                           enviroment-factors.sav，纳排（权重/尿肌酐），
#                           尿暴露肌酐校正，写出 EnvResult。
#
#  register_block: "hashimoto_env_assemble"
#  典型流水线: 第一步（在 data_clean 之前）；对齐 Feiler 2026 方法迁移课题
#
#  # ── 前置条件 ─────────────────────────────────────────────────────────────
#  require_config = config$hashimoto_env_assemble$raw_dir（或 data$raw_dir）
#
#  # ── 配置 config$hashimoto_env_assemble ───────────────────────────────────
#  hashimoto_env_assemble = list(
#    enable              = TRUE,
#    raw_dir             = NULL,   # 含 D01_baseline_*.RData / enviroment-factors.sav /
#                                  # Envrioment_code.RData / 结局 csv
#    baseline_pattern    = "^D01_baseline_NHANES.*\\.RData$",
#    baseline_obj        = "baseline",
#    exposure_sav        = "enviroment-factors.sav",
#    exposure_code_rdata = "Envrioment_code.RData",
#    exposure_code_obj   = "Envrioment_code",
#    outcome_csv_pattern = "\\.csv$",
#    id_column           = "SEQN",
#    baseline_id_column  = "ID",   # baseline 中 SEQN 存于 ID
#    outcome_column      = "DN",
#    analysis_group      = "Hashimoto",
#    reference_group     = "No Hashimoto",
#    weight_primary      = "WTSA2YR",  # 2011–12 尿 VOC/PAH/砷/金属 subsample A；勿用血 VOC 的 WTSVOC2Y
#    weight_fallback     = "WTSC2YR",
#    creat_col           = "UrineCreatinine",
#    creat_alias         = "URXUCR",
#    adjust_urine_creat  = TRUE,   # URX* ÷ 尿肌酐 × 100
#    # 按人删：毒物候选列行缺失率 > 该阈值则剔除（默认 1/3；NULL/NA 关闭）
#    toxin_row_missing_threshold = 1/3,
#    save_merged         = TRUE,
#    merged_obj          = "EnvResult",
#    merged_filename     = "D03_EnvResult_Hashimoto_Env.RData"
#  ),
#
#  # ── 读写 ctx / 产出 ───────────────────────────────────────────────────────
#  写: ctx$data$raw = EnvResult；ctx$results$voc_columns；environment_dkd_prepared=TRUE
#      （复用 data_clean 对 EnvResult 的短路）；Tables/Flowchart_attrition*.csv
###############################################################################

.hea04_find_one <- function(dir, pattern, label) {
  hits <- list.files(dir, pattern = pattern, full.names = TRUE, ignore.case = TRUE)
  if (!length(hits)) {
    stop("hashimoto_env_assemble: 未找到 ", label, "（pattern=", pattern, "）于 ", dir,
         call. = FALSE)
  }
  hits[[1L]]
}

# 多个 CSV 时优先选含结局列的文件（避免尿肌酐等辅助表抢匹配）
.hea04_find_outcome_csv <- function(dir, pattern, out_col) {
  hits <- list.files(dir, pattern = pattern, full.names = TRUE, ignore.case = TRUE)
  if (!length(hits)) {
    stop("hashimoto_env_assemble: 未找到 outcome CSV（pattern=", pattern, "）于 ", dir,
         call. = FALSE)
  }
  out_col <- as.character(out_col %||% "DN")[1L]
  scored <- vapply(hits, function(p) {
    nm <- tryCatch(names(data.table::fread(p, nrows = 0L, showProgress = FALSE)),
                   error = function(e) character(0))
    if (out_col %in% nm) 2L else if (grepl("\u6865\u672c|Hashimoto|DN", basename(p), ignore.case = TRUE)) 1L else 0L
  }, integer(1L))
  ord <- order(-scored, basename(hits))
  hits <- hits[ord]
  if (!max(scored)) {
    stop("hashimoto_env_assemble: 候选 CSV 均无结局列 ", out_col, "：",
         paste(basename(hits), collapse = ", "), call. = FALSE)
  }
  hits[[1L]]
}

.hea04_load_baseline <- function(path, obj_name) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  if (!exists(obj_name, envir = e, inherits = FALSE)) {
    dfs <- ls(envir = e)
    dfs <- dfs[vapply(dfs, function(nm) is.data.frame(e[[nm]]), logical(1L))]
    if (!length(dfs)) stop("hashimoto_env_assemble: baseline RData 无 data.frame", call. = FALSE)
    obj_name <- dfs[[1L]]
  }
  as.data.frame(e[[obj_name]], stringsAsFactors = FALSE)
}

.hea04_load_code <- function(path, obj_name) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  if (!exists(obj_name, envir = e, inherits = FALSE)) {
    stop("hashimoto_env_assemble: 缺少 ", obj_name, " in ", path, call. = FALSE)
  }
  as.data.frame(e[[obj_name]], stringsAsFactors = FALSE)
}

.hea04_attrition_row <- function(step, n_before, n_after, exclude_label) {
  data.frame(
    step          = as.character(step),
    n_start       = as.integer(n_before),
    n_end         = as.integer(n_after),
    n_excluded    = as.integer(n_before - n_after),
    exclude_label = as.character(exclude_label),
    stringsAsFactors = FALSE
  )
}

block_hashimoto_env_assemble <- function(ctx, ...) {
  cfg <- ctx$config
  bl  <- cfg$hashimoto_env_assemble %||% list()
  if (!isTRUE(bl$enable %||% TRUE)) {
    cli::cli_alert_info("hashimoto_env_assemble: enable=FALSE，跳过。")
    return(ctx)
  }

  raw_dir <- bl$raw_dir %||% cfg$data$raw_dir %||% NULL
  if (is.null(raw_dir) || !nzchar(as.character(raw_dir)[1L])) {
    stop("hashimoto_env_assemble: 请配置 raw_dir", call. = FALSE)
  }
  raw_dir <- normalizePath(as.character(raw_dir)[1L], winslash = "/", mustWork = TRUE)

  id_col      <- as.character(bl$id_column %||% "SEQN")[1L]
  base_id_col <- as.character(bl$baseline_id_column %||% "ID")[1L]
  out_col     <- as.character(bl$outcome_column %||% "DN")[1L]
  wt_primary  <- as.character(bl$weight_primary %||% "WTSA2YR")[1L]
  wt_fallback <- as.character(bl$weight_fallback %||% "WTSVOC2Y")[1L]
  creat_col   <- as.character(bl$creat_col %||% "UrineCreatinine")[1L]
  creat_alias <- as.character(bl$creat_alias %||% "URXUCR")[1L]
  analysis_grp  <- as.character(bl$analysis_group %||% cfg$project$analysis_group %||% "Hashimoto")[1L]
  reference_grp <- as.character(bl$reference_group %||% cfg$project$reference_group %||% "No Hashimoto")[1L]

  baseline_path <- .hea04_find_one(raw_dir, bl$baseline_pattern %||% "^D01_baseline_NHANES.*\\.RData$", "baseline RData")
  sav_path      <- file.path(raw_dir, bl$exposure_sav %||% "enviroment-factors.sav")
  code_path     <- file.path(raw_dir, bl$exposure_code_rdata %||% "Envrioment_code.RData")
  if (!file.exists(sav_path)) stop("缺少暴露 sav: ", sav_path, call. = FALSE)
  if (!file.exists(code_path)) stop("缺少暴露编码表: ", code_path, call. = FALSE)
  outcome_path  <- .hea04_find_outcome_csv(
    raw_dir, bl$outcome_csv_pattern %||% "\\.csv$", out_col
  )

  cli::cli_h2("hashimoto_env_assemble")
  cli::cli_alert_info("baseline: {.file {basename(baseline_path)}}")
  cli::cli_alert_info("outcome:  {.file {basename(outcome_path)}}")
  cli::cli_alert_info("exposure: {.file {basename(sav_path)}}")

  baseline <- .hea04_load_baseline(baseline_path, bl$baseline_obj %||% "baseline")
  if (!base_id_col %in% names(baseline)) {
    stop("baseline 缺少 ID 列: ", base_id_col, call. = FALSE)
  }
  baseline[[id_col]] <- suppressWarnings(as.numeric(as.character(baseline[[base_id_col]])))
  baseline <- baseline[is.finite(baseline[[id_col]]), , drop = FALSE]
  baseline <- baseline[!duplicated(baseline[[id_col]]), , drop = FALSE]

  outcome <- as.data.frame(data.table::fread(outcome_path, showProgress = FALSE),
                           stringsAsFactors = FALSE)
  if (!id_col %in% names(outcome)) {
    stop("outcome CSV 缺少 ", id_col, call. = FALSE)
  }
  if (!out_col %in% names(outcome)) {
    stop("outcome CSV 缺少结局列 ", out_col, call. = FALSE)
  }
  outcome[[id_col]] <- suppressWarnings(as.numeric(as.character(outcome[[id_col]])))
  outcome[[out_col]] <- suppressWarnings(as.integer(as.character(outcome[[out_col]])))
  keep_out <- c(id_col, out_col, intersect(c("LBXATG", "LBXTPO"), names(outcome)))
  outcome <- outcome[, keep_out, drop = FALSE]
  outcome <- outcome[is.finite(outcome[[id_col]]), , drop = FALSE]
  outcome <- outcome[!duplicated(outcome[[id_col]]), , drop = FALSE]

  if (!requireNamespace("haven", quietly = TRUE)) {
    stop("hashimoto_env_assemble: 需要 haven 读 .sav", call. = FALSE)
  }
  env_sav <- as.data.frame(haven::read_sav(sav_path), stringsAsFactors = FALSE)
  if (!id_col %in% names(env_sav)) {
    stop("enviroment-factors.sav 缺少 ", id_col, call. = FALSE)
  }
  env_sav[[id_col]] <- suppressWarnings(as.numeric(as.character(env_sav[[id_col]])))
  env_sav <- env_sav[is.finite(env_sav[[id_col]]), , drop = FALSE]
  env_sav <- env_sav[!duplicated(env_sav[[id_col]]), , drop = FALSE]

  code <- .hea04_load_code(code_path, bl$exposure_code_obj %||% "Envrioment_code")
  lab_col <- if ("Labels" %in% names(code)) "Labels" else names(code)[grep("(?i)label", names(code))[1L]]
  if (is.na(lab_col) || !nzchar(lab_col)) stop("Envrioment_code 无 Labels 列", call. = FALSE)
  exposure_labels <- unique(as.character(code[[lab_col]]))
  exposure_labels <- exposure_labels[nzchar(exposure_labels) & !is.na(exposure_labels)]

  attr_rows <- list()

  # Step1: baseline ∩ outcome（有 DN）
  d <- merge(outcome, baseline, by = id_col, all = FALSE, suffixes = c("", ".base"))
  n0 <- nrow(d)
  attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
    "Linked baseline and outcome (DN available)", n0, n0, ""
  )
  d <- d[is.finite(d[[out_col]]), , drop = FALSE]
  n1 <- nrow(d)
  attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
    "Complete DN outcome", n0, n1, "Missing DN"
  )

  # Step2: 链接暴露表
  d <- merge(d, env_sav, by = id_col, all = FALSE, suffixes = c("", ".env"))
  n2 <- nrow(d)
  attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
    "Linked environment exposure table", n1, n2, "No environment-factors link"
  )

  # Step3: 主分析权重缺失或 ≤0
  wt_col_use <- if (wt_primary %in% names(d) &&
                     any(is.finite(suppressWarnings(as.numeric(d[[wt_primary]]))) &
                           suppressWarnings(as.numeric(d[[wt_primary]])) > 0, na.rm = TRUE)) {
    wt_primary
  } else if (wt_fallback %in% names(d)) {
    cli::cli_alert_warning("主权重 {wt_primary} 不可用，回退 {wt_fallback}")
    wt_fallback
  } else {
    stop("找不到可用权重列: ", wt_primary, " / ", wt_fallback, call. = FALSE)
  }
  d[[wt_col_use]] <- suppressWarnings(as.numeric(as.character(d[[wt_col_use]])))
  keep_wt <- is.finite(d[[wt_col_use]]) & d[[wt_col_use]] > 0
  n3 <- sum(keep_wt)
  attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
    paste0("Positive survey weight (", wt_col_use, ")"),
    n2, n3,
    paste0("Missing or non-positive ", wt_col_use)
  )
  d <- d[keep_wt, , drop = FALSE]

  # Step4: 尿肌酐缺失或 ≤0（必须排除，否则尿暴露无法校正）
  if (!creat_col %in% names(d)) {
    stop("缺少尿肌酐列: ", creat_col, call. = FALSE)
  }
  d[[creat_col]] <- suppressWarnings(as.numeric(as.character(d[[creat_col]])))
  keep_cr <- is.finite(d[[creat_col]]) & d[[creat_col]] > 0
  n4 <- sum(keep_cr)
  attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
    paste0("Positive urine creatinine (", creat_col, ")"),
    n3, n4,
    paste0("Missing or non-positive ", creat_col)
  )
  d <- d[keep_cr, , drop = FALSE]
  cli::cli_alert_info("排除缺/非正尿肌酐: 保留 {n4} / {n3}")

  # Step5: 毒物候选列行缺失 > 阈值（默认 1/3）→ 删人
  # 先锁定暴露池（校正前），再按行缺失筛，避免「列缺失高」把未测周期人混进分析集
  d[[creat_alias]] <- d[[creat_col]]
  voc_in_data <- intersect(exposure_labels, names(d))
  serum_keep <- voc_in_data[grepl("^(LBX|LBD)", voc_in_data)]
  urine_keep <- voc_in_data[grepl("^(URX|URD)", voc_in_data)]
  urine_keep <- setdiff(urine_keep, c(creat_alias, "URXUCR", creat_col))
  voc_columns <- unique(c(urine_keep, serum_keep))
  voc_columns <- voc_columns[voc_columns %in% names(d)]
  voc_columns <- setdiff(
    voc_columns,
    c("LBXATG", "LBXTPO", "DN", "Group", creat_alias, creat_col, "URXUCR")
  )

  row_miss_thr <- suppressWarnings(as.numeric(bl$toxin_row_missing_threshold %||% (1 / 3))[1L])
  n5 <- n4
  if (is.finite(row_miss_thr) && row_miss_thr >= 0 && row_miss_thr < 1 && length(voc_columns) >= 2L) {
    miss_mat <- vapply(
      voc_columns,
      function(nm) !is.finite(suppressWarnings(as.numeric(as.character(d[[nm]])))),
      logical(nrow(d))
    )
    if (is.null(dim(miss_mat))) {
      miss_mat <- matrix(miss_mat, nrow = nrow(d), ncol = length(voc_columns))
    }
    row_miss <- rowMeans(miss_mat)
    keep_tox <- is.finite(row_miss) & row_miss <= row_miss_thr
    n5 <- sum(keep_tox)
    attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
      sprintf("Toxin row-missing <= %.0f%% (%d candidates)", 100 * row_miss_thr, length(voc_columns)),
      n4, n5,
      sprintf("Toxin missing > %.0f%%", 100 * row_miss_thr)
    )
    d <- d[keep_tox, , drop = FALSE]
    cli::cli_alert_info(
      "毒物行缺失 <= {round(100 * row_miss_thr, 1)}%: 保留 {n5} / {n4}（候选列 {length(voc_columns)}）"
    )
  } else {
    cli::cli_alert_info("toxin_row_missing_threshold 未启用或候选列不足，跳过按人毒物缺失筛")
  }

  # 周期与权重缩放 new_Weight = wt / C
  if (!"cycle" %in% names(d) && "Source_File" %in% names(d)) {
    d$cycle <- as.character(d$Source_File)
  }
  if (!"cycle" %in% names(d)) {
    stop("暴露表缺少 cycle / Source_File，无法缩放权重", call. = FALSE)
  }
  d$cycle <- as.character(d$cycle)
  d$Source_File <- d$cycle
  cycles <- sort(unique(stats::na.omit(d$cycle)))
  C <- length(cycles)
  if (C < 1L) stop("无有效 NHANES 周期", call. = FALSE)
  d$new_Weight <- as.numeric(d[[wt_col_use]]) / C
  if (!"WTMEC2YR" %in% names(d)) {
    d$WTMEC2YR <- d[[wt_col_use]]
  } else {
    d$WTMEC2YR <- suppressWarnings(as.numeric(as.character(d$WTMEC2YR)))
  }

  # 结局展示标签（供 baseline_nhanes / UV）
  d$Group <- ifelse(d[[out_col]] == 1L, analysis_grp, reference_grp)
  d$Group <- factor(d$Group, levels = c(reference_grp, analysis_grp))
  # 保留数值 DN
  d[[out_col]] <- as.integer(d[[out_col]] == 1L)

  if (isTRUE(bl$adjust_urine_creat %||% TRUE) && length(urine_keep)) {
    # 尿浓度 / 尿肌酐 × 100 → µg/g creatinine（不依赖 exwas_to_num）
    cr <- suppressWarnings(as.numeric(as.character(d[[creat_alias]])))
    n_adj <- 0L
    for (nm in urine_keep) {
      if (!nm %in% names(d)) next
      x <- suppressWarnings(as.numeric(as.character(d[[nm]])))
      d[[nm]] <- ifelse(is.finite(x) & is.finite(cr) & cr > 0, x / cr * 100, NA_real_)
      n_adj <- n_adj + 1L
    }
    cli::cli_alert_success("尿肌酐校正: {n_adj} 列（urine / creat × 100）")
  }

  # 分析集分叉人数
  n_case <- sum(d[[out_col]] == 1L, na.rm = TRUE)
  n_ctrl <- sum(d[[out_col]] == 0L, na.rm = TRUE)
  attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
    paste0("Analytic cohort (DN cases=", n_case, "; controls=", n_ctrl, ")"),
    n5, nrow(d), ""
  )
  attrition <- do.call(rbind, attr_rows)

  # 落盘
  out_root <- ctx$output_dir %||% cfg$project$output_dir %||% getwd()
  tab_dir  <- ctx$output_dir_tables %||% file.path(out_root, "Tables")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  attr_path <- file.path(tab_dir, "Flowchart_attrition_Hashimoto_Env.csv")
  utils::write.csv(attrition, attr_path, row.names = FALSE, fileEncoding = "UTF-8")

  merged_obj <- bl$merged_obj %||% "EnvResult"
  assign(merged_obj, d)
  out_path <- NULL
  if (isTRUE(bl$save_merged %||% TRUE)) {
    # raw_dir = .../data/RawData → sibling under data/
    cand <- file.path(dirname(raw_dir), bl$merged_filename %||% "D03_EnvResult_Hashimoto_Env.RData")
    out_path <- normalizePath(cand, winslash = "/", mustWork = FALSE)
    dir.create(dirname(out_path), recursive = TRUE, showWarnings = FALSE)
    save(list = merged_obj, file = out_path)
    cli::cli_alert_info("已保存 {.file {out_path}}")
  }

  ctx$data$raw <- d
  ctx$results$environment_dkd_prepared <- TRUE
  ctx$results$hashimoto_env_assembled <- TRUE
  ctx$results$voc_columns <- voc_columns
  ctx$results$environment_exposure_code <- code
  ctx$results$environment_prepare_meta <- list(
    baseline_path = baseline_path,
    outcome_path  = outcome_path,
    sav_path      = sav_path,
    out_path      = out_path,
    n             = nrow(d),
    n_voc         = length(voc_columns),
    weight_col    = wt_col_use,
    weight_cycles = cycles,
    weight_C      = C,
    weight_formula = sprintf("new_Weight = %s / %d; cycles=%s",
                             wt_col_use, C, paste(cycles, collapse = ",")),
    n_case = n_case,
    n_ctrl = n_ctrl
  )
  ctx$results$environment_raw_snapshot <- d
  ctx$results$attrition_flowchart_rows <- attrition
  # 同步写入标准 attrition$log，供后续 attrition_record / Fig1 使用
  if (exists("attrition_ensure_log", mode = "function")) {
    ctx <- attrition_ensure_log(ctx)
  } else {
    ctx$results$attrition <- list(log = list())
  }
  for (i in seq_len(nrow(attrition))) {
    entry <- list(
      step_id = paste0("assemble_", i),
      label   = as.character(attrition$step[i]),
      n       = as.integer(attrition$n_end[i]),
      kind    = "include",
      meta    = list(
        block = "hashimoto_env_assemble",
        n_start = as.integer(attrition$n_start[i]),
        n_excluded = as.integer(attrition$n_excluded[i]),
        exclude_label = as.character(attrition$exclude_label[i]),
        source = "assemble"
      ),
      source = "assemble"
    )
    ctx$results$attrition$log[[length(ctx$results$attrition$log) + 1L]] <- entry
  }

  ctx$config$environment <- ctx$config$environment %||% list()
  ctx$config$environment$voc_columns <- voc_columns
  ctx$config$incidence <- ctx$config$incidence %||% list()
  ctx$config$incidence$index_exclude_vars <- unique(c(
    as.character(ctx$config$incidence$index_exclude_vars %||% character(0)),
    voc_columns
  ))
  ctx$config$nhanes <- ctx$config$nhanes %||% list()
  ctx$config$nhanes$survey_weight <- "new_Weight"
  ctx$config$nhanes$auto_new_weight <- FALSE
  # 优先尿液 URX* 作 survey weight 锚点；禁止抗体列
  urx_first <- voc_columns[grepl("^URX", voc_columns)]
  cut_var <- if (length(urx_first)) urx_first[[1L]] else if (length(voc_columns)) voc_columns[[1L]] else NULL
  if (!is.null(cut_var)) {
    ctx$config$nhanes$cutoff_index_var <- cut_var
  }
  if (!is.null(out_path)) {
    ctx$config$data <- ctx$config$data %||% list()
    ctx$config$data$rawdata_path <- out_path
    ctx$config$data$rawdata_obj  <- merged_obj
  }

  # 供后续 parent_sum / analysis_exclusion
  ctx$config$analysis_exclusion <- ctx$config$analysis_exclusion %||% list()
  dis <- unique(c(
    as.character(ctx$config$analysis_exclusion$disease_vars %||% character(0)),
    out_col, "LBXATG", "LBXTPO", "Group"
  ))
  ctx$config$analysis_exclusion$disease_vars <- dis

  cli::cli_alert_success(
    "assemble: n={nrow(d)} (cases={n_case}), VOC={length(voc_columns)}, C={C}, weight={wt_col_use}/C"
  )
  print(table(d$Group, useNA = "ifany"))
  ctx
}

register_block(
  "hashimoto_env_assemble",
  block_hashimoto_env_assemble,
  "桥本 DN×环境：合并 baseline/结局/暴露，权重与尿肌酐纳排，尿暴露肌酐校正 → EnvResult"
)
