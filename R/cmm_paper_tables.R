###############################################################################
# cmm_paper_tables.R — Liu 2026 CMM 文献表格式
#
# 由 R/ckm_block_helpers.R 在 cmm_metsir_fi_cum.R 之后加载。
# 三线表、双行表头、分组加粗、水平缩进、脚注、Times New Roman。
# 数值保持本地估计，不改写成文献人数或文献 HR。
###############################################################################

cmm_paper_int <- function(n) {
  n <- suppressWarnings(as.integer(n))
  if (!length(n) || is.na(n)) return("")
  format(n, big.mark = ",", scientific = FALSE, trim = TRUE)
}

cmm_paper_p <- function(x) {
  x <- trimws(as.character(x %||% ""))
  if (!nzchar(x) || is.na(x)) return("")
  x <- sub("^<\\s*", "< ", x)
  x <- sub("^>\\s*", "> ", x)
  x
}

cmm_paper_pct_cell <- function(x) {
  x <- trimws(as.character(x %||% ""))
  if (!nzchar(x) || is.na(x)) return("")
  m <- regexec("^([0-9,]+)\\s*\\(([0-9.]+)%\\)$", x)
  hit <- regmatches(x, m)[[1]]
  if (length(hit) == 3L) {
    n <- as.integer(gsub(",", "", hit[[2]]))
    return(sprintf("%s (%.2f%%)", cmm_paper_int(n), as.numeric(hit[[3]])))
  }
  if (grepl("^[0-9,]+$", x)) return(cmm_paper_int(gsub(",", "", x)))
  x
}

cmm_paper_blank <- function(x) {
  x <- as.character(x)
  x[is.na(x)] <- ""
  x
}

cmm_read_flat_xlsx <- function(path) {
  raw <- openxlsx::read.xlsx(path, colNames = FALSE, skipEmptyRows = FALSE)
  title <- as.character(raw[1, 1])
  hdr_row <- 3L
  hdr <- as.character(unlist(raw[hdr_row, ], use.names = FALSE))
  hdr <- hdr[!is.na(hdr) & nzchar(hdr)]
  body <- raw[seq.int(hdr_row + 1L, nrow(raw)), seq_along(hdr), drop = FALSE]
  names(body) <- hdr
  for (nm in names(body)) body[[nm]] <- cmm_paper_blank(body[[nm]])
  list(title = title, body = body)
}

cmm_pub_write <- function(path, title, header1, header2 = NULL, body,
                          bold_rows = integer(0), note = "",
                          widths = NULL, landscape = FALSE,
                          left_cols = 1L, merges = NULL) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("openxlsx is required for CMM publication tables", call. = FALSE)
  }
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  body <- as.data.frame(body, stringsAsFactors = FALSE, check.names = FALSE)
  nc <- ncol(body)
  header1 <- as.character(header1)
  if (length(header1) != nc) stop("header1 length mismatch for ", basename(path), call. = FALSE)
  if (!is.null(header2)) {
    header2 <- as.character(header2)
    if (length(header2) != nc) stop("header2 length mismatch for ", basename(path), call. = FALSE)
  }
  wb <- openxlsx::createWorkbook()
  openxlsx::modifyBaseFont(wb, fontSize = 11, fontName = "Times New Roman")
  openxlsx::addWorksheet(wb, "Table", gridLines = FALSE)
  openxlsx::writeData(wb, "Table", title, startRow = 1, startCol = 1)
  openxlsx::mergeCells(wb, "Table", cols = seq_len(nc), rows = 1)
  hrow <- 2L
  openxlsx::writeData(wb, "Table", t(header1), startRow = hrow, startCol = 1, colNames = FALSE)
  if (!is.null(header2)) {
    openxlsx::writeData(wb, "Table", t(header2), startRow = hrow + 1L, startCol = 1, colNames = FALSE)
  }
  if (!is.null(merges)) {
    for (mg in merges) {
      openxlsx::mergeCells(wb, "Table", cols = mg$cols, rows = mg$rows)
    }
  }
  body_start <- if (is.null(header2)) 3L else 4L
  if (nrow(body)) {
    openxlsx::writeData(wb, "Table", body, startRow = body_start, startCol = 1, colNames = FALSE)
  }
  last_body <- body_start + max(nrow(body), 1L) - 1L
  note_row <- last_body + 1L
  if (nzchar(note)) {
    openxlsx::writeData(wb, "Table", note, startRow = note_row, startCol = 1)
    openxlsx::mergeCells(wb, "Table", cols = seq_len(nc), rows = note_row)
  }

  title_style <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 12, textDecoration = "bold",
    halign = "left", valign = "center", wrapText = TRUE
  )
  head_top <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE,
    border = "top", borderStyle = "medium"
  )
  head_bot <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE,
    border = "bottom", borderStyle = "thin"
  )
  head_both <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE,
    border = c("top", "bottom"), borderStyle = c("medium", "thin")
  )
  left_style <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, halign = "left", valign = "center", wrapText = TRUE
  )
  center_style <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, halign = "center", valign = "center", wrapText = TRUE
  )
  bold_left <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "left", valign = "center", wrapText = TRUE
  )
  bold_center <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE
  )
  last_left <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, halign = "left", valign = "center",
    wrapText = TRUE, border = "bottom", borderStyle = "medium"
  )
  last_center <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, halign = "center", valign = "center",
    wrapText = TRUE, border = "bottom", borderStyle = "medium"
  )
  last_bold_left <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "left", valign = "center", wrapText = TRUE,
    border = "bottom", borderStyle = "medium"
  )
  last_bold_center <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 11, textDecoration = "bold",
    halign = "center", valign = "center", wrapText = TRUE,
    border = "bottom", borderStyle = "medium"
  )
  note_style <- openxlsx::createStyle(
    fontName = "Times New Roman", fontSize = 9, halign = "left", valign = "top", wrapText = TRUE
  )

  openxlsx::addStyle(wb, "Table", title_style, rows = 1, cols = seq_len(nc), gridExpand = TRUE, stack = TRUE)
  openxlsx::setRowHeights(wb, "Table", rows = 1, heights = 36)
  if (is.null(header2)) {
    openxlsx::addStyle(wb, "Table", head_both, rows = hrow, cols = seq_len(nc), gridExpand = TRUE, stack = TRUE)
    openxlsx::setRowHeights(wb, "Table", rows = hrow, heights = 32)
  } else {
    openxlsx::addStyle(wb, "Table", head_top, rows = hrow, cols = seq_len(nc), gridExpand = TRUE, stack = TRUE)
    openxlsx::addStyle(wb, "Table", head_bot, rows = hrow + 1L, cols = seq_len(nc), gridExpand = TRUE, stack = TRUE)
    openxlsx::setRowHeights(wb, "Table", rows = hrow:(hrow + 1L), heights = c(20, 22))
  }
  if (nrow(body)) {
    for (i in seq_len(nrow(body))) {
      rr <- body_start + i - 1L
      is_last <- identical(rr, last_body)
      is_bold <- i %in% bold_rows
      for (cc in seq_len(nc)) {
        is_left <- cc %in% left_cols
        st <- if (is_last && is_bold && is_left) last_bold_left
        else if (is_last && is_bold) last_bold_center
        else if (is_last && is_left) last_left
        else if (is_last) last_center
        else if (is_bold && is_left) bold_left
        else if (is_bold) bold_center
        else if (is_left) left_style
        else center_style
        openxlsx::addStyle(wb, "Table", st, rows = rr, cols = cc, stack = TRUE)
      }
    }
  }
  if (nzchar(note)) {
    openxlsx::addStyle(wb, "Table", note_style, rows = note_row, cols = seq_len(nc), gridExpand = TRUE, stack = TRUE)
    note_h <- max(48, 16 * ceiling(nchar(note) / max(40, 12 * nc)))
    openxlsx::setRowHeights(wb, "Table", rows = note_row, heights = note_h)
  }
  if (is.null(widths)) widths <- rep(16, nc)
  openxlsx::setColWidths(wb, "Table", cols = seq_len(nc), widths = widths)
  openxlsx::pageSetup(
    wb, "Table", orientation = if (isTRUE(landscape)) "landscape" else "portrait",
    fitToWidth = 1, fitToHeight = 0, paperSize = 9
  )
  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  surg <- c("R/pub_xlsx_surgical.R", "E:/01block/01Block-new-Final/R/pub_xlsx_surgical.R")
  surg <- surg[file.exists(surg)][1]
  if (!is.na(surg) && !exists("pub_xlsx_strip", mode = "function")) {
    try(source(surg, local = FALSE), silent = TRUE)
  }
  if (exists("pub_xlsx_strip", mode = "function")) try(pub_xlsx_strip(path), silent = TRUE)
  invisible(path)
}

