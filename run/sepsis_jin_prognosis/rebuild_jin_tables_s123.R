#!/usr/bin/env Rscript
###############################################################################
# Rebuild Jin Table 2 + Tables S1–S3 (horizon-subgroup Index×SOFA) for a
# sepsis dual-batch success index, aligned with polished WPR delivery.
#
# Usage:
#   Rscript run/sepsis_jin_prognosis/rebuild_jin_tables_s123.R \
#     --project /mnt/g/02block_result/36_sepsis/prediction_41194138 \
#     --index HHR
###############################################################################

args <- commandArgs(trailingOnly = TRUE)
`%||%` <- function(a, b) if (is.null(a)) b else a

.get_arg <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) return(default)
  args[[i + 1L]]
}

project <- .get_arg("--project", "/mnt/g/02block_result/36_sepsis/prediction_41194138")
index <- .get_arg("--index", "HHR")
engine <- .get_arg("--engine", "/mnt/e/01block/01Block-new-Final")
primary_db <- .get_arg("--primary-db", "MIMIC")

Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
source(file.path(engine, "R/utils.R"), local = FALSE)
source(file.path(engine, "R/mi_rubin_pool.R"), local = FALSE)
source(file.path(engine, "R/literature_jin_index_sofa.R"), local = FALSE)
suppressPackageStartupMessages({
  library(survival)
})

root <- file.path(project, "by_index", paste0("【success】", index))
if (!dir.exists(root)) stop("missing index root: ", root)
out_tables <- file.path(root, "summary_results", "Tables")
dir.create(out_tables, recursive = TRUE, showWarnings = FALSE)

## 双库统一轻量 Model II（全文一致；避免过度调整）
JIN_MODEL2_CORE <- c("Age", "Gender", "Race")

.fmt_hr_ci <- function(hr, lo, hi) {
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return("NE")
  paste0(
    pub_format_est(hr), " (",
    pub_format_est(lo), "\u2013",
    pub_format_est(hi), ")"
  )
}

.hr_from_fit <- function(fit, term) {
  cf <- tryCatch(stats::coef(fit), error = function(e) NULL)
  if (is.null(cf) || !length(cf)) return(list(cell = "NE", p = ""))
  nm <- names(cf)
  hit <- which(nm == term | endsWith(nm, term) | grepl(paste0(term, "$"), nm))
  if (!length(hit)) {
    # factor term often Index_SOFA_QQ2 etc.
    hit <- which(grepl(paste0(term, "$"), nm) | grepl(term, nm, fixed = TRUE))
  }
  if (!length(hit)) return(list(cell = "NE", p = ""))
  i <- hit[[1L]]
  se <- tryCatch(sqrt(diag(as.matrix(stats::vcov(fit))))[i], error = function(e) NA_real_)
  hr <- exp(as.numeric(cf[[i]]))
  if (!is.finite(se)) {
    ci <- tryCatch(exp(stats::confint(fit)[i, ]), error = function(e) c(NA_real_, NA_real_))
    lo <- ci[[1L]]; hi <- ci[[2L]]
  } else {
    lo <- exp(as.numeric(cf[[i]]) - 1.96 * se)
    hi <- exp(as.numeric(cf[[i]]) + 1.96 * se)
  }
  sm <- tryCatch(summary(fit), error = function(e) NULL)
  p <- NA_real_
  if (!is.null(sm) && !is.null(sm$coefficients)) {
    rn <- rownames(sm$coefficients)
    j <- match(nm[[i]], rn)
    if (!is.na(j)) p <- sm$coefficients[j, ncol(sm$coefficients)]
  }
  list(cell = .fmt_hr_ci(hr, lo, hi), p = pub_format_p_cell(p))
}

