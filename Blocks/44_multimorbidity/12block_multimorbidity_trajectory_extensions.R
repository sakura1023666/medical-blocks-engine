###############################################################################
#  multimorbidity_trajectory_extensions — 轨迹二次/敏感性/亚组（对齐手写 step03/04）
#
#  register_block: "multimorbidity_trajectory_extensions"
#  config$multimorbidity$trajectory_extensions = list(
#    secondary_age = TRUE,
#    fixed_k = 4L,
#    jackknife80 = TRUE,
#    low_edu_only = TRUE,
#    female_only = FALSE,   # ELSA 可开
#    subgroup_forest = TRUE,
#    stratify_vars = c("Gender","Age_group","Education")
#  )
###############################################################################

local({
  hp <- file.path("Blocks", "44_multimorbidity", "00_mm_gee_helpers.R")
  if (file.exists(hp)) source(hp, local = FALSE)
  hs <- file.path("Blocks", "44_multimorbidity", "00_mm_handstyle_plots.R")
  if (file.exists(hs)) source(hs, local = FALSE)
  sg <- file.path("Blocks", "44_multimorbidity", "00_mm_subgroup_rigorous.R")
  if (file.exists(sg)) source(sg, local = FALSE)
  km <- file.path("Blocks", "26_trajectory", "27block_trajectory_kml3d.R")
  if (file.exists(km) && !exists(".mm_build_joint_matrix", mode = "function")) {
    source(km, local = FALSE)
  }
})

.mm_tex_plain <- function(x) {
  if (inherits(x, c("haven_labelled", "haven_labelled_spss"))) {
    if (requireNamespace("haven", quietly = TRUE)) x <- haven::zap_labels(x)
    else {
      attr(x, "labels") <- NULL
      class(x) <- setdiff(class(x), c("haven_labelled", "haven_labelled_spss"))
    }
  }
  x
}

.mm_tex_cluster_once <- function(data, mm, id_col, waves, k_fixed = NULL, seed = 20260331L,
                                 id_keep = NULL) {
  if (!exists(".mm_build_joint_matrix", mode = "function")) {
    source(file.path("Blocks", "26_trajectory", "27block_trajectory_kml3d.R"), local = FALSE)
  }
  wave_col <- as.character(mm$wave_col %||% "wave")[1L]
  col_a <- as.character(mm$exposure_a_col %||% mm$bmi_col %||% "Frailty_Score")[1L]
  col_b <- as.character(mm$exposure_b_col %||% mm$depression_score_col %||% "Depression_Score")[1L]
  d <- data
  d[[id_col]] <- as.character(.mm_tex_plain(d[[id_col]]))
  d[[wave_col]] <- as.integer(suppressWarnings(as.numeric(.mm_tex_plain(d[[wave_col]]))))
  if (!is.null(id_keep)) d <- d[d[[id_col]] %in% as.character(id_keep), , drop = FALSE]
  built <- .mm_build_joint_matrix(d, id_col, wave_col, as.integer(waves), col_a, col_b)
  mat <- built$mat
  keep <- stats::complete.cases(mat)
  mat2 <- mat[keep, , drop = FALSE]
  ids2 <- built$id[keep]
  if (nrow(mat2) < 30L) return(NULL)
  mat_z <- scale(mat2)
  mat_z[!is.finite(mat_z)] <- 0
  min_prop <- suppressWarnings(as.numeric(mm$min_cluster_prop %||% 0.05)[1L])
  k_cand <- as.integer(mm$kml3d_k_candidates %||% 2:8)
  if (!is.null(k_fixed) && is.finite(as.integer(k_fixed)[1L])) {
    set.seed(as.integer(seed)[1L] + as.integer(k_fixed)[1L])
    km <- stats::kmeans(mat_z, centers = as.integer(k_fixed)[1L], nstart = 25L, iter.max = 100L)
    cl <- km$cluster
    best_k <- as.integer(k_fixed)[1L]
  } else {
    ch_best <- -Inf; best_k <- NA_integer_; cl <- NULL
    for (k in k_cand) {
      set.seed(as.integer(seed)[1L] + k)
      km <- tryCatch(stats::kmeans(mat_z, centers = k, nstart = 25L, iter.max = 100L), error = function(e) NULL)
      if (is.null(km)) next
      prop <- min(tabulate(km$cluster, nbins = k)) / length(km$cluster)
      ch <- .mm_calinski_harabasz(mat_z, km$cluster)
      ok <- is.finite(ch) && prop >= min_prop
      if (isTRUE(ok) && ch > ch_best) {
        ch_best <- ch; best_k <- k; cl <- km$cluster
      }
    }
    if (is.null(cl)) return(NULL)
  }
  data.frame(
    ID = as.character(ids2),
    cluster = paste0("Group", as.integer(cl)),
    k = best_k,
    stringsAsFactors = FALSE
  )
}