cmm_t1_note <- function() {
  txt <- paste(
    "Note. Continuous variables are shown as mean (standard deviation) or median (interquartile range).",
    "Categorical variables are shown as n (%), with percentages based on available observations.",
    "Columns are defined by CMM status during Wave 1 cohort follow-up, including cases first recorded at Waves 2-3.",
    "The Wave 3 and cumulative measures and class assignments use exposure data through Wave 3.",
    "Participants without paired Wave 3 measures are listed as unclassified; percentages use the column sample size.",
    "BMI, body mass index. CMM, cardiometabolic multimorbidity. FI, frailty index.",
    "METS-IR, metabolic score for insulin resistance."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  txt
}

cmm_t2_note <- function() {
  txt <- paste(
    "Note. Follow-up began at Wave 1 for baseline measures and at the Wave 3 landmark for cumulative measures.",
    "Values are hazard ratios (HRs) and 95% CIs from Cox proportional hazards models.",
    "Model 1 was adjusted for age, sex, and marital status.",
    "Model 2 was adjusted for age, sex, marital status, residence, drinking status, smoking status, education level,",
    "liver disease, kidney disease, dyslipidemia, hypertension, glucose-lowering medication use,",
    "antihypertensive medication use, and lipid-lowering medication use.",
    "Per-SD estimates use the analytical-sample SD. T1 was the reference category.",
    "Abbreviations: CI, confidence interval. CMM, cardiometabolic multimorbidity. FI, frailty index.",
    "HR, hazard ratio. METS-IR, metabolic score for insulin resistance. SD, standard deviation."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  txt
}

cmm_t3_note <- function() {
  txt <- paste(
    "Note. Follow-up began at the Wave 3 landmark. Values are HRs and 95% CIs from Cox proportional hazards models.",
    "Model 1 and Model 2 adjustments are defined in Table 2. Class 1 was the reference group.",
    "Abbreviations: CI, confidence interval. CMM, cardiometabolic multimorbidity. FI, frailty index.",
    "HR, hazard ratio. METS-IR, metabolic score for insulin resistance."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  txt
}

cmm_t4_note <- function() {
  txt <- paste(
    "Note. Follow-up began at Wave 1 for baseline measures and at the Wave 3 landmark for cumulative measures.",
    "Values are Model 2 HRs and 95% CIs for each SD increase in the corresponding exposure.",
    "Model 2 was adjusted for all covariates listed in Table 2 except the stratifying variable.",
    "P values for interaction were derived from multiplicative interaction terms.",
    "Abbreviations: CI, confidence interval. CMM, cardiometabolic multimorbidity.",
    "HR, hazard ratio. METS-IR, metabolic score for insulin resistance. SD, standard deviation."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  txt
}

cmm_t5_note <- function() {
  txt <- paste(
    "Note. AUCs and 95% CIs were obtained from conventional ROC analyses using binary CMM status observed during Wave 1 cohort follow-up,",
    "including cases first recorded at Waves 2-3. Cumulative scores incorporate measurements through Wave 3.",
    "The sample-derived thresholds are on the original score scales. Sensitivity and specificity were evaluated in the same sample.",
    "An asterisk indicates P < 0.05 for the DeLong comparison with cumulative METS-IR-FI.",
    "NRI estimates are reported with 95% CIs.",
    "Abbreviations: AUC, area under the receiver operating characteristic curve. CI, confidence interval.",
    "CMM, cardiometabolic multimorbidity. FI, frailty index. METS-IR, metabolic score for insulin resistance.",
    "NRI, net reclassification improvement. ROC, receiver operating characteristic."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  txt
}

cmm_t6_note <- function() {
  txt <- paste(
    "Note. Estimates are Model 2 HRs and 95% CIs. Sensitivity analyses 1-5 present estimates from the individual imputed datasets.",
    "Sensitivity analysis 6 excluded participants who developed CMM within 2 years.",
    "Sensitivity analysis 7 further adjusted for low-density lipoprotein cholesterol, total cholesterol, C-reactive protein, creatinine, and uric acid.",
    "Sensitivity analysis 8 pools the log-HR estimates and their variances from analyses 1-5 using Rubin's rules.",
    "Class 1 was the reference group.",
    "Abbreviations: CI, confidence interval. CMM, cardiometabolic multimorbidity. HR, hazard ratio.",
    "METS-IR-FI, combined metabolic score for insulin resistance and frailty index. SD, standard deviation."
  )
  if (exists("cmm_relabel", mode = "function")) txt <- cmm_relabel(txt)
  txt
}

cmm_disease_rows <- function(d) {
  if (is.null(d) || !nrow(d)) return(NULL)
  ev1 <- if (exists("cmm_profile", mode = "function")) cmm_profile()$outcome_event else "Incident CMM"
  ev0 <- if (exists("cmm_profile", mode = "function")) cmm_profile()$outcome_none else "No incident CMM"
  d$Incident_CMM <- factor(
    ifelse(d$event_base == 1, ev1, ev0),
    levels = c(ev0, ev1)
  )
  specs <- list(
    list(col = "cmm1_dm", lab = "DM"),
    list(col = "cmm1_heart", lab = "Heart disease"),
    list(col = "cmm1_stroke", lab = "Stroke")
  )
  rows <- list()
  for (sp in specs) {
    if (!sp$col %in% names(d)) next
    v <- cmm_yes(d[[sp$col]])
    ok <- !is.na(v)
    tab <- table(factor(ifelse(v[ok] == 1, "Yes", "No"), levels = c("No", "Yes")),
                 d$Incident_CMM[ok])
    p <- tryCatch(stats::chisq.test(tab)$p.value, error = function(e) NA_real_)
    rows[[length(rows) + 1L]] <- data.frame(
      Characteristic = sp$lab, `No incident CMM` = "", `Incident CMM` = "",
      P = cmm_fmt_p(p), stringsAsFactors = FALSE, check.names = FALSE
    )
    for (lv in c("No", "Yes")) {
      a <- as.integer(tab[lv, ev0])
      b <- as.integer(tab[lv, ev1])
      n0 <- sum(d$Incident_CMM[ok] == ev0)
      n1 <- sum(d$Incident_CMM[ok] == ev1)
      rows[[length(rows) + 1L]] <- data.frame(
        Characteristic = paste0("  ", lv),
        `No incident CMM` = sprintf("%s (%.2f%%)", cmm_paper_int(a), 100 * a / max(n0, 1L)),
        `Incident CMM` = sprintf("%s (%.2f%%)", cmm_paper_int(b), 100 * b / max(n1, 1L)),
        P = "", stringsAsFactors = FALSE, check.names = FALSE
      )
    }
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

cmm_reshape_table1 <- function(body, disease = NULL) {
  lab_map <- c(
    "No. of participants" = "Overall cohort, No.",
    "Age, years" = "Age, y",
    "Wave 1 METS-IR" = "METS-IR Wave 1",
    "Wave 1 FI" = "FI Wave 1",
    "Wave 1 METS-IR-FI" = "METS-IR-FI Wave 1",
    "Wave 3 METS-IR" = "METS-IR Wave 3",
    "Wave 3 FI" = "FI Wave 3",
    "Wave 3 METS-IR-FI" = "METS-IR-FI Wave 3",
    "Education" = "Education level",
    "Current drinking" = "Drinking status",
    "Current smoking" = "Smoking status",
    "Glucose-lowering medication" = "Glucose-lowering medication use",
    "Antihypertensive medication" = "Antihypertensive medication use",
    "Lipid-lowering medication" = "Lipid-lowering medication use",
    "  Primary" = "  Primary school",
    "  High school and above" = "  High school or above"
  )
  if (exists("cmm_triple_labs", mode = "function") && exists("cmm_profile_active", mode = "function") &&
      isTRUE(cmm_profile_active())) {
    labs <- cmm_triple_labs()
    lab_map[paste("Wave 1", labs[1])] <- paste(labs[1], "Wave 1")
    lab_map[paste("Wave 1", labs[3])] <- paste(labs[3], "Wave 1")
    lab_map[paste("Wave 3", labs[1])] <- paste(labs[1], "Wave 3")
    lab_map[paste("Wave 3", labs[3])] <- paste(labs[3], "Wave 3")
  }
  if ("Overall" %in% names(body)) body$Overall <- NULL
  if ("P value" %in% names(body) && !"P" %in% names(body)) names(body)[names(body) == "P value"] <- "P"
  ch <- as.character(body$Characteristic)
  ch <- ifelse(ch %in% names(lab_map), unname(lab_map[ch]), ch)
  if (exists("cmm_relabel", mode = "function")) ch <- cmm_relabel(ch)
  body$Characteristic <- ch
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    drop_h <- grepl("^(Hypertension|Antihypertensive medication)", body$Characteristic)
    # keep indented Yes/No only if header kept; drop header and following indented rows
    keep <- rep(TRUE, nrow(body))
    i <- 1L
    while (i <= nrow(body)) {
      if (body$Characteristic[i] %in% c("Hypertension", "Antihypertensive medication use",
                                        "Antihypertensive medication")) {
        j <- i
        while (j < nrow(body) && startsWith(body$Characteristic[j + 1L], "  ")) j <- j + 1L
        keep[i:j] <- FALSE
        i <- j + 1L
      } else {
        i <- i + 1L
      }
    }
    body <- body[keep, , drop = FALSE]
  }
  # paper marital order: Other then Married
  i_m <- which(body$Characteristic == "  Married")
  i_o <- which(body$Characteristic == "  Other")
  if (length(i_m) == 1L && length(i_o) == 1L && i_m < i_o) {
    tmp <- body[i_m, ]
    body[i_m, ] <- body[i_o, ]
    body[i_o, ] <- tmp
  }
  labs <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  order_keys <- c(
    "Overall cohort, No.", "Age, y", "Height, m", "Weight, kg", "BMI, kg/m\u00b2",
    paste(labs[1], "Wave 1"), paste(labs[1], "Wave 3"), "FI Wave 1", "FI Wave 3",
    paste(labs[3], "Wave 1"), paste(labs[3], "Wave 3"),
    paste("Cumulative", labs[1]), "Cumulative FI", paste("Cumulative", labs[3]),
    "Sex", "Residence", "Marital status", "Education level",
    "Drinking status", "Smoking status",
    "Liver disease", "Kidney disease", "Dyslipidemia", "Hypertension",
    "Antihypertensive medication use", "Glucose-lowering medication use",
    "Lipid-lowering medication use",
    "DM", "Heart disease", "Stroke",
    paste(labs[1], "trajectory class"), "FI trajectory class", paste(labs[3], "trajectory class")
  )
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    order_keys <- setdiff(order_keys, c("Hypertension", "Antihypertensive medication use"))
  }
  # attach following indented levels to each header
  groups <- list()
  i <- 1L
  while (i <= nrow(body)) {
    key <- body$Characteristic[i]
    j <- i
    if (!startsWith(key, "  ")) {
      while (j < nrow(body) && startsWith(body$Characteristic[j + 1L], "  ")) j <- j + 1L
    }
    groups[[key]] <- body[i:j, , drop = FALSE]
    i <- j + 1L
  }
  if (!is.null(disease) && nrow(disease)) {
    k <- 1L
    while (k <= nrow(disease)) {
      key <- disease$Characteristic[k]
      j <- k
      while (j < nrow(disease) && startsWith(disease$Characteristic[j + 1L], "  ")) j <- j + 1L
      groups[[key]] <- disease[k:j, , drop = FALSE]
      k <- j + 1L
    }
  }
  keep <- intersect(order_keys, names(groups))
  extra <- setdiff(names(groups), keep)
  out <- do.call(rbind, c(groups[keep], groups[extra]))
  rownames(out) <- NULL
  n0 <- gsub(",", "", out$`No incident CMM`[out$Characteristic == "Overall cohort, No."])
  n1 <- gsub(",", "", out$`Incident CMM`[out$Characteristic == "Overall cohort, No."])
  out$`No incident CMM` <- vapply(out$`No incident CMM`, cmm_paper_pct_cell, character(1))
  out$`Incident CMM` <- vapply(out$`Incident CMM`, cmm_paper_pct_cell, character(1))
  out$`No incident CMM` <- gsub("([0-9])-([0-9])", "\\1–\\2", out$`No incident CMM`)
  out$`Incident CMM` <- gsub("([0-9])-([0-9])", "\\1–\\2", out$`Incident CMM`)
  # 分类百分比按该变量有记录的人数重算，与脚注 available observations 一致
  i <- 1L
  while (i <= nrow(out)) {
    if (!startsWith(out$Characteristic[i], "  ") && i < nrow(out) && startsWith(out$Characteristic[i + 1L], "  ")) {
      j <- i + 1L
      while (j < nrow(out) && startsWith(out$Characteristic[j + 1L], "  ")) j <- j + 1L
      for (col in c("No incident CMM", "Incident CMM")) {
        ns <- vapply(out[[col]][ (i + 1L):j ], function(z) {
          m <- regexec("^([0-9,]+)", z)
          hit <- regmatches(z, m)[[1]]
          if (length(hit) == 2L) as.integer(gsub(",", "", hit[[2]])) else NA_integer_
        }, integer(1))
        den <- sum(ns, na.rm = TRUE)
        if (den > 0L) {
          for (k in seq_along(ns)) {
            if (!is.na(ns[[k]])) {
              out[[col]][i + k] <- sprintf("%s (%.2f%%)", cmm_paper_int(ns[[k]]), 100 * ns[[k]] / den)
            }
          }
        }
      }
      i <- j + 1L
    } else {
      i <- i + 1L
    }
  }
  out$P <- vapply(out$P, cmm_paper_p, character(1))
  out$Characteristic[out$Characteristic == "Overall cohort, No."] <- "Overall cohort, No."
  # overall row already holds counts; header carries n
  list(
    header1 = c("Characteristic", "No incident CMM", "Incident CMM", "P value"),
    header2 = c("", sprintf("(n = %s)", cmm_paper_int(n0)), sprintf("(n = %s)", cmm_paper_int(n1)), ""),
    body = out[, c("Characteristic", "No incident CMM", "Incident CMM", "P"), drop = FALSE],
    bold = which(!startsWith(out$Characteristic, "  ") & out$Characteristic != "Overall cohort, No." &
                   !out$Characteristic %in% c("Age, y", "Height, m", "Weight, kg", "BMI, kg/m\u00b2",
                                              "METS-IR Wave 1", "METS-IR Wave 3", "FI Wave 1", "FI Wave 3",
                                              "METS-IR-FI Wave 1", "METS-IR-FI Wave 3",
                                              "Cumulative METS-IR", "Cumulative FI", "Cumulative METS-IR-FI")),
    merges = list(
      list(cols = 1, rows = 2:3),
      list(cols = 4, rows = 2:3)
    ),
    widths = c(42, 22, 22, 12),
    note = cmm_t1_note()
  )
}

cmm_model_header <- function() {
  list(
    header1 = c("Exposure", "Crude model", "", "Model 1", "", "Model 2", ""),
    header2 = c("", "HR (95% CI)", "P value", "HR (95% CI)", "P value", "HR (95% CI)", "P value"),
    merges = list(
      list(cols = 1, rows = 2:3),
      list(cols = 2:3, rows = 2),
      list(cols = 4:5, rows = 2),
      list(cols = 6:7, rows = 2)
    )
  )
}

cmm_reshape_table2 <- function(body) {
  rows <- list()
  bold <- integer(0)
  labs <- unique(sub(" (T[123]|P for trend|\\(per SD increase\\))$", "", body$Exposure))
  # body exposure already like "Baseline METS-IR (per SD increase)"
  labs <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  blocks <- c(
    paste("Baseline", labs[1]), "Baseline FI", paste("Baseline", labs[3]),
    paste("Cumulative", labs[1]), "Cumulative FI", paste("Cumulative", labs[3])
  )
  hr_cols <- c("Crude model HR (95% CI)", "Crude model P value",
               "Model 1 HR (95% CI)", "Model 1 P value",
               "Model 2 HR (95% CI)", "Model 2 P value")
  take <- function(name) {
    hit <- body[body$Exposure == name, hr_cols, drop = FALSE]
    if (!nrow(hit)) return(rep("", 6))
    as.character(unlist(hit[1, ], use.names = FALSE))
  }
  for (lab in blocks) {
    cont <- take(paste0(lab, " (per SD increase)"))
    rows[[length(rows) + 1L]] <- c(paste0(lab, " (per SD increase)"), cont)
    bold <- c(bold, length(rows))
    rows[[length(rows) + 1L]] <- c(paste0(lab, " tertiles"), rep("", 6))
    bold <- c(bold, length(rows))
    for (lv in c("T1", "T2", "T3")) {
      vals <- take(paste0(lab, " ", lv))
      vals <- ifelse(vals == "Reference", "Reference", vals)
      rows[[length(rows) + 1L]] <- c(paste0("  ", lv), vals)
    }
    tr <- take(paste0(lab, " P for trend"))
    rows[[length(rows) + 1L]] <- c("  P for trend", tr)
  }
  mat <- do.call(rbind, rows)
  df <- as.data.frame(mat, stringsAsFactors = FALSE)
  names(df) <- c("Exposure", "cHR", "cP", "m1HR", "m1P", "m2HR", "m2P")
  for (nm in c("cP", "m1P", "m2P")) df[[nm]] <- vapply(df[[nm]], cmm_paper_p, character(1))
  hd <- cmm_model_header()
  list(
    header1 = hd$header1, header2 = hd$header2, merges = hd$merges,
    body = df, bold = bold, widths = c(38, 20, 12, 20, 12, 20, 12),
    note = cmm_t2_note(), landscape = TRUE
  )
}

cmm_reshape_table3 <- function(body) {
  rows <- list()
  bold <- integer(0)
  hr_cols <- c("Crude model HR (95% CI)", "Crude model P value",
               "Model 1 HR (95% CI)", "Model 1 P value",
               "Model 2 HR (95% CI)", "Model 2 P value")
  labs <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  classes <- c(paste(labs[1], "trajectory class"), "FI trajectory class", paste(labs[3], "trajectory class"))
  for (lab in classes) {
    rows[[length(rows) + 1L]] <- c(lab, rep("", 6))
    bold <- c(bold, length(rows))
    for (lv in c("Class 1", "Class 2", "Class 3")) {
      hit <- body[body$Exposure == paste(lab, lv), hr_cols, drop = FALSE]
      vals <- if (nrow(hit)) as.character(unlist(hit[1, ], use.names = FALSE)) else rep("", 6)
      rows[[length(rows) + 1L]] <- c(paste0("  ", lv), vals)
    }
  }
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- c("Exposure", "cHR", "cP", "m1HR", "m1P", "m2HR", "m2P")
  for (nm in c("cP", "m1P", "m2P")) df[[nm]] <- vapply(df[[nm]], cmm_paper_p, character(1))
  hd <- cmm_model_header()
  list(
    header1 = hd$header1, header2 = hd$header2, merges = hd$merges,
    body = df, bold = bold, widths = c(34, 20, 12, 20, 12, 20, 12),
    note = cmm_t3_note(), landscape = TRUE
  )
}

cmm_reshape_table4 <- function(body) {
  lab_map <- c(
    "Age group: P for interaction" = "Age, y",
    "Sex: P for interaction" = "Sex",
    "Marital: P for interaction" = "Marital status",
    "Current drinking: P for interaction" = "Drinking status",
    "Current smoking: P for interaction" = "Smoking status",
    "Hypertension: P for interaction" = "Hypertension",
    "Liver disease: P for interaction" = "Liver disease",
    "Kidney disease: P for interaction" = "Kidney disease",
    "Dyslipidemia: P for interaction" = "Dyslipidemia",
    "Glucose-lowering medication: P for interaction" = "Glucose-lowering medication use",
    "Antihypertensive medication: P for interaction" = "Antihypertensive medication use",
    "Lipid-lowering medication: P for interaction" = "Lipid-lowering medication use"
  )
  ch <- as.character(body[[1]])
  ch <- ifelse(ch %in% names(lab_map), unname(lab_map[ch]), ch)
  body[[1]] <- ch
  names(body) <- c("Subgroup", "bHR", "bP", "cHR", "cP")
  body$bP <- vapply(body$bP, cmm_paper_p, character(1))
  body$cP <- vapply(body$cP, cmm_paper_p, character(1))
  bold <- which(!startsWith(body$Subgroup, "  "))
  list(
    header1 = c("Subgroup", "Baseline METS-IR-FI", "P for interaction",
                "Cumulative METS-IR-FI", "P for interaction"),
    header2 = c("", "HR (95% CI)", "", "HR (95% CI)", ""),
    merges = list(
      list(cols = 1, rows = 2:3),
      list(cols = 3, rows = 2:3),
      list(cols = 5, rows = 2:3)
    ),
    body = body, bold = bold, widths = c(36, 24, 16, 26, 16),
    note = cmm_t4_note(), landscape = TRUE
  )
}

cmm_reshape_table5 <- function(body) {
  names(body) <- c("Predictor", "AUC", "Threshold", "Specificity", "Sensitivity", "NRI", "DeLong")
  body$Threshold <- sub("(\\.[0-9]*[1-9])0+$", "\\1", body$Threshold)
  body$Threshold <- sub("\\.000$", "", body$Threshold)
  out <- body[, c("Predictor", "AUC", "Threshold", "Specificity", "Sensitivity", "NRI")]
  list(
    header1 = c("Predictor", "AUC (95% CI)", "Sample-derived", "Specificity", "Sensitivity", "NRI (95% CI), %"),
    header2 = c("", "", "ROC threshold", "", "", ""),
    merges = list(
      list(cols = 1, rows = 2:3),
      list(cols = 2, rows = 2:3),
      list(cols = 4, rows = 2:3),
      list(cols = 5, rows = 2:3),
      list(cols = 6, rows = 2:3)
    ),
    body = out, bold = integer(0),
    widths = c(28, 24, 16, 14, 14, 24),
    note = cmm_t5_note(), landscape = TRUE
  )
}

cmm_reshape_table6 <- function(body) {
  rows <- list()
  bold <- integer(0)
  rows[[1]] <- as.character(unlist(body[1, ], use.names = FALSE))
  rows[[2]] <- as.character(unlist(body[2, ], use.names = FALSE))
  labj <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs()[[3]] else "METS-IR-FI"
  rows[[3]] <- c(paste(labj, "trajectory class"), rep("", ncol(body) - 1L))
  bold <- 3L
  rows[[4]] <- c("  Class 1", as.character(unlist(body[3, -1], use.names = FALSE)))
  rows[[5]] <- c("  Class 2", as.character(unlist(body[4, -1], use.names = FALSE)))
  rows[[6]] <- c("  Class 3", as.character(unlist(body[5, -1], use.names = FALSE)))
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- paste0("V", seq_len(ncol(df)))
  list(
    header1 = c("Exposure", paste("Sensitivity analysis", 1:8)),
    header2 = NULL,
    body = df, bold = bold,
    widths = c(36, rep(16, 8)),
    note = cmm_t6_note(), landscape = TRUE, left_cols = 1L
  )
}

cmm_s1_paper <- function() {
  out <- data.frame(
    No = 1:28,
    Domain = c(rep("Chronic conditions", 6), rep("Sensory/general health", 3),
               rep("Activities of daily living", 5), rep("Instrumental activities", 5),
               rep("Mobility/physical function", 7), "Mental health", "Cognitive function"),
    `Deficit item` = c(
      "Physician-diagnosed cancer", "Physician-diagnosed arthritis",
      "Physician-diagnosed chronic lung disease", "Physician-diagnosed asthma",
      "Physician-diagnosed emotional, nervous, or psychiatric problems",
      "Physician-diagnosed memory-related disease", "Vision problems", "Hearing problems",
      "General health status", "Difficulty dressing", "Difficulty bathing or showering",
      "Difficulty eating", "Difficulty getting in or out of bed", "Difficulty using the toilet",
      "Difficulty managing money", "Difficulty taking medications",
      "Difficulty shopping for groceries", "Difficulty preparing meals",
      "Difficulty doing housework", "Difficulty walking 100 yards",
      "Difficulty rising from a chair after prolonged sitting",
      "Difficulty climbing several flights of stairs without resting",
      "Difficulty lifting or carrying >10 pounds",
      "Difficulty picking up a coin from a table",
      "Difficulty stooping, kneeling, or crouching",
      "Difficulty reaching arms above shoulder level",
      "Depressive symptoms (CESD-10)", "Memory and orientation performance"
    ),
    `Scoring rule` = c(rep("Yes = 1; no = 0", 8),
                       "Poor/fair = 1; excellent/very good/good = 0",
                       rep("Yes = 1; no = 0", 17),
                       "CESD-10 <= 10 = 0; > 10 = 1",
                       "Continuous deficit score from 0 to 1"),
    Interpretation = "Higher score = greater deficit",
    stringsAsFactors = FALSE, check.names = FALSE
  )
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    extra <- data.frame(
      No = 29:32,
      Domain = rep("Chronic conditions", 4),
      `Deficit item` = c(
        "Physician-diagnosed diabetes", "Physician-diagnosed heart disease",
        "Physician-diagnosed stroke", "Physician-diagnosed hypertension"
      ),
      `Scoring rule` = rep("Yes = 1; no = 0", 4),
      Interpretation = c(rep("Higher score = greater deficit", 3),
                         "Listed; excluded from scoring because it defines the outcome"),
      stringsAsFactors = FALSE, check.names = FALSE
    )
    out <- rbind(out, extra)
  }
  out
}

cmm_reshape_s2 <- function(body) {
  models <- if (exists("cmm_triple_labs", mode = "function")) cmm_triple_labs() else c("METS-IR", "FI", "METS-IR-FI")
  var_map <- c(
    "Age" = "Age", "Sex" = "Sex", "Marital" = "Marital status",
    "Residence" = "Residence", "Current drinking" = "Drinking status",
    "Current smoking" = "Smoking status", "Education" = "Education level",
    "Liver disease" = "Liver disease", "Kidney disease" = "Kidney disease",
    "Dyslipidemia" = "Dyslipidemia", "Hypertension" = "Hypertension",
    "Glucose-lowering medication" = "Glucose-lowering medication use",
    "Antihypertensive medication" = "Antihypertensive medication use",
    "Lipid-lowering medication" = "Lipid-lowering medication use"
  )
  expo_names <- stats::setNames(c(paste("Wave 1", models[1]), "Wave 1 FI", paste("Wave 1", models[3])), models)
  grab <- function(model, variable) {
    hit <- body$VIF[body$Model == model & body$Variable == variable]
    if (!length(hit)) "" else hit[[1]]
  }
  rows <- list(c(
    "Exposure in the corresponding model",
    grab(models[1], expo_names[[models[1]]]),
    grab("FI", expo_names[["FI"]]),
    grab(models[3], expo_names[[models[3]]])
  ))
  order_vars <- c("Sex", "Marital status", "Age", "Residence", "Drinking status",
                  "Smoking status", "Education level", "Liver disease", "Kidney disease",
                  "Dyslipidemia", "Hypertension", "Glucose-lowering medication use",
                  "Antihypertensive medication use", "Lipid-lowering medication use")
  if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
    order_vars <- setdiff(order_vars, c("Hypertension", "Antihypertensive medication use"))
  }
  inv <- setNames(names(var_map), var_map)
  for (lab in order_vars) {
    raw <- unname(inv[[lab]])
    rows[[length(rows) + 1L]] <- c(lab, grab(models[1], raw), grab("FI", raw), grab(models[3], raw))
  }
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- c("Variable", paste(models[1], "model"), "FI model", paste(models[3], "model"))
  list(
    header1 = names(df), header2 = NULL, body = df, bold = 1L,
    widths = c(42, 18, 16, 20),
    note = paste(
      "Note. Variance inflation factors were assessed separately for each baseline exposure and its covariates.",
      "The exposure row gives the VIF for the exposure named in each column.",
      "Abbreviations: FI, frailty index. METS-IR, metabolic score for insulin resistance. VIF, variance inflation factor."
    )
  )
}

cmm_s3_paper <- function(pool, base, land) {
  pct <- function(n, N) if (!is.finite(N) || N <= 0) "" else sprintf("%.2f", 100 * n / N)
  nn <- function(n, N) sprintf("%s / %s", cmm_paper_int(n), cmm_paper_int(N))
  avail <- function(x) sum(!is.na(x))
  pos <- function(x) sum(cmm_yes(x) == 1, na.rm = TRUE)
  dm_n <- pos(pool$cmm1_dm); dm_N <- avail(pool$cmm1_dm)
  ht_n <- pos(pool$cmm1_heart); ht_N <- avail(pool$cmm1_heart)
  st_n <- pos(pool$cmm1_stroke); st_N <- avail(pool$cmm1_stroke)
  # baseline disease count on pool participants with all three components known
  known <- !is.na(cmm_yes(pool$cmm1_dm)) & !is.na(cmm_yes(pool$cmm1_heart)) & !is.na(cmm_yes(pool$cmm1_stroke))
  burden <- cmm_yes(pool$cmm1_dm) + cmm_yes(pool$cmm1_heart) + cmm_yes(pool$cmm1_stroke)
  n_known <- sum(known)
  n0 <- sum(known & burden == 0)
  n1 <- sum(known & burden == 1)
  inc <- base$event_base == 1
  n_inc <- sum(inc, na.rm = TRUE)
  n_base <- nrow(base)
  w2 <- sum(base$cmm_first_wave == 2, na.rm = TRUE)
  w3 <- sum(base$cmm_first_wave == 3, na.rm = TRUE)
  after <- sum(base$cmm_first_wave %in% c(4, 5), na.rm = TRUE)
  # combinations at first CMM ascertainment
  combo <- function(wave, dm, heart, stroke) {
    data.frame(dm = cmm_yes(dm), heart = cmm_yes(heart), stroke = cmm_yes(stroke))
  }
  parts <- list()
  for (w in c(2, 3, 4, 5)) {
    hit <- which(base$cmm_first_wave == w)
    if (!length(hit)) next
    parts[[length(parts) + 1L]] <- combo(
      w, base[[paste0("cmm", w, "_dm")]][hit],
      base[[paste0("cmm", w, "_heart")]][hit],
      base[[paste0("cmm", w, "_stroke")]][hit]
    )
  }
  cb <- if (length(parts)) do.call(rbind, parts) else data.frame(dm = integer(), heart = integer(), stroke = integer())
  both_ok <- !is.na(cb$dm) & !is.na(cb$heart) & !is.na(cb$stroke)
  cb <- cb[both_ok, , drop = FALSE]
  c_dh <- sum(cb$dm == 1 & cb$heart == 1 & cb$stroke == 0)
  c_ds <- sum(cb$dm == 1 & cb$heart == 0 & cb$stroke == 1)
  c_hs <- sum(cb$dm == 0 & cb$heart == 1 & cb$stroke == 1)
  c_all <- sum(cb$dm == 1 & cb$heart == 1 & cb$stroke == 1)
  n_cb <- nrow(cb)
  land_ex <- max(n_base - nrow(land), 0L)
  rows <- list(
    c("Baseline disease burden at Wave 1", "", ""),
    c("  No cardiometabolic disease", nn(n0, n_known), pct(n0, n_known)),
    c("  Exactly one cardiometabolic disease", nn(n1, n_known), pct(n1, n_known)),
    c("Baseline component diagnoses", "", ""),
    c("  Diabetes or hyperglycaemia", nn(dm_n, dm_N), pct(dm_n, dm_N)),
    c("  Heart disease", nn(ht_n, ht_N), pct(ht_n, ht_N)),
    c("  Stroke", nn(st_n, st_N), pct(st_n, st_N)),
    c(if (exists("cmm_profile", mode = "function") && identical(cmm_profile()$outcome, "hypertension")) "Incident hypertension and timing of first assessment" else "Incident CMM and timing of first assessment", "", ""),
    c(if (exists("cmm_profile", mode = "function") && identical(cmm_profile()$outcome, "hypertension")) "  All incident hypertension cases" else "  All incident CMM cases", nn(n_inc, n_base), pct(n_inc, n_base)),
    c("  First recorded at Wave 2", nn(w2, n_inc), pct(w2, n_inc)),
    c("  First recorded at Wave 3", nn(w3, n_inc), pct(w3, n_inc)),
    c("  First recorded after Wave 3", nn(after, n_inc), pct(after, n_inc)),
    c("  Participants not retained in the landmark analysis set", nn(land_ex, n_base), pct(land_ex, n_base)),
    c("  Landmark analysis set", nn(nrow(land), n_base), pct(nrow(land), n_base)),
    c(if (exists("cmm_profile", mode = "function") && identical(cmm_profile()$outcome, "hypertension")) "Cardiometabolic diagnoses at first hypertension ascertainment" else "Disease combinations at first CMM ascertainment", "", ""),
    c("  Diabetes or hyperglycaemia and heart disease only", nn(c_dh, n_cb), pct(c_dh, n_cb)),
    c("  Diabetes or hyperglycaemia and stroke only", nn(c_ds, n_cb), pct(c_ds, n_cb)),
    c("  Heart disease and stroke only", nn(c_hs, n_cb), pct(c_hs, n_cb)),
    c("  All three component diseases", nn(c_all, n_cb), pct(c_all, n_cb))
  )
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- c("Characteristic", "n / N", "%")
  bold <- which(!startsWith(df$Characteristic, "  "))
  list(
    header1 = c("Characteristic", "n / N", "%"), header2 = NULL,
    body = df, bold = bold, widths = c(62, 22, 12),
    note = paste(
      "Note. CMM was defined as the presence of at least two of diabetes or hyperglycaemia, heart disease, and stroke.",
      "Baseline component percentages use the number of pool participants with a known value as the denominator.",
      "Incident timing percentages use incident CMM cases as the denominator.",
      "The landmark row uses the analysis set after paired-exposure and follow-up requirements.",
      sprintf("Combination percentages use the %s incident cases with known component status at first ascertainment.", cmm_paper_int(n_cb)),
      "Abbreviations: CMM, cardiometabolic multimorbidity."
    )
  )
}

cmm_reshape_s4 <- function(body) {
  names(body) <- c("Item", "Reporting recommendation", "Manuscript location and status")
  body$`Manuscript location and status` <- "Reported in the Tables, Figures, and Methods of this analysis."
  list(
    header1 = names(body), header2 = NULL, body = body, bold = integer(0),
    widths = c(10, 36, 62), left_cols = c(1L, 2L, 3L),
    note = "Note. Items follow the STROBE checklist for cohort studies. Location refers to this analysis package."
  )
}

cmm_reshape_s5 <- function(body) {
  # long Model/HR/P -> Table 2 layout, Model 2 without glucose-lowering medication
  models <- c(crude = "Crude model", m1 = "Model 1", m2 = "Model 2")
  blocks <- c("Baseline METS-IR-FI", "Cumulative METS-IR-FI")
  rows <- list()
  bold <- integer(0)
  grab <- function(expo, model) {
    hit <- body[body$Exposure == expo & body$Model == model, , drop = FALSE]
    if (!nrow(hit)) return(c("", ""))
    c(hit$HR[[1]], hit$P[[1]])
  }
  for (lab in blocks) {
    cont <- unlist(lapply(names(models), function(m) grab(paste0(lab, " (per SD increase)"), m)))
    rows[[length(rows) + 1L]] <- c(paste0(lab, " (per SD increase)"), cont)
    bold <- c(bold, length(rows))
    rows[[length(rows) + 1L]] <- c(paste0(lab, " tertiles"), rep("", 6))
    bold <- c(bold, length(rows))
    for (lv in c("T1", "T2", "T3")) {
      vals <- unlist(lapply(names(models), function(m) grab(paste0(lab, " ", lv), m)))
      rows[[length(rows) + 1L]] <- c(paste0("  ", lv), vals)
    }
    tr <- unlist(lapply(names(models), function(m) grab(paste0(lab, " P for trend"), m)))
    rows[[length(rows) + 1L]] <- c("  P for trend", tr)
  }
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- c("Exposure", "cHR", "cP", "m1HR", "m1P", "m2HR", "m2P")
  for (nm in c("cP", "m1P", "m2P")) df[[nm]] <- vapply(df[[nm]], cmm_paper_p, character(1))
  hd <- cmm_model_header()
  list(
    header1 = hd$header1, header2 = hd$header2, merges = hd$merges,
    body = df, bold = bold, widths = c(42, 20, 12, 20, 12, 20, 12),
    note = paste(
      "Note. Model 2 omits glucose-lowering medication because that medication participates in the diabetes component definition.",
      "Other Model 2 covariates are those listed in Table 2. T1 was the reference category.",
      "Abbreviations: CI, confidence interval. HR, hazard ratio. METS-IR-FI, combined metabolic score for insulin resistance and frailty index."
    ),
    landscape = TRUE
  )
}

cmm_reshape_s6 <- function(body) {
  body[[2]] <- vapply(body[[2]], cmm_paper_p, character(1))
  list(
    header1 = c("Model", "Global PH P"), header2 = NULL, body = body,
    bold = integer(0), widths = c(32, 16),
    note = "Note. Schoenfeld global tests for the Model 2 Cox models. PH, proportional hazards."
  )
}

cmm_generic_pub <- function(df, title) {
  df <- as.data.frame(df, stringsAsFactors = FALSE, check.names = FALSE)
  for (nm in names(df)) df[[nm]] <- cmm_paper_blank(df[[nm]])
  bold <- which(!startsWith(as.character(df[[1]]), "  ") &
                  apply(df[, -1, drop = FALSE], 1, function(r) all(!nzchar(r) | r == "")))
  list(
    header1 = names(df), header2 = NULL, body = df, bold = bold,
    widths = pmax(14, pmin(42, nchar(names(df)) + 8)),
    note = "", left_cols = 1L
  )
}

cmm_write_spec <- function(path, title, spec) {
  cmm_pub_write(
    path = path, title = title,
    header1 = spec$header1, header2 = spec$header2, body = spec$body,
    bold_rows = spec$bold %||% integer(0), note = spec$note %||% "",
    widths = spec$widths, landscape = isTRUE(spec$landscape),
    left_cols = spec$left_cols %||% 1L, merges = spec$merges
  )
}

# Override the flat writer. Filename decides the paper layout.
cmm_write_xlsx <- function(df, path, title) {
  bn <- basename(path)
  spec <- NULL
  if (grepl("^Table 1\\. Baseline", bn) && "Characteristic" %in% names(df)) {
    disease <- NULL
    if (exists(".cmm_table1_disease", envir = .GlobalEnv, inherits = FALSE)) {
      disease <- get(".cmm_table1_disease", envir = .GlobalEnv)
    }
    spec <- cmm_reshape_table1(df, disease)
  } else if (grepl("^Table 2\\. Cox associations", bn)) {
    spec <- cmm_reshape_table2(df)
  } else if (grepl("^Table 3\\. Cox associations of two-wave", bn)) {
    spec <- cmm_reshape_table3(df)
  } else if (grepl("^Table 4\\.", bn)) {
    spec <- cmm_reshape_table4(df)
  } else if (grepl("^Table 5\\.", bn)) {
    spec <- cmm_reshape_table5(df)
    title <- { t5 <- "Table 5. Exploratory discrimination and reclassification comparisons for baseline and cumulative METS-IR, FI, and METS-IR-FI"; if (exists("cmm_relabel", mode = "function")) cmm_relabel(t5) else t5 }
  } else if (grepl("^Table 6\\.", bn)) {
    spec <- cmm_reshape_table6(df)
  } else if (grepl("^Table S1\\.", bn)) {
    s1 <- cmm_s1_paper()
    spec <- list(
      header1 = names(s1), body = s1, bold = integer(0),
      widths = c(8, 28, 62, 42, 32), left_cols = c(2L, 3L, 4L, 5L),
      note = {
        note_s1 <- if (exists("cmm_profile", mode = "function") && isTRUE(cmm_profile()$drop_htn_covars)) {
          paste(
            "Note. Thirty-two source items were retained. Hypertension was excluded from scoring because it defines the outcome.",
            "Diabetes, heart disease and stroke remained in the score. Higher scores indicate greater deficit."
          )
        } else {
          paste(
            "Note. Hypertension, diabetes, heart disease, and stroke were excluded from the frailty index",
            "because they overlap with the cardiometabolic multimorbidity outcome or its correlates used in adjustment.",
            "Higher scores indicate greater deficit."
          )
        }
        if (exists("cmm_relabel", mode = "function")) note_s1 <- cmm_relabel(note_s1)
        note_s1
      },
      landscape = TRUE
    )
  } else if (grepl("^Table S2\\.", bn) && all(c("Model", "Variable", "VIF") %in% names(df))) {
    spec <- cmm_reshape_s2(df)
  } else if (grepl("^Table S4\\.", bn)) {
    spec <- cmm_reshape_s4(df)
  } else if (grepl("^Table S5\\.", bn) && "Model" %in% names(df)) {
    spec <- cmm_reshape_s5(df)
  } else if (grepl("^Table S6\\.", bn)) {
    spec <- cmm_reshape_s6(df)
  } else if (grepl("^Table S3\\.", bn) && exists(".cmm_s3_spec", envir = .GlobalEnv, inherits = FALSE)) {
    spec <- get(".cmm_s3_spec", envir = .GlobalEnv)
  } else {
    spec <- cmm_generic_pub(df, title)
  }
  cmm_write_spec(path, title, spec)
}

cmm_restyle_delivery_tables <- function(tab_dir, base = NULL, land = NULL, pool = NULL) {
  if (!is.null(base)) {
    assign(".cmm_table1_disease", cmm_disease_rows(base), envir = .GlobalEnv)
  }
  if (!is.null(pool) && !is.null(base) && !is.null(land)) {
    assign(".cmm_s3_spec", cmm_s3_paper(pool, base, land), envir = .GlobalEnv)
  }
  files <- list.files(tab_dir, pattern = "\\.xlsx$", full.names = TRUE)
  files <- files[!grepl("^~\\$", basename(files))]
  for (fp in files) {
    flat <- cmm_read_flat_xlsx(fp)
    # already restyled tables have a blank second header row or note; skip only if caller passes originals
    cmm_write_xlsx(flat$body, fp, flat$title)
  }
  invisible(files)
}