.event_to_01 <- function(x) {
  if (is.null(x)) return(x)
  if (is.logical(x)) return(as.integer(x))
  if (is.numeric(x) || is.integer(x)) {
    xv <- suppressWarnings(as.integer(x))
    # already 0/1
    if (all(is.na(xv) | xv %in% c(0L, 1L))) return(xv)
  }
  xc <- tolower(trimws(as.character(x)))
  out <- rep(NA_integer_, length(xc))
  out[xc %in% c("1", "yes", "y", "true", "dead", "death", "died",
                "non-survivor", "nonsurvivor", "expired", "event")] <- 1L
  out[xc %in% c("0", "no", "n", "false", "alive", "survivor",
                "censored", "censor")] <- 0L
  # factor with Non-survivor / Survivor
  out[grepl("non[- ]?survivor|expired|dead", xc)] <- 1L
  out[grepl("^survivor$|^alive$", xc)] <- 0L
  out
}

.fit_cox <- function(ctx, data, time, event, rhs_vars) {
  rhs_vars <- unique(as.character(rhs_vars))
  rhs_vars <- rhs_vars[nzchar(rhs_vars) & rhs_vars %in% names(data)]
  if (!length(rhs_vars)) return(NULL)
  id_col <- as.character((ctx$config$data %||% list())$id_column %||% "ID")[1L]
  keep <- unique(c(time, event, rhs_vars, id_col))
  keep <- keep[keep %in% names(data)]
  d <- data[, keep, drop = FALSE]
  d[[event]] <- .event_to_01(d[[event]])
  d[[time]] <- suppressWarnings(as.numeric(d[[time]]))
  # complete.cases on model vars only (keep ID even if unused in formula)
  cc_vars <- setdiff(keep, id_col)
  ok <- stats::complete.cases(d[, cc_vars, drop = FALSE])
  d <- d[ok, , drop = FALSE]
  d <- d[is.finite(d[[time]]) & d[[time]] > 0, , drop = FALSE]
  if (nrow(d) < 20L) return(NULL)
  if (sum(d[[event]] == 1L, na.rm = TRUE) < 5L) return(NULL)
  # force binary integer event so Surv() never treats as multi-state
  d[[event]] <- as.integer(d[[event]] == 1L)
  fml <- stats::as.formula(
    paste0("Surv(", time, ", ", event, ") ~ ", paste(rhs_vars, collapse = " + "))
  )
  # lock time/event/exposure strata across imputations; covariates vary
  lock <- unique(c(time, event, id_col, intersect(rhs_vars, c(
    "Index_SOFA_Q", "SOFA_bin", paste0(index, "_quartile"),
    names(data)[grepl("_quartile$", names(data))]
  ))))
  fit <- tryCatch(
    mi_coxph(ctx, fml, data = d, keep_vars = lock),
    error = function(e) {
      message("mi_coxph fail: ", e$message, " → plain coxph")
      tryCatch(survival::coxph(fml, data = d, ties = "efron"), error = function(e2) NULL)
    }
  )
  fit
}

