###############################################################################
#  competing_supp_tables — 补充材料 1–6（案例多段骨架 + 可区分灵敏度）
#
#  Supp1: 四分位亚组（主事件 + Overall mortality）
#  Supp2≡MOESM2: Cox + Competing Handle + No handle + MI1/2（全队列；充分校正混杂）
#  Supp3≡MOESM3: Competing Handle + No handle + MI1/2（全队列）
#  Supp4≡MOESM4: Standard Cox · Handle extreme values + No handle extreme values
#  （VIF 共线性另有 .competing_supp_vif_table，不占用 Supp4 号）
#  Supp5: 轨迹亚组
#  Supp6: 轨迹 Standard + Competing(Handle/No handle) + MI1/2
###############################################################################

.competing_supp_trim <- function(x) {
  if (is.factor(x)) {
    levels(x) <- trimws(levels(x))
    return(factor(trimws(as.character(x)), levels = unique(trimws(levels(x)))))
  }
  if (is.character(x)) return(trimws(x))
  x
}

.competing_supp_pick_strata <- function(data, bl = list(), exclude = character(),
                                        min_level_n = 40L) {
  # 优先临床二分类（对齐案例 Gender/Age/Hypertension/CKD/Hyperlipidemia…）
  prefer <- unique(c(
    "Gender", "Age", "Hypertension", "CKD", "Hyperlipidemia", "CHD", "Diabetes",
    "Stroke", "COPD", "HF", "Smoking", "Drinking", "Ventilation",
    as.character(bl$supp_strata_vars %||% character(0)),
    as.character(bl$stratify_vars %||% character(0)),
    as.character(bl$baseline_vars %||% character(0)),
    as.character(bl$demographic_vars %||% character(0))
  ))
  # Race 多水平且稀疏，默认不进亚组（可用 config$competing_risk$supp_strata_vars 强制）
  prefer <- setdiff(prefer, c(exclude, "Age_group", "Race"))
  out <- character(0)
  # 年龄切点：按本病（ICU AKI/CRRT）文献常用 65；可用 competing_risk$age_cutoff 覆盖
  # （勿照搬 Lai 心衰 MOESM 的 80）
  age_cut <- as.numeric((bl$age_cutoff %||% 65L)[1L])
  if (!is.finite(age_cut) || age_cut <= 0) age_cut <- 65
  if ("Age" %in% names(data) && is.numeric(data$Age) && !"Age" %in% exclude) {
    ag <- ifelse(
      data$Age >= age_cut,
      paste0("\u2265 ", age_cut),
      paste0("< ", age_cut)
    )
    if (min(table(ag, useNA = "no")) >= min_level_n) out <- c(out, "Age")
  }
  for (v in prefer) {
    if (v %in% out || identical(v, "Age") || !v %in% names(data)) next
    x <- data[[v]]
    if (all(is.na(x))) next
    if (is.numeric(x) && length(unique(stats::na.omit(x))) > 8L) next
    xf <- tryCatch(factor(.competing_supp_trim(x)), error = function(e) NULL)
    if (is.null(xf)) next
    nlev <- nlevels(xf)
    if (nlev < 2L || nlev > 4L) next
    tab <- table(xf, useNA = "no")
    if (!length(tab) || min(as.integer(tab)) < min_level_n) next
    out <- c(out, v)
  }
  unique(out)
}