# 对齐手写 FixedK4：基线虚弱×抑郁阈值四分组（Neither / Frailty only / Depression only / Both）
.mm_tex_fixedk_baseline4 <- function(data, mm, id_col, waves) {
  wave_col <- as.character(mm$wave_col %||% "wave")[1L]
  fr <- as.character(mm$exposure_a_col %||% mm$bmi_col %||% "Frailty_Score")[1L]
  dep <- as.character(mm$exposure_b_col %||% mm$depression_score_col %||% "Depression_Score")[1L]
  fr_cut <- suppressWarnings(as.numeric(mm$bmi_cutoff %||% 0.25)[1L])
  dep_cut <- suppressWarnings(as.numeric(mm$depression_cutoff %||% 10)[1L])
  base_w <- as.integer(mm$baseline_wave %||% waves[1L])[1L]
  d <- data
  d[[id_col]] <- as.character(.mm_tex_plain(d[[id_col]]))
  d[[wave_col]] <- as.integer(suppressWarnings(as.numeric(.mm_tex_plain(d[[wave_col]]))))
  bl <- d[d[[wave_col]] == base_w, c(id_col, fr, dep), drop = FALSE]
  bl <- bl[!duplicated(bl[[id_col]]), , drop = FALSE]
  fs <- suppressWarnings(as.numeric(.mm_tex_plain(bl[[fr]])))
  ds <- suppressWarnings(as.numeric(.mm_tex_plain(bl[[dep]])))
  g <- ifelse(
    is.na(fs) | is.na(ds), NA_character_,
    ifelse(fs >= fr_cut & ds >= dep_cut, "Both",
           ifelse(fs >= fr_cut & ds < dep_cut, "Frailty only",
                  ifelse(fs < fr_cut & ds >= dep_cut, "Depression only", "Neither")))
  )
  ok <- !is.na(g)
  data.frame(
    ID = bl[[id_col]][ok],
    cluster = g[ok],
    k = 4L,
    stringsAsFactors = FALSE
  )
}

.mm_tex_pick_ref <- function(membership, data, mm, id_col) {
  # 参考簇：平均 frailty+depression 最低（对齐手写按 mean 排序取 first）
  wave_col <- as.character(mm$wave_col %||% "wave")[1L]
  fr <- as.character(mm$exposure_a_col %||% "Frailty_Score")[1L]
  dep <- as.character(mm$exposure_b_col %||% "Depression_Score")[1L]
  d <- data
  d[[id_col]] <- as.character(.mm_tex_plain(d[[id_col]]))
  m <- merge(d, membership, by.x = id_col, by.y = "ID", all.y = FALSE)
  if (!fr %in% names(m) || !dep %in% names(m)) return(levels(factor(membership$cluster))[1L])
  agg <- stats::aggregate(
    cbind(as.numeric(.mm_tex_plain(m[[fr]])), as.numeric(.mm_tex_plain(m[[dep]]))),
    by = list(cluster = m$cluster),
    FUN = function(z) mean(z, na.rm = TRUE)
  )
  names(agg)[2:3] <- c("mf", "md")
  agg <- agg[order(agg$mf, agg$md), , drop = FALSE]
  as.character(agg$cluster[1L])
}