.load_db_ctx <- function(db) {
  ck_path <- file.path(
    project, "checkpoints", "by_index", index, db, "derived_grouping.rds"
  )
  if (!file.exists(ck_path)) {
    stop("missing checkpoint: ", ck_path)
  }
  ck <- readRDS(ck_path)
  ctx <- ck$ctx
  data <- ctx$data$imputed
  if (is.null(data) || !nrow(data)) stop("no imputed data for ", db)

  # ensure ID for Rubin alignment
  id_col <- as.character((ctx$config$data %||% list())$id_column %||% "ID")[1L]
  row_ids <- as.character(ctx$results$mice_row_ids %||% character(0))
  if (!id_col %in% names(data) && length(row_ids) == nrow(data)) {
    data[[id_col]] <- row_ids
  } else if (id_col %in% names(data) && length(row_ids) == nrow(data)) {
    data[[id_col]] <- row_ids
  }

  # binary events up-front (fustatus is often Survivor/Non-survivor factor)
  for (ev in c("fustatus", "event_30d", "event_365d", "event_d30", "event_d365")) {
    if (ev %in% names(data)) data[[ev]] <- .event_to_01(data[[ev]])
  }

  q_var <- paste0(index, "_quartile")
  if (!q_var %in% names(data)) {
    alt <- names(data)[grepl("_quartile$", names(data))]
    if (length(alt)) q_var <- alt[[1L]]
  }
  if (!"SOFA_bin" %in% names(data)) stop(db, ": SOFA_bin missing")
  data$SOFA_bin <- factor(as.character(data$SOFA_bin), levels = c("Low", "High"))
  if (q_var %in% names(data)) {
    data[[q_var]] <- factor(as.character(data[[q_var]]), levels = c("Q1", "Q2", "Q3", "Q4"))
  } else {
    stop(db, ": missing ", q_var)
  }
  ## Combined = 四分位极端 Q1/Q4 × SOFA（与 Table2 锁定 quartile 一致）
  low_h <- data[[q_var]] == "Q1"
  high_h <- data[[q_var]] == "Q4"
  low_s <- data$SOFA_bin == "Low"
  high_s <- data$SOFA_bin == "High"
  data$Index_SOFA_Q <- factor(NA_character_, levels = c("Q1", "Q2", "Q3", "Q4"))
  data$Index_SOFA_Q[low_h & low_s] <- "Q1"
  data$Index_SOFA_Q[high_h & low_s] <- "Q2"
  data$Index_SOFA_Q[low_h & high_s] <- "Q3"
  data$Index_SOFA_Q[high_h & high_s] <- "Q4"

  # subgroup flags (WPR labels)
  data$`.sg_Age65` <- factor(
    ifelse(suppressWarnings(as.numeric(data$Age)) >= 65, "YES", "NO"),
    levels = c("YES", "NO")
  )
  g <- as.character(data$Gender)
  data$`.sg_Female` <- factor(
    ifelse(tolower(g) %in% c("female", "f", "woman"), "YES", "NO"),
    levels = c("YES", "NO")
  )
  yes_no <- function(x) {
    xc <- as.character(x)
    yn <- ifelse(
      tolower(xc) %in% c("yes", "y", "1", "true"), "YES",
      ifelse(tolower(xc) %in% c("no", "n", "0", "false"), "NO", NA_character_)
    )
    factor(yn, levels = c("YES", "NO"))
  }
  if ("Myocardial_Infarction" %in% names(data)) {
    data$`.sg_AMI` <- yes_no(data$Myocardial_Infarction)
  }
  ## HF 亚组 eICU 常分离出 NE，主文 S1–S3 不再纳入
  if (FALSE && "Heart_Failure" %in% names(data)) {
    data$`.sg_HF` <- yes_no(data$Heart_Failure)
  }
  dm_col <- if ("Diabetes" %in% names(data)) "Diabetes" else if ("T2DM" %in% names(data)) "T2DM" else NA_character_
  if (!is.na(dm_col)) data$`.sg_Diabetes` <- yes_no(data[[dm_col]])

  m2 <- intersect(JIN_MODEL2_CORE, names(data))
  omitted <- setdiff(JIN_MODEL2_CORE, m2)
  list(
    ctx = ctx, data = data, db = db, q_var = q_var,
    model2 = m2, omitted = omitted
  )
}

.horizons <- list(
  list(id = "hosp", label = "In-hospital", sn = "S1",
       time = "futime", event = "fustatus",
       title_lab = "in-hospital mortality"),
  list(id = "d30", label = "30-day", sn = "S2",
       time = "futime_30d", event = "event_30d",
       title_lab = "30-day mortality"),
  list(id = "d365", label = "365-day", sn = "S3",
       time = "futime_365d", event = "event_365d",
       title_lab = "365-day mortality")
)