.competing_supp_subgroup <- function(data, time_var, event_col, exp_var, causes, strata_vars,
                                     min_n = 30L, age_cutoff = 65L) {
  if (!requireNamespace("survival", quietly = TRUE)) return(data.frame(note = "no survival"))
  if (!exp_var %in% names(data)) return(data.frame(note = "no exposure"))
  data[[exp_var]] <- .competing_supp_trim(factor(data[[exp_var]]))
  # n (%) 分母 = 暴露非缺失分析集（禁止用含暴露 NA 的全表 N，否则 % 严重偏低）
  data <- data[!is.na(data[[exp_var]]), , drop = FALSE]
  rows <- list()
  n_total <- nrow(data)
  primary_nm <- names(causes)[1L]
  age_cut <- as.numeric(age_cutoff)[1L]
  if (!is.finite(age_cut) || age_cut <= 0) age_cut <- 65

  for (sg in strata_vars) {
    if (identical(sg, "Age") && "Age" %in% names(data) && is.numeric(data$Age)) {
      data$Age_group <- ifelse(
        data$Age >= age_cut,
        paste0("\u2265 ", age_cut),
        paste0("< ", age_cut)
      )
      sg_use <- "Age_group"
      sg_name <- "Age"
    } else {
      if (!sg %in% names(data)) next
      sg_use <- sg
      sg_name <- sg
      data[[sg_use]] <- .competing_supp_trim(data[[sg_use]])
    }
    lvls <- levels(factor(data[[sg_use]]))
    pint <- setNames(rep(NA_real_, length(causes)), names(causes))
    for (cause_nm in names(causes)) {
      cause <- causes[[cause_nm]]
      data$evt <- as.integer(data[[event_col]] == cause)
      ok <- !is.na(data[[exp_var]]) & !is.na(data[[sg_use]]) & !is.na(data[[time_var]])
      if (sum(ok) < 40L) next
      f0 <- tryCatch(
        survival::coxph(stats::as.formula(paste0("Surv(", time_var, ", evt)~", exp_var, "+", sg_use)),
                        data = data[ok, , drop = FALSE]),
        error = function(e) NULL
      )
      f1 <- tryCatch(
        survival::coxph(stats::as.formula(paste0("Surv(", time_var, ", evt)~", exp_var, "*", sg_use)),
                        data = data[ok, , drop = FALSE]),
        error = function(e) NULL
      )
      if (!is.null(f0) && !is.null(f1)) {
        pint[[cause_nm]] <- tryCatch({
          an <- anova(f0, f1, test = "Chisq")
          as.numeric(an$`Pr(>|Chi|)`[2])
        }, error = function(e) NA_real_)
      }
    }

    exp_lvls <- levels(factor(data[[exp_var]]))
    pint_primary <- if (!is.null(primary_nm)) pint[[primary_nm]] else NA_real_
    for (lv in lvls) {
      sub <- data[as.character(data[[sg_use]]) == as.character(lv) & !is.na(data[[exp_var]]), , drop = FALSE]
      if (nrow(sub) < min_n) next
      n_fmt <- if (exists("pub_format_int", mode = "function")) {
        pub_format_int(nrow(sub))
      } else {
        format(nrow(sub), big.mark = ",", scientific = FALSE, trim = TRUE)
      }
      n_lab <- sprintf("%s (%.1f)", n_fmt, 100 * nrow(sub) / max(1, n_total))
      for (cause_nm in names(causes)) {
        cause <- causes[[cause_nm]]
        sub$evt <- as.integer(sub[[event_col]] == cause)
        n_evt <- sum(sub$evt, na.rm = TRUE)
        ref <- exp_lvls[1]
        # 参考组 0 事件 → 相对 Q1/T1 的 HR 不可估（写 NE，避免空白被误认为漏算）
        evt_by_exp <- tapply(sub$evt, as.character(sub[[exp_var]]), sum)
        ref_evt <- suppressWarnings(as.integer(evt_by_exp[[as.character(ref)]]))
        if (length(ref_evt) != 1L || is.na(ref_evt)) ref_evt <- 0L
        pint_m <- pint[["Overall mortality"]]
        if (is.null(pint_m) || (length(pint_m) == 1L && is.na(pint_m))) {
          pint_m <- pint[["Mortality"]]
        }
        rows[[length(rows) + 1L]] <- data.frame(
          Subgroup = sg_name, Level = as.character(lv), n = nrow(sub),
          n_lab = n_lab, Quartile = paste0(exp_var, ref), Outcome = cause_nm,
          HR_CI = "", P = "",
          P_int_Primary = pint_primary,
          P_int_Mortality = pint_m,
          stringsAsFactors = FALSE
        )
        if (n_evt < 3L) {
          # 事件过少：非参考水平标 NE
          for (el in setdiff(exp_lvls, ref)) {
            rows[[length(rows) + 1L]] <- data.frame(
              Subgroup = sg_name, Level = as.character(lv), n = nrow(sub),
              n_lab = n_lab, Quartile = paste0(exp_var, el), Outcome = cause_nm,
              HR_CI = "NE", P = "NE",
              P_int_Primary = pint_primary, P_int_Mortality = pint_m,
              stringsAsFactors = FALSE
            )
          }
          next
        }
        fit <- tryCatch(
          survival::coxph(stats::as.formula(paste0("Surv(", time_var, ", evt)~", exp_var)), data = sub),
          error = function(e) NULL
        )
        if (is.null(fit) || identical(as.integer(ref_evt), 0L)) {
          for (el in setdiff(exp_lvls, ref)) {
            rows[[length(rows) + 1L]] <- data.frame(
              Subgroup = sg_name, Level = as.character(lv), n = nrow(sub),
              n_lab = n_lab, Quartile = paste0(exp_var, el), Outcome = cause_nm,
              HR_CI = "NE", P = "NE",
              P_int_Primary = pint_primary, P_int_Mortality = pint_m,
              stringsAsFactors = FALSE
            )
          }
          next
        }
        s <- summary(fit)
        for (i in seq_len(nrow(s$coefficients))) {
          hr <- as.numeric(s$conf.int[i, "exp(coef)"])
          lo <- as.numeric(s$conf.int[i, "lower .95"])
          hi <- as.numeric(s$conf.int[i, "upper .95"])
          ne <- !is.finite(hr) || !is.finite(hi) || abs(hr) > 1e4 || abs(hi) > 1e4
          hr_ci <- if (ne) {
            "NE"
          } else if (exists(".competing_supp_fmt_hr_ci", mode = "function")) {
            .competing_supp_fmt_hr_ci(hr, lo, hi)
          } else {
            sprintf("%.2f(%.2f-%.2f)", hr, lo, hi)
          }
          p_lab <- if (ne) {
            "NE"
          } else if (exists(".competing_supp_fmt_p", mode = "function")) {
            .competing_supp_fmt_p(s$coefficients[i, "Pr(>|z|)"])
          } else {
            sprintf("%.3f", s$coefficients[i, "Pr(>|z|)"])
          }
          rows[[length(rows) + 1L]] <- data.frame(
            Subgroup = sg_name, Level = as.character(lv), n = nrow(sub),
            n_lab = n_lab,
            Quartile = rownames(s$coefficients)[i],
            Outcome = cause_nm,
            HR_CI = hr_ci,
            P = p_lab,
            P_int_Primary = pint_primary,
            P_int_Mortality = pint_m,
            stringsAsFactors = FALSE
          )
        }
      }
    }
  }
  if (!length(rows)) data.frame(note = "no subgroup") else do.call(rbind, rows)
}

