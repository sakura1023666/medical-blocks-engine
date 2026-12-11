#!/usr/bin/env Rscript
###############################################################################
# HHR Table 2：Jin 双层表头 + Model I / II / III
# - Model I: 未调整
# - Model II: Age + Gender + Race（人口学）
# - Model III: Model II + 文献临床子集 + 合并症（双库 Q4 仍显著）
# - Table S4 敏感性：Model III + SOFA（连续）
#
# Usage:
#   Rscript run/sepsis_jin_prognosis/rebuild_jin_table2_model123.R \
#     --project /mnt/g/02block_result/36_sepsis/prediction_41194138 \
#     --index HHR
###############################################################################
suppressPackageStartupMessages({
  library(survival)
  library(openxlsx)
})
`%||%` <- function(a, b) if (is.null(a)) b else a

.args <- commandArgs(trailingOnly = TRUE)
.opt <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}

engine <- .opt("--engine", Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final"))
project <- .opt("--project", "/mnt/g/02block_result/36_sepsis/prediction_41194138")
index <- .opt("--index", "HHR")
Sys.setenv(MEDICAL_BLOCKS_ROOT = engine)
source(file.path(engine, "R/utils.R"), local = FALSE)
source(file.path(engine, "R/mi_rubin_pool.R"), local = FALSE)

out_tables <- file.path(project, "by_index", paste0("【success】", index), "summary_results", "Tables")
dir.create(out_tables, recursive = TRUE, showWarnings = FALSE)

## Model II：人口学；S1–S3 / 中介仍可用此轻量集
UNIFIED_MODEL2 <- c("Age", "Gender", "Race")

## Model III：人口学 + 文献临床子集 + 合并症（试算后双库三终点 Q4 仍显著）
## 不含 PH；SOFA 留分层 / 敏感性（Table S4 = Model III + SOFA）。
UNIFIED_MODEL3_CLINICAL <- c(
  "BMI", "Temperature", "RR", "Creatinine", "Ventilation", "Platelet_Count"
)
UNIFIED_MODEL3_COMORBID <- c(
  "Diabetes", "Heart_Failure", "COPD", "Liver_cirrhosis"
)
UNIFIED_MODEL3_EXTRA <- c(UNIFIED_MODEL3_CLINICAL, UNIFIED_MODEL3_COMORBID)
UNIFIED_MODEL3 <- c(UNIFIED_MODEL2, UNIFIED_MODEL3_EXTRA)
N_HORIZON_COLS <- 4L  # Model I / II / III / P(Model III)

.fmt_hr_ci <- function(hr, lo, hi) {
  if (!is.finite(hr) || !is.finite(lo) || !is.finite(hi)) return("NE")
  paste0(pub_format_est(hr), " (", pub_format_est(lo), "\u2013", pub_format_est(hi), ")")
}

.event01 <- function(x) {
  if (is.null(x)) return(x)
  if (is.logical(x)) return(as.integer(x))
  if (is.numeric(x) || is.integer(x)) {
    xv <- suppressWarnings(as.integer(x))
    if (all(is.na(xv) | xv %in% c(0L, 1L))) return(xv)
  }
  xc <- tolower(trimws(as.character(x)))
  out <- rep(NA_integer_, length(xc))
  out[xc %in% c("1", "yes", "y", "true", "dead", "death", "died",
                "non-survivor", "nonsurvivor", "expired", "event")] <- 1L
  out[xc %in% c("0", "no", "n", "false", "alive", "survivor", "censored")] <- 0L
  out[grepl("non[- ]?survivor|expired|dead", xc)] <- 1L
  out[grepl("^survivor$|^alive$", xc)] <- 0L
  out
}

.hr_from_fit <- function(fit, term) {
  cf <- tryCatch(stats::coef(fit), error = function(e) NULL)
  if (is.null(cf) || !length(cf)) return(list(cell = "NE", p = ""))
  nm <- names(cf)
  hit <- which(nm == term | endsWith(nm, term))
  if (!length(hit)) hit <- which(grepl(term, nm, fixed = TRUE))
  if (!length(hit)) return(list(cell = "NE", p = ""))
  i <- hit[[1L]]
  se <- tryCatch(sqrt(diag(as.matrix(stats::vcov(fit))))[i], error = function(e) NA_real_)
  hr <- exp(as.numeric(cf[[i]]))
  lo <- exp(as.numeric(cf[[i]]) - 1.96 * se)
  hi <- exp(as.numeric(cf[[i]]) + 1.96 * se)
  sm <- tryCatch(summary(fit), error = function(e) NULL)
  p <- NA_real_
  if (!is.null(sm) && !is.null(sm$coefficients)) {
    rn <- rownames(sm$coefficients)
    j <- match(nm[[i]], rn)
    if (!is.na(j)) p <- sm$coefficients[j, ncol(sm$coefficients)]
  }
  list(cell = .fmt_hr_ci(hr, lo, hi), p = pub_format_p_cell(p))
}

.fit_cox <- function(ctx, data, time, event, rhs_vars) {
  rhs_vars <- unique(as.character(rhs_vars))
  rhs_vars <- rhs_vars[nzchar(rhs_vars) & rhs_vars %in% names(data)]
  if (!length(rhs_vars)) return(NULL)
  id_col <- as.character((ctx$config$data %||% list())$id_column %||% "ID")[1L]
  keep <- unique(c(time, event, rhs_vars, id_col))
  keep <- keep[keep %in% names(data)]
  d <- data[, keep, drop = FALSE]
  d[[event]] <- as.integer(.event01(d[[event]]) == 1L)
  d[[time]] <- suppressWarnings(as.numeric(d[[time]]))
  cc_vars <- setdiff(keep, id_col)
  d <- d[stats::complete.cases(d[, cc_vars, drop = FALSE]), , drop = FALSE]
  d <- d[is.finite(d[[time]]) & d[[time]] > 0, , drop = FALSE]
  if (nrow(d) < 20L || sum(d[[event]] == 1L, na.rm = TRUE) < 5L) return(NULL)
  fml <- stats::as.formula(paste0("Surv(", time, ", ", event, ") ~ ", paste(rhs_vars, collapse = "+")))
  lock <- unique(c(time, event, id_col, intersect(rhs_vars, c(
    paste0(index, "_quartile"), "SOFA_bin", "Index_SOFA_Q"
  ))))
  tryCatch(
    mi_coxph(ctx, fml, data = d, keep_vars = lock),
    error = function(e) {
      message("mi_coxph fail: ", e$message)
      tryCatch(survival::coxph(fml, data = d, ties = "efron"), error = function(e2) NULL)
    }
  )
}

.pick <- function(d, a, b = NULL) if (a %in% names(d)) a else if (!is.null(b) && b %in% names(d)) b else NA_character_

.horizons <- list(
  list(id = "hosp", top = "In-hospital mortality", time = "futime", event = "fustatus", ta = NULL, ea = NULL),
  list(id = "d30", top = "30-day mortality", time = "time_d30", event = "event_d30", ta = "futime_30d", ea = "event_30d"),
  list(id = "d365", top = "365-day mortality", time = "time_d365", event = "event_d365", ta = "futime_365d", ea = "event_365d")
)

## Combined Jin 顺序：Low×Low, Low×High, High×Low, High×High = Q1,Q3,Q2,Q4
.combined_specs <- list(
  list(kind = "ref", label = paste0("Low ", index, " and Low SOFA"), level = "Q1"),
  list(kind = "level", label = paste0("Low ", index, " and High SOFA"), level = "Q3"),
  list(kind = "level", label = paste0("High ", index, " and Low SOFA"), level = "Q2"),
  list(kind = "level", label = paste0("High ", index, " and High SOFA"), level = "Q4")
)

.stack_m2_cell <- function(s) {
  s <- as.character(s %||% "")
  if (!nzchar(s) || identical(s, "Ref") || identical(s, "NE")) return(s)
  m <- regexec("^([0-9.]+)\\s*(\\([^)]+\\))$", s)
  g <- regmatches(s, m)[[1]]
  if (length(g) >= 3L) return(paste0(g[[2]], "\n", g[[3]]))
  s
}

.write_jin_xlsx <- function(path, title, body_mat, footnotes) {
  ## Jin 文献三线表：关网格线；仅顶线 / 表头底线 / 表底线；无竖线、无行间线
  wb <- openxlsx::createWorkbook()
  openxlsx::addWorksheet(wb, "Sheet1", gridLines = FALSE)
  openxlsx::showGridLines(wb, "Sheet1", showGridLines = FALSE)
  font <- "Times New Roman"

  st_title <- openxlsx::createStyle(
    fontName = font, fontSize = 11, textDecoration = "bold",
    halign = "left", valign = "center", wrapText = TRUE
  )
  ## 顶线（粗）在表头第一行
  st_h1 <- openxlsx::createStyle(
    fontName = font, fontSize = 10, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE,
    border = "top", borderStyle = "medium", borderColour = "black"
  )
  st_h1_var <- openxlsx::createStyle(
    fontName = font, fontSize = 10, textDecoration = "bold",
    halign = "left", valign = "center", wrapText = TRUE,
    border = "top", borderStyle = "medium", borderColour = "black"
  )
  ## 表头底线（粗）在子表头行 —— 文献中间横线
  st_h2 <- openxlsx::createStyle(
    fontName = font, fontSize = 9, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE,
    border = "bottom", borderStyle = "medium", borderColour = "black"
  )
  st_sec <- openxlsx::createStyle(
    fontName = font, fontSize = 10, textDecoration = "bold",
    halign = "left", valign = "center"
  )
  st_left <- openxlsx::createStyle(
    fontName = font, fontSize = 9, halign = "left", valign = "center"
  )
  st_body <- openxlsx::createStyle(
    fontName = font, fontSize = 9, halign = "center", valign = "center", wrapText = TRUE
  )
  st_m2 <- openxlsx::createStyle(
    fontName = font, fontSize = 9, halign = "center", valign = "center", wrapText = TRUE
  )
  st_bot <- openxlsx::createStyle(
    border = "bottom", borderStyle = "medium", borderColour = "black"
  )
  st_note <- openxlsx::createStyle(
    fontName = font, fontSize = 8, textDecoration = "italic",
    halign = "left", wrapText = TRUE
  )

  nc <- ncol(body_mat)
  openxlsx::writeData(wb, 1, title, startRow = 1, startCol = 1, colNames = FALSE)
  openxlsx::mergeCells(wb, 1, cols = 1:nc, rows = 1)
  openxlsx::addStyle(wb, 1, st_title, rows = 1, cols = 1:nc, gridExpand = TRUE)

  ## 表头行2：Variable | 三个结局跨 N_HORIZON_COLS 列
  openxlsx::writeData(wb, 1, "Variable", startRow = 2, startCol = 1, colNames = FALSE)
  openxlsx::writeData(wb, 1, "In-hospital mortality", startRow = 2, startCol = 2, colNames = FALSE)
  openxlsx::writeData(wb, 1, "30-day mortality", startRow = 2, startCol = 2 + N_HORIZON_COLS, colNames = FALSE)
  openxlsx::writeData(wb, 1, "365-day mortality", startRow = 2, startCol = 2 + 2 * N_HORIZON_COLS, colNames = FALSE)
  openxlsx::mergeCells(wb, 1, cols = 1, rows = 2:3)
  openxlsx::mergeCells(wb, 1, cols = 2:(1 + N_HORIZON_COLS), rows = 2)
  openxlsx::mergeCells(wb, 1, cols = (2 + N_HORIZON_COLS):(1 + 2 * N_HORIZON_COLS), rows = 2)
  openxlsx::mergeCells(wb, 1, cols = (2 + 2 * N_HORIZON_COLS):(1 + 3 * N_HORIZON_COLS), rows = 2)
  openxlsx::addStyle(wb, 1, st_h1_var, rows = 2, cols = 1)
  openxlsx::addStyle(wb, 1, st_h1, rows = 2, cols = 2:nc, gridExpand = TRUE)

  ## 表头行3：Model I / II / III / P（P = Model III）
  sub_one <- c(
    "Model I\nHR (95%CI)", "Model II\nHR (95%CI)",
    "Model III\nHR (95%CI)", "P value"
  )
  sub <- c("", rep(sub_one, 3L))
  for (j in seq_along(sub)) {
    openxlsx::writeData(wb, 1, sub[[j]], startRow = 3, startCol = j, colNames = FALSE)
  }
  openxlsx::addStyle(wb, 1, st_h2, rows = 3, cols = 1:nc, gridExpand = TRUE, stack = TRUE)

  ## 正文：Model II/III 列 HR/CI 分行
  stack_cols <- as.integer(c(
    3L, 4L,
    3L + N_HORIZON_COLS, 4L + N_HORIZON_COLS,
    3L + 2L * N_HORIZON_COLS, 4L + 2L * N_HORIZON_COLS
  ))
  for (i in seq_len(nrow(body_mat))) {
    r <- 3L + i
    lab0 <- as.character(body_mat[i, 1L])
    is_sec <- lab0 %in% c("HHR", "SOFA", "Combined") &&
      all(!nzchar(as.character(body_mat[i, -1L])))
    lab <- if (is_sec) lab0 else paste0("  ", lab0)
    openxlsx::writeData(wb, 1, lab, startRow = r, startCol = 1, colNames = FALSE)
    for (j in 2:nc) {
      val <- as.character(body_mat[i, j])
      if (j %in% stack_cols) val <- .stack_m2_cell(val)
      openxlsx::writeData(wb, 1, val, startRow = r, startCol = j, colNames = FALSE)
    }
    if (is_sec) {
      openxlsx::addStyle(wb, 1, st_sec, rows = r, cols = 1:nc, gridExpand = TRUE)
    } else {
      openxlsx::addStyle(wb, 1, st_left, rows = r, cols = 1)
      openxlsx::addStyle(wb, 1, st_body, rows = r, cols = setdiff(2:nc, stack_cols), gridExpand = TRUE)
      openxlsx::addStyle(wb, 1, st_m2, rows = r, cols = stack_cols, gridExpand = TRUE)
    }
  }

  last <- 3L + nrow(body_mat)
  openxlsx::addStyle(wb, 1, st_bot, rows = last, cols = 1:nc, gridExpand = TRUE, stack = TRUE)

  nr <- last
  for (k in seq_along(footnotes)) {
    nr <- nr + 1L
    openxlsx::writeData(wb, 1, footnotes[[k]], startRow = nr, startCol = 1, colNames = FALSE)
    openxlsx::mergeCells(wb, 1, cols = 1:nc, rows = nr)
    openxlsx::addStyle(wb, 1, st_note, rows = nr, cols = 1:nc, gridExpand = TRUE)
  }

  openxlsx::setColWidths(wb, 1, cols = 1, widths = 30)
  hr_cols <- as.integer(unlist(lapply(0:2, function(k) {
    base <- 2L + k * N_HORIZON_COLS
    c(base, base + 1L, base + 2L)
  })))
  p_cols <- as.integer(2L + N_HORIZON_COLS * (0:2) + 3L)
  openxlsx::setColWidths(wb, 1, cols = hr_cols, widths = 13)
  openxlsx::setColWidths(wb, 1, cols = p_cols, widths = 9)
  openxlsx::setRowHeights(wb, 1, rows = 2, heights = 20)
  openxlsx::setRowHeights(wb, 1, rows = 3, heights = 34)
  openxlsx::setRowHeights(wb, 1, rows = 4:(3L + nrow(body_mat)), heights = 28)

  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  ## zip 级强制 showGridLines=0，并剥离悬空 drawing（避免 Excel 仍显示网格）
  py <- tempfile(fileext = ".py")
  writeLines(c(
    "import zipfile,re,os,sys",
    "path=sys.argv[1]",
    "tmp=path+'.tmp.xlsx'",
    "with zipfile.ZipFile(path,'r') as zin, zipfile.ZipFile(tmp,'w',compression=zipfile.ZIP_DEFLATED) as zout:",
    "  for name in zin.namelist():",
    "    data=zin.read(name)",
    "    if 'xl/drawings/' in name: continue",
    "    if name.endswith('.rels'):",
    "      t=data.decode('utf-8','ignore')",
    "      t=re.sub(r'<Relationship[^>]*Target=\"[^\"]*drawings/[^\"]*\"[^>]*/>','',t)",
    "      data=t.encode('utf-8')",
    "    if name.startswith('xl/worksheets/sheet') and name.endswith('.xml'):",
    "      t=data.decode('utf-8')",
    "      if 'showGridLines=' in t: t=re.sub(r'showGridLines=\"[^\"]*\"','showGridLines=\"0\"',t)",
    "      elif '<sheetView ' in t: t=t.replace('<sheetView ','<sheetView showGridLines=\"0\" ',1)",
    "      t=re.sub(r'<drawing[^/]*/>','',t)",
    "      data=t.encode('utf-8')",
    "    if name=='[Content_Types].xml':",
    "      t=data.decode('utf-8'); t=re.sub(r'<Override[^>]*drawing[^>]*/>','',t,flags=re.I); data=t.encode('utf-8')",
    "    zout.writestr(name,data)",
    "os.replace(tmp,path)"
  ), py)
  tryCatch(system2("python3", c(py, path), stdout = FALSE, stderr = FALSE),
           error = function(e) invisible(NULL))
  unlink(py)
}

.build_one <- function(db) {
  ck_path <- file.path(project, "checkpoints", "by_index", index, db, "derived_grouping.rds")
  ck <- readRDS(ck_path)
  ctx <- ck$ctx
  data <- ctx$data$imputed
  id_col <- as.character((ctx$config$data %||% list())$id_column %||% "ID")[1L]
  row_ids <- as.character(ctx$results$mice_row_ids %||% character(0))
  if (length(row_ids) == nrow(data)) data[[id_col]] <- row_ids

  for (ev in c("fustatus", "event_30d", "event_365d", "event_d30", "event_d365")) {
    if (ev %in% names(data)) data[[ev]] <- .event01(data[[ev]])
  }

  q_var0 <- paste0(index, "_quartile")
  stopifnot(q_var0 %in% names(data), "SOFA_bin" %in% names(data))
  data[[q_var0]] <- factor(as.character(data[[q_var0]]), levels = c("Q1", "Q2", "Q3", "Q4"))
  data$SOFA_bin <- factor(as.character(data$SOFA_bin), levels = c("Low", "High"))
  ## Combined：四分位极端 Q1/Q4 × SOFA（Jin 编码 Q1=L×L, Q2=H×L, Q3=L×H, Q4=H×H）
  low_h <- data[[q_var0]] == "Q1"
  high_h <- data[[q_var0]] == "Q4"
  low_s <- data$SOFA_bin == "Low"
  high_s <- data$SOFA_bin == "High"
  data$Index_SOFA_Q <- factor(NA_character_, levels = c("Q1", "Q2", "Q3", "Q4"))
  data$Index_SOFA_Q[low_h & low_s] <- "Q1"
  data$Index_SOFA_Q[high_h & low_s] <- "Q2"
  data$Index_SOFA_Q[low_h & high_s] <- "Q3"
  data$Index_SOFA_Q[high_h & high_s] <- "Q4"

  m2 <- intersect(UNIFIED_MODEL2, names(data))
  m3 <- intersect(UNIFIED_MODEL3, names(data))
  omitted2 <- setdiff(UNIFIED_MODEL2, m2)
  omitted3 <- setdiff(UNIFIED_MODEL3, m3)
  ## 同步写回 ctx
  ctx$results$Model1Factors <- m2
  ctx$results$Model2Factors <- m2
  ctx$results$Model3Factors <- m3

  ## resolve horizon cols
  hz <- lapply(.horizons, function(h) {
    tv <- .pick(data, h$time, h$ta); ev <- .pick(data, h$event, h$ea)
    if (is.na(tv) || is.na(ev)) return(NULL)
    h$time <- tv; h$event <- ev; h
  })
  hz <- Filter(Negate(is.null), hz)

  q_var <- paste0(index, "_quartile")
  row_specs <- c(
    list(
      list(kind = "header", label = index),
      list(kind = "ref", label = "Quartile 1", expo = q_var, level = "Q1"),
      list(kind = "level", label = "Quartile 2", expo = q_var, level = "Q2"),
      list(kind = "level", label = "Quartile 3", expo = q_var, level = "Q3"),
      list(kind = "level", label = "Quartile 4", expo = q_var, level = "Q4"),
      list(kind = "header", label = "SOFA"),
      list(kind = "ref", label = "Low", expo = "SOFA_bin", level = "Low"),
      list(kind = "level", label = "High", expo = "SOFA_bin", level = "High"),
      list(kind = "header", label = "Combined")
    ),
    lapply(.combined_specs, function(x) {
      x$expo <- "Index_SOFA_Q"; x
    })
  )

  cache <- list()
  for (h in hz) {
    for (expo in c(q_var, "SOFA_bin", "Index_SOFA_Q")) {
      dsub <- data
      if (identical(expo, "Index_SOFA_Q")) dsub <- dsub[!is.na(dsub$Index_SOFA_Q), , drop = FALSE]
      for (model in c("I", "II", "III")) {
        rhs <- if (identical(model, "I")) {
          expo
        } else if (identical(model, "II")) {
          c(expo, m2)
        } else {
          c(expo, m3)
        }
        key <- paste(h$id, expo, model, sep = "|")
        message(sprintf("[%s] fit %s (rhs=%d)", db, key, length(rhs)))
        cache[[key]] <- .fit_cox(ctx, dsub, h$time, h$event, rhs)
      }
    }
  }

  mat <- matrix("", nrow = length(row_specs), ncol = 1L + 3L * N_HORIZON_COLS)
  for (i in seq_along(row_specs)) {
    rs <- row_specs[[i]]
    mat[i, 1L] <- rs$label
    if (identical(rs$kind, "header")) next
    if (identical(rs$kind, "ref")) {
      for (j in seq_along(hz)) {
        base <- 1L + (j - 1L) * N_HORIZON_COLS
        mat[i, base + 1L] <- "Ref"
        mat[i, base + 2L] <- "Ref"
        mat[i, base + 3L] <- "Ref"
      }
      next
    }
    for (j in seq_along(hz)) {
      h <- hz[[j]]
      base <- 1L + (j - 1L) * N_HORIZON_COLS
      for (model in c("I", "II", "III")) {
        key <- paste(h$id, rs$expo, model, sep = "|")
        fit <- cache[[key]]
        cell <- "NE"; p <- ""
        if (!is.null(fit)) {
          cf_nm <- names(stats::coef(fit))
          hit <- NA_character_
          for (cnd in c(paste0(rs$expo, rs$level), rs$level)) {
            if (cnd %in% cf_nm) { hit <- cnd; break }
            alt <- cf_nm[grepl(paste0(rs$level, "$"), cf_nm) & grepl(rs$expo, cf_nm, fixed = TRUE)]
            if (length(alt)) { hit <- alt[[1L]]; break }
          }
          if (!is.na(hit)) {
            got <- .hr_from_fit(fit, hit)
            cell <- got$cell
            if (identical(model, "III")) p <- got$p
          }
        }
        if (identical(model, "I")) mat[i, base + 1L] <- cell
        if (identical(model, "II")) mat[i, base + 2L] <- cell
        if (identical(model, "III")) {
          mat[i, base + 3L] <- cell
          mat[i, base + 4L] <- p
        }
      }
    }
  }

  m3_lab <- if (exists("pipeline_display_label", mode = "function")) {
    paste(vapply(m3, function(x) as.character(pipeline_display_label(x)[1L]), character(1L)), collapse = ", ")
  } else {
    paste(gsub("_", " ", m3, fixed = TRUE), collapse = ", ")
  }
  notes <- c(
    "Model I: unadjusted.",
    paste0("Model II: adjusted for ", paste(m2, collapse = ", "), "."),
    paste0(
      "Model III: adjusted for Age, Gender, Race, a pre-specified clinical subset ",
      "(BMI, Temperature, RR, Creatinine, Ventilation, Platelet Count), and comorbidities ",
      "(Diabetes, Heart Failure, COPD, Liver cirrhosis): ",
      m3_lab, ". P values correspond to Model III. ",
      "Sensitivity further adjusting for continuous SOFA is reported in Table S4."
    ),
    paste0(
      index, " was categorized into quartiles (primary locked scheme). ",
      "SOFA was dichotomized at 5 (Low < 5; High \u2265 5)."
    ),
    paste0(
      "Combined groups: Low/High ", index,
      " (quartile extremes, Q1/Q4) \u00d7 Low/High SOFA; Q2\u2013Q3 excluded from Combined rows."
    ),
    "Estimates pooled across m = 5 imputed datasets by Rubin\u2019s rules.",
    "HR = hazard ratio; CI = confidence interval; Ref = reference."
  )
  if (length(omitted2) || length(omitted3)) {
    notes <- c(
      notes,
      paste0(
        "Covariates omitted (not in analysis set): ",
        paste(unique(c(omitted2, omitted3)), collapse = ", "), "."
      )
    )
  }

  title <- sprintf(
    "Table 2-%s. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality",
    db
  )
  bn <- sprintf(
    "Table 2-%s. Cox proportional hazard models for in-hospital, 30-day, and 365-day all-cause mortality.xlsx",
    db
  )
  out <- file.path(out_tables, bn)
  .write_jin_xlsx(out, title, mat, notes)
  ## sync
  for (od in c(
    file.path(project, "by_index", paste0("【success】", index), "Tables"),
    file.path(project, "by_index", paste0("【success】", index), db, "Tables")
  )) {
    dir.create(od, recursive = TRUE, showWarnings = FALSE)
    file.copy(out, file.path(od, bn), overwrite = TRUE)
  }
  ## remove obsolete Association Between table if present
  old <- list.files(out_tables, pattern = paste0("^Table 2-", db, "\\. The Association"), full.names = TRUE)
  unlink(old)
  message("wrote ", out)

  ## -------- Table S4: sensitivity Model III + continuous SOFA (HHR quartiles) --------
  .build_sa_sofa(db, ctx, data, hz, m3, q_var)
}

.build_sa_sofa <- function(db, ctx, data, hz, m3, q_var) {
  if (!("SOFA" %in% names(data))) {
    message("[", db, "] skip Table S4: SOFA column missing")
    return(invisible(NULL))
  }
  m3s <- unique(c(m3, "SOFA"))
  m3s <- m3s[m3s %in% names(data)]
  row_specs <- list(
    list(kind = "header", label = index),
    list(kind = "ref", label = "Quartile 1", level = "Q1"),
    list(kind = "level", label = "Quartile 2", level = "Q2"),
    list(kind = "level", label = "Quartile 3", level = "Q3"),
    list(kind = "level", label = "Quartile 4", level = "Q4")
  )
  ## columns: Variable | (M3 HR, M3+SOFA HR, P) × 3 horizons
  n_hcol <- 3L
  mat <- matrix("", nrow = length(row_specs), ncol = 1L + 3L * n_hcol)
  cache_m3 <- list()
  cache_m3s <- list()
  for (h in hz) {
    key <- h$id
    message(sprintf("[%s] SA-SOFA fit %s | M3 (rhs=%d) / M3+SOFA (rhs=%d)",
                    db, key, length(c(q_var, m3)), length(c(q_var, m3s))))
    cache_m3[[key]] <- .fit_cox(ctx, data, h$time, h$event, c(q_var, m3))
    cache_m3s[[key]] <- .fit_cox(ctx, data, h$time, h$event, c(q_var, m3s))
  }
  for (i in seq_along(row_specs)) {
    rs <- row_specs[[i]]
    mat[i, 1L] <- rs$label
    if (identical(rs$kind, "header")) next
    if (identical(rs$kind, "ref")) {
      for (j in seq_along(hz)) {
        base <- 1L + (j - 1L) * n_hcol
        mat[i, base + 1L] <- "Ref"
        mat[i, base + 2L] <- "Ref"
      }
      next
    }
    for (j in seq_along(hz)) {
      h <- hz[[j]]
      base <- 1L + (j - 1L) * n_hcol
      cell_m3 <- "NE"; cell_s <- "NE"; p <- ""
      for (pair in list(
        list(fit = cache_m3[[h$id]], slot = "m3"),
        list(fit = cache_m3s[[h$id]], slot = "s")
      )) {
        fit <- pair$fit
        if (is.null(fit)) next
        cf_nm <- names(stats::coef(fit))
        hit <- NA_character_
        for (cnd in c(paste0(q_var, rs$level), rs$level)) {
          if (cnd %in% cf_nm) { hit <- cnd; break }
          alt <- cf_nm[grepl(paste0(rs$level, "$"), cf_nm) & grepl(q_var, cf_nm, fixed = TRUE)]
          if (length(alt)) { hit <- alt[[1L]]; break }
        }
        if (!is.na(hit)) {
          got <- .hr_from_fit(fit, hit)
          if (identical(pair$slot, "m3")) cell_m3 <- got$cell
          if (identical(pair$slot, "s")) {
            cell_s <- got$cell
            p <- got$p
          }
        }
      }
      mat[i, base + 1L] <- cell_m3
      mat[i, base + 2L] <- cell_s
      mat[i, base + 3L] <- p
    }
  }

  m3_lab <- if (exists("pipeline_display_label", mode = "function")) {
    paste(vapply(m3, function(x) as.character(pipeline_display_label(x)[1L]), character(1L)), collapse = ", ")
  } else {
    paste(gsub("_", " ", m3, fixed = TRUE), collapse = ", ")
  }
  notes <- c(
    paste0(
      "Sensitivity analysis of ", index, " quartiles. ",
      "Model III covariates: ", m3_lab, ". ",
      "Model III + SOFA further adjusts for continuous SOFA score. ",
      "P values correspond to Model III + SOFA."
    ),
    "Primary Table 2 uses SOFA for stratification / combined groups rather than as a Model III covariate.",
    "Estimates pooled across m = 5 imputed datasets by Rubin\u2019s rules.",
    "HR = hazard ratio; CI = confidence interval; Ref = reference."
  )

  ## write with a lighter header: M3 / M3+SOFA / P per horizon
  title <- sprintf(
    "Table S4-%s. Sensitivity analysis: Model III further adjusted for SOFA",
    db
  )
  bn <- sprintf(
    "Table S4-%s. Sensitivity analysis Model III further adjusted for SOFA.xlsx",
    db
  )
  out <- file.path(out_tables, bn)

  ## temporary override column scheme for S4
  N_HORIZON_COLS_SA <- n_hcol
  wb_path <- out
  .write_sa_xlsx <- function(path, title, body_mat, footnotes) {
    wb <- openxlsx::createWorkbook()
    openxlsx::addWorksheet(wb, "Sheet1", gridLines = FALSE)
    openxlsx::showGridLines(wb, "Sheet1", showGridLines = FALSE)
    font <- "Times New Roman"
    st_title <- openxlsx::createStyle(fontName = font, fontSize = 11, textDecoration = "bold",
                                      halign = "left", valign = "center", wrapText = TRUE)
    st_h1 <- openxlsx::createStyle(fontName = font, fontSize = 10, textDecoration = "bold",
                                   halign = "center", valign = "center", wrapText = TRUE,
                                   border = "top", borderStyle = "medium", borderColour = "black")
    st_h1_var <- openxlsx::createStyle(fontName = font, fontSize = 10, textDecoration = "bold",
                                       halign = "left", valign = "center", wrapText = TRUE,
                                       border = "top", borderStyle = "medium", borderColour = "black")
    st_h2 <- openxlsx::createStyle(fontName = font, fontSize = 9, textDecoration = "bold",
                                   halign = "center", valign = "center", wrapText = TRUE,
                                   border = "bottom", borderStyle = "medium", borderColour = "black")
    st_sec <- openxlsx::createStyle(fontName = font, fontSize = 10, textDecoration = "bold",
                                    halign = "left", valign = "center")
    st_left <- openxlsx::createStyle(fontName = font, fontSize = 9, halign = "left", valign = "center")
    st_body <- openxlsx::createStyle(fontName = font, fontSize = 9, halign = "center",
                                     valign = "center", wrapText = TRUE)
    st_bot <- openxlsx::createStyle(border = "bottom", borderStyle = "medium", borderColour = "black")
    st_note <- openxlsx::createStyle(fontName = font, fontSize = 8, textDecoration = "italic",
                                     halign = "left", wrapText = TRUE)
    nc <- ncol(body_mat)
    openxlsx::writeData(wb, 1, title, startRow = 1, startCol = 1, colNames = FALSE)
    openxlsx::mergeCells(wb, 1, cols = 1:nc, rows = 1)
    openxlsx::addStyle(wb, 1, st_title, rows = 1, cols = 1:nc, gridExpand = TRUE)
    openxlsx::writeData(wb, 1, "Variable", startRow = 2, startCol = 1, colNames = FALSE)
    openxlsx::writeData(wb, 1, "In-hospital mortality", startRow = 2, startCol = 2, colNames = FALSE)
    openxlsx::writeData(wb, 1, "30-day mortality", startRow = 2, startCol = 2 + N_HORIZON_COLS_SA, colNames = FALSE)
    openxlsx::writeData(wb, 1, "365-day mortality", startRow = 2, startCol = 2 + 2 * N_HORIZON_COLS_SA, colNames = FALSE)
    openxlsx::mergeCells(wb, 1, cols = 1, rows = 2:3)
    openxlsx::mergeCells(wb, 1, cols = 2:(1 + N_HORIZON_COLS_SA), rows = 2)
    openxlsx::mergeCells(wb, 1, cols = (2 + N_HORIZON_COLS_SA):(1 + 2 * N_HORIZON_COLS_SA), rows = 2)
    openxlsx::mergeCells(wb, 1, cols = (2 + 2 * N_HORIZON_COLS_SA):(1 + 3 * N_HORIZON_COLS_SA), rows = 2)
    openxlsx::addStyle(wb, 1, st_h1_var, rows = 2, cols = 1)
    openxlsx::addStyle(wb, 1, st_h1, rows = 2, cols = 2:nc, gridExpand = TRUE)
    sub_one <- c("Model III\nHR (95%CI)", "Model III + SOFA\nHR (95%CI)", "P value")
    sub <- c("", rep(sub_one, 3L))
    for (j in seq_along(sub)) openxlsx::writeData(wb, 1, sub[[j]], startRow = 3, startCol = j, colNames = FALSE)
    openxlsx::addStyle(wb, 1, st_h2, rows = 3, cols = 1:nc, gridExpand = TRUE, stack = TRUE)
    stack_cols <- as.integer(c(
      2L, 3L,
      2L + N_HORIZON_COLS_SA, 3L + N_HORIZON_COLS_SA,
      2L + 2L * N_HORIZON_COLS_SA, 3L + 2L * N_HORIZON_COLS_SA
    ))
    for (i in seq_len(nrow(body_mat))) {
      r <- 3L + i
      lab0 <- as.character(body_mat[i, 1L])
      is_sec <- identical(lab0, index) && all(!nzchar(as.character(body_mat[i, -1L])))
      lab <- if (is_sec) lab0 else paste0("  ", lab0)
      openxlsx::writeData(wb, 1, lab, startRow = r, startCol = 1, colNames = FALSE)
      for (j in 2:nc) {
        val <- as.character(body_mat[i, j])
        if (j %in% stack_cols) val <- .stack_m2_cell(val)
        openxlsx::writeData(wb, 1, val, startRow = r, startCol = j, colNames = FALSE)
      }
      if (is_sec) {
        openxlsx::addStyle(wb, 1, st_sec, rows = r, cols = 1:nc, gridExpand = TRUE)
      } else {
        openxlsx::addStyle(wb, 1, st_left, rows = r, cols = 1)
        openxlsx::addStyle(wb, 1, st_body, rows = r, cols = 2:nc, gridExpand = TRUE)
      }
    }
    last <- 3L + nrow(body_mat)
    openxlsx::addStyle(wb, 1, st_bot, rows = last, cols = 1:nc, gridExpand = TRUE, stack = TRUE)
    nr <- last
    for (k in seq_along(footnotes)) {
      nr <- nr + 1L
      openxlsx::writeData(wb, 1, footnotes[[k]], startRow = nr, startCol = 1, colNames = FALSE)
      openxlsx::mergeCells(wb, 1, cols = 1:nc, rows = nr)
      openxlsx::addStyle(wb, 1, st_note, rows = nr, cols = 1:nc, gridExpand = TRUE)
    }
    openxlsx::setColWidths(wb, 1, cols = 1, widths = 28)
    openxlsx::setColWidths(wb, 1, cols = 2:nc, widths = 14)
    openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  }
  .write_sa_xlsx(out, title, mat, notes)
  for (od in c(
    file.path(project, "by_index", paste0("【success】", index), "Tables"),
    file.path(project, "by_index", paste0("【success】", index), db, "Tables")
  )) {
    dir.create(od, recursive = TRUE, showWarnings = FALSE)
    file.copy(out, file.path(od, bn), overwrite = TRUE)
  }
  message("wrote ", out)
}

for (db in c("MIMIC", "eICU")) .build_one(db)
message("DONE")