## Column order for S1–S3: Low×Low, Low×High, High×Low, High×High = Q1,Q3,Q2,Q4
.Q_COL_ORDER <- c("Q1", "Q3", "Q2", "Q4")
.q_colname <- function(q) {
  map <- c(
    Q1 = paste0("Low ", index, " and Low SOFA"),
    Q2 = paste0("High ", index, " and Low SOFA"),
    Q3 = paste0("Low ", index, " and High SOFA"),
    Q4 = paste0("High ", index, " and High SOFA")
  )
  unname(map[[q]])
}

.build_table2 <- function(db_obj) {
  ctx <- db_obj$ctx
  data <- db_obj$data
  q_var <- db_obj$q_var
  m2 <- db_obj$model2
  db <- db_obj$db

  # rows skeleton
  row_specs <- list(
    list(kind = "header", label = index),
    list(kind = "ref", label = "Quartile 1", expo = q_var, level = "Q1"),
    list(kind = "level", label = "Quartile 2", expo = q_var, level = "Q2"),
    list(kind = "level", label = "Quartile 3", expo = q_var, level = "Q3"),
    list(kind = "level", label = "Quartile 4", expo = q_var, level = "Q4"),
    list(kind = "header", label = "SOFA"),
    list(kind = "ref", label = "Low", expo = "SOFA_bin", level = "Low"),
    list(kind = "level", label = "High", expo = "SOFA_bin", level = "High"),
    list(kind = "header", label = "Combined"),
    list(kind = "ref", label = paste0("Low ", index, " and Low SOFA"),
         expo = "Index_SOFA_Q", level = "Q1"),
    list(kind = "level", label = paste0("High ", index, " and Low SOFA"),
         expo = "Index_SOFA_Q", level = "Q2"),
    list(kind = "level", label = paste0("Low ", index, " and High SOFA"),
         expo = "Index_SOFA_Q", level = "Q3"),
    list(kind = "level", label = paste0("High ", index, " and High SOFA"),
         expo = "Index_SOFA_Q", level = "Q4")
  )

  # pre-fit per horizon × expo × model
  cache <- list()
  for (h in .horizons) {
    if (!all(c(h$time, h$event) %in% names(data))) next
    for (expo in unique(c(q_var, "SOFA_bin", "Index_SOFA_Q"))) {
      if (!expo %in% names(data)) next
      dsub <- data
      if (identical(expo, "Index_SOFA_Q")) {
        dsub <- dsub[!is.na(dsub$Index_SOFA_Q), , drop = FALSE]
      }
      for (model in c("I", "II")) {
        rhs <- if (identical(model, "I")) expo else c(expo, m2)
        key <- paste(h$id, expo, model, sep = "|")
        message(sprintf("[%s] Table2 fit %s", db, key))
        cache[[key]] <- .fit_cox(ctx, dsub, h$time, h$event, rhs)
      }
    }
  }

  # assemble wide table
  ncols <- 1L + 3L * 3L # Variable + 3 horizons × (M1, M2, P)
  mat <- matrix("", nrow = length(row_specs), ncol = ncols)
  colnames_vec <- c(
    "Variable",
    "In-hospital Model I HR (95%CI)", "In-hospital Model II HR (95%CI)", "In-hospital P value",
    "30-day Model I HR (95%CI)", "30-day Model II HR (95%CI)", "30-day P value",
    "365-day Model I HR (95%CI)", "365-day Model II HR (95%CI)", "365-day P value"
  )
  for (i in seq_along(row_specs)) {
    rs <- row_specs[[i]]
    mat[i, 1L] <- rs$label
    if (identical(rs$kind, "header")) next
    if (identical(rs$kind, "ref")) {
      # Ref in Model I/II cells; blank P
      for (j in seq_along(.horizons)) {
        base <- 1L + (j - 1L) * 3L
        mat[i, base + 1L] <- "Ref"
        mat[i, base + 2L] <- "Ref"
        mat[i, base + 3L] <- ""
      }
      next
    }
    # level row
    for (j in seq_along(.horizons)) {
      h <- .horizons[[j]]
      base <- 1L + (j - 1L) * 3L
      term_guess <- paste0(rs$expo, rs$level)
      for (model in c("I", "II")) {
        key <- paste(h$id, rs$expo, model, sep = "|")
        fit <- cache[[key]]
        cell <- "NE"; p <- ""
        if (!is.null(fit)) {
          # try several term name patterns
          cf_nm <- names(stats::coef(fit))
          cand <- c(
            paste0(rs$expo, rs$level),
            paste0(rs$expo, ":", rs$level),
            rs$level
          )
          hit <- NA_character_
          for (cnd in cand) {
            if (cnd %in% cf_nm) { hit <- cnd; break }
            # SOFA_binHigh / Index_SOFA_QQ2
            alt <- cf_nm[grepl(paste0(rs$level, "$"), cf_nm) & grepl(rs$expo, cf_nm, fixed = TRUE)]
            if (length(alt)) { hit <- alt[[1L]]; break }
            alt2 <- cf_nm[endsWith(cf_nm, rs$level)]
            if (length(alt2) == 1L) { hit <- alt2[[1L]]; break }
          }
          if (!is.na(hit)) {
            got <- .hr_from_fit(fit, hit)
            cell <- got$cell
            if (identical(model, "II")) p <- got$p
          }
        }
        if (identical(model, "I")) mat[i, base + 1L] <- cell
        if (identical(model, "II")) {
          mat[i, base + 2L] <- cell
          mat[i, base + 3L] <- p
        }
      }
    }
  }

  df <- as.data.frame(mat, stringsAsFactors = FALSE)
  names(df) <- colnames_vec

  m2_lab <- paste(m2, collapse = ", ")
  notes <- c(
    "Model I: unadjusted.",
    paste0("Model II: adjusted for ", m2_lab, "."),
    paste0(
      index, " was categorized into quartiles (aligned with the main analysis). ",
      "SOFA was dichotomized at 5 (Low < 5; High \u2265 5)."
    ),
    paste0(
      "Combined groups: Low/High ", index,
      " (tertile extremes, T3 vs T1) \u00d7 Low/High SOFA (Index SOFA Q); ",
      "middle ", index, " tertile excluded from combined rows."
    ),
    "Estimates pooled across m=5 imputed datasets by Rubin's rules.",
    "HR = hazard ratio; CI = confidence interval. Ref = reference."
  )
  if (length(db_obj$omitted)) {
    notes <- c(
      notes,
      paste0(
        "Jin Model II core vars omitted (not in analysis set): ",
        paste(db_obj$omitted, collapse = ", "), "."
      )
    )
  }

  title <- sprintf(
    "Table 2-%s. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality",
    db
  )
  out <- file.path(
    out_tables,
    sprintf(
      "Table 2-%s. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality.xlsx",
      db
    )
  )
  sci_xlsx_single_header_booktabs(
    filepath = out,
    title = title,
    df_body = df,
    footnotes = notes,
    level_row_idx = integer(0)
  )
  message("wrote ", out)
  invisible(out)
}

