###############################################################################
#  轨迹簇亚组 GEE — 对齐手写 step04 forest_plots_complete.R（严谨版）
###############################################################################

.mm_sg_to01 <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.numeric(x) || is.integer(x)) {
    return(ifelse(x %in% 1, 1, ifelse(x %in% c(0, 2), 0, NA_real_)))
  }
  x_chr <- tolower(trimws(as.character(x)))
  x_chr[x_chr %in% c("", "na", "nan", "null")] <- NA
  ifelse(grepl("^yes$|^1$|^true$|sarcopenia|^是$|^有$", x_chr), 1,
         ifelse(grepl("^no$|^0$|^2$|^false$|normal|non-sarcopenia|^否$|^无$", x_chr), 0,
                suppressWarnings(as.numeric(x_chr))))
}

.mm_sg_yesno <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.numeric(x) || is.integer(x)) {
    return(ifelse(x %in% 1, "Yes", ifelse(x %in% c(0, 2), "No", NA_character_)))
  }
  x_chr <- tolower(trimws(as.character(x)))
  x_chr[x_chr %in% c("", "na", "nan", "null")] <- NA
  ifelse(x_chr %in% c("1", "yes", "y", "true", "是", "有"), "Yes",
         ifelse(x_chr %in% c("0", "2", "no", "n", "false", "否", "无"), "No",
                ifelse(is.na(x_chr), NA_character_, trimws(as.character(x)))))
}

.mm_sg_gender <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.numeric(x) || is.integer(x)) {
    return(ifelse(x %in% 1, "Male", ifelse(x %in% 2, "Female", NA_character_)))
  }
  x_chr <- tolower(trimws(as.character(x)))
  ifelse(x_chr %in% c("1", "male", "m"), "Male",
         ifelse(x_chr %in% c("2", "female", "famale", "f", "女"), "Female",
                ifelse(is.na(x_chr) | !nzchar(x_chr), NA_character_, trimws(as.character(x)))))
}

.mm_sg_plain <- function(x) {
  if (inherits(x, c("haven_labelled", "haven_labelled_spss"))) {
    if (requireNamespace("haven", quietly = TRUE)) x <- haven::zap_labels(x)
    else {
      attr(x, "labels") <- NULL
      class(x) <- setdiff(class(x), c("haven_labelled", "haven_labelled_spss"))
    }
  }
  x
}

.mm_sg_find <- function(df, candidates) {
  hit <- candidates[candidates %in% names(df)]
  if (!length(hit)) NA_character_ else hit[[1L]]
}

.mm_sg_drop_const <- function(df, vars) {
  vars[vapply(vars, function(v) {
    v %in% names(df) && length(unique(stats::na.omit(df[[v]]))) > 1L
  }, logical(1))]
}

.mm_sg_extract <- function(fit, exponentiate = TRUE) {
  co <- summary(fit)$coefficients
  out <- data.frame(
    term = rownames(co),
    estimate = co[, 1],
    std.error = co[, 2],
    p.value = co[, ncol(co)],
    stringsAsFactors = FALSE
  )
  out$conf.low <- out$estimate - 1.96 * out$std.error
  out$conf.high <- out$estimate + 1.96 * out$std.error
  if (isTRUE(exponentiate)) {
    out$estimate_exp <- exp(out$estimate)
    out$conf.low_exp <- exp(out$conf.low)
    out$conf.high_exp <- exp(out$conf.high)
  }
  out
}

.mm_sg_wald_p <- function(fit, pattern = "Joint_Cluster_fct.*:") {
  cf <- stats::coef(fit)
  V <- tryCatch(stats::vcov(fit), error = function(e) NULL)
  if (is.null(V)) return(NA_real_)
  idx <- grep(pattern, names(cf))
  if (!length(idx)) return(NA_real_)
  b <- cf[idx]
  VV <- V[idx, idx, drop = FALSE]
  tryCatch({
    W <- as.numeric(t(b) %*% solve(VV) %*% b)
    1 - stats::pchisq(W, df = length(b))
  }, error = function(e) NA_real_)
}

