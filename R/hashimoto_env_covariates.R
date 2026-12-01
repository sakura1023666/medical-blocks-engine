# 桥本环境课题：全文协变量
# 默认严格口径：仅 UV 显著协变量 → 迭代剔到 VIF<4；强制 Age+Gender；暴露永不进协变量

hashimoto_env_resolve_model2_covariates <- function(ckpt_dir,
                                                    data = NULL,
                                                    force_keep = c("Age", "Gender"),
                                                    exposure_like = NULL,
                                                    strict_uv_vif4 = TRUE,
                                                    study_reports_dir = NULL) {
  force_keep <- as.character(force_keep)
  force_keep <- force_keep[nzchar(force_keep)]

  # 优先读严格锁文件
  if (isTRUE(strict_uv_vif4)) {
    cand_dirs <- unique(c(
      study_reports_dir,
      if (!is.null(ckpt_dir)) file.path(dirname(dirname(dirname(ckpt_dir))), "reports"),
      if (!is.null(ckpt_dir)) file.path(dirname(dirname(ckpt_dir)), "reports")
    ))
    for (rd in cand_dirs) {
      if (is.null(rd) || !nzchar(rd)) next
      lock_rds <- file.path(rd, "covariate_lock_uv_vif_lt4.rds")
      lock_txt <- file.path(rd, "covariate_lock_uv_vif_lt4.txt")
      if (file.exists(lock_rds)) {
        lk <- readRDS(lock_rds)
        covars <- as.character(lk$final %||% character(0))
        if (length(covars)) {
          if (!is.null(data)) covars <- intersect(covars, names(data))
          return(list(
            covariates = unique(c(intersect(force_keep, if (is.null(data)) force_keep else names(data)), covars)),
            dropped_exposures = character(0),
            source = "strict UV-sig -> VIF<4 lock (covariate_lock_uv_vif_lt4.rds)"
          ))
        }
      }
      if (file.exists(lock_txt)) {
        lines <- readLines(lock_txt, warn = FALSE)
        hit <- grep("^final=", lines, value = TRUE)
        if (length(hit)) {
          covars <- trimws(strsplit(sub("^final=", "", hit[[1]]), ",", fixed = TRUE)[[1]])
          if (!is.null(data)) covars <- intersect(covars, names(data))
          return(list(
            covariates = unique(c(intersect(force_keep, if (is.null(data)) force_keep else names(data)), covars)),
            dropped_exposures = character(0),
            source = "strict UV-sig -> VIF<4 lock (covariate_lock_uv_vif_lt4.txt)"
          ))
        }
      }
    }
  }

  pick_from_rds <- function(path, keys) {
    if (!file.exists(path)) return(NULL)
    r <- tryCatch(readRDS(path)$ctx$results, error = function(e) NULL)
    if (is.null(r)) return(NULL)
    for (k in keys) {
      v <- r[[k]]
      if (is.character(v) && length(v)) return(unique(as.character(v)))
    }
    NULL
  }

  keys <- c(
    "Model2Factors", "dag_adjustment_set",
    "vif_screen_pass_weighted", "vif_screen_pass",
    "vif_final_pass"
  )
  covars <- NULL
  for (nm in c(
    "dag_minimal_adjust.rds", "multicollinearity_nhanes_screen.rds",
    "multicollinearity_final.rds", "univariate_nhanes.rds"
  )) {
    covars <- pick_from_rds(file.path(ckpt_dir, nm), keys)
    if (!is.null(covars) && length(covars)) break
  }
  if (is.null(covars) || !length(covars)) {
    covars <- force_keep
  }

  # 强制 Age+Gender（及别名）
  gender_aliases <- c("Gender", "Sex")
  if (!any(force_keep %in% covars)) {
    covars <- unique(c(force_keep, covars))
  } else {
    for (fk in force_keep) {
      if (fk == "Gender" && !fk %in% covars && any(gender_aliases %in% covars)) next
      if (!fk %in% covars) covars <- c(fk, covars)
    }
  }

  # 暴露列不得进协变量
  if (is.null(exposure_like) || !length(exposure_like)) {
    exposure_like <- character(0)
  }
  exposure_like <- unique(as.character(exposure_like))
  is_expo <- function(nm) {
    nm %in% exposure_like ||
      grepl("^(URX|URD|LBX|LBD|Sum_)", nm) ||
      grepl("^(VOC|PAH|Metal)", nm, ignore.case = TRUE)
  }
  dropped_expo <- covars[vapply(covars, is_expo, logical(1))]
  covars <- covars[!vapply(covars, is_expo, logical(1))]

  if (!is.null(data)) {
    covars <- intersect(covars, names(data))
  }
  covars <- unique(covars[nzchar(covars)])

  list(
    covariates = covars,
    dropped_exposures = dropped_expo,
    source = "UV->VIF->DAG Model2Factors (force Age+Gender; no exposures)"
  )
}
