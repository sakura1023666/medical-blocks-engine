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
#    # 分析周期（在算列缺失前锁定）。VOC 全池须含测 VOC 的周期，否则列缺失>40%会整列剔 VOC。
#    cycles_keep = NULL,  # e.g. c("2011-2012")
#    # 默认：列缺失率 > 40% → 整列剔除（不删人）。比「全家桶行缺失删人」合理。
#    toxin_col_missing_threshold = 0.40,
#    # 可选按人删（默认关）：仅当显式写 toxin_row_missing_vars 本轨列时使用
#    toxin_row_missing_threshold = NULL,
#    toxin_row_missing_vars = NULL,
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
  .hea04_resolve_path <- function(p, root) {
    p <- as.character(p %||% "")[1L]
    if (!nzchar(p)) return(p)
    if (grepl("^(~|/|[A-Za-z]:)", p)) return(path.expand(p))
    file.path(root, p)
  }
  sav_path  <- .hea04_resolve_path(bl$exposure_sav %||% "enviroment-factors.sav", raw_dir)
  code_path <- .hea04_resolve_path(bl$exposure_code_rdata %||% "Envrioment_code.RData", raw_dir)
  if (!file.exists(sav_path)) stop("缺少暴露 sav: ", sav_path, call. = FALSE)
  if (!file.exists(code_path)) stop("缺少暴露编码表: ", code_path, call. = FALSE)
  outcome_path <- {
    oc <- as.character(bl$outcome_csv %||% "")[1L]
    if (nzchar(oc)) {
      p <- .hea04_resolve_path(oc, raw_dir)
      if (!file.exists(p)) stop("hashimoto_env_assemble: outcome_csv 不存在: ", p, call. = FALSE)
      p
    } else {
      .hea04_find_outcome_csv(
        raw_dir, bl$outcome_csv_pattern %||% "\\.csv$", out_col
      )
    }
  }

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

  # Step4b: 锁定分析周期（须在列缺失计算之前，否则跨周期 VOC 会被整列剔掉）
  if (!"cycle" %in% names(d) && "Source_File" %in% names(d)) {
    d$cycle <- as.character(d$Source_File)
  }
  if ("cycle" %in% names(d)) {
    d$cycle <- as.character(d$cycle)
    d$Source_File <- d$cycle
  }
  cycles_keep <- bl$cycles_keep %||% NULL
  if (!is.null(cycles_keep) && length(cycles_keep)) {
    cycles_keep <- unique(as.character(cycles_keep))
    if (!"cycle" %in% names(d)) {
      stop("hashimoto_env_assemble: 配置了 cycles_keep 但数据无 cycle 列", call. = FALSE)
    }
    n_before_cy <- nrow(d)
    d <- d[d$cycle %in% cycles_keep, , drop = FALSE]
    n4 <- nrow(d)
    attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
      paste0("Cycles kept (", paste(cycles_keep, collapse = ", "), ")"),
      n_before_cy, n4,
      paste0("Outside cycles: ", paste(cycles_keep, collapse = "/"))
    )
    cli::cli_alert_info(
      "cycles_keep={paste(cycles_keep, collapse=',')}: 保留 {n4} / {n_before_cy}"
    )
  }

  # Step5: 毒物列缺失 > 阈值（默认 40%）→ 整列剔除（不删人）
  # 可选 Step5b: 仅当显式配置 toxin_row_missing_vars 时才按人删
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

  col_thr_raw <- bl$toxin_col_missing_threshold
  col_miss_thr <- if (is.null(col_thr_raw) || isFALSE(col_thr_raw) ||
                       (length(col_thr_raw) == 1L && (is.na(col_thr_raw) ||
                         identical(as.character(col_thr_raw)[1L], "")))) {
    NA_real_
  } else {
    suppressWarnings(as.numeric(col_thr_raw)[1L])
  }
  # 未写时默认 0.40（用户口径：缺失>40% 整列剔）
  if (!length(bl) || is.null(col_thr_raw)) {
    if (!("toxin_col_missing_threshold" %in% names(bl))) {
      col_miss_thr <- 0.40
    }
  }

  dropped_cols <- character(0)
  if (is.finite(col_miss_thr) && col_miss_thr >= 0 && col_miss_thr < 1 && length(voc_columns)) {
    col_miss <- vapply(
      voc_columns,
      function(nm) {
        x <- suppressWarnings(as.numeric(as.character(d[[nm]])))
        mean(!is.finite(x))
      },
      numeric(1)
    )
    keep_cols <- names(col_miss)[is.finite(col_miss) & col_miss <= col_miss_thr]
    dropped_cols <- setdiff(voc_columns, keep_cols)
    voc_columns <- keep_cols
    urine_keep <- intersect(urine_keep, voc_columns)
    serum_keep <- intersect(serum_keep, voc_columns)
    if (length(dropped_cols)) {
      drop_lab <- paste(utils::head(dropped_cols, 12L), collapse = ",")
      if (length(dropped_cols) > 12L) drop_lab <- paste0(drop_lab, ",...")
      cli::cli_alert_info(
        "毒物列缺失 > {round(100 * col_miss_thr, 1)}%: 剔除 {length(dropped_cols)} 列，保留 {length(voc_columns)} 列（例: {drop_lab}）"
      )
    } else {
      cli::cli_alert_info(
        "毒物列缺失 > {round(100 * col_miss_thr, 1)}%: 无列被剔，保留 {length(voc_columns)} 列"
      )
    }
    # 人数不变；Fig1 用 exclude_label 记被剔列数
    attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
      sprintf(
        "Toxin columns kept (missing <= %.0f%%; %d cols)",
        100 * col_miss_thr, length(voc_columns)
      ),
      n4, n4,
      if (length(dropped_cols)) {
        sprintf("Dropped %d toxin columns with missing > %.0f%%", length(dropped_cols), 100 * col_miss_thr)
      } else {
        ""
      }
    )
  } else {
    cli::cli_alert_info("toxin_col_missing_threshold 未启用，跳过按列缺失剔除")
  }

  # Step5c: 检出率门槛（原始浓度，肌酐校正前）
  # detect = 有限值中严格大于该列最小值（NHANES LOD/√2 填充值代理）的比例。
  # 极低检出列经肌酐校正后会变成「常数/肌酐」假暴露，禁止进相关/混合物。
  det_thr_raw <- bl$toxin_min_detect_rate
  det_thr <- if (is.null(det_thr_raw) || isFALSE(det_thr_raw) ||
                  (length(det_thr_raw) == 1L && (is.na(det_thr_raw) ||
                    identical(as.character(det_thr_raw)[1L], "")))) {
    NA_real_
  } else {
    suppressWarnings(as.numeric(det_thr_raw)[1L])
  }
  hard_drop <- unique(as.character(bl$toxin_hard_drop_vars %||% character(0)))
  hard_drop <- hard_drop[nzchar(hard_drop)]
  # 默认硬丢：砷胆碱 / 砷酸（双未检出 → 肌酐校正假共线）
  if (isTRUE(bl$toxin_drop_arsenic_lod_artifacts %||% TRUE)) {
    hard_drop <- unique(c(hard_drop, "URXUAC", "URXUAS5"))
  }
  detect_stats <- NULL
  dropped_detect <- character(0)
  if (length(voc_columns)) {
    detect_rate <- vapply(
      voc_columns,
      function(nm) {
        x <- suppressWarnings(as.numeric(as.character(d[[nm]])))
        ok <- is.finite(x)
        if (sum(ok) < 30L) return(0)
        mn <- min(x[ok])
        mean(x[ok] > mn + 1e-12)
      },
      numeric(1)
    )
    detect_stats <- data.frame(
      Variable = voc_columns,
      Detect_gt_min = as.numeric(detect_rate[voc_columns]),
      stringsAsFactors = FALSE
    )
    drop_hard <- intersect(voc_columns, hard_drop)
    drop_low <- if (is.finite(det_thr) && det_thr > 0 && det_thr < 1) {
      voc_columns[is.finite(detect_rate) & detect_rate < det_thr]
    } else {
      character(0)
    }
    dropped_detect <- unique(c(drop_hard, drop_low))
    if (length(dropped_detect)) {
      voc_columns <- setdiff(voc_columns, dropped_detect)
      urine_keep <- intersect(urine_keep, voc_columns)
      serum_keep <- intersect(serum_keep, voc_columns)
      cli::cli_alert_info(
        "毒物检出率门控: 剔除 {length(dropped_detect)} 列（hard={length(drop_hard)}, detect<{if (is.finite(det_thr)) round(100*det_thr,1) else NA}%={length(setdiff(drop_low, drop_hard))}），保留 {length(voc_columns)}"
      )
      attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
        sprintf(
          "Toxin detect-rate kept (n_cols=%d; min_detect=%s)",
          length(voc_columns),
          if (is.finite(det_thr)) paste0(round(100 * det_thr, 1), "%") else "off"
        ),
        n4, n4,
        sprintf(
          "Dropped %d low-detect/hard-drop toxin columns",
          length(dropped_detect)
        )
      )
    } else if (is.finite(det_thr)) {
      cli::cli_alert_info(
        "毒物检出率门控 (>= {round(100 * det_thr, 1)}%): 无列被剔，保留 {length(voc_columns)}"
      )
    }
  }

  # 可选：把仍保留的砷物种合成 Sum_As_speciated（供 parent-sum / 探索；个体低检出已剔除）
  as_members <- unique(as.character(
    bl$toxin_arsenic_sum_members %||%
      c("URXUAS3", "URXUAB", "URXUMMA", "URXUDMA", "URXUAC", "URXUAS5")
  ))
  as_members <- intersect(as_members, names(d))
  as_keep_for_sum <- setdiff(as_members, dropped_detect %||% character(0))
  # 合成只用通过检出门槛的成员；若硬丢 AC/AS5，不把它们加进和
  as_keep_for_sum <- intersect(as_keep_for_sum, voc_columns)
  if (isTRUE(bl$toxin_merge_arsenic_sum %||% TRUE) && length(as_keep_for_sum) >= 2L) {
    mat <- vapply(
      as_keep_for_sum,
      function(nm) suppressWarnings(as.numeric(as.character(d[[nm]]))),
      numeric(nrow(d))
    )
    if (is.null(dim(mat))) {
      mat <- matrix(mat, nrow = nrow(d), ncol = length(as_keep_for_sum))
    }
    # 行内至少 1 个有限值才求和；全 NA → NA
    row_ok <- rowSums(is.finite(mat)) > 0
    sum_as <- rowSums(mat, na.rm = TRUE)
    sum_as[!row_ok] <- NA_real_
    sum_nm <- as.character(bl$toxin_arsenic_sum_name %||% "Sum_As_speciated")[1L]
    d[[sum_nm]] <- sum_as
    if (!sum_nm %in% voc_columns) {
      voc_columns <- c(voc_columns, sum_nm)
      urine_keep <- c(urine_keep, sum_nm)
    }
    cli::cli_alert_success(
      "砷物种合并: {sum_nm} = sum({paste(as_keep_for_sum, collapse='+')})"
    )
  }

  # 可选：按人删。threshold 有限且未点名列时 → 默认用「列缺失筛后」的全部 voc_columns（Dong/Feiler 1/3 口径）
  thr_raw <- bl$toxin_row_missing_threshold
  row_miss_thr <- if (is.null(thr_raw) || isFALSE(thr_raw) ||
                       (length(thr_raw) == 1L && (is.na(thr_raw) ||
                         identical(as.character(thr_raw)[1L], "")))) {
    NA_real_
  } else {
    suppressWarnings(as.numeric(thr_raw)[1L])
  }
  miss_vars_cfg <- bl$toxin_row_missing_vars %||% bl$exposure_pool %||% NULL
  miss_vars <- if (is.null(miss_vars_cfg) || !length(miss_vars_cfg)) {
    if (is.finite(row_miss_thr)) {
      voc_columns
    } else {
      character(0)
    }
  } else {
    intersect(unique(as.character(miss_vars_cfg)), voc_columns)
  }
  n5 <- n4
  if (is.finite(row_miss_thr) && row_miss_thr >= 0 && row_miss_thr < 1 && length(miss_vars) >= 2L) {
    miss_mat <- vapply(
      miss_vars,
      function(nm) !is.finite(suppressWarnings(as.numeric(as.character(d[[nm]])))),
      logical(nrow(d))
    )
    if (is.null(dim(miss_mat))) {
      miss_mat <- matrix(miss_mat, nrow = nrow(d), ncol = length(miss_vars))
    }
    row_miss <- rowMeans(miss_mat)
    keep_tox <- is.finite(row_miss) & row_miss <= row_miss_thr
    n5 <- sum(keep_tox)
    attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
      sprintf(
        "Toxin row-missing <= %.0f%% (%d pool cols)",
        100 * row_miss_thr, length(miss_vars)
      ),
      n4, n5,
      sprintf("Toxin missing > %.0f%%", 100 * row_miss_thr)
    )
    d <- d[keep_tox, , drop = FALSE]
    cli::cli_alert_info(
      "毒物行缺失 <= {round(100 * row_miss_thr, 1)}%: 保留 {n5} / {n4}（池列 {length(miss_vars)}）"
    )
  }

  # TEST_ONLY（非发表）：按白名单保留 ID；默认只删对照、病例全留。
  # 用于人为探测「Age+Sex 后危险方向」流水线行为，禁止当正式纳排。
  keep_ids_file <- bl$test_only_keep_ids_file %||% NULL
  if (!is.null(keep_ids_file) && nzchar(as.character(keep_ids_file)[1L])) {
    keep_path <- as.character(keep_ids_file)[1L]
    if (!file.exists(keep_path)) {
      stop("test_only_keep_ids_file 不存在: ", keep_path, call. = FALSE)
    }
    keep_ids <- unique(trimws(readLines(keep_path, warn = FALSE)))
    keep_ids <- keep_ids[nzchar(keep_ids)]
    id_col <- if ("ID" %in% names(d)) {
      "ID"
    } else if ("SEQN" %in% names(d)) {
      "SEQN"
    } else {
      stop("TEST_ONLY keep-ids 需要 ID 或 SEQN 列", call. = FALSE)
    }
    drop_controls_only <- isTRUE(bl$test_only_drop_controls_only %||% TRUE)
    n_before_test <- nrow(d)
    id_chr <- as.character(d[[id_col]])
    in_keep <- id_chr %in% keep_ids
    if (drop_controls_only) {
      is_case <- suppressWarnings(as.integer(d[[out_col]])) == 1L
      # 病例一律保留；对照仅保留白名单
      keep_row <- is_case | in_keep
    } else {
      keep_row <- in_keep
    }
    d <- d[keep_row, , drop = FALSE]
    n_after_test <- nrow(d)
    n_case_t <- sum(suppressWarnings(as.integer(d[[out_col]])) == 1L, na.rm = TRUE)
    n_ctrl_t <- n_after_test - n_case_t
    attr_rows[[length(attr_rows) + 1L]] <- .hea04_attrition_row(
      "TEST_ONLY control subsample (not for publication)",
      n_before_test, n_after_test,
      sprintf("Dropped controls not in keep-list (file=%s)", basename(keep_path))
    )
    cli::cli_alert_warning(
      "TEST_ONLY 对照子样（不发表）: {n_before_test} -> {n_after_test} (cases={n_case_t}, ctrl={n_ctrl_t}); file={basename(keep_path)}"
    )
    n5 <- n_after_test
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
    dropped_toxin_cols = dropped_cols,
    dropped_detect_cols = dropped_detect,
    toxin_detect_stats = detect_stats,
    toxin_min_detect_rate = det_thr,
    toxin_col_missing_threshold = col_miss_thr,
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