.mm_sg_estimable <- function(ds, exposure_var, outcome_var,
                             min_rows = 10L, min_ids = 10L,
                             min_outcome_n = 5L, min_cell_n = 3L) {
  if (nrow(ds) < min_rows) return(list(ok = FALSE, reason = paste0("nrow<", min_rows)))
  if (length(unique(ds$ID)) < min_ids) return(list(ok = FALSE, reason = paste0("ID<", min_ids)))
  ytab <- table(ds[[outcome_var]])
  if (length(ytab) < 2L) return(list(ok = FALSE, reason = "only_one_outcome_class"))
  if (any(ytab < min_outcome_n)) return(list(ok = FALSE, reason = paste0("outcome_count<", min_outcome_n)))
  xtab <- table(ds[[exposure_var]], ds[[outcome_var]])
  if (nrow(xtab) < 2L || ncol(xtab) < 2L) {
    return(list(ok = FALSE, reason = "cluster_or_outcome_has_single_level"))
  }
  if (any(xtab == 0)) return(list(ok = FALSE, reason = "zero_cell_in_cluster_by_outcome"))
  if (min(xtab) < min_cell_n) return(list(ok = FALSE, reason = paste0("cell_n<", min_cell_n)))
  list(ok = TRUE, reason = NA_character_)
}

.mm_sg_cluster_labs <- function(membership, data, mm, id_col) {
  # membership: ID, cluster (Group1/Group2 或数字)
  wave_col <- as.character(mm$wave_col %||% "wave")[1L]
  fr <- as.character(mm$exposure_a_col %||% mm$bmi_col %||% "Frailty_Score")[1L]
  dep <- as.character(mm$exposure_b_col %||% mm$depression_score_col %||% "Depression_Score")[1L]
  fr_cut <- suppressWarnings(as.numeric(mm$bmi_cutoff %||% 0.25)[1L])
  dep_cut <- suppressWarnings(as.numeric(mm$depression_cutoff %||% 10)[1L])
  d <- data
  d[[id_col]] <- as.character(.mm_sg_plain(d[[id_col]]))
  mem <- membership
  names(mem)[1:2] <- c("ID", "cluster")
  m <- merge(d, mem, by.x = id_col, by.y = "ID", all.y = FALSE)
  if (!fr %in% names(m) || !dep %in% names(m)) {
    labs <- unique(as.character(mem$cluster))
    return(data.frame(
      Cluster = labs,
      Joint_Trajectory_Group = labs,
      Joint_Severity = seq_along(labs),
      stringsAsFactors = FALSE
    ))
  }
  agg <- stats::aggregate(
    cbind(as.numeric(.mm_sg_plain(m[[fr]])), as.numeric(.mm_sg_plain(m[[dep]]))),
    by = list(cluster = as.character(m$cluster)),
    FUN = function(z) mean(z, na.rm = TRUE)
  )
  names(agg)[2:3] <- c("mean_fr", "mean_dep")
  agg <- agg[order(agg$mean_fr, agg$mean_dep), , drop = FALSE]
  fr_lev <- ifelse(agg$mean_fr >= fr_cut, "Frailty", "Non Frailty")
  dep_lev <- ifelse(agg$mean_dep >= dep_cut, "Depression", "Non Depression")
  gname <- ifelse(
    fr_lev == "Non Frailty" & dep_lev == "Non Depression", "Non Depression, Non Frailty",
    ifelse(fr_lev == "Non Frailty" & dep_lev == "Depression", "Depression only",
    ifelse(fr_lev == "Frailty" & dep_lev == "Non Depression", "Frailty only",
           "Both Depression and Frailty"))
  )
  data.frame(
    Cluster = as.character(agg$cluster),
    Joint_Trajectory_Group = gname,
    Joint_Severity = seq_len(nrow(agg)),
    stringsAsFactors = FALSE
  )
}