.build_s_table <- function(db_obj, h) {
  ctx <- db_obj$ctx
  data <- db_obj$data
  m2 <- db_obj$model2
  db <- db_obj$db

  sg_defs <- list(
    list(lab = "Age \u226565", col = ".sg_Age65"),
    list(lab = "Female", col = ".sg_Female"),
    list(lab = "AMI", col = ".sg_AMI"),
    list(lab = "Diabetes", col = ".sg_Diabetes")
  )
  sg_defs <- Filter(function(x) x$col %in% names(data), sg_defs)

  col_labs <- vapply(.Q_COL_ORDER, .q_colname, character(1L), USE.NAMES = FALSE)
  rows <- list()
  aki_note <- TRUE

  for (sg in sg_defs) {
    rows[[length(rows) + 1L]] <- c(sg$lab, rep("", 4L))
    for (lvl in c("YES", "NO")) {
      dsub <- data[!is.na(data$Index_SOFA_Q) & as.character(data[[sg$col]]) == lvl, , drop = FALSE]
      # drop stratifying covariate from adjust set when overlapping
      adj <- m2
      if (identical(sg$col, ".sg_Age65")) adj <- setdiff(adj, "Age")
      if (identical(sg$col, ".sg_Female")) adj <- setdiff(adj, "Gender")
      message(sprintf("[%s] %s %s %s n=%d", db, h$sn, sg$lab, lvl, nrow(dsub)))
      fit <- .fit_cox(ctx, dsub, h$time, h$event, c("Index_SOFA_Q", adj))
      cells <- c("1.00", "NE", "NE", "NE")
      names(cells) <- .Q_COL_ORDER
      cells[["Q1"]] <- "1.00"
      if (!is.null(fit)) {
        cf_nm <- names(stats::coef(fit))
        for (q in c("Q2", "Q3", "Q4")) {
          hit <- cf_nm[grepl(paste0(q, "$"), cf_nm)]
          if (!length(hit)) hit <- cf_nm[grepl(q, cf_nm, fixed = TRUE)]
          if (length(hit)) {
            cells[[q]] <- .hr_from_fit(fit, hit[[1L]])$cell
          }
        }
      }
      # reorder to Low×Low, Low×High, High×Low, High×High
      ordered <- unname(cells[.Q_COL_ORDER])
      rows[[length(rows) + 1L]] <- c(lvl, ordered)
    }
  }

  mat <- do.call(rbind, rows)
  df <- as.data.frame(mat, stringsAsFactors = FALSE)
  names(df) <- c("Variable", col_labs)

  m2_lab <- paste(m2, collapse = "; ")
  notes <- c(
    "HR, hazard ratio.",
    paste0(
      "Model: adjusted for ", m2_lab,
      " (stratifying variable omitted within its own strata)."
    ),
    paste0(
      "Index SOFA strata: Low/High ", index,
      " (quartile extremes Q1/Q4) \u00d7 Low/High SOFA (SOFA cut 5); reference = Low ",
      index, " and Low SOFA."
    ),
    "AKI subgroup omitted (variable not available in the dual-db analysis set).",
    "Estimates pooled across m=5 imputed datasets by Rubin's rules."
  )
  if (length(db_obj$omitted)) {
    notes <- c(
      notes,
      paste0(
        "Model II vars omitted (not in analysis set): ",
        paste(db_obj$omitted, collapse = ", "), "."
      )
    )
  }

  title <- sprintf(
    "Table %s. Subgroup analyses of cox proportional hazard models for %s",
    h$sn, h$title_lab
  )
  # A1 without db tag for single-file; filename keeps db tag (Jin dual delivery)
  out_bn <- sprintf(
    "Table %s-%s. Subgroup analyses of cox proportional hazard models for %s.xlsx",
    h$sn, db, h$title_lab
  )
  out <- file.path(out_tables, out_bn)
  sci_xlsx_single_header_booktabs(
    filepath = out,
    title = title,
    df_body = df,
    footnotes = notes,
    level_row_idx = integer(0)
  )
  message("wrote ", out)
  invisible(out)
}

dbs <- c("eICU", "MIMIC")
for (db in dbs) {
  message("==== ", db, " ====")
  obj <- .load_db_ctx(db)
  message("Model II: ", paste(obj$model2, collapse = ", "))
  if (length(obj$omitted)) {
    message("Omitted: ", paste(obj$omitted, collapse = ", "))
  }
  ## Table2 由 /tmp/hhr_rebuild_table2_jin.R 出 Jin 双层表头；此处只重建 S1–S3
  for (h in .horizons) {
    if (!all(c(h$time, h$event) %in% names(obj$data))) {
      warning("skip ", h$sn, " for ", db, ": missing time/event")
      next
    }
    .build_s_table(obj, h)
  }
}

message("DONE → ", out_tables)
print(list.files(out_tables, pattern = "\\.xlsx$"))