block_competing_supp_tables <- function(ctx, ...) {
  bl <- ctx$config$competing_risk %||% list()
  cfg <- ctx$config
  root <- cfg$project$root %||% getwd()
  source(file.path(root, "R/competing_supp_fit.R"), local = FALSE)
  source(file.path(root, "R/competing_supp_xlsx.R"), local = FALSE)
  if (!exists(".competing_fit_one_cox", mode = "function")) {
    source(file.path(root, "Blocks/55_competing_risk_full/09block_competing_models_123.R"), local = FALSE)
  }

  data_h <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data_h)) stop("competing_supp_tables: 无数据", call. = FALSE)

  index_var <- bl$index_var %||% {
    (cfg$incidence %||% list())$index_var %||% "TyG"
  }
  time_var <- bl$time_var %||% "competing_time_28d"
  event_col <- bl$event_type_col %||% "competing_status_28d"
  exp_q <- bl$exposure_var %||% paste0(index_var, "_quartile")
  exp_t <- bl$trajectory_var %||% paste0(index_var, "_trajectory")
  primary <- as.integer(bl$primary_cause %||% 1L)[1L]
  death <- as.integer(bl$death_cause %||% 2L)[1L]
  horizons <- as.integer(bl$model_horizons %||% c(7L, 14L, 28L))
  db <- as.character(cfg$project$database %||% "MIMIC")[1L]
  out_dir <- file.path(cfg$project$output_dir %||% "Output", "Tables")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  primary_lbl <- as.character(bl$primary_event_label %||% "AKI")[1L]
  if (!nzchar(primary_lbl)) primary_lbl <- "AKI"
  death_lbl <- as.character(bl$death_event_label %||% "Overall mortality")[1L]
  causes <- list()
  causes[[primary_lbl]] <- primary
  causes[[death_lbl]] <- death

  # No-handle = 主文分析集；主文未裁极端值时禁止用 analysis_exclusion 异源重建（防 MI Age 矛盾）
  data_base <- data_h
  id_col <- as.character((cfg$data %||% list())$id_column %||% "ID")[1L]
  main_trim <- suppressWarnings(as.numeric(
    bl$trim_quantile %||%
      (cfg$trim_index_extreme %||% list())$trim_quantile %||%
      0
  )[1L])
  if (is.finite(main_trim) && main_trim > 0) {
    data_u <- .competing_supp_resolve_untrimmed(ctx, data_base, index_var)
  } else {
    data_u <- data_base
    cli::cli_alert_info("主文 trim_quantile=0：No-handle 起点 = 分析集 imputed（n={nrow(data_u)}）")
  }
  for (ev in unique(c(exp_q, exp_t))) {
    if (!ev %in% names(data_base)) next
    if (!id_col %in% names(data_u) || !id_col %in% names(data_base)) next
    data_u[[ev]] <- data_base[[ev]][match(data_u[[id_col]], data_base[[id_col]])]
  }
  # 仅保留可计算暴露 + 时间/结局完整行（禁把全库 18k 空 GAR 行带进 No-handle/MI）
  if (index_var %in% names(data_u)) {
    ok_ix <- is.finite(suppressWarnings(as.numeric(data_u[[index_var]])))
    ok_t <- is.finite(suppressWarnings(as.numeric(data_u[[time_var]])))
    ok_e <- !is.na(data_u[[event_col]])
    n0 <- nrow(data_u)
    data_u <- data_u[ok_ix & ok_t & ok_e, , drop = FALSE]
    cli::cli_alert_info(
      "No-handle 分析集：有限 {index_var}+时间/结局 n={nrow(data_u)}（自 {n0} 剔除 {n0 - nrow(data_u)}）"
    )
  }
  # 敏感性 Handle 裁剪比例：优先 competing_risk$supp_extreme_trim_quantile，默认 0.01
  # （与主文 trim_quantile=0 解耦——主文可不裁，补充表仍须真对比）
  p_supp <- suppressWarnings(as.numeric(
    bl$supp_extreme_trim_quantile %||%
      (cfg$trim_index_extreme %||% list())$trim_quantile %||%
      0.01
  )[1L])
  if (!is.finite(p_supp) || p_supp <= 0) p_supp <- 0.01
  trim_res <- .competing_supp_apply_extreme_trim(data_u, index_var, p_trim = p_supp)
  data_h <- trim_res$data
  if (!isTRUE(trim_res$applied) || as.integer(trim_res$n_drop %||% 0L) < 1L) {
    stop(
      "SUPP_EXTREME_TRIM_EMPTY: Handle 敏感性未剔除任何人（n_drop=0）。",
      "禁止导出假 Handle/No-handle 双段；请检查指标分布或调高 supp_extreme_trim_quantile。",
      call. = FALSE
    )
  }
  # Handle 子集继承 No-handle 的分位/轨迹标签（不重切）
  for (ev in unique(c(exp_q, exp_t))) {
    if (!ev %in% names(data_u)) next
    if (!id_col %in% names(data_h) || !id_col %in% names(data_u)) next
    data_h[[ev]] <- data_u[[ev]][match(data_h[[id_col]], data_u[[id_col]])]
  }
  cli::cli_alert_info(
    "补充表极端值敏感性: No-handle n={trim_res$n_before}; Handle n={trim_res$n_after}; drop={trim_res$n_drop}; p={round(100 * trim_res$p_trim, 2)}% each tail; [{round(trim_res$q_lo, 3)}, {round(trim_res$q_hi, 3)}]"
  )

  cov_h <- .competing_supp_cov_pools(data_h, bl, ctx)
  cov_u <- .competing_supp_cov_pools(data_u, bl, ctx)
  skeleton <- unique(c(cov_h$all, cov_u$all))
  cov_src <- as.character(cov_h$source %||% "unknown")[1L]
  footnote <- sprintf(
    paste0(
      "Model 1: unadjusted; Model 2: %s; Model 3: %s. ",
      "Handle extreme values: excluded participants with %s outside the %.1f–%.1f percentiles ",
      "(n dropped = %d; analytic No-handle n = %s; Handle n = %s). ",
      "Cause-specific Cox = event of interest as failure, competing events censored; ",
      "Competing-risk = Fine-Gray subdistribution (cmprsk::crr). ",
      "Main Fine-Gray/Cox inference uses Rubin pooling when enabled; ",
      "imputed-dataset sensitivity blocks are omitted when Model 2/3 covariates are complete. ",
      "If Handle and No-handle estimates differ before rounding but would print identically at the default digits, or if rounding would make a confidence interval appear to include 1 while the unrounded interval does not, extra decimal places are shown."
    ),

    if (length(cov_h$m2)) paste(.competing_supp_display_label(cov_h$m2), collapse = ", ") else "none",
    if (length(cov_h$m3)) paste(.competing_supp_display_label(cov_h$m3), collapse = ", ") else "none",
    index_var,
    100 * trim_res$p_trim, 100 * (1 - trim_res$p_trim),
    as.integer(trim_res$n_drop),
    if (exists("pub_format_int", mode = "function")) pub_format_int(as.integer(trim_res$n_before)) else as.integer(trim_res$n_before),
    if (exists("pub_format_int", mode = "function")) pub_format_int(as.integer(trim_res$n_after)) else as.integer(trim_res$n_after)
  )
  cli::cli_alert_info(
    "补充表协变量来源={cov_src}; m2={paste(cov_h$m2, collapse=', ')}; m3={paste(cov_h$m3, collapse=', ')}"
  )

  excl <- unique(c(
    as.character((cfg$data %||% list())$id_column %||% "ID"),
    "ID", "subject_id", "SEQN",
    time_var, event_col, index_var, exp_q, exp_t,
    paste0(index_var, c("_quartile", "_trajectory")),
    "hosp_day", "is_hosp_dead", "competing_time_28d", "competing_status_28d",
    "Acute_Renal_Failure", "AKI"
  ))
  strata_vars <- .competing_supp_pick_strata(data_h, bl = bl, exclude = excl, min_level_n = 40L)
  if (!length(strata_vars)) {
    strata_vars <- intersect(c("Gender", "Age", "Hypertension", "CKD"), names(data_h))
  }
  cli::cli_alert_info(
    "补充表亚组={paste(strata_vars, collapse=', ')}; 骨架协变量={paste(skeleton, collapse=', ')}; 主事件={primary_lbl}"
  )

  # ---- Table S1 / S5 亚组：主文 No-handle 分析集（禁用 Handle 截尾队列冒充主口径）----
  age_cut <- as.numeric(bl$age_cutoff %||% 65L)[1L]
  if (!is.finite(age_cut) || age_cut <= 0) age_cut <- 65
  strata_vars <- .competing_supp_pick_strata(data_u, bl = bl, exclude = excl, min_level_n = 40L)
  if (!length(strata_vars)) {
    strata_vars <- intersect(c("Gender", "Age", "Hypertension", "CKD"), names(data_u))
  }
  s1 <- .competing_supp_subgroup(
    data_u, time_var, event_col, exp_q, causes, strata_vars, age_cutoff = age_cut
  )
  .competing_write_supp_subgroup_xlsx(
    file.path(out_dir, sprintf("Table S1-%s. Subgroup analysis by quartile.xlsx", db)),
    s1, db = db, exposure_lab = "Quartile",
    outcome1 = primary_lbl, outcome2 = death_lbl
  )

  s5 <- if (exp_t %in% names(data_u)) {
    .competing_supp_subgroup(
      data_u, time_var, event_col, exp_t, causes, strata_vars, age_cutoff = age_cut
    )
  } else data.frame(note = "no trajectory")
  # S4 原「标准 Cox 极端值」已并入 S2 → 轨迹亚组顺延为 S4（禁断号 S5）
  old_s5 <- list.files(out_dir, pattern = sprintf("^Table S5-%s\\.", db), full.names = TRUE)
  if (length(old_s5)) unlink(old_s5)
  .competing_write_supp_subgroup_xlsx(
    file.path(out_dir, sprintf("Table S4-%s. Subgroup analysis by trajectory.xlsx", db)),
    s5, db = db, exposure_lab = "Trajectory",
    outcome1 = primary_lbl, outcome2 = death_lbl
  )

  # ---- 四分位：重拟合展示模型 ----
  cli::cli_alert_info("补充表重拟合四分位 Model1–3（handled / unhandled）…")
  tab_q_h <- .competing_supp_fit_models(
    data_h, time_var, event_col, exp_q, primary, horizons = horizons,
    cov_pools = cov_h, methods = c("standard", "competing"), bl = bl, ctx = ctx
  )
  tab_q_u <- .competing_supp_fit_models(
    data_u, time_var, event_col, exp_q, primary, horizons = horizons,
    cov_pools = cov_u, methods = c("standard", "competing"), bl = bl, ctx = ctx
  )
  .competing_supp_assert_handle_differs(tab_q_h, tab_q_u, method = "competing", context = "quartile")
  .competing_supp_assert_handle_differs(tab_q_h, tab_q_u, method = "standard", context = "quartile")

  # S2=仅 cause-specific（禁 Fine-Gray 拷贝与 S3 R12 全同）；S3=Fine-Gray 敏感性
  mi_secs_q_std <- .competing_supp_fit_mi_sections(
    ctx, data_u, time_var, event_col, exp_q, primary,
    horizons, cov_u, skeleton, bl, n_mi = 2L, method = "standard"
  )
  mi_secs_q <- .competing_supp_fit_mi_sections(
    ctx, data_u, time_var, event_col, exp_q, primary,
    horizons, cov_u, skeleton, bl, n_mi = 2L, method = "competing"
  )
  old_s2 <- list.files(out_dir, pattern = sprintf("^Table S2-%s\\.", db), full.names = TRUE)
  if (length(old_s2)) unlink(old_s2)
  .competing_write_supp_models_xlsx(
    file.path(out_dir, sprintf(
      "Table S2-%s. Cause-specific Cox by quartile (sensitivity).xlsx", db
    )),
    sections = c(
      list(
        list(
          tab = tab_q_u, method = "standard",
          skeleton_vars = skeleton,
          section_title = "Cause-specific Cox regression",
          extra_note = "No handle extreme values (main analytic sample)"
        ),
        list(
          tab = tab_q_h, method = "standard",
          skeleton_vars = skeleton,
          section_title = NULL,
          extra_note = "Handle extreme values"
        )
      ),
      mi_secs_q_std
    ),
    horizons = horizons, model_ids = 1:3, covs_footnote = footnote
  )

  footnote_fg_s3 <- paste0(
    footnote,
    " The No-handle Fine-Gray block replicates primary Table 5 exposure estimates."
  )
  footnote_fg_s5 <- paste0(
    footnote,
    " The No-handle Fine-Gray block replicates primary Table 6 exposure estimates."
  )
  # Supp3：Handle / No-handle extremes（对齐原文 MOESM3–4）；可用 export_extremes_supp_tables=FALSE 关闭
  export_extremes_supp <- !isFALSE((bl$export_extremes_supp_tables %||% TRUE))
  if (isTRUE(export_extremes_supp)) {
    .competing_write_supp_models_xlsx(
      file.path(out_dir, sprintf(
        "Table S3-%s. Competing-risk Cox sensitivity (extremes handled).xlsx", db
      )),
      sections = c(
        list(
          list(
            tab = tab_q_h, method = "competing",
            skeleton_vars = skeleton,
            section_title = "Competing Risk Cox regression",
            extra_note = "Handle extreme values"
          ),
          list(
            tab = tab_q_u, method = "competing",
            skeleton_vars = skeleton,
            section_title = NULL,
            extra_note = "No handle extreme values"
          )
        ),
        mi_secs_q
      ),
      horizons = horizons, model_ids = 1:3, covs_footnote = footnote_fg_s3
    )

    # 旧「Table S4 = Standard Cox extremes」已并入 S2，不再导出；勿删现行 S4（轨迹亚组）
  } else {
    old3 <- list.files(
      out_dir,
      pattern = sprintf("^Table S3-%s\\.", db),
      full.names = TRUE
    )
    if (length(old3)) {
      unlink(old3)
      cli::cli_alert_info("已跳过 Table S3；删除旧文件 {length(old3)} 个")
    }
  }

  # 额外：VIF 共线性诊断（不占用案例 Supp4 编号；单独文件）
  vif_tab <- .competing_supp_vif_table(
    data_h, vars = cov_h$m3 %||% skeleton, bl = bl, ctx = ctx, include_exposure = TRUE
  )
  cli::cli_alert_info(
    "补充表 VIF（另存）：n_var={nrow(vif_tab)}; strict={attr(vif_tab,'vif_threshold_strict') %||% 4}"
  )
  .competing_write_supp_vif_xlsx(
    file.path(out_dir, sprintf(
      "Supplementary Material-%s. Multicollinearity Analysis (VIF).xlsx", db
    )),
    vif_df = vif_tab,
    db = db
  )

  # ---- Supp6 轨迹：cause-specific + Fine-Gray Handle/No-handle（禁三区块 Q 行全同）----
  if (exp_t %in% names(data_h)) {
    cli::cli_alert_info("补充表重拟合轨迹 Model1–3…")
    tab_t_h <- .competing_supp_fit_models(
      data_h, time_var, event_col, exp_t, primary, horizons = horizons,
      cov_pools = cov_h, methods = c("standard", "competing"), bl = bl, ctx = ctx
    )
    tab_t_u <- if (exp_t %in% names(data_u) && any(!is.na(data_u[[exp_t]]))) {
      .competing_supp_fit_models(
        data_u[!is.na(data_u[[exp_t]]), , drop = FALSE],
        time_var, event_col, exp_t, primary, horizons = horizons,
        cov_pools = cov_u, methods = c("standard", "competing"), bl = bl, ctx = ctx
      )
    } else {
      stop("SUPP_TRAJ_NOHANDLE_MISSING: 轨迹 No-handle 数据不可用", call. = FALSE)
    }
    .competing_supp_assert_handle_differs(tab_t_h, tab_t_u, method = "competing", context = "trajectory")
    .competing_supp_assert_handle_differs(tab_t_h, tab_t_u, method = "standard", context = "trajectory")

    mi_secs_t_std <- .competing_supp_fit_mi_sections(
      ctx, data_u, time_var, event_col, exp_t, primary,
      horizons, cov_u, skeleton, bl, n_mi = 2L, method = "standard"
    )
    mi_secs_t <- .competing_supp_fit_mi_sections(
      ctx, data_u, time_var, event_col, exp_t, primary,
      horizons, cov_u, skeleton, bl, n_mi = 2L, method = "competing"
    )
    # 原 S6 → S5（S4 已让给轨迹亚组）
    old_s6 <- list.files(out_dir, pattern = sprintf("^Table S[56]-%s\\.", db), full.names = TRUE)
    if (length(old_s6)) unlink(old_s6)
    .competing_write_supp_models_xlsx(
      file.path(out_dir, sprintf(
        "Table S5-%s. Cause-specific and competing-risk Cox by trajectory.xlsx", db
      )),
      sections = c(
        list(
          list(
            tab = tab_t_u, method = "standard", skeleton_vars = skeleton,
            section_title = "Cause-specific Cox regression",
            extra_note = "No handle extreme values (main analytic sample)"
          ),
          list(
            tab = tab_t_h, method = "standard", skeleton_vars = skeleton,
            section_title = NULL,
            extra_note = "Handle extreme values"
          ),
          list(
            tab = tab_t_h, method = "competing", skeleton_vars = skeleton,
            section_title = "Fine-Gray competing-risk regression",
            extra_note = "Handle extreme values"
          ),
          list(
            tab = tab_t_u, method = "competing", skeleton_vars = skeleton,
            section_title = NULL,
            extra_note = "No handle extreme values"
          )
        ),
        mi_secs_t_std,
        mi_secs_t
      ),
      horizons = horizons, model_ids = 1:3, covs_footnote = footnote_fg_s5
    )
  } else {
    cli::cli_alert_warning("无轨迹变量 {exp_t}，跳过 Table S5（轨迹敏感性）")
  }

  # 中间拟合结果只留在 ctx$results，不往 Tables/ 落 csv
  ctx$results$competing_supp_tables <- list(
    ok = TRUE,
    n_supp1 = NROW(s1), n_supp5 = NROW(s5),
    strata_vars = strata_vars,
    skeleton_vars = skeleton,
    cov_source = cov_src,
    primary_event_label = primary_lbl,
    death_event_label = death_lbl,
    footnote = footnote,
    early_lag_days = NULL,
    early_n_excluded = NULL,
    n_handled = nrow(data_h),
    n_unhandled = nrow(data_u),
    extreme_trim = trim_res[c("n_before", "n_after", "n_drop", "p_trim", "q_lo", "q_hi", "applied")],
    models_quartile_handled = tab_q_h,
    models_quartile_unhandled = tab_q_u,
    models_quartile_early_excl = NULL,
    vif_table = vif_tab
  )
  cli::cli_alert_success(
    "补充材料 1–6 已导出; Handle n={nrow(data_h)}; No-handle n={nrow(data_u)}; drop={trim_res$n_drop}"
  )
  ctx
}

if (exists("register_block", mode = "function")) {
  register_block("competing_supp_tables", block_competing_supp_tables, "补充材料 1–6")
}