.mm_tex_run_gee <- function(data, membership, analysis_name, mm, bl, id_col, out_subdir,
                            ref_override = NULL) {
  if (!exists(".mm_gee_prepare_analysis_data", mode = "function")) {
    source(file.path("Blocks", "44_multimorbidity", "00_mm_gee_helpers.R"), local = FALSE)
  }
  if (!requireNamespace("geepack", quietly = TRUE)) return(NULL)
  suppressPackageStartupMessages(library(geepack))

  out_col <- as.character(bl$outcome_col %||% "Sarcopenia")[1L]
  time_col <- as.character(bl$time_col %||% mm$wave_col %||% "wave")[1L]
  fam <- as.character(bl$family %||% "binomial")[1L]
  # 对齐手写 gee_part：Crude / Model1=Edu+HTN / Model2=+DM
  cov_m2 <- as.character(bl$traj_covariates_m1 %||% c("Education", "Hypertension"))
  cov_m3 <- as.character(bl$traj_covariates_m2 %||% c("Education", "Hypertension", "Diabetes"))

  d <- data
  d[[id_col]] <- as.character(.mm_tex_plain(d[[id_col]]))
  mem <- membership
  names(mem)[1:2] <- c("ID", "cluster")
  d <- merge(d, mem[, c("ID", "cluster")], by.x = id_col, by.y = "ID", all.x = TRUE)
  d <- d[!is.na(d$cluster), , drop = FALSE]

  # 与主轨迹 GEE 相同：结局仅 followup 波
  if (is.null(bl$followup_waves) && is.null(mm$followup_waves)) {
    wv <- as.integer(mm$waves %||% integer(0))
    bw <- as.integer(mm$baseline_wave %||% NA_integer_)[1L]
    if (length(wv) && is.finite(bw)) bl$followup_waves <- setdiff(wv, bw)
  }

  prep <- .mm_gee_prepare_analysis_data(
    d, mm, bl, out_col, time_col, id_col,
    cov_names = unique(c(cov_m2, cov_m3, "Gender", "Age", "Education", "Race"))
  )
  d2 <- prep$data
  time_use <- prep$time_col
  if (!is.null(ref_override) && nzchar(as.character(ref_override)[1L]) &&
      as.character(ref_override)[1L] %in% as.character(d2$cluster)) {
    ref <- as.character(ref_override)[1L]
  } else {
    ref <- .mm_tex_pick_ref(mem, data, mm, id_col)
  }
  d2$cluster <- factor(as.character(d2$cluster))
  if (ref %in% levels(d2$cluster)) d2$cluster <- stats::relevel(d2$cluster, ref = ref)

  mapn <- function(v) {
    v <- as.character(v)
    v <- ifelse(grepl("_bl$", v), v, paste0(v, "_bl"))
    v[v %in% names(d2)]
  }
  cov_lists <- list(
    Model1 = character(0),
    Model2 = mapn(cov_m2),
    Model3 = unique(c(mapn(cov_m2), mapn(cov_m3)))
  )
  # 对齐手写 gee_part：各模型按自身公式 complete.cases
  tab <- .mm_gee_fit_models(
    d2, out_col, "cluster", time_use, id_col, cov_lists, fam,
    lock_on = NULL, export_or = identical(fam, "binomial"), ref_level = ref
  )
  if (is.null(tab)) return(NULL)
  tab$Analysis <- analysis_name
  tab$ref_cluster <- ref
  dir.create(out_subdir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(tab, file.path(out_subdir, "gee_Table_Joint_Trajectory.csv"), row.names = FALSE)
  utils::write.csv(mem, file.path(out_subdir, "membership.csv"), row.names = FALSE)
  tab
}

.mm_tex_subgroup_traj <- function(data, membership, mm, bl, id_col, out_dir, fig_dir, strata) {
  if (!requireNamespace("geepack", quietly = TRUE)) return(NULL)
  suppressPackageStartupMessages(library(geepack))
  out_col <- as.character(bl$outcome_col %||% "Sarcopenia")[1L]
  time_col <- as.character(bl$time_col %||% mm$wave_col %||% "wave")[1L]
  fam <- as.character(bl$family %||% "binomial")[1L]
  fam_obj <- if (identical(fam, "binomial")) stats::binomial(link = "logit") else stats::gaussian()

  d <- data
  d[[id_col]] <- as.character(.mm_tex_plain(d[[id_col]]))
  mem <- membership
  names(mem)[1:2] <- c("ID", "cluster")
  d <- merge(d, mem[, c("ID", "cluster")], by.x = id_col, by.y = "ID", all.x = TRUE)
  d <- d[!is.na(d$cluster), , drop = FALSE]

  # 基线分层变量
  bl_cfg <- bl
  bl_cfg$covariates_from_baseline <- TRUE
  prep <- .mm_gee_prepare_analysis_data(
    d, mm, bl_cfg, out_col, time_col, id_col,
    cov_names = unique(c(strata, "Education", "Gender", "Age"))
  )
  d2 <- prep$data
  time_use <- prep$time_col
  ref <- .mm_tex_pick_ref(mem, data, mm, id_col)
  d2$cluster <- stats::relevel(factor(as.character(d2$cluster)), ref = ref)

  rows <- list()
  for (sv0 in strata) {
    sv <- if (paste0(sv0, "_bl") %in% names(d2)) paste0(sv0, "_bl") else sv0
    if (identical(sv0, "Age_group") && !sv %in% names(d2)) {
      age_col <- if ("Age_bl" %in% names(d2)) "Age_bl" else if ("Age" %in% names(d2)) "Age" else NA
      if (!is.na(age_col)) {
        d2$Age_group_bl <- ifelse(as.numeric(d2[[age_col]]) >= 65, "Age>=65", "Age<65")
        sv <- "Age_group_bl"
      }
    }
    if (!sv %in% names(d2)) next
    for (lv in unique(stats::na.omit(as.character(d2[[sv]])))) {
      sub <- d2[as.character(d2[[sv]]) == lv, , drop = FALSE]
      if (nrow(sub) < 30L || length(unique(sub[[id_col]])) < 10L) next
      need <- c(out_col, id_col, "cluster", time_use)
      sub <- sub[stats::complete.cases(sub[, need]), , drop = FALSE]
      if (nlevels(droplevels(factor(sub$cluster))) < 2L) next
      sub <- sub[order(sub[[id_col]]), , drop = FALSE]
      sub$.gee_id <- as.integer(factor(as.character(sub[[id_col]])))
      form <- stats::as.formula(paste(out_col, "~ cluster +", time_use))
      fit <- tryCatch(
        geepack::geeglm(form, data = sub, id = sub$.gee_id, family = fam_obj, corstr = "exchangeable"),
        error = function(e) NULL
      )
      if (is.null(fit)) next
      sm <- summary(fit)$coefficients
      se <- sm[, "Std.err"]
      tab <- data.frame(
        stratum_var = sv, stratum_level = lv,
        term = rownames(sm), beta = sm[, "Estimate"], se = se,
        lo95 = sm[, "Estimate"] - 1.96 * se,
        hi95 = sm[, "Estimate"] + 1.96 * se,
        p = sm[, "Pr(>|W|)"],
        n = nrow(sub), n_id = length(unique(sub[[id_col]])),
        stringsAsFactors = FALSE
      )
      if (identical(fam, "binomial")) {
        tab$OR <- exp(tab$beta)
        tab$OR_lo <- exp(tab$lo95)
        tab$OR_hi <- exp(tab$hi95)
      }
      rows[[paste(sv, lv)]] <- tab
    }
  }
  if (!length(rows)) return(NULL)
  res <- do.call(rbind, rows)
  utils::write.csv(res, file.path(out_dir, "Table_Trajectory_Subgroup_GEE.csv"), row.names = FALSE)

  res
}

block_multimorbidity_trajectory_extensions <- function(ctx, ...) {
  mm <- ctx$config$multimorbidity %||% list()
  bl <- ctx$config$multimorbidity_gee %||% list()
  tex <- mm$trajectory_extensions %||% list()
  data <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(data)) stop("trajectory_extensions: 无数据", call. = FALSE)

  id_col <- as.character(mm$id_col %||% ctx$config$data$id_column %||% "ID")[1L]
  cl_col <- as.character(mm$trajectory_cluster_col %||% "trajectory_cluster")[1L]
  waves <- as.integer(mm$waves %||% 1:3)
  seed <- as.integer(mm$kml3d_seed %||% 20260331L)[1L]
  out_root <- file.path(ctx$config$project$output_dir %||% "Output", "Tables", "Trajectory_Extensions")
  fig_dir <- file.path(ctx$config$project$output_dir %||% "Output", "Figures", "pdf")
  dir.create(out_root, recursive = TRUE, showWarnings = FALSE)
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  # 主分析 membership
  if (!cl_col %in% names(data)) {
    stop("trajectory_extensions: 缺 ", cl_col, "；请先跑 kml3d", call. = FALSE)
  }
  main_mem <- unique(data.frame(
    ID = as.character(.mm_tex_plain(data[[id_col]])),
    cluster = as.character(data[[cl_col]]),
    stringsAsFactors = FALSE
  ))
  main_mem <- main_mem[!is.na(main_mem$cluster), , drop = FALSE]

  all_tabs <- list()

  # Main（再导出一份标准目录，便于对照手写 GEE_MainAnalysis）
  if (isTRUE(tex$export_main %||% TRUE)) {
    t0 <- .mm_tex_run_gee(
      data, main_mem, "Main Analysis", mm, bl, id_col,
      file.path(out_root, "GEE_MainAnalysis")
    )
    if (!is.null(t0)) all_tabs[["Main"]] <- t0
  }

  # Secondary age
  if (isTRUE(tex$secondary_age %||% TRUE)) {
    # 需要 Age 基线
    d_age <- data
    d_age[[id_col]] <- as.character(.mm_tex_plain(d_age[[id_col]]))
    wave_col <- as.character(mm$wave_col %||% "wave")[1L]
    base_w <- as.integer(mm$baseline_wave %||% waves[1L])[1L]
    if ("Age" %in% names(d_age)) {
      bl_age <- d_age[as.integer(suppressWarnings(as.numeric(.mm_tex_plain(d_age[[wave_col]])))) == base_w,
                      c(id_col, "Age"), drop = FALSE]
      bl_age <- bl_age[!duplicated(bl_age[[id_col]]), ]
      names(bl_age) <- c("ID", "Age_bl")
      bl_age$Age_bl <- suppressWarnings(as.numeric(.mm_tex_plain(bl_age$Age_bl)))
      ids_lt <- bl_age$ID[is.finite(bl_age$Age_bl) & bl_age$Age_bl < 65]
      ids_ge <- bl_age$ID[is.finite(bl_age$Age_bl) & bl_age$Age_bl >= 65]
      if (length(ids_lt)) {
        t1 <- .mm_tex_run_gee(
          data[as.character(.mm_tex_plain(data[[id_col]])) %in% ids_lt, , drop = FALSE],
          main_mem[main_mem$ID %in% ids_lt, , drop = FALSE],
          "Secondary analysis (age <65)", mm, bl, id_col,
          file.path(out_root, "GEE_SecondaryAnalysis_LT65")
        )
        if (!is.null(t1)) all_tabs[["LT65"]] <- t1
      }
      if (length(ids_ge)) {
        t2 <- .mm_tex_run_gee(
          data[as.character(.mm_tex_plain(data[[id_col]])) %in% ids_ge, , drop = FALSE],
          main_mem[main_mem$ID %in% ids_ge, , drop = FALSE],
          "Secondary analysis (age >=65)", mm, bl, id_col,
          file.path(out_root, "GEE_SecondaryAnalysis_GE65")
        )
        if (!is.null(t2)) all_tabs[["GE65"]] <- t2
      }
    }
  }

  # Fixed k：默认对齐手写 = 基线四分组；mode="kmeans" 才做固定 k 重聚类
  fk_mode <- tolower(as.character(tex$fixed_k_mode %||% "baseline4")[1L])
  fk <- as.integer(tex$fixed_k %||% mm$fixed_k_sensitivity %||% 4L)[1L]
  if (identical(fk_mode, "baseline4") || identical(fk_mode, "baseline_four")) {
    mem_k <- .mm_tex_fixedk_baseline4(data, mm, id_col, waves)
    if (!is.null(mem_k) && nrow(mem_k)) {
      t3 <- .mm_tex_run_gee(
        data, mem_k,
        paste0("Sensitivity analysis (fixed k=", fk, " joint clustering)"),
        mm, bl, id_col, file.path(out_root, paste0("GEE_Sensitivity_FixedK", fk)),
        ref_override = "Neither"
      )
      if (!is.null(t3)) all_tabs[[paste0("FixedK", fk)]] <- t3
    }
  } else if (is.finite(fk) && fk >= 2L) {
    mem_k <- .mm_tex_cluster_once(data, mm, id_col, waves, k_fixed = fk, seed = seed)
    if (!is.null(mem_k)) {
      t3 <- .mm_tex_run_gee(
        data, mem_k, paste0("Sensitivity analysis (fixed k=", fk, " kmeans)"),
        mm, bl, id_col, file.path(out_root, paste0("GEE_Sensitivity_FixedK", fk))
      )
      if (!is.null(t3)) all_tabs[[paste0("FixedK", fk)]] <- t3
    }
  }

  # Jackknife 80%
  if (isTRUE(tex$jackknife80 %||% TRUE)) {
    set.seed(seed + 791L)
    ids <- unique(as.character(.mm_tex_plain(data[[id_col]])))
    keep <- sample(ids, size = max(2L, floor(0.8 * length(ids))))
    mem_jk <- .mm_tex_cluster_once(data, mm, id_col, waves, k_fixed = NULL, seed = seed + 791L, id_keep = keep)
    if (!is.null(mem_jk)) {
      t4 <- .mm_tex_run_gee(
        data[as.character(.mm_tex_plain(data[[id_col]])) %in% keep, , drop = FALSE],
        mem_jk, "Secondary sensitivity (80% subsample re-cluster)",
        mm, bl, id_col, file.path(out_root, "GEE_SecondarySensitivity_80pctRecluster")
      )
      if (!is.null(t4)) all_tabs[["Jackknife80"]] <- t4
    }
  }

  # Low education only（优先 Education_bl；续跑时 Gender/Education 原列可能已被 _bl 替换）
  if (isTRUE(tex$low_edu_only %||% TRUE)) {
    edu_col <- if ("Education_bl" %in% names(data)) "Education_bl" else if ("Education" %in% names(data)) "Education" else NA_character_
    if (!is.na(edu_col)) {
      wave_col <- as.character(mm$wave_col %||% "wave")[1L]
      base_w <- as.integer(mm$baseline_wave %||% waves[1L])[1L]
      if (identical(edu_col, "Education_bl")) {
        edu <- data[!duplicated(as.character(.mm_tex_plain(data[[id_col]]))), c(id_col, edu_col), drop = FALSE]
      } else {
        edu <- data[as.integer(suppressWarnings(as.numeric(.mm_tex_plain(data[[wave_col]])))) == base_w,
                    c(id_col, edu_col), drop = FALSE]
        edu <- edu[!duplicated(as.character(.mm_tex_plain(edu[[id_col]]))), ]
      }
      edu_chr <- tolower(trimws(as.character(.mm_tex_plain(edu[[edu_col]]))))
      ids_low <- as.character(.mm_tex_plain(edu[[id_col]]))[grepl("below high school", edu_chr)]
      if (length(ids_low)) {
        # 亚组内 Education 无变异，勿再进模型
        bl_low <- bl
        bl_low$traj_covariates_m1 <- setdiff(as.character(bl$traj_covariates_m1 %||% c("Education", "Hypertension")), "Education")
        bl_low$traj_covariates_m2 <- setdiff(as.character(bl$traj_covariates_m2 %||% c("Education", "Hypertension", "Diabetes")), "Education")
        t5 <- .mm_tex_run_gee(
          data[as.character(.mm_tex_plain(data[[id_col]])) %in% ids_low, , drop = FALSE],
          main_mem[main_mem$ID %in% ids_low, , drop = FALSE],
          "Sensitivity analysis (Below High School only)",
          mm, bl_low, id_col, file.path(out_root, "GEE_Sensitivity_LowEduOnly")
        )
        if (!is.null(t5)) all_tabs[["LowEdu"]] <- t5
      }
    }
  }

  # Female only
  if (isTRUE(tex$female_only %||% FALSE)) {
    g_col <- if ("Gender_bl" %in% names(data)) "Gender_bl" else if ("Gender" %in% names(data)) "Gender" else NA_character_
    if (!is.na(g_col)) {
      wave_col <- as.character(mm$wave_col %||% "wave")[1L]
      base_w <- as.integer(mm$baseline_wave %||% waves[1L])[1L]
      if (identical(g_col, "Gender_bl")) {
        g <- data[!duplicated(as.character(.mm_tex_plain(data[[id_col]]))), c(id_col, g_col), drop = FALSE]
      } else {
        g <- data[as.integer(suppressWarnings(as.numeric(.mm_tex_plain(data[[wave_col]])))) == base_w,
                  c(id_col, g_col), drop = FALSE]
        g <- g[!duplicated(as.character(.mm_tex_plain(g[[id_col]]))), ]
      }
      g_chr <- tolower(trimws(as.character(.mm_tex_plain(g[[g_col]]))))
      ids_f <- as.character(.mm_tex_plain(g[[id_col]]))[grepl("female|女", g_chr)]
      if (length(ids_f)) {
        t6 <- .mm_tex_run_gee(
          data[as.character(.mm_tex_plain(data[[id_col]])) %in% ids_f, , drop = FALSE],
          main_mem[main_mem$ID %in% ids_f, , drop = FALSE],
          "Sensitivity analysis (Female only)",
          mm, bl, id_col, file.path(out_root, "GEE_Sensitivity_FemaleOnly")
        )
        if (!is.null(t6)) all_tabs[["Female"]] <- t6
      }
    }
  }

  if (length(all_tabs)) {
    combined <- do.call(rbind, all_tabs)
    utils::write.csv(combined, file.path(out_root, "Combined_GEE_Results.csv"), row.names = FALSE)
    utils::write.csv(
      combined,
      file.path(ctx$config$project$output_dir %||% "Output", "Tables", "Combined_Trajectory_GEE_Results.csv"),
      row.names = FALSE
    )
  }

  # 轨迹簇亚组森林（完整严谨：对齐 step04 forest_plots_complete.R）
  sub_tab <- NULL
  if (isTRUE(tex$subgroup_forest %||% TRUE)) {
    if (!exists(".mm_subgroup_rigorous", mode = "function")) {
      source(file.path("Blocks", "44_multimorbidity", "00_mm_subgroup_rigorous.R"), local = FALSE)
    }
    if (!exists(".mm_plot_subgroup_forest_rigorous", mode = "function")) {
      source(file.path("Blocks", "44_multimorbidity", "00_mm_handstyle_plots.R"), local = FALSE)
    }
    # 续跑时 Gender/Education 可能只剩 _bl：rigorous 内部会从原列或 _bl 补齐
    # 为尽量还原手写，优先用原始 AfterMI（若仍在 ctx 外，则用当前 data）
    data_sg <- data
    fig_dirs <- if (exists(".mm_hs_fig_dirs", mode = "function")) .mm_hs_fig_dirs(ctx) else fig_dir
    sg_out <- .mm_subgroup_rigorous(
      data_sg, main_mem, mm, bl, id_col, out_root,
      fig_dirs = fig_dirs,
      cohort = as.character(ctx$config$project$database %||% "CHARLS")[1L]
    )
    if (!is.null(sg_out)) sub_tab <- sg_out$clean
  }

  # 各扩展分析 Fig3 森林图写入对应子目录
  if (exists(".mm_plot_traj_fig3_forest", mode = "function") && length(all_tabs)) {
    cohort <- as.character(ctx$config$project$database %||% "CHARLS")[1L]
    for (nm in names(all_tabs)) {
      subdir <- file.path(out_root, switch(
        nm,
        LT65 = "GEE_SecondaryAnalysis_LT65",
        GE65 = "GEE_SecondaryAnalysis_GE65",
        FixedK4 = "GEE_Sensitivity_FixedK4",
        Jackknife80 = "GEE_SecondarySensitivity_80pctRecluster",
        LowEdu = "GEE_Sensitivity_LowEduOnly",
        Female = "GEE_Sensitivity_FemaleOnly",
        Main = "GEE_MainAnalysis",
        nm
      ))
      if (!dir.exists(subdir)) next
      lab <- as.character(all_tabs[[nm]]$Analysis[1] %||% nm)
      ref0 <- as.character(all_tabs[[nm]]$ref_cluster[1] %||% NA)
      .mm_plot_traj_fig3_forest(
        all_tabs[[nm]], "cluster", c(subdir, fig_dir),
        cohort = cohort, analysis_label = lab, ref_lab = ref0
      )
    }
  }

  ctx$results$multimorbidity_trajectory_extensions <- list(
    analyses = names(all_tabs),
    combined = if (length(all_tabs)) do.call(rbind, all_tabs) else NULL,
    subgroup = sub_tab,
    output_dir = out_root
  )
  cli::cli_alert_success(
    "轨迹扩展完成（analyses={paste(names(all_tabs), collapse=', ')}; subgroup={!is.null(sub_tab)}）"
  )
  ctx
}

register_block(
  "multimorbidity_trajectory_extensions",
  block_multimorbidity_trajectory_extensions,
  "轨迹二次/敏感性/亚组扩展"
)