#' 严谨轨迹簇亚组分析（对齐 step04）
.mm_subgroup_rigorous <- function(data, membership, mm, bl, id_col, out_dir,
                                  fig_dirs = NULL, cohort = "CHARLS") {
  if (!requireNamespace("geepack", quietly = TRUE)) return(NULL)
  suppressPackageStartupMessages(library(geepack))

  wave_col <- as.character(mm$wave_col %||% "wave")[1L]
  out_col0 <- as.character(bl$outcome_col %||% "Sarcopenia")[1L]
  baseline_wave <- as.integer(mm$baseline_wave %||% mm$waves[1L])[1L]
  waves_all <- as.integer(mm$waves %||% sort(unique(stats::na.omit(as.integer(.mm_sg_plain(data[[wave_col]]))))))
  follow_waves <- as.integer(mm$followup_waves %||% bl$followup_waves %||%
                               setdiff(waves_all, baseline_wave))
  if (!length(follow_waves)) follow_waves <- setdiff(waves_all, baseline_wave)

  min_total_rows <- 10L; min_total_ids <- 10L
  min_rows_per_level <- 10L; min_ids_per_level <- 10L
  min_outcome_n <- 5L; min_cell_n <- 3L
  plot_or_min <- 0.05; plot_or_max <- 5

  # ---- 整理 long + baseline ----
  d <- as.data.frame(data)
  d[[id_col]] <- as.character(.mm_sg_plain(d[[id_col]]))
  d[[wave_col]] <- as.integer(suppressWarnings(as.numeric(.mm_sg_plain(d[[wave_col]]))))

  age_var <- .mm_sg_find(d, c("Age", "age"))
  disease_var <- .mm_sg_find(d, c(out_col0, "Sarcopenia", "disease"))
  gender_var <- .mm_sg_find(d, c("Gender", "Sex", "gender", "Gender_bl"))
  edu_var <- .mm_sg_find(d, c("Education", "education", "Education_bl"))
  mar_var <- .mm_sg_find(d, c("Marital_status", "Marital_Status", "Marital", "Marital_bl"))
  htn_var <- .mm_sg_find(d, c("Hypertension", "Hypertension_bl"))
  dm_var <- .mm_sg_find(d, c("Diabetes", "Diabetes_bl"))
  cancer_var <- .mm_sg_find(d, c("Cancer", "Cancer_bl"))
  smoke_var <- .mm_sg_find(d, c("Smoken", "Smoking", "Smoking_status", "Smoking_bl"))
  drink_var <- .mm_sg_find(d, c("Alcohol_drinking", "Drinking_status", "Drinking_bl"))

  getc <- function(v) if (is.na(v) || !v %in% names(d)) NULL else .mm_sg_plain(d[[v]])

  dat <- data.frame(
    ID = d[[id_col]],
    wave = d[[wave_col]],
    Age = if (!is.null(getc(age_var))) suppressWarnings(as.numeric(getc(age_var))) else NA_real_,
    sarcopenia = if (!is.null(getc(disease_var))) .mm_sg_to01(getc(disease_var)) else NA_real_,
    Gender = if (!is.null(getc(gender_var))) .mm_sg_gender(getc(gender_var)) else NA_character_,
    Education = if (!is.null(getc(edu_var))) trimws(as.character(getc(edu_var))) else NA_character_,
    Marital_status = if (!is.null(getc(mar_var))) trimws(as.character(getc(mar_var))) else NA_character_,
    Hypertension = if (!is.null(getc(htn_var))) .mm_sg_yesno(getc(htn_var)) else NA_character_,
    Diabetes = if (!is.null(getc(dm_var))) .mm_sg_yesno(getc(dm_var)) else NA_character_,
    Cancer = if (!is.null(getc(cancer_var))) .mm_sg_yesno(getc(cancer_var)) else NA_character_,
    Smoken = if (!is.null(getc(smoke_var))) .mm_sg_yesno(getc(smoke_var)) else NA_character_,
    Alcohol_drinking = if (!is.null(getc(drink_var))) .mm_sg_yesno(getc(drink_var)) else NA_character_,
    stringsAsFactors = FALSE
  )
  dat$Education[dat$Education %in% c("", "NA", "Na", "na")] <- NA
  dat$Marital_status[dat$Marital_status %in% c("", "NA", "Na", "na")] <- NA

  baseline <- dat[dat$wave == baseline_wave, , drop = FALSE]
  baseline <- baseline[!duplicated(baseline$ID), , drop = FALSE]
  baseline$Age_bl <- baseline$Age
  baseline$AgeGroup <- ifelse(baseline$Age < 65, "<65",
                              ifelse(baseline$Age >= 65, ">=65", NA_character_))
  baseline$Gender_bl <- baseline$Gender
  baseline$Education_bl <- baseline$Education
  baseline$Marital_bl <- baseline$Marital_status
  baseline$Hypertension_bl <- baseline$Hypertension
  baseline$Diabetes_bl <- baseline$Diabetes
  baseline$Cancer_bl <- baseline$Cancer
  baseline$Smoking_bl <- baseline$Smoken
  baseline$Drinking_bl <- baseline$Alcohol_drinking
  baseline$sarcopenia_bl <- baseline$sarcopenia
  bl_keep <- c("ID", "Age_bl", "AgeGroup", "Gender_bl", "Education_bl", "Marital_bl",
               "Hypertension_bl", "Diabetes_bl", "Cancer_bl", "Smoking_bl", "Drinking_bl",
               "sarcopenia_bl")
  baseline <- baseline[, bl_keep, drop = FALSE]

  # 若数据已是 _bl 宽表（续跑后），用每人首行补
  if (all(is.na(baseline$Gender_bl)) && "Gender_bl" %in% names(d)) {
    u <- d[!duplicated(d[[id_col]]), , drop = FALSE]
    baseline$Gender_bl <- .mm_sg_gender(u$Gender_bl)[match(baseline$ID, u[[id_col]])]
  }
  for (pair in list(
    c("Education_bl", "Education_bl"), c("Marital_bl", "Marital_status"),
    c("Hypertension_bl", "Hypertension_bl"), c("Diabetes_bl", "Diabetes_bl"),
    c("Cancer_bl", "Cancer_bl"), c("Smoking_bl", "Smoken"), c("Drinking_bl", "Alcohol_drinking"),
    c("Age_bl", "Age")
  )) {
    dest <- pair[1]; src <- pair[2]
    if (all(is.na(baseline[[dest]])) && src %in% names(d)) {
      u <- d[!duplicated(d[[id_col]]), , drop = FALSE]
      if (dest %in% c("Hypertension_bl", "Diabetes_bl", "Cancer_bl", "Smoking_bl", "Drinking_bl")) {
        baseline[[dest]] <- .mm_sg_yesno(u[[src]])[match(baseline$ID, u[[id_col]])]
      } else if (dest == "Age_bl") {
        baseline$Age_bl <- suppressWarnings(as.numeric(.mm_sg_plain(u[[src]])))[match(baseline$ID, u[[id_col]])]
        baseline$AgeGroup <- ifelse(baseline$Age_bl < 65, "<65",
                                    ifelse(baseline$Age_bl >= 65, ">=65", NA_character_))
      } else {
        baseline[[dest]] <- trimws(as.character(.mm_sg_plain(u[[src]])))[match(baseline$ID, u[[id_col]])]
      }
    }
  }

  follow <- dat[dat$wave %in% follow_waves, c("ID", "wave", "sarcopenia"), drop = FALSE]
  follow$time_fu <- match(follow$wave, follow_waves) - 1L

  mem <- membership
  names(mem)[1:2] <- c("ID", "cluster")
  mem$ID <- as.character(mem$ID)
  mem$Joint_Cluster <- as.character(mem$cluster)
  cluster_labs <- .mm_sg_cluster_labs(mem, data, mm, id_col)
  # 参考簇：最低 mean_fr/mean_dep → cluster_labs 第一行
  ref_chr <- as.character(cluster_labs$Cluster[1L])

  analysis_dat <- merge(mem[, c("ID", "Joint_Cluster")], baseline, by = "ID", all.x = TRUE)
  analysis_dat <- merge(analysis_dat, follow, by = "ID", all.x = FALSE)
  analysis_dat <- analysis_dat[!is.na(analysis_dat$sarcopenia), , drop = FALSE]
  analysis_dat$Joint_Cluster_fct <- stats::relevel(
    factor(as.character(analysis_dat$Joint_Cluster)), ref = ref_chr
  )
  for (v in c("AgeGroup", "Gender_bl", "Education_bl", "Marital_bl",
              "Hypertension_bl", "Diabetes_bl", "Cancer_bl", "Smoking_bl", "Drinking_bl")) {
    if (v %in% names(analysis_dat)) {
      if (identical(v, "AgeGroup")) {
        analysis_dat[[v]] <- factor(analysis_dat[[v]], levels = c("<65", ">=65"))
      } else {
        analysis_dat[[v]] <- factor(analysis_dat[[v]])
      }
    }
  }
  analysis_dat <- analysis_dat[order(analysis_dat$ID, analysis_dat$time_fu), , drop = FALSE]

  # 手写当前启用的调整协变量
  base_covariates <- c("Gender_bl", "Education_bl", "Hypertension_bl", "Diabetes_bl", "time_fu")
  # 也允许 config 覆盖
  if (!is.null(bl$subgroup_adjust_covariates)) {
    base_covariates <- as.character(bl$subgroup_adjust_covariates)
  }
  covariates_available <- base_covariates[vapply(base_covariates, function(v) {
    v %in% names(analysis_dat) && sum(!is.na(analysis_dat[[v]])) > 0
  }, logical(1))]

  subgroup_specs <- list(
    list(var = "AgeGroup", label = "Age"),
    list(var = "Gender_bl", label = "Gender"),
    list(var = "Education_bl", label = "Educational status"),
    list(var = "Marital_bl", label = "Marital status"),
    list(var = "Hypertension_bl", label = "Hypertension"),
    list(var = "Diabetes_bl", label = "Diabetes"),
    list(var = "Cancer_bl", label = "Cancer"),
    list(var = "Smoking_bl", label = "Smoking status"),
    list(var = "Drinking_bl", label = "Drinking status")
  )
  if (!is.null(bl$subgroup_specs) && length(bl$subgroup_specs)) {
    # optional override not used for now
  }

  fit_one <- function(varname, varlabel) {
    if (!varname %in% names(analysis_dat)) {
      return(list(results = NULL, excluded = data.frame(
        Variable = varlabel, Subgroup = NA_character_, Reason = "var_missing",
        stringsAsFactors = FALSE
      )))
    }
    d0 <- analysis_dat[!is.na(analysis_dat[[varname]]), , drop = FALSE]
    d0[[varname]] <- droplevels(factor(d0[[varname]]))
    excl <- list(); res <- list()
    if (nrow(d0) < min_total_rows || length(unique(d0$ID)) < min_total_ids) {
      return(list(results = NULL, excluded = data.frame(
        Variable = varlabel, Subgroup = NA_character_,
        Reason = "total_too_small", stringsAsFactors = FALSE
      )))
    }

    adjust_int <- setdiff(covariates_available, varname)
    if (identical(varname, "AgeGroup")) adjust_int <- setdiff(adjust_int, "Age_bl")
    adjust_int <- .mm_sg_drop_const(d0, adjust_int)

    p_int <- NA_real_
    need_int <- unique(c("sarcopenia", "ID", "Joint_Cluster_fct", varname, adjust_int))
    d_int <- d0[, need_int, drop = FALSE]
    d_int <- d_int[stats::complete.cases(d_int), , drop = FALSE]
    if (nrow(d_int) >= min_total_rows && length(unique(d_int$ID)) >= min_total_ids) {
      rhs <- paste(c(paste0("Joint_Cluster_fct * ", varname), adjust_int), collapse = " + ")
      fit_int <- tryCatch(
        geepack::geeglm(
          stats::as.formula(paste("sarcopenia ~", rhs)),
          id = ID, data = d_int, family = stats::binomial(link = "logit"),
          corstr = "exchangeable"
        ),
        error = function(e) NULL
      )
      if (!is.null(fit_int)) p_int <- .mm_sg_wald_p(fit_int)
    }

    for (sg in levels(d0[[varname]])) {
      ds0 <- d0[as.character(d0[[varname]]) == sg, , drop = FALSE]
      ds0 <- droplevels(ds0)
      adjust_sub <- setdiff(covariates_available, varname)
      if (identical(varname, "AgeGroup")) adjust_sub <- setdiff(adjust_sub, "Age_bl")
      adjust_sub <- .mm_sg_drop_const(ds0, adjust_sub)
      need <- unique(c("sarcopenia", "ID", "Joint_Cluster_fct", adjust_sub))
      ds <- ds0[, need, drop = FALSE]
      ds <- ds[stats::complete.cases(ds), , drop = FALSE]
      ds <- droplevels(ds)
      chk <- .mm_sg_estimable(ds, "Joint_Cluster_fct", "sarcopenia",
                              min_rows_per_level, min_ids_per_level, min_outcome_n, min_cell_n)
      if (!chk$ok) {
        excl[[length(excl) + 1L]] <- data.frame(
          Variable = varlabel, Subgroup = sg, Reason = chk$reason, stringsAsFactors = FALSE
        )
        next
      }
      rhs <- paste(c("Joint_Cluster_fct", adjust_sub), collapse = " + ")
      fit_sub <- tryCatch(
        geepack::geeglm(
          stats::as.formula(paste("sarcopenia ~", rhs)),
          id = ID, data = ds, family = stats::binomial(link = "logit"),
          corstr = "exchangeable"
        ),
        error = function(e) e
      )
      if (inherits(fit_sub, "error")) {
        excl[[length(excl) + 1L]] <- data.frame(
          Variable = varlabel, Subgroup = sg,
          Reason = paste0("model_error: ", fit_sub$message), stringsAsFactors = FALSE
        )
        next
      }
      er <- .mm_sg_extract(fit_sub, TRUE)
      er <- er[grepl("^Joint_Cluster_fct", er$term) & !grepl(":", er$term), , drop = FALSE]
      if (!nrow(er)) next
      er$Cluster <- sub("^Joint_Cluster_fct", "", er$term)
      er$Variable <- varlabel
      er$Subgroup <- as.character(sg)
      er$P_interaction <- p_int
      er$N_rows <- nrow(ds)
      er$N_ID <- length(unique(ds$ID))
      er$Event_n <- sum(ds$sarcopenia == 1, na.rm = TRUE)
      er$NonEvent_n <- sum(ds$sarcopenia == 0, na.rm = TRUE)
      er <- merge(er, cluster_labs, by = "Cluster", all.x = TRUE)
      res[[length(res) + 1L]] <- er
    }
    list(
      results = if (length(res)) do.call(rbind, res) else NULL,
      excluded = if (length(excl)) do.call(rbind, excl) else NULL
    )
  }

  all_res <- list(); all_excl <- list()
  for (sp in subgroup_specs) {
    out <- fit_one(sp$var, sp$label)
    if (!is.null(out$results)) all_res[[sp$label]] <- out$results
    if (!is.null(out$excluded)) all_excl[[sp$label]] <- out$excluded
  }
  if (!length(all_res)) return(NULL)
  sub_res_all <- do.call(rbind, all_res)
  excluded_pre <- if (length(all_excl)) do.call(rbind, all_excl) else NULL

  sub_res_all$finite_ok <- is.finite(sub_res_all$estimate_exp) &
    is.finite(sub_res_all$conf.low_exp) & is.finite(sub_res_all$conf.high_exp) &
    sub_res_all$conf.low_exp > 0
  sub_res_all$extreme_reason <- ifelse(!sub_res_all$finite_ok, "non_finite_or_nonpositive_CI",
    ifelse(sub_res_all$estimate_exp < plot_or_min, paste0("OR<", plot_or_min),
    ifelse(sub_res_all$estimate_exp > plot_or_max, paste0("OR>", plot_or_max),
    ifelse(sub_res_all$conf.low_exp < plot_or_min, paste0("CI_low<", plot_or_min),
    ifelse(sub_res_all$conf.high_exp > plot_or_max, paste0("CI_high>", plot_or_max), NA_character_)))))

  excluded_post <- sub_res_all[!is.na(sub_res_all$extreme_reason),
                               c("Variable", "Subgroup", "extreme_reason"), drop = FALSE]
  if (nrow(excluded_post)) names(excluded_post)[3] <- "Reason"
  sub_res <- sub_res_all[is.na(sub_res_all$extreme_reason), , drop = FALSE]
  if (!nrow(sub_res)) return(NULL)

  sub_res$OR_95CI <- sprintf("%.2f [%.2f, %.2f]", sub_res$estimate_exp, sub_res$conf.low_exp, sub_res$conf.high_exp)
  sub_res$P_fmt <- ifelse(sub_res$p.value < 0.001, "<0.001", sprintf("%.3f", sub_res$p.value))
  sub_res$Pint_fmt <- ifelse(is.na(sub_res$P_interaction), "",
                             ifelse(sub_res$P_interaction < 0.001, "<0.001",
                                    sprintf("%.3f", sub_res$P_interaction)))
  sub_res$Sig <- ifelse(sub_res$p.value < 0.001, "***",
                        ifelse(sub_res$p.value < 0.01, "**",
                               ifelse(sub_res$p.value < 0.05, "*", "")))

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  forest_dir <- file.path(out_dir, "ForestPlots_Rigorous")
  dir.create(forest_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(sub_res_all, file.path(forest_dir, "Subgroup_Analysis_Results_All.csv"), row.names = FALSE)
  utils::write.csv(sub_res, file.path(forest_dir, "Subgroup_Analysis_Results_Clean.csv"), row.names = FALSE)
  excl_all <- rbind(excluded_pre, excluded_post)
  if (!is.null(excl_all) && nrow(excl_all)) {
    utils::write.csv(excl_all, file.path(forest_dir, "Subgroup_Excluded_Results.csv"), row.names = FALSE)
  }
  utils::write.csv(sub_res, file.path(out_dir, "Table_Trajectory_Subgroup_GEE.csv"), row.names = FALSE)

  # 设计说明
  writeLines(c(
    paste0(cohort, " 亚组分析设计（对齐 step04）"),
    paste0("- 基线波 baseline_wave = ", baseline_wave),
    paste0("- 随访波 follow_waves = ", paste(follow_waves, collapse = ", ")),
    "- 暴露: Joint_Cluster（轨迹簇）；亚组变量取自基线",
    paste0("- 调整协变量: ", paste(covariates_available, collapse = ", ")),
    paste0("- 参照簇: ", ref_chr, " / ", cluster_labs$Joint_Trajectory_Group[cluster_labs$Cluster == ref_chr][1])
  ), file.path(forest_dir, "Analysis_Design_Subgroup_Baseline.txt"))

  # 绘图
  if (exists(".mm_plot_subgroup_forest_rigorous", mode = "function")) {
    .mm_plot_subgroup_forest_rigorous(
      sub_res, fig_dirs %||% out_dir, forest_dir,
      cohort = cohort,
      best_k = length(unique(mem$Joint_Cluster)),
      ref_lbl = cluster_labs$Joint_Trajectory_Group[cluster_labs$Cluster == ref_chr][1],
      baseline_wave = baseline_wave,
      follow_waves = follow_waves
    )
  }

  list(
    clean = sub_res, all = sub_res_all, excluded = excl_all,
    ref = ref_chr, cluster_labs = cluster_labs,
    follow_waves = follow_waves, baseline_wave = baseline_wave
  )
}
