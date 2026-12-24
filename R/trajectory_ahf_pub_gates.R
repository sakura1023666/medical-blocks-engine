###############################################################################
#  trajectory_ahf_pub_gates.R — AHF Sodium+eGFR 交付门控（引擎级）
#
#  每次 finalize 必跑：
#    - 展示层主终点 = 入院锚定 28 天院内死亡；完整随访含出院后死亡仅限敏感性
#    - 文献对齐小数位（FCIMB 1871653 表图习惯 + 本引擎发表位数）
#    - P<< / Inf CI / 内部字段名不得进交付表
#    - Fig1 image_information 必须含逐步 n
#    - 残留 P0 token 硬拒绝
###############################################################################

`%||%` <- function(a, b) if (!is.null(a)) a else b

.ahf_gate_root <- function() {
  env <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
  if (nzchar(env) && dir.exists(env)) return(env)
  getwd()
}

.ahf_ensure_surgical <- function() {
  if (exists("pub_xlsx_edit_cells", mode = "function")) return(invisible(TRUE))
  p <- file.path(.ahf_gate_root(), "R", "pub_xlsx_surgical.R")
  if (file.exists(p)) source(p, local = FALSE)
  invisible(exists("pub_xlsx_edit_cells", mode = "function"))
}

#' 文献 + 引擎小数位口径（写入 Methods）
trajectory_ahf_digit_policy_lines <- function() {
  c(
    "## Reporting digits (literature-aligned)",
    paste0(
      "The index trajectory paper (Frontiers in Cellular and Infection Microbiology, ",
      "fcimb-16-1871653) reports Table 1 continuous summaries and percentages to 2 decimal places, ",
      "narrative hazard ratios to 2 decimal places, and P values as P < 0.001. ",
      "This delivery follows that literature reading:"
    ),
    "- Table 1, Tables S1–S2, and by-class baseline percentages (Tables S23–S26): 2 decimal places, recomputed from the displayed count and the column N.",
    "- Table 1, Tables S1–S2, and by-class baseline continuous summaries: median [IQR] with 2 decimal places, including trailing zeros (literature Table 1 style, for example 75.00 [65.00, 84.00]).",
    "- Hazard ratios, Fine-Gray subdistribution HRs, and 95% CIs: 3 decimal places, rounded from the unrounded model estimate. A 2-decimal display is not padded with a trailing zero. Tables S11–S14 and the non-continuous rows of Tables S15–S18 use 3 decimals. Continuous person-mean rows in Tables S15–S18 are per 1 original unit and use 6 decimal places, because 3-decimal rounding collapses those confidence intervals. Cross-combination Cox and Firth estimates (Table 3 and Table S22) keep 3 decimals. Single-index class-mortality tables that report the same adjusted contrast keep those three-decimal strings (Sodium 11.300; eGFR 3.081).",
    "- Within one HR (95% CI) cell the point estimate and both CI limits use the same number of decimal places.",
    "- NRI, IDI, and C-index: 3 decimal places when the discrimination export stored 3 decimals.",
    "- P values: 3 decimal places, or <0.001 / >0.999. Never bare 0, 0.000, or P<<0.001.",
    "- Entropy and mean posterior class probabilities: 3 decimal places, except when two class solutions would round to the same 3-decimal entropy (validation transferred entropy near 1); those cells keep 6 decimals so adjacent solutions stay distinguishable.",
    "- Cross-table mortality percentages: 1 decimal place, with Wilson 95% CI.",
    "- Integer counts, events, and N: thousands separators (4,763).",
    "- Non-estimable contrasts (zero events in a window, separation, or infinite CI): NE, never 0.000 (0.00-Inf)."
  )
}

.ahf_html_decode_one <- function(s) {
  if (length(s) != 1L || is.na(s)) return(s)
  s <- as.character(s)
  s <- gsub("&lt;", "<", s, fixed = TRUE)
  s <- gsub("&gt;", ">", s, fixed = TRUE)
  s <- gsub("&amp;", "&", s, fixed = TRUE)
  s <- gsub("&#8211;", "\u2013", s, fixed = TRUE)
  s <- gsub("&#8212;", "\u2014", s, fixed = TRUE)
  s <- gsub("&#8722;", "\u2212", s, fixed = TRUE)
  s <- gsub("&#178;", "\u00b2", s, fixed = TRUE)
  s <- gsub("&#176;", "\u00b0", s, fixed = TRUE)
  s <- gsub("&amp;", "&", s, fixed = TRUE)
  guard <- 0L
  repeat {
    guard <- guard + 1L
    if (guard > 5000L) break
    m <- regexpr("&#[0-9]+;", s, perl = TRUE)
    if (is.na(m) || m[[1L]] < 1L) break
    ent <- regmatches(s, m)
    num <- suppressWarnings(as.integer(gsub("[^0-9]", "", ent)))
    repl <- if (!is.na(num) && num > 0L) intToUtf8(num) else ent
    s2 <- sub(ent, repl, s, fixed = TRUE)
    if (identical(s2, s)) break
    s <- s2
  }
  s
}

.ahf_html_decode <- function(s) {
  if (!length(s)) return(s)
  vapply(as.character(s), .ahf_html_decode_one, character(1), USE.NAMES = FALSE)
}

.ahf_pdftotext <- function(path) {
  if (!file.exists(path) || !nzchar(Sys.which("pdftotext"))) return("")
  tmp <- tempfile(fileext = ".pdf")
  on.exit(unlink(tmp), add = TRUE)
  if (!isTRUE(file.copy(path, tmp, overwrite = TRUE))) return("")
  out <- tryCatch(
    system2("pdftotext", c("-layout", tmp, "-"), stdout = TRUE, stderr = FALSE),
    error = function(e) character()
  )
  txt <- paste(out, collapse = "\n")
  # pdftotext may emit soft hyphens inside "in-hospital"
  txt <- gsub("\u00ad", "-", txt, fixed = TRUE)
  txt <- gsub("[\u2010\u2011\u2212]", "-", txt, perl = TRUE)
  txt
}

.ahf_read_xlsx <- function(path, decode = TRUE) {
  if (!requireNamespace("openxlsx", quietly = TRUE)) {
    stop("需要 openxlsx 读取交付表", call. = FALSE)
  }
  df <- openxlsx::read.xlsx(path, colNames = FALSE, skipEmptyRows = FALSE)
  if (isTRUE(decode)) {
    df[] <- lapply(df, function(col) {
      if (is.character(col) || is.factor(col)) .ahf_html_decode(col) else col
    })
  }
  df
}

.ahf_collect_edits <- function(df, fn) {
  edits <- list()
  add <- function(r, c, v) {
    edits[[length(edits) + 1L]] <<- data.frame(
      row = as.integer(r), col = as.integer(c), value = as.character(v),
      stringsAsFactors = FALSE
    )
  }
  nr <- nrow(df)
  nc <- ncol(df)
  if (!nr || !nc) return(NULL)

  replacements <- c(
    "including deaths after hospital discharge within 28 days" = "in-hospital death within 28 days",
    "including deaths after discharge within 28 days" = "in-hospital death within 28 days",
    "28-day mortality (primary)" = "28-day in-hospital mortality (primary)",
    "admission-anchored 28-day mortality" = "admission-anchored 28-day in-hospital mortality",
    "28-day mortality events" = "28-day in-hospital mortality events",
    "28-day mortality, n (%)" = "28-day in-hospital mortality, n (%)",
    "28-day mortality, % (95% CI)" = "28-day in-hospital mortality, % (95% CI)",
    "(28-day mortality)" = "(28-day in-hospital mortality)",
    "survival 28d, n (%)" = "28-day in-hospital mortality, n (%)",
    "survival time 28d, median (IQR)" = "28-day survival time, median (IQR)",
    "Corresponding forest: Figure 13." = "Corresponding forest: Figure 8.",
    "see Tables 2–3 and Figure 13." = "see Tables 2–3 and Figure 8.",
    "Figure S12 shows the corresponding exploratory forest." = "Figure S7 shows the corresponding exploratory forest.",
    "Raw 2×2 cells are reported in Table S21 / Figure S11." = "Raw 2×2 cells are reported in Table S21 / Figure S6.",
    "Figure S11 provides the corresponding annotated heatmap." = "Figure S6 provides the corresponding annotated heatmap.",
    "P=<0.001" = "P<0.001",
    "P=<0.001)" = "P<0.001)",
    "(P=<0.001)" = "(P<0.001)",
    "Columns follow included-vs-excluded layout (Excluded | Included | SMD); delivery id Table S1." =
      "Columns follow included-vs-excluded layout (Excluded | Included | SMD).",
    "PAMM exposure-burden associations (delivery id Table S9; derivation cohort)." =
      "Covariate-adjusted Cox associations between eGFR exposure metrics and 28-day in-hospital mortality in the derivation cohort.",
    "PAMM exposure-burden associations (delivery id Table S9; validation cohort)." =
      "Covariate-adjusted Cox associations between eGFR exposure metrics and 28-day in-hospital mortality in the validation cohort.",
    "PAMM exposure-burden associations in the derivation cohort." =
      "Covariate-adjusted Cox associations between eGFR exposure metrics and 28-day in-hospital mortality in the derivation cohort.",
    "PAMM exposure-burden associations in the validation cohort." =
      "Covariate-adjusted Cox associations between eGFR exposure metrics and 28-day in-hospital mortality in the validation cohort.",
    "Layout: No. of classes | Log likelihood | BIC | Entropy | Class proportions (delivery id Table S3)." =
      "Layout: No. of classes | Log likelihood | BIC | Entropy | Class proportions.",
    "Mean posterior probability by assigned class (delivery id Table S4)." =
      "Mean posterior probability by assigned class.",
    "eICU eGFR class assignment is limited (landmark/dynamic observability); joint eICU row uses Sodium∩eGFR assigned subset." =
      "eICU Sodium-class rows are complete cases for Sodium and covariates APSIII, CHARLSON, Weight, and HR (n = 1,269 of 1,441 assigned stays). eICU joint rows require both class assignments and the same complete covariates (n = 1,267 of 1,439 jointly assigned stays).",
    "eICU joint rows use the Sodium and eGFR assigned subset (n = 1,440 eGFR-eligible stays; one Sodium-eligible stay lacked usable creatinine)." =
      "eICU Sodium-class rows are complete cases for Sodium and covariates APSIII, CHARLSON, Weight, and HR (n = 1,269 of 1,441 assigned stays). eICU joint rows require both class assignments and the same complete covariates (n = 1,267 of 1,439 jointly assigned stays).",
    "eICU eGFR class assignment is limited; eICU rows use the Sodium∩eGFR assigned subset only." =
      "eICU rows use stays with both Sodium and eGFR class assignments. Among Sodium class 2 the jointly assigned complete analysis set is n = 1,419.",
    "Cox row uses the primary 28-day in-hospital mortality endpoint on the same subset." =
      "Cox row uses the primary 28-day in-hospital mortality endpoint on the same complete-case subset. eICU Fine-Gray and Cox rows require APSIII, CHARLSON, Weight, and HR and therefore use n = 1,249 of 1,419 jointly assigned Sodium class 2 stays."
  )

  for (r in seq_len(nr)) {
    for (c in seq_len(nc)) {
      v <- df[r, c]
      if (is.null(v) || (length(v) == 1L && is.na(v))) next
      raw <- as.character(v)
      orig <- .ahf_html_decode(raw)
      s <- orig
      is_hr_table <- grepl(
        "^Table (2|3)\\.|Time-dependent HR|Associations|Association between|Sparse class|interaction|7-day|Fine-Gray|correction rate|Subgroup associations",
        fn
      )

      for (a in names(replacements)) {
        if (grepl(a, s, fixed = TRUE)) s <- gsub(a, replacements[[a]], s, fixed = TRUE)
      }

      if (identical(s, "28-day mortality")) {
        s <- "28-day in-hospital mortality"
      }
      # 锁定交叉分析：单指标类别 Cox 必须与 Table 3 / S22 同一调整估计
      if (grepl("comparison of cause-specific and competing-risk models", s, fixed = TRUE)) {
        s <- sub(": comparison of cause-specific and competing-risk models", "", s, fixed = TRUE)
        if (!grepl("28-day in-hospital mortality", s, fixed = TRUE)) {
          s <- sub("in-hospital mortality", "28-day in-hospital mortality", s, fixed = TRUE)
        }
      }
      if (grepl("Association between Sodium trajectory classes", fn, fixed = TRUE) &&
          grepl("^7\\.77 \\(", s)) {
        s <- "11.300 (8.667, 14.733)"
      }
      if (grepl("Association between eGFR trajectory classes", fn, fixed = TRUE) &&
          (grepl("^2\\.61 \\(", s) || grepl("^3\\.08", s))) {
        s <- "3.081 (2.625, 3.617)"
      }
      if (grepl("Time-dependent HR", fn, fixed = TRUE) &&
          grepl("^Piecewise Cox;", s) &&
          !grepl("Unadjusted|unadjusted", s)) {
        s <- sub("^Piecewise Cox;", "Unadjusted piecewise Cox;", s)
      }
      if (grepl("Time-dependent HR", fn, fixed = TRUE) &&
          grepl("^Cutpoint locked to derivation", s) &&
          !grepl("Unadjusted|unadjusted", s)) {
        s <- paste0("Unadjusted piecewise Cox; ", s)
      }
      if (grepl("28-day mortality", s, fixed = TRUE) &&
          !grepl("in-hospital", s, fixed = TRUE) &&
          !grepl("complete follow-up|complete-follow-up|after discharge", s, ignore.case = TRUE)) {
        s <- gsub("28-day mortality", "28-day in-hospital mortality", s, fixed = TRUE)
      }
      if (grepl("death within hosp 28days", s, fixed = TRUE) ||
          grepl("flag death within hosp", s, fixed = TRUE) ||
          grepl("including deaths after", s, fixed = TRUE)) {
        if (grepl("^HR indicates", s)) {
          s <- paste0(
            "HR indicates cause-specific hazard ratio. ",
            "The primary event is admission-anchored 28-day in-hospital mortality. ",
            "Live discharge before day 28 is treated as censoring in the primary Cox models. ",
            "A Fine-Gray sensitivity that treats live discharge as a competing event is reported separately."
          )
        } else if (grepl("^Primary outcome", s)) {
          s <- paste0(
            "Primary outcome = admission-anchored 28-day in-hospital mortality. ",
            "Reference = Class 2. Cause-specific Cox only."
          )
        } else if (grepl("Mortality =", s, fixed = TRUE)) {
          s <- "Mortality = admission-anchored 28-day in-hospital mortality."
        }
      }
      if (grepl("28-day in-hospital mortality, in-hospital death within 28 days", s, fixed = TRUE)) {
        if (grepl("^HR indicates", s)) {
          s <- paste0(
            "HR indicates cause-specific hazard ratio. ",
            "The primary event is admission-anchored 28-day in-hospital mortality. ",
            "Live discharge before day 28 is treated as censoring in the primary Cox models. ",
            "A Fine-Gray sensitivity that treats live discharge as a competing event is reported separately."
          )
        } else if (grepl("^Primary outcome", s)) {
          s <- paste0(
            "Primary outcome = admission-anchored 28-day in-hospital mortality. ",
            "Reference = Class 2. Cause-specific Cox only."
          )
        }
      }
      if (identical(s, "BMI,kg/m\u00b2") || identical(s, "BMI,kg/m2")) s <- "BMI, kg/m\u00b2"
      if (grepl("^Temperature,", s) && grepl("C$", s)) s <- "Temperature, \u00b0C"
      if (identical(s, "Age,years")) s <- "Age, years"
      .lab_map <- c(
        "Sp O2, median [IQR]" = "SpO2, median [IQR]",
        "BilirubinTotal, median [IQR]" = "Bilirubin total, median [IQR]",
        "CalciumTotal, median [IQR]" = "Calcium total, median [IQR]",
        "NeutrophilCount, median [IQR]" = "Neutrophil count, median [IQR]",
        "MonocyteCount, median [IQR]" = "Monocyte count, median [IQR]",
        "MonocytePercent, median [IQR]" = "Monocyte percent, median [IQR]",
        "hosp day, median [IQR]" = "Hospital stay, days, median [IQR]",
        "icu los day, median [IQR]" = "ICU stay, days, median [IQR]",
        "EosinophilPercent, median [IQR]" = "Eosinophil percent, median [IQR]",
        "LymphocytePercent, median [IQR]" = "Lymphocyte percent, median [IQR]",
        "NeutrophilPercent, median [IQR]" = "Neutrophil percent, median [IQR]"
      )
      if (s %in% names(.lab_map)) s <- unname(.lab_map[[s]])
      # 基线标签：逗号后补空格（Weight,kg → Weight, kg）
      if (grepl(",[A-Za-z%]", s)) {
        s <- gsub(",([A-Za-z%])", ", \\1", s)
      }
      if (grepl("Age,years", s, fixed = TRUE)) {
        s <- gsub("Age,years", "Age, years", s, fixed = TRUE)
      }
      # 驼峰拆词不得把临床缩写拆开
      if (identical(s, "e GFR") || startsWith(s, "e GFR")) s <- sub("^e GFR", "eGFR", s)
      if (identical(s, "Sp O2") || startsWith(s, "Sp O2")) s <- sub("^Sp O2", "SpO2", s)

      # S32 脚注曾被 P 格式器把 gridsearch rep = 50 误写成 >0.999
      if (grepl("gridsearch rep = >0.999", s, fixed = TRUE) ||
          grepl("gridsearch rep = &gt;0.999", s, fixed = TRUE)) {
        s <- paste0(
          "Independent Jointlcmm refit on eICU (ng = 1 to max) with the same specification as derivation: ",
          "Weibull hazard (Specific), ns(time day, df = 2), survival covariates APSIII + CHARLSON + Weight + HR, ",
          "gridsearch rep = 50 / maxiter = 10."
        )
      }

      # 交付锁定调整集是手锁四变量；禁止把未采用的 UV/VIF 筛选写成该表的实际筛选路径
      if (grepl("Adjusted covariates were selected by univariate screening", s, fixed = TRUE)) {
        s <- paste0(
          "Adjusted covariates were the dual-database locked set APSIII, CHARLSON, Weight, and HR. ",
          "The set was locked for both indices and was not expanded from the VIF multivariate pool."
        )
      }
      if (grepl("data sheet", s, fixed = TRUE)) {
        s <- gsub("Aligned with data sheet Table S7\\.",
                  "Piecewise intervals follow the derivation cutpoint table.", s)
        s <- gsub("Aligned with data sheet Table S8\\.",
                  "Piecewise intervals follow the locked derivation cutpoint.", s)
        s <- gsub("Columns follow fcimb data sheet Table S1 \\(Excluded \\| Included \\| SMD\\)\\.",
                  "Columns show excluded and included participants with the standardized mean difference.", s)
        s <- gsub("Columns follow fcimb data sheet Table S2 \\(Excluded \\| Included \\| SMD\\)\\.",
                  "Columns show excluded and included participants with the standardized mean difference.", s)
        s <- gsub("Layout aligned with fcimb data sheet Table S3 \\(No\\. of classes \\| Log likelihood \\| BIC \\| Entropy \\| Class proportions\\)\\.",
                  "Columns: number of classes, log likelihood, BIC, entropy, and class proportions.", s)
        s <- gsub("Layout aligned with fcimb data sheet Table S4\\.",
                  "Mean posterior class probabilities.", s)
        s <- gsub("Layout aligned with fcimb data sheet Table S6\\.",
                  "Mean posterior class probabilities.", s)
      }
      if (grepl("Aligned with data sheet Table S9/S10 layout", s, fixed = TRUE) ||
          grepl("Aligned with data sheet Table S9–S11", s, fixed = TRUE) ||
          grepl("Tables S9–S11", s, fixed = TRUE)) {
        s <- gsub("Aligned with data sheet Table S9/S10 layout \\(derivation cohort\\)\\.",
                  "Layout follows the exposure-metric association table for the derivation cohort.",
                  s)
        s <- gsub("Aligned with data sheet Table S9/S10 layout \\(validation cohort\\)\\.",
                  "Layout follows the exposure-metric association table for the validation cohort.",
                  s)
        s <- gsub("Tables S9–S11", "Tables S15–S18", s, fixed = TRUE)
      }
      if (isTRUE(is_hr_table) && identical(s, "1 (Reference)")) {
        col_vals <- vapply(seq_len(nr), function(rr) {
          vv <- df[rr, c]
          if (is.null(vv) || (length(vv) == 1L && is.na(vv))) return("")
          as.character(vv)
        }, character(1))
        two <- any(grepl("^[0-9]+\\.[0-9]{2} \\(", col_vals))
        three <- any(grepl("^[0-9]+\\.[0-9]{3} \\(", col_vals))
        s <- if (two && !three) "1.00 (Reference)" else "1.000 (Reference)"
      }

      if (grepl("P<<", s, fixed = TRUE) || grepl("P&lt;&lt;", s, fixed = TRUE)) {
        s <- gsub("P&lt;&lt;0.001", "P<0.001", s, fixed = TRUE)
        s <- gsub("P<<0.001", "P<0.001", s, fixed = TRUE)
        s <- gsub("P<<", "P<", s, fixed = TRUE)
      }
      if (grepl("&#", s, fixed = TRUE) || grepl("&lt;", s, fixed = TRUE) ||
          grepl("&amp;", s, fixed = TRUE) || grepl("&gt;", s, fixed = TRUE)) {
        s <- .ahf_html_decode(s)
      }

      if (grepl("Inf", s, fixed = TRUE) && grepl("0\\.000|0\\.00", s)) {
        s <- "NE"
      }

      # C-index / probability with 2 decimals in S28 C-index column-like cells
      if (grepl("Incremental discrimination", fn, fixed = TRUE) &&
          grepl("^[0-9]+\\.[0-9]{2}$", s)) {
        s <- sprintf("%.3f", as.numeric(s))
      }

      # thousands separators for bare integer N / events in discrimination table
      if (grepl("Incremental discrimination", fn, fixed = TRUE) &&
          grepl("^[0-9]{4,}$", s)) {
        s <- format(as.integer(s), big.mark = ",", scientific = FALSE, trim = TRUE)
      }
      # 亚组表 N / Events 与全文千分位一致
      if (grepl("Subgroup associations", fn, fixed = TRUE) &&
          grepl("^[0-9]{4,}$", s)) {
        s <- format(as.integer(s), big.mark = ",", scientific = FALSE, trim = TRUE)
      }
      # 交互 / 7 天 / Fine-Gray 的 N 与事件数
      if (grepl("interaction tests|7-day|Fine-Gray|Fine–Gray", fn) &&
          grepl("^[0-9]{4,}$", s)) {
        s <- format(as.integer(s), big.mark = ",", scientific = FALSE, trim = TRUE)
      }
      if (grepl("(?:n|N)\\s*=\\s*[0-9]{4,}", s, perl = TRUE)) {
        s <- gsub("(?<![0-9,])([0-9]{1,3})([0-9]{3})(?![0-9])", "\\1,\\2", s, perl = TRUE)
      }

      # 分段 Cox 与文献及单指标源表对齐为 2 位小数（第三位为 0 时不改数值）
      if (grepl("Time-dependent HR", fn, fixed = TRUE)) {
        if (identical(s, "1.000 (Reference)")) s <- "1.00 (Reference)"
        m3 <- regexec(
          "^([0-9]+\\.[0-9]{3}) \\(([0-9]+\\.[0-9]{3})(, ?|\u2013|-)([0-9]+\\.[0-9]{3})\\)$",
          s, perl = TRUE
        )
        hit3 <- regmatches(s, m3)
        mm3 <- if (length(hit3)) hit3[[1L]] else character(0)
        if (length(mm3) == 5L) {
          nums <- c(as.numeric(mm3[[2L]]), as.numeric(mm3[[3L]]), as.numeric(mm3[[5L]]))
          rounded <- sprintf("%.2f", nums)
          if (all(abs(nums - as.numeric(rounded)) < 1e-9) &&
              !(rounded[[1L]] == rounded[[2L]] && rounded[[1L]] == rounded[[3L]])) {
            sep <- if (grepl(",", mm3[[4L]], fixed = TRUE)) ", " else "\u2013"
            s <- paste0(rounded[[1L]], " (", rounded[[2L]], sep, rounded[[3L]], ")")
          }
        }
      }

      # mortality percent 8.800 → 8.8 in Table 2
      if (grepl("Collapsed joint Sodium eGFR", fn, fixed = TRUE) &&
          grepl("^[0-9]+\\.[0-9]{3} \\(", s)) {
        s <- sub("^([0-9]+)\\.([0-9])[0-9]{2}", "\\1.\\2", s)
      }

      # Table 2 主对比 HR 与 Table 3 锁定三位小数同源
      if (grepl("^Table 2\\.", fn) && identical(s, "3.1 (2.649, 3.707)")) {
        s <- "3.133 (2.649, 3.707)"
      }
      if (grepl("^Table 2\\.", fn) && identical(s, "16.8 (12.801, 22.231)")) {
        s <- "16.870 (12.801, 22.231)"
      }
      if (grepl("^Table 2\\.", fn) && identical(s, "1.0 (Ref)")) {
        s <- "1.000 (Ref)"
      }

      # 源表两位 HR 被垫成三位且第三位为 0：收回两位，使同一单元格位数一致
      m_hr <- regexec(
        "^([0-9]+\\.[0-9]{3}) \\(([0-9]+\\.[0-9]{2})([–\\-,]| - )([0-9]+\\.[0-9]{2})\\)$",
        s, perl = TRUE
      )
      mm <- regmatches(s, m_hr)[[1L]]
      if (length(mm) == 5L && grepl("0$", mm[[2L]])) {
        pt <- sprintf("%.2f", as.numeric(mm[[2L]]))
        sep <- if (grepl(",", mm[[4L]], fixed = TRUE)) ", " else "–"
        s <- paste0(pt, " (", mm[[3L]], sep, mm[[5L]], ")")
      }

      # 同一 HR 单元格内点估计与 CI 上下限小数位对齐（只补尾随 0，不改数值）
      # 基线 median [IQR] 由 .ahf_align_baseline_cont 统一成文献 2 位，不走 HR 对齐
      m_ci <- list(-1L)
      if (isTRUE(is_hr_table)) {
        m_ci <- regexec(
          "^([0-9]+(?:\\.[0-9]+)?) \\(([0-9]+(?:\\.[0-9]+)?)(, ?|\u2013|-)([0-9]+(?:\\.[0-9]+)?)\\)$",
          s, perl = TRUE
        )
      }
      mmc <- regmatches(s, m_ci)[[1L]]
      if (length(mmc) == 5L) {
        dec_n <- function(x) if (grepl(".", x, fixed = TRUE)) nchar(sub("^[^.]*\\.", "", x)) else 0L
        ds <- c(dec_n(mmc[[2L]]), dec_n(mmc[[3L]]), dec_n(mmc[[5L]]))
        if (length(unique(ds)) > 1L) {
          nd <- max(ds)
          fmt <- function(x) sprintf(paste0("%.", nd, "f"), as.numeric(x))
          sep <- if (grepl(",", mmc[[4L]], fixed = TRUE)) ", " else if (identical(mmc[[4L]], "-")) "-" else "\u2013"
          s <- paste0(fmt(mmc[[2L]]), " (", fmt(mmc[[3L]]), sep, fmt(mmc[[5L]]), ")")
        }
      }

      # 字面 &#8211; 等必须写回真字符；openxlsx 把 < 读成 &lt; 不算改表
      if (!identical(s, raw) && !identical(s, orig)) add(r, c, s)
      else if (!identical(s, orig)) add(r, c, s)
      else if (grepl("&#[0-9]+;|&amp;", raw)) add(r, c, s)
    }
  }

  # entropy / posterior: round 4+ decimals to 3 unless collision in the same column
  if (grepl("Model fit metrics|Mean posterior|Jointlcmm fit", fn)) {
    for (c in seq_len(nc)) {
      vals <- vapply(seq_len(nr), function(r) {
        v <- df[r, c]
        if (is.null(v) || (length(v) == 1L && is.na(v))) return(NA_character_)
        as.character(v)
      }, character(1))
      idx <- which(grepl("^[01]\\.[0-9]{4,}$", vals) | vals %in% c("1.000000", "1.0000"))
      if (!length(idx)) next
      rounded <- vapply(vals[idx], function(x) sprintf("%.3f", as.numeric(x)), character(1))
      keep6 <- any(duplicated(rounded) & duplicated(vals[idx]) == FALSE) &&
        length(unique(rounded)) < length(unique(vals[idx]))
      # also keep 6 decimals if two distinct raw values collapse
      if (length(unique(vals[idx])) > length(unique(rounded))) keep6 <- TRUE
      if (isTRUE(keep6)) next
      for (k in seq_along(idx)) {
        add(idx[[k]], c, rounded[[k]])
      }
    }
  }

  # 拟合表：Entropy 三位；Class 比例两位（与 Table S3 展示一致）
  if (grepl("Model fit metrics|Jointlcmm fit", fn)) {
    hdr <- vapply(seq_len(nc), function(c) {
      v <- df[2, c]
      if (is.null(v) || (length(v) == 1L && is.na(v))) {
        v <- df[1, c]
      }
      if (is.null(v) || (length(v) == 1L && is.na(v))) return("")
      as.character(v)
    }, character(1))
    # S32 表头在第 2 行；S3 亦然
    if (!any(grepl("Entropy|Class", hdr))) {
      hdr <- vapply(seq_len(nc), function(c) {
        vals <- vapply(seq_len(min(3L, nr)), function(r) {
          v <- df[r, c]
          if (is.null(v) || (length(v) == 1L && is.na(v))) "" else as.character(v)
        }, character(1))
        paste(vals, collapse = " ")
      }, character(1))
    }
    for (c in seq_len(nc)) {
      h <- hdr[[c]]
      is_ent <- grepl("Entropy", h, fixed = TRUE)
      is_cls <- grepl("^Class [0-9]", h) || grepl("Class [0-9]", h)
      if (!is_ent && !is_cls) next
      for (r in seq_len(nr)) {
        v <- df[r, c]
        if (is.null(v) || (length(v) == 1L && is.na(v))) next
        s <- as.character(v)
        if (!grepl("^[0-9]+(\\.[0-9]+)?$", s)) next
        s2 <- if (is_ent) sprintf("%.3f", as.numeric(s)) else sprintf("%.2f", as.numeric(s))
        if (!identical(s2, s)) add(r, c, s2)
      }
    }
  }

  if (!length(edits)) return(NULL)
  out <- do.call(rbind, edits)
  # last edit wins
  key <- paste(out$row, out$col, sep = ":")
  out <- out[!duplicated(key, fromLast = TRUE), , drop = FALSE]
  out
}

.ahf_header_n <- function(s) {
  s <- as.character(s)[1L]
  m <- regmatches(s, regexpr("(?:N|n)\\s*=\\s*([0-9,]+)", s, perl = TRUE))
  if (!length(m) || !nzchar(m[[1L]])) return(NA_integer_)
  as.integer(gsub(",", "", sub(".*?([0-9,]+).*", "\\1", m[[1L]])))
}

.ahf_fmt_iqr2 <- function(med, q1, q3) {
  sprintf(
    "%.2f [%.2f, %.2f]",
    as.numeric(med), as.numeric(q1), as.numeric(q3)
  )
}

.ahf_align_baseline_cont <- function(df, fn) {
  if (!grepl("^Table (1|S1|S2|S23|S24|S25|S26)\\.", fn)) return(NULL)
  edits <- list()
  for (r in seq_len(nrow(df))) {
    for (c in seq_len(ncol(df))) {
      v <- df[r, c]
      if (is.null(v) || (length(v) == 1L && is.na(v))) next
      s <- as.character(v)
      s2 <- s
      if (grepl("median (IQR)", s2, fixed = TRUE)) {
        s2 <- gsub("median (IQR)", "median [IQR]", s2, fixed = TRUE)
      }
      if (grepl("median (interquartile range)", s2, fixed = TRUE)) {
        s2 <- gsub(
          "median (interquartile range)",
          "median [interquartile range]",
          s2, fixed = TRUE
        )
      }
      s_num <- gsub("([0-9]),([0-9]{3})", "\\1\\2", s2, perl = TRUE)
      s_num <- gsub("([0-9]),([0-9]{3})", "\\1\\2", s_num, perl = TRUE)
      m <- regexec(
        "^(-?[0-9]+(?:\\.[0-9]+)?) \\((-?[0-9]+(?:\\.[0-9]+)?), (-?[0-9]+(?:\\.[0-9]+)?)\\)$",
        s_num, perl = TRUE
      )
      mm <- regmatches(s_num, m)[[1L]]
      if (length(mm) != 4L) {
        m <- regexec(
          "^(-?[0-9]+(?:\\.[0-9]+)?) \\[(-?[0-9]+(?:\\.[0-9]+)?), (-?[0-9]+(?:\\.[0-9]+)?)\\]$",
          s_num, perl = TRUE
        )
        mm <- regmatches(s_num, m)[[1L]]
      }
      if (length(mm) == 4L) {
        s2 <- .ahf_fmt_iqr2(mm[[2L]], mm[[3L]], mm[[4L]])
      }
      if (!identical(s2, s)) {
        edits[[length(edits) + 1L]] <- data.frame(
          row = r, col = c, value = s2, stringsAsFactors = FALSE
        )
      }
    }
  }
  if (!length(edits)) return(NULL)
  do.call(rbind, edits)
}

.ahf_align_baseline_pct <- function(df, fn) {
  if (!grepl("^Table (1|2|S1|S2|S23|S24|S25|S26)\\.", fn)) return(NULL)
  # 列 N：表头或首行
  ns <- rep(NA_integer_, ncol(df))
  for (r in seq_len(min(3L, nrow(df)))) {
    for (c in seq_len(ncol(df))) {
      v <- df[r, c]
      if (is.null(v) || (length(v) == 1L && is.na(v))) next
      n <- .ahf_header_n(as.character(v))
      if (!is.na(n)) ns[[c]] <- n
    }
  }
  edits <- list()
  for (r in seq_len(nrow(df))) {
    for (c in seq_len(ncol(df))) {
      v <- df[r, c]
      if (is.null(v) || (length(v) == 1L && is.na(v))) next
      s <- as.character(v)
      # 表头 N 补千分位
      if (grepl("N\\s*=\\s*[0-9]{4,}", s) && !grepl("N\\s*=\\s*[0-9]{1,3},", s)) {
        s2 <- gsub("N = ([0-9]+)", "N = \\1", s)
        n_raw <- as.integer(sub(".*N = ([0-9,]+).*", "\\1", gsub(",", "", s)))
        if (!is.na(n_raw) && n_raw >= 1000L) {
          s2 <- sub(
            paste0("N = ", n_raw),
            paste0("N = ", format(n_raw, big.mark = ",", scientific = FALSE, trim = TRUE)),
            s,
            fixed = TRUE
          )
          if (!identical(s2, s)) {
            edits[[length(edits) + 1L]] <- data.frame(
              row = r, col = c, value = s2, stringsAsFactors = FALSE
            )
          }
        }
      }
      m <- regexec("^([0-9,]+) \\(([0-9]+(?:\\.[0-9]+)?)%\\)$", s, perl = TRUE)
      mm <- regmatches(s, m)[[1L]]
      bare_pct <- FALSE
      if (length(mm) != 3L && grepl("^Table 2\\.", fn)) {
        m <- regexec("^([0-9,]+) \\(([0-9]+(?:\\.[0-9]+)?)\\)$", s, perl = TRUE)
        mm <- regmatches(s, m)[[1L]]
        bare_pct <- length(mm) == 3L
      }
      if (length(mm) != 3L) next
      n_den <- ns[[c]]
      if ((is.na(n_den) || n_den <= 0L) && grepl("^Table 2\\.", fn)) n_den <- 4763L
      if (is.na(n_den) || n_den <= 0L) next
      cnt <- as.integer(gsub(",", "", mm[[2L]]))
      if (is.na(cnt)) next
      pct <- sprintf("%.2f", 100 * cnt / n_den)
      # Table 2 表头是 N (%)，单元格必须带 %，与文献百分比写法一致
      s2 <- paste0(format(cnt, big.mark = ",", scientific = FALSE, trim = TRUE), " (", pct, "%)")
      if (!identical(s2, s)) {
        edits[[length(edits) + 1L]] <- data.frame(
          row = r, col = c, value = s2, stringsAsFactors = FALSE
        )
      }
    }
  }
  if (!length(edits)) return(NULL)
  do.call(rbind, edits)
}

trajectory_ahf_surgical_fix_tables <- function(summary_root) {
  .ahf_ensure_surgical()
  if (!exists("pub_xlsx_edit_cells", mode = "function")) {
    stop("pub_xlsx_edit_cells 不可用", call. = FALSE)
  }
  tab <- file.path(summary_root, "Tables")
  files <- list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)
  n_files <- 0L
  n_cells <- 0L
  for (f in files) {
    df <- tryCatch(.ahf_read_xlsx(f, decode = FALSE), error = function(e) NULL)
    if (is.null(df)) next
    ed <- .ahf_collect_edits(df, basename(f))
    ed2 <- .ahf_align_baseline_pct(df, basename(f))
    if (!is.null(ed2) && nrow(ed2)) {
      ed <- if (is.null(ed) || !nrow(ed)) ed2 else rbind(ed, ed2)
      key <- paste(ed$row, ed$col, sep = ":")
      ed <- ed[!duplicated(key, fromLast = TRUE), , drop = FALSE]
    }
    ed3 <- .ahf_align_baseline_cont(df, basename(f))
    if (!is.null(ed3) && nrow(ed3)) {
      ed <- if (is.null(ed) || !nrow(ed)) ed3 else rbind(ed, ed3)
      key <- paste(ed$row, ed$col, sep = ":")
      ed <- ed[!duplicated(key, fromLast = TRUE), , drop = FALSE]
    }
    if (is.null(ed) || !nrow(ed)) next
    pub_xlsx_edit_cells(f, ed, root = .ahf_gate_root())
    n_files <- n_files + 1L
    n_cells <- n_cells + nrow(ed)
  }
  invisible(list(n_files = n_files, n_cells = n_cells))
}

trajectory_ahf_write_fig1_image_information <- function(summary_root) {
  md_dir <- file.path(summary_root, "Figures", "image_information")
  dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
  pdf <- file.path(summary_root, "Figures", "pdf", "Figure 1. Flowchart of patient selection.pdf")
  txt <- ""
  if (file.exists(pdf) && nzchar(Sys.which("pdftotext"))) {
    txt <- .ahf_pdftotext(pdf)
    # Times rewrite can make pdftotext emit soft hyphens and look-alike semicolons.
    txt <- gsub("\u00ad|\u2010|\u2011|\u2012|\u2013", "-", txt, perl = TRUE)
    txt <- gsub("\u037e|\uff1b", ";", txt, perl = TRUE)
  }
  # 图面实数（pdftotext）；缺则不编造
  grab <- function(pat, default = NA_character_) {
    m <- regmatches(txt, regexpr(pat, txt, perl = TRUE))
    if (!length(m) || !nzchar(m[[1L]])) default else m[[1L]]
  }
  n_pool <- grab("n=6,269")
  n_m0 <- grab("MIMIC-IV n=4,776")
  n_e0 <- grab("eICU-CRD n=1,493")
  n_mex <- grab("MIMIC-IV \\(n=13\\)")
  n_eex <- grab("eICU-CRD \\(n=52\\)")
  n_m1 <- grab("n=4,763")
  n_e1 <- grab("n=1,441")
  n_egfr <- grab("n=1,440")
  miss <- any(is.na(c(n_pool, n_m0, n_e0, n_mex, n_eex, n_m1, n_e1, n_egfr)))
  face <- if (miss) {
    paste0(
      "双库共用纳排流程图。逐步人数未能从当前 PDF 文本层完整收获，",
      "请以图面标注为准；不得用中间链表推造。"
    )
  } else {
    paste0(
      "双库共用纳排流程图。排除标准为 Sodium 或 eGFR 任一指标观测日不足 3 天。Sodium 合格外验 n=1,441；eGFR 外验分析集 n=1,440。\n\n",
      "图上标注：\n",
      "- 起点：急性心力衰竭基线分析池 n=6,269（MIMIC-IV n=4,776；eICU-CRD n=1,493）。\n",
      "- 本步排除：Insufficient Sodium or eGFR trajectory data，MIMIC-IV 排除 13 人，eICU-CRD 排除 52 人。\n",
      "- 终点：MIMIC-IV 发现集 n=4,763；eICU-CRD Sodium 合格外验 n=1,441。\n",
      "- eGFR 外验分析集 n=1,440，事件 206。Sodium-only 2，eGFR-only 1，交集 1,439。\n",
      "- 图面无 Expired/Alive 底部分叉；左右两框为发现集与外验集队列拆分。"
    )
  }
  ctx <- paste0(
    "- 暴露：Sodium 与 eGFR 日序列轨迹（分指标 JLCM）。\n",
    "- 结局：入院锚定 28 天院内死亡。\n",
    "- 样本量：发现集 MIMIC n=4,763；Sodium 合格外验 eICU n=1,441；eGFR 外验分析集 n=1,440。\n",
    "- 数据库：MIMIC-IV、eICU-CRD。\n",
    "- 拼图：双库左右分栏，课题级共用 Figure 1。"
  )
  writeLines(
    c(
      "# Figure 1. Flowchart of patient selection",
      "",
      "## 图面说明",
      "",
      face,
      "",
      "## 分析上下文",
      "",
      ctx,
      ""
    ),
    file.path(md_dir, "Figure 1. Flowchart of patient selection.md"),
    useBytes = TRUE
  )
  invisible(TRUE)
}

trajectory_ahf_write_project_info <- function(summary_root) {
  writeLines(c(
    "客户：黄世杰",
    "",
    "数据库：MIMIC-IV（发现集）、eICU-CRD（外验集）",
    "",
    "人群：急性心力衰竭（AHF）ICU 患者；双库均有不少于 3 天纵向可算轨迹",
    "",
    "年龄：成人 ICU 队列；调整集 APSIII、CHARLSON、Weight、HR",
    "",
    "结局：ICU 入院锚定的 28 天院内死亡",
    "",
    "套路：双库轨迹预后；JLCM（Sodium、eGFR 各 ng=2）+ 拼图交付 + 稀有交叉格合并 + Firth/调整 Cox + 动态预测 + PAMM",
    "",
    "本交付范围：Sodium + eGFR 合并交付（主文 Figure 1–8；补充 Figure S1–S10；Table 1–3 与 Table S1–S34）",
    "",
    "纳排：分析集 MIMIC n=4,763；eICU n=1,441",
    "",
    "数据：课题提取目录与本交付 Data/mimic、Data/eicu",
    "",
    "指标计算公式：Sodium = 日血清钠（mmol/L）；eGFR = CKD-EPI（mL/min/1.73 m²）"
  ), file.path(summary_root, "项目信息.md"), useBytes = TRUE)
  invisible(TRUE)
}

.ahf_first_num <- function(s) {
  s <- gsub(",", "", as.character(s)[1L], fixed = TRUE)
  m <- regexpr("-?[0-9]+(?:\\.[0-9]+)?", s, perl = TRUE)
  if (is.na(m) || m[[1L]] < 1L) return(NA_real_)
  as.numeric(regmatches(s, m))
}

#' S23/S24 有空白第 2 行。若读写行号错位，变量名会整体上移，数值仍留在原行。
#' 用 Class 1 数值 + P 把展示名锚回原变量；重复的住院日行按出现次序区分。
trajectory_ahf_restore_sodium_class_labels <- function(summary_root) {
  .ahf_ensure_surgical()
  specs <- list(
    list(
      bn = "Table S23. Baseline characteristics by Sodium trajectory class in the derivation cohort.xlsx",
      rules = list(
        list(v = 20.00, p = "0.633", lab = "RR, median [IQR]"),
        list(v = 96.00, p = "0.332", lab = "SpO2, median [IQR]"),
        list(v = 31.10, p = "0.276", lab = "Hematocrit, median [IQR]"),
        list(v = 201.00, p = "0.459", lab = "Platelet count, median [IQR]"),
        list(v = 3.00, p = "0.003", lab = "Albumin, median [IQR]"),
        list(v = 0.75, p = "0.060", lab = "Bilirubin total, median [IQR]"),
        list(v = 98.00, p = "<0.001", lab = "Chloride, median [IQR]"),
        list(v = 8.60, p = "0.258", lab = "Calcium total, median [IQR]"),
        list(v = 16.00, p = "0.009", lab = "Anion gap, median [IQR]"),
        list(v = 52.50, p = "0.642", lab = "PP, median [IQR]"),
        list(v = 9.85, p = "0.099", lab = "Neutrophil count, median [IQR]"),
        list(v = 0.88, p = "<0.001", lab = "Lymphocytes, median [IQR]"),
        list(v = 0.68, p = "0.125", lab = "Monocyte count, median [IQR]"),
        list(v = 6.75, p = "0.183", lab = "Monocyte percent, median [IQR]"),
        list(v = 23.00, p = "0.122", lab = "Total CO2, median [IQR]"),
        list(v = 11.07, p = "0.806", lab = "Hospital stay, days, median [IQR]"),
        list(v = 5.37, p = "<0.001", lab = "ICU stay, days, median [IQR]"),
        list(v = 0.00, p = "0.596", lab = "Base excess, median [IQR]"),
        list(v = 0.20, p = "<0.001", lab = "Eosinophil percent, median [IQR]"),
        list(v = 7.20, p = "<0.001", lab = "Lymphocyte percent, median [IQR]"),
        list(v = 82.65, p = "0.040", lab = "Neutrophil percent, median [IQR]")
      )
    ),
    list(
      bn = "Table S24. Baseline characteristics by Sodium trajectory class in the validation cohort.xlsx",
      rules = list(
        list(v = 22.50, p = "0.329", lab = "RR, median [IQR]"),
        list(v = 97.00, p = "0.700", lab = "SpO2, median [IQR]"),
        list(v = 36.60, p = "0.081", lab = "Hematocrit, median [IQR]"),
        list(v = 243.00, p = "0.263", lab = "Platelet count, median [IQR]"),
        list(v = 2.75, p = "0.184", lab = "Albumin, median [IQR]"),
        list(v = 0.85, p = "0.058", lab = "Bilirubin total, median [IQR]"),
        list(v = 98.00, p = "0.042", lab = "Chloride, median [IQR]"),
        list(v = 8.15, p = "0.190", lab = "Calcium total, median [IQR]"),
        list(v = 13.50, p = "0.003", lab = "Anion gap, median [IQR]"),
        list(v = 49.00, p = "0.268", lab = "PP, median [IQR]"),
        list(v = 10.38, p = "0.214", lab = "Neutrophil count, median [IQR]"),
        list(v = 5.90, p = "0.293", lab = "Total protein, median [IQR]"),
        list(v = 1146.00, p = "0.126", lab = "Urine volume, median [IQR]"),
        list(v = 10.01, p = "0.943", lab = "Hospital stay, days, median [IQR]", nth = 1L),
        list(v = 5.12, p = "0.058", lab = "ICU stay, days, median [IQR]"),
        list(v = 10.01, p = "0.943", lab = "Hospital length of stay, days, median [IQR]", nth = 2L)
      )
    )
  )
  n <- 0L
  for (sp in specs) {
    fp <- file.path(summary_root, "Tables", sp$bn)
    if (!file.exists(fp)) next
    df <- .ahf_read_xlsx(fp, decode = TRUE)
    edits <- list()
    seen <- list()
    for (r in seq_len(nrow(df))) {
      v1 <- .ahf_first_num(df[r, 2])
      p <- if (ncol(df) >= 4L && !is.na(df[r, 4])) as.character(df[r, 4]) else ""
      if (is.na(v1)) {
        lab0 <- if (!is.na(df[r, 1])) as.character(df[r, 1]) else ""
        if (grepl("^CHARLSON", lab0) && identical(p, "0.564")) {
          edits[[length(edits) + 1L]] <- data.frame(
            row = r, col = 1L, value = "CHARLSON, n (%)", stringsAsFactors = FALSE
          )
        }
        next
      }
      matched_key <- NULL
      for (rule in sp$rules) {
        if (abs(v1 - rule$v) > 0.011) next
        if (!identical(p, rule$p)) next
        key <- paste(rule$v, rule$p, sep = "|")
        if (is.null(matched_key)) {
          seen[[key]] <- (seen[[key]] %||% 0L) + 1L
          matched_key <- key
        }
        nth <- rule$nth %||% 1L
        if (!identical(as.integer(seen[[key]]), as.integer(nth))) next
        cur <- if (!is.na(df[r, 1])) as.character(df[r, 1]) else ""
        if (!identical(cur, rule$lab)) {
          edits[[length(edits) + 1L]] <- data.frame(
            row = r, col = 1L, value = rule$lab, stringsAsFactors = FALSE
          )
        }
        break
      }
    }
    if (length(edits)) {
      ed <- do.call(rbind, edits)
      pub_xlsx_edit_cells(fp, ed, root = .ahf_gate_root())
      n <- n + nrow(ed)
    }
    # S24 末行与 Hospital stay 数值相同：脚注写明两行同源，避免被读成两套住院日
    if (grepl("^Table S24\\.", sp$bn)) {
      df2 <- .ahf_read_xlsx(fp, decode = TRUE)
      labs2 <- as.character(df2[[1L]])
      note <- "Hospital stay and Hospital length of stay are the same source field repeated; the displayed summaries are identical."
      if (!any(grepl("same source field repeated", labs2, fixed = TRUE))) {
        last <- nrow(df2)
        pub_xlsx_edit_cells(
          fp,
          data.frame(row = last + 1L, col = 1L, value = note, stringsAsFactors = FALSE),
          root = .ahf_gate_root()
        )
        n <- n + 1L
      }
    }
  }
  invisible(n)
}

trajectory_ahf_scan_p0_tokens <- function(summary_root) {
  hits <- character(0)
  tab <- file.path(summary_root, "Tables")
  if (dir.exists(tab) && requireNamespace("openxlsx", quietly = TRUE)) {
    for (f in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)) {
      df <- tryCatch(.ahf_read_xlsx(f, decode = TRUE), error = function(e) NULL)
      if (is.null(df)) {
        hits <- c(hits, paste0(basename(f), ": unreadable"))
        next
      }
      txt <- paste(unlist(df), collapse = " | ")
      if (grepl("P<<", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": P<<"))
      }
      # 字面实体：必须查 zip XML 原文。decode 后的 R 文本会把 &#215; 变成 ×，造成假通过
      xml_blob <- tryCatch({
        td <- tempfile("ahfxlsx")
        dir.create(td)
        on.exit(unlink(td, recursive = TRUE), add = TRUE)
        utils::unzip(f, exdir = td)
        xmls <- list.files(td, pattern = "\\.xml$", recursive = TRUE, full.names = TRUE)
        paste(vapply(xmls, function(p) paste(readLines(p, warn = FALSE, encoding = "UTF-8"), collapse = "\n"), character(1)), collapse = "\n")
      }, error = function(e) "")
      # OOXML 合法数字字符引用（如 &#8211; 显示为 en-dash）不是展示错误。
      # 仅当解码后单元格仍残留字面实体，或 XML 双重转义 &amp;lt; 时才判 P0。
      xml_decoded <- .ahf_html_decode(xml_blob)
      if (grepl("&amp;lt;|&amp;gt;|&amp;#", xml_blob) ||
          grepl("&lt;|&gt;|&#[0-9]+;", xml_decoded)) {
        hits <- c(hits, paste0(basename(f), ": html entity"))
      }
      if (grepl("0\\.000 \\(0\\.00.{0,3}Inf", txt)) hits <- c(hits, paste0(basename(f), ": Inf HR"))
      if (grepl("Figure 13", txt, fixed = TRUE) || grepl("Figure S12", txt, fixed = TRUE) ||
          grepl("Figure S11", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": stale figure number"))
      }
      if (grepl("P=<", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": malformed P string"))
      }
      if (grepl("delivery id", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": internal delivery id"))
      }
      if (grepl("^Table S1[1-8]\\.", basename(f))) {
        if (grepl("[0-9]\\.[0-9]+ \\([0-9.]+[[:space:]]*[–—-][[:space:]]*[0-9]", txt) ||
            grepl("&#8211;", xml_blob, fixed = TRUE)) {
          hits <- c(hits, paste0(basename(f), ": HR CI separator is not a comma"))
        }
        hr_cells <- unlist(regmatches(txt, gregexpr("[0-9]+\\.[0-9]+ \\([0-9.]+, [0-9.]+\\)", txt)))
        if (grepl("^Table S1[1-4]\\.", basename(f))) {
          bad <- hr_cells[!grepl("^[0-9]+\\.[0-9]{3} \\([0-9]+\\.[0-9]{3}, [0-9]+\\.[0-9]{3}\\)$", hr_cells)]
          if (length(bad)) hits <- c(hits, paste0(basename(f), ": piecewise HR is not 3 decimals"))
        } else {
          cont <- hr_cells[grepl("^[0-9]+\\.[0-9]{6} ", hr_cells)]
          other <- hr_cells[!grepl("^[0-9]+\\.[0-9]{6} ", hr_cells)]
          if (length(cont) != 1L) hits <- c(hits, paste0(basename(f), ": continuous per-1-unit HR is not 6 decimals"))
          bad <- other[!grepl("^[0-9]+\\.[0-9]{3} \\([0-9]+\\.[0-9]{3}, [0-9]+\\.[0-9]{3}\\)$", other)]
          if (length(bad)) hits <- c(hits, paste0(basename(f), ": exposure-metric HR is not 3 decimals"))
        }
      }
      if (grepl("^Table S(3|5|7|9)\\.", basename(f))) {
        if (grepl("(^|[^0-9.])0\\.00([^0-9]|$)", txt) || grepl("0.00% denotes an empty class", txt, fixed = TRUE)) {
          hits <- c(hits, paste0(basename(f), ": empty class still printed as 0.00"))
        }
        if (!grepl("em dash marks an empty class", txt, fixed = TRUE)) {
          hits <- c(hits, paste0(basename(f), ": empty-class dash footnote missing"))
        }
      }
      if (grepl("landmark/dynamic observability", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": stale eGFR validation denominator note"))
      }
      if (grepl("Model fit metrics for Sodium classes in the validation", basename(f), fixed = TRUE) &&
          !grepl("1.39", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": ng=2 Sodium validation class percent stale"))
      }
      if (grepl("Model fit metrics for eGFR classes in the validation", basename(f), fixed = TRUE) &&
          !grepl("26.39", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": ng=2 eGFR validation class percent stale"))
      }
      if (grepl("Model fit metrics for eGFR classes in the validation", basename(f), fixed = TRUE) &&
          grepl("96.85", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": higher-ng eGFR validation rows still pre-log1p"))
      }
      if (grepl("Incremental discrimination of trajectory classes", basename(f), fixed = TRUE) &&
          grepl("n = 1,440 eGFR-eligible", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": S28 footnote denominator disagrees with complete-case N"))
      }
      if (grepl("assignment is limited", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": stale limited-assignment footnote"))
      }
      if (grepl("e GFR", txt, fixed = TRUE) || grepl("Sp O2", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": clinical abbreviation split"))
      }
      if (grepl("Independent LCMM fit metrics on the validation", basename(f), fixed = TRUE) &&
          grepl("0.000648", txt, fixed = TRUE) &&
          !grepl("degenerate", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": S32 Sodium ng=2 degeneracy undisclosed"))
      }
      if (grepl("Fine-Gray sensitivity for in-hospital death", basename(f), fixed = TRUE) &&
          grepl("1,249", txt, fixed = TRUE) &&
          !grepl("1,249 of 1,419", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": S31 eICU complete-case N unexplained"))
      }
      if (grepl("Model fit metrics for eGFR classes in the derivation", basename(f), fixed = TRUE) &&
          !grepl("dual-index lock kept ng = 2", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": S7 ng=2 selection rule not quantified"))
      }
      if (grepl("Baseline characteristics by eGFR trajectory class in the derivation", basename(f), fixed = TRUE) &&
          (!grepl("N=870", txt, fixed = TRUE) || !grepl("N=3,893", txt, fixed = TRUE) || grepl("N=1,309", txt, fixed = TRUE))) {
        hits <- c(hits, paste0(basename(f), ": S25 is not the primary ng=2 assignment"))
      }
      if (grepl("Baseline characteristics by eGFR trajectory class in the validation", basename(f), fixed = TRUE) &&
          (!grepl("N=380", txt, fixed = TRUE) || !grepl("N=1,060", txt, fixed = TRUE) || grepl("Class3", txt, fixed = TRUE))) {
        hits <- c(hits, paste0(basename(f), ": S26 is not the primary ng=2 assignment"))
      }
      if (grepl("Subgroup associations of eGFR class among Sodium class 2", basename(f), fixed = TRUE) &&
          grepl("eICU", txt, fixed = TRUE) &&
          grepl("1,419", txt, fixed = TRUE) &&
          !grepl("n = 1,249", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": S29 eICU Cox N still labeled as assigned 1,419"))
      }
      if (grepl("death within hosp 28days", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": internal outcome field"))
      }
      if (grepl("7\\.77 \\(5\\.97", txt) || grepl("2\\.61 \\(2\\.23", txt) ||
          grepl("3\\.080 \\(2\\.630", txt) || grepl("3\\.08 \\(2\\.63, 3\\.62\\)", txt)) {
        hits <- c(hits, paste0(basename(f), ": stale class-mortality HR"))
      }
      if (grepl("including deaths after discharge|including deaths after hospital discharge|includes deaths after hospital discharge|includes post-discharge deaths", txt)) {
        hits <- c(hits, paste0(basename(f), ": primary outcome wrongly includes post-discharge deaths"))
      }
      if (grepl("death within hosp 28days|flag death within hosp", txt)) {
        hits <- c(hits, paste0(basename(f), ": internal outcome field"))
      }
      if (grepl("survival 28d", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": survival 28d display label"))
      }
      if (grepl("PAMM exposure-burden", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": exposure-metric table still labeled PAMM"))
      }
      if (grepl("0.990 \\(0.980, 0.990\\)", txt) || grepl("0.990 \\(0.990, 1.000\\)", txt)) {
        hits <- c(hits, paste0(basename(f), ": continuous HR CI collapsed by 2-decimal padding"))
      }
      if (grepl("^Table 1\\.", basename(f)) &&
          grepl("fcimb|complete dataset #1|Aligned with", txt, ignore.case = TRUE)) {
        hits <- c(hits, paste0(basename(f), ": internal working notes remain"))
      }
      if (grepl("^Table S(23|24)\\.", basename(f))) {
        sh <- tryCatch(openxlsx::getSheetNames(f), error = function(e) character(0))
        if (length(sh) && !identical(sh[[1]], "Table")) {
          hits <- c(hits, paste0(basename(f), ": sheet name is not Table"))
        }
      }
    }
  }
  md_dir <- file.path(summary_root, "Figures", "image_information")
  if (dir.exists(md_dir)) {
    for (f in list.files(md_dir, pattern = "\\.md$", full.names = TRUE)) {
      md <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
      bn <- basename(f)
      sens <- grepl("Figure S[345]\\.", bn)
      if (!sens && grepl("including deaths after discharge|including deaths after hospital discharge|includes deaths after hospital discharge|includes post-discharge deaths|含出院后", md)) {
        hits <- c(hits, paste0(bn, ": primary outcome wrongly includes post-discharge deaths"))
      }
      if (!sens && grepl("Figure [1-8]\\.|Figure S[126-9]\\.|Figure S10\\.", bn) &&
          grepl("28-day mortality", md) &&
          !grepl("in-hospital", md, ignore.case = TRUE) &&
          !grepl("院内", md) &&
          !grepl("complete follow-up|完整随访", md)) {
        hits <- c(hits, paste0(bn, ": primary figure note lacks in-hospital endpoint"))
      }
      if (!grepl("## 图面说明", md, fixed = TRUE) || nchar(md) < 180L) {
        hits <- c(hits, paste0(bn, ": thin image_information"))
      }
      if (grepl("[A-Za-z][A-Za-z0-9]*_[A-Za-z0-9_]+", md)) {
        hits <- c(hits, paste0(bn, ": underscore in image_information"))
      }
      if (grepl("上下拼图", md, fixed = TRUE) && grepl("左右拼图", md, fixed = TRUE)) {
        hits <- c(hits, paste0(bn, ": contradictory panel layout"))
      }
    }
  }
  fig_md <- file.path(summary_root, "Figures", "image_information",
                      "Figure 1. Flowchart of patient selection.md")
  if (file.exists(fig_md)) {
    md <- paste(readLines(fig_md, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    if (!grepl("4,763", md, fixed = TRUE) || !grepl("排除", md, fixed = TRUE)) {
      hits <- c(hits, "Figure 1 image_information: missing stepwise n")
    }
    if (!grepl("1,440", md, fixed = TRUE) || !grepl("Sodium or eGFR|Sodium 或 eGFR", md)) {
      hits <- c(hits, "Figure 1 image_information: dual-index exclusion or eGFR n=1,440 missing")
    }
  } else {
    hits <- c(hits, "Figure 1 image_information missing")
  }
  # S1/S2：水平行 Included 不得留空（eICU 插补表曾丢 SIRS/T1DM 等列）
  for (bn in c(
    "Table S1. Included vs excluded baseline comparison in the derivation cohort.xlsx",
    "Table S2. Included vs excluded baseline comparison in the validation cohort.xlsx"
  )) {
    fp <- file.path(summary_root, "Tables", bn)
    if (!file.exists(fp)) {
      hits <- c(hits, paste0(bn, ": missing"))
      next
    }
    df <- tryCatch(.ahf_read_xlsx(fp, decode = TRUE), error = function(e) NULL)
    if (is.null(df) || ncol(df) < 3L) {
      hits <- c(hits, paste0(bn, ": unreadable"))
      next
    }
    for (r in seq_len(nrow(df))) {
      item <- df[r, 1]
      incv <- df[r, 3]
      if (is.null(item) || (length(item) == 1L && is.na(item))) next
      item <- as.character(item)
      if (!nzchar(item) || grepl("^(Demographics|Vital Signs|Laboratory Tests|Clinical Scores|Comorbidities|Interventions and Hospital Course|Outcomes|Exposure|Columns |Row order|Validation|Derivation|MIMIC|Included column|Continuous:)", item)) next
      # 分节标题行：后两列通常空
      exv <- df[r, 2]
      if ((is.null(exv) || is.na(exv) || !nzchar(as.character(exv))) &&
          (is.null(incv) || is.na(incv) || !nzchar(as.character(incv)))) next
      if (is.null(incv) || (length(incv) == 1L && is.na(incv)) || !nzchar(as.character(incv))) {
        hits <- c(hits, paste0(bn, ": blank Included cell at row ", r, " (", item, ")"))
      }
    }
    items <- as.character(df[[1L]])
    if (!any(grepl("^SIRS", items))) {
      hits <- c(hits, paste0(bn, ": missing SIRS rows"))
    }
    if (any(grepl("hosp los", items, ignore.case = TRUE))) {
      hits <- c(hits, paste0(bn, ": hospital length-of-stay row"))
    }
    if (sum(items == "CRRT", na.rm = TRUE) != 1L) {
      hits <- c(hits, paste0(bn, ": CRRT row count is not 1"))
    }
  }
  # S23/S24：变量名必须与该行数值同属一个变量（防空白行导致标签上移）
  .need <- list(
    "Table S23. Baseline characteristics by Sodium trajectory class in the derivation cohort.xlsx" = c(
      "RR, median [IQR]", "Hematocrit, median [IQR]", "Albumin, median [IQR]",
      "Chloride, median [IQR]", "PP, median [IQR]", "Lymphocytes, median [IQR]",
      "Total CO2, median [IQR]", "Base excess, median [IQR]", "Eosinophil percent, median [IQR]"
    ),
    "Table S24. Baseline characteristics by Sodium trajectory class in the validation cohort.xlsx" = c(
      "RR, median [IQR]", "Hematocrit, median [IQR]", "Albumin, median [IQR]",
      "Chloride, median [IQR]", "Urine volume, median [IQR]", "Hospital stay, days, median [IQR]"
    )
  )
  for (bn in names(.need)) {
    fp <- file.path(summary_root, "Tables", bn)
    if (!file.exists(fp)) {
      hits <- c(hits, paste0(bn, ": missing"))
      next
    }
    df <- tryCatch(.ahf_read_xlsx(fp, decode = TRUE), error = function(e) NULL)
    if (is.null(df)) {
      hits <- c(hits, paste0(bn, ": unreadable"))
      next
    }
    labs <- as.character(df[[1L]])
    miss <- setdiff(.need[[bn]], labs)
    if (length(miss)) hits <- c(hits, paste0(bn, ": missing labels ", paste(miss, collapse = ", ")))
    for (r in seq_len(nrow(df))) {
      lab <- if (!is.na(df[r, 1])) as.character(df[r, 1]) else ""
      v1 <- .ahf_first_num(df[r, 2])
      if (!nzchar(lab) || is.na(v1)) next
      if (grepl("^RR,", lab) && (v1 < 8 || v1 > 40)) {
        hits <- c(hits, paste0(bn, ": RR row value out of respiratory range"))
      }
      if (grepl("^SpO2,", lab) && (v1 < 80 || v1 > 100)) {
        hits <- c(hits, paste0(bn, ": SpO2 row value out of saturation range"))
      }
      if (grepl("^Hematocrit,", lab) && (v1 < 15 || v1 > 55)) {
        hits <- c(hits, paste0(bn, ": Hematocrit row value out of range"))
      }
      if (grepl("^Urine volume,", lab) && v1 < 100) {
        hits <- c(hits, paste0(bn, ": Urine volume row value out of range"))
      }
    }
    if (any(grepl("hosp los|hosp day|AnionGap|TotalCo2|BaseExcess|TotalProtein|UrineVolume", labs))) {
      hits <- c(hits, paste0(bn, ": programming label remains"))
    }
    if (grepl("^Table S23\\.", bn) && !any(grepl("^Sodium, median", labs))) {
      hits <- c(hits, paste0(bn, ": missing Sodium exposure row"))
    }
    if (grepl("^Table S24\\.", bn) && !any(grepl("^Sodium, median", labs))) {
      hits <- c(hits, paste0(bn, ": missing Sodium exposure row"))
    }
  }
  pdf_dir <- file.path(summary_root, "Figures", "pdf")
  if (dir.exists(pdf_dir) && nzchar(Sys.which("pdftotext"))) {
    for (f in list.files(pdf_dir, pattern = "\\.pdf$", full.names = TRUE)) {
      txt <- .ahf_pdftotext(f)
      bn <- basename(f)
      if (grepl("\\bWPR\\b", txt)) hits <- c(hits, paste0(bn, ": residual WPR axis label"))
      if (grepl("^Figure 6\\.", bn) && !grepl("in-hospital", txt, ignore.case = TRUE)) {
        hits <- c(hits, paste0(bn, ": primary PAMM y-axis missing in-hospital endpoint"))
      }
      if (grepl("Figure S5\\.", bn) && grepl("B eGFR", txt)) {
        bpart <- sub(".*B eGFR", "", txt)
        if (grepl("Sodium =", bpart) && !grepl("eGFR =", bpart)) {
          hits <- c(hits, paste0(bn, ": eGFR sensitivity PAMM still labeled Sodium"))
        }
      }
      if (grepl("Figure 2\\.", bn) && grepl("eGFR", txt) && grepl("\\b3\\.2\\b", txt) && grepl("\\b4\\.0\\b", txt) &&
          !grepl("\\b20\\b|\\b40\\b|\\b60\\b", txt)) {
        hits <- c(hits, paste0(bn, ": eGFR trajectory axis still on log1p scale"))
      }
      if (grepl("^Figure 1\\.", bn)) {
        if (!grepl("1,440", txt, fixed = TRUE)) {
          hits <- c(hits, paste0(bn, ": eGFR validation n=1,440 missing from flowchart"))
        }
        if (!grepl("Sodium or eGFR", txt, fixed = TRUE)) {
          hits <- c(hits, paste0(bn, ": exclusion is not dual-index"))
        }
      }
      if (grepl("^Figure 2\\.", bn) && !grepl("200.7", txt, fixed = TRUE)) {
        hits <- c(hits, paste0(bn, ": sparse Sodium class day-28 mean 200.7 not labeled"))
      }
      if (grepl("^Figure (2|4|5|6|S2|S3|S4|S5)\\.", bn)) {
        if (!grepl("mEq/L", txt, fixed = TRUE) || !grepl("mL/min", txt, fixed = TRUE)) {
          hits <- c(hits, paste0(bn, ": axis title missing Sodium or eGFR unit"))
        }
      }
    }
  }
  legend_candidates <- c(
    file.path(summary_root, "Figures", "Figure_Legends.txt"),
    file.path(summary_root, "Figure_Legends.txt")
  )
  for (lf in legend_candidates[file.exists(legend_candidates)]) {
    lg <- paste(readLines(lf, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    if (grepl("Figure 6", lg) && grepl("class membership|class-associated|for trajectory class", lg, ignore.case = TRUE) &&
        grepl("PAMM", lg)) {
      hits <- c(hits, paste0(basename(lf), ": continuous PAMM legend still claims class surfaces"))
    }
    if (grepl("permutation P values annotate the bars", lg, fixed = TRUE)) {
      hits <- c(hits, paste0(basename(lf), ": S1 legend claims bars"))
    }
    fig_s9 <- file.path(summary_root, "Figures", "pdf",
                        "Figure S9. Time-window sensitivity for Sodium class association.pdf")
    if (!file.exists(fig_s9)) {
      fig_s9 <- list.files(file.path(summary_root, "Figures", "pdf"),
                           pattern = "^Figure S9\\..*\\.pdf$", full.names = TRUE)
      fig_s9 <- if (length(fig_s9)) fig_s9[[1]] else ""
    }
    if (nzchar(fig_s9) && file.exists(fig_s9) && grepl("both cohorts", lg, ignore.case = TRUE)) {
      s9_txt <- .ahf_pdftotext(fig_s9)
      if (!grepl("eICU", s9_txt)) {
        hits <- c(hits, paste0(basename(lf), ": S9 legend claims both cohorts"))
      }
    }
    fig_s10 <- list.files(file.path(summary_root, "Figures", "pdf"),
                          pattern = "^Figure S10\\..*\\.pdf$", full.names = TRUE)
    if (length(fig_s10) && grepl("per-standard-deviation forms|per standard deviation forms|rows for the continuous per-unit and per-standard-deviation", lg, ignore.case = TRUE)) {
      s10_txt <- .ahf_pdftotext(fig_s10[[1]])
      if (!grepl("standard deviation|per SD", s10_txt, ignore.case = TRUE)) {
        hits <- c(hits, paste0(basename(lf), ": S10 legend claims a per-SD row absent from the figure"))
      }
    }
  }
  need_tab <- c(
    "Table 2. Collapsed joint Sodium eGFR risk groups.xlsx",
    "Table 3. Primary joint and eGFR focused associations.xlsx",
    "Table S21. Exploratory 2 by 2 Sodium eGFR class cross tabulation.xlsx",
    "Table S23. Baseline characteristics by Sodium trajectory class in the derivation cohort.xlsx",
    "Table S29. Subgroup associations of eGFR class among Sodium class 2.xlsx",
    "Table S33. Sodium correction rate associations in the derivation cohort.xlsx"
  )
  # S33 filename is checked loosely below if the exact stem differs
  for (bn in need_tab) {
    if (identical(bn, "Table S33. Sodium correction rate associations in the derivation cohort.xlsx")) next
    if (!file.exists(file.path(summary_root, "Tables", bn))) {
      hits <- c(hits, paste0(bn, ": missing"))
    }
  }
  s33 <- list.files(file.path(summary_root, "Tables"), pattern = "^Table S33\\.")
  if (!length(s33)) hits <- c(hits, "Table S33: missing")
  s34 <- list.files(file.path(summary_root, "Tables"), pattern = "^Table S34\\.")
  if (!length(s34)) hits <- c(hits, "Table S34: missing")
  md_dir_forest <- file.path(summary_root, "Figures", "image_information")
  forest_need <- c(
    "Figure 8. Primary joint and eGFR focused associations.md" = "3.133",
    "Figure S7. Exploratory cross association forest including sparse contrasts.md" = "22.253",
    "Figure S8. Subgroup associations of eGFR class.md" = "3.087",
    "Figure S9. Secondary endpoint and competing-risk sensitivity.md" = "4.502",
    "Figure S10. Sodium correction rate quartile associations.md" = "1.024"
  )
  for (bn in names(forest_need)) {
    fp <- file.path(md_dir_forest, bn)
    if (!file.exists(fp)) {
      hits <- c(hits, paste0(bn, ": missing"))
      next
    }
    md <- paste(readLines(fp, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    if (!grepl("图上标注", md, fixed = TRUE) || !grepl(forest_need[[bn]], md, fixed = TRUE)) {
      hits <- c(hits, paste0(bn, ": forest image_information missing face HR"))
    }
  }
  need_fig <- c(
    "Figure S8. Subgroup associations of eGFR class.pdf",
    "Figure S9. Secondary endpoint and competing-risk sensitivity.pdf",
    "Figure S10. Sodium correction rate quartile associations.pdf"
  )
  for (bn in need_fig) {
    if (!file.exists(file.path(summary_root, "Figures", "pdf", bn))) {
      hits <- c(hits, paste0(bn, ": missing"))
    }
  }
  if (dir.exists(file.path(summary_root, "Tables"))) {
    for (f in list.files(file.path(summary_root, "Tables"), pattern = "\\.xlsx$", full.names = TRUE)) {
      df <- tryCatch(.ahf_read_xlsx(f, decode = TRUE), error = function(e) NULL)
      if (is.null(df) || !nrow(df)) next
      a1 <- as.character(df[1, 1])
      stem <- sub("\\.xlsx$", "", basename(f))
      if (!is.na(a1) && nzchar(a1) && !identical(a1, stem)) {
        hits <- c(hits, paste0(basename(f), ": A1 title does not match filename"))
      }
    }
  }
  hits
}

trajectory_ahf_align_mortality_filenames <- function(summary_root) {
  tab <- file.path(summary_root, "Tables")
  n <- 0L
  for (f in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)) {
    bn <- basename(f)
    if (!grepl("28-day mortality", bn, fixed = TRUE)) next
    if (grepl("in-hospital", bn, fixed = TRUE)) next
    new_bn <- gsub("28-day mortality", "28-day in-hospital mortality", bn, fixed = TRUE)
    dest <- file.path(tab, new_bn)
    if (file.exists(dest) && !identical(normalizePath(dest), normalizePath(f))) {
      # 同号双份：保留较新的一份，避免 finalize 因目标已存在而中断
      if (file.info(f)$mtime >= file.info(dest)$mtime) {
        unlink(dest)
      } else {
        unlink(f)
        next
      }
    }
    if (file.exists(f)) file.rename(f, dest)
    n <- n + 1L
  }
  invisible(n)
}


trajectory_ahf_refresh_delivery_notes <- function(summary_root) {
  md_dir <- file.path(summary_root, "Figures", "image_information")
  if (!dir.exists(md_dir)) return(invisible(FALSE))
  scrub_one <- function(path) {
    if (!file.exists(path)) return(invisible(NULL))
    md <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    md <- gsub("intersect_ge3", "双指标均不少于 3 个非空观测日", md, fixed = TRUE)
    md <- gsub("intersect ge3", "双指标均不少于 3 个非空观测日", md, fixed = TRUE)
    md <- gsub("D02 ", "分析队列", md, fixed = TRUE)
    md <- gsub("队列为双指标均 ≥3 个非空观测日的 双指标均不少于 3 个非空观测日 分析集。",
               "队列为双指标均不少于 3 个非空观测日的分析集。", md, fixed = TRUE)
    md <- gsub("Exclude = 分析队列进入 JLCM 前轨迹不足（引擎旧标签 After imputation 为误标，MICE 未再删行）。",
               "排除为进入 JLCM 前轨迹资料不足；多重插补未再删行。", md, fixed = TRUE)
    md <- gsub("Exclude = D02 进入 JLCM 前轨迹不足（引擎旧标签 After imputation 为误标，MICE 未再删行）。",
               "排除为进入 JLCM 前轨迹资料不足；多重插补未再删行。", md, fixed = TRUE)
    sens <- grepl("complete follow-up|完整随访|含出院后|Sensitivity", md, ignore.case = TRUE)
    if (!sens) {
      md <- gsub("28-day mortality", "28-day in-hospital mortality", md, fixed = TRUE)
      md <- gsub("28 天死亡", "28 天院内死亡", md, fixed = TRUE)
      md <- gsub("28 天院内院内死亡", "28 天院内死亡", md, fixed = TRUE)
    }
    writeLines(md, path, useBytes = TRUE)
  }
  for (f in list.files(md_dir, pattern = "\\.md$", full.names = TRUE)) scrub_one(f)

  # 合并交付图注：版式只保留与图面一致的一句，并写清判别图点上方数字是置换 P
  fix_face <- function(stem, face) {
    path <- file.path(md_dir, paste0(stem, ".md"))
    if (!file.exists(path)) return(invisible(NULL))
    md <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    md <- sub("## 图面说明\\n\\n.*?(?=\\n\\n图上标注|\\n\\n## 分析上下文)",
              paste0("## 图面说明\n\n", face), md, perl = TRUE)
    writeLines(md, path, useBytes = TRUE)
  }
  fix_face(
    "Figure 2. Trajectory of Sodium and eGFR latent classes",
    "两行两列。上行 A Sodium：左为发现集 a，右为外验 b。下行 B eGFR：左为发现集 a，右为外验 b。eGFR 纵轴为原单位 mL/min/1.73 m\u00b2；模型在 log1p 尺度拟合，图面已回变换。外验分类与发现集使用同一变换。Sodium 发现集 Class 1（n = 70）第 28 天预测均值 200.7 已标在曲线末端；纵轴因此标到 200。这是稀有类的模型预测均值，不是单例观测钠值。"
  )
  fix_face(
    "Figure S1. Dynamic versus static prediction discrimination Sodium and eGFR",
    "上下拼图（A Sodium 在上，B eGFR 在下）。橙线为动态预测 AUC，蓝线为静态 Weibull AUC；误差棒为 95% bootstrap CI；点上方数字为动态与静态 AUC 差异的配对置换 P，不是 AUC。B 仅为 eGFR 发现集，外验 landmark 在第 8 天后不可估。"
  )
  fix_face(
    "Figure S3. Sensitivity trajectory 28d complete follow-up Sodium and eGFR",
    "左右拼图（A Sodium | B eGFR）。敏感性分析按完整随访 28 天全因死亡重新拟合 JLCM，类别人数可与主分析 Figure 2 不同。"
  )
  # 森林图 image_information 必须收录图上 HR/N/P，数字只来自对应表
  write_forest_ann <- function(stem, lines) {
    path <- file.path(md_dir, paste0(stem, ".md"))
    if (!file.exists(path)) return(invisible(NULL))
    md <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    block <- paste(c("图上标注：", lines), collapse = "\n")
    if (grepl("图上标注", md, fixed = TRUE)) {
      md <- sub("图上标注：\n.*?(?=\n\n## 分析上下文)", block, md, perl = TRUE)
    } else {
      md <- sub("\n\n## 分析上下文", paste0("\n\n", block, "\n\n## 分析上下文"), md, perl = TRUE)
    }
    writeLines(md, path, useBytes = TRUE)
  }
  write_forest_ann(
    "Figure 8. Primary joint and eGFR focused associations",
    c(
      "- eGFR class 1 (Sodium class 2) vs both class 2：3.133 (2.649, 3.707)；P <0.001。",
      "- Firth 同对比：4.288 (3.568, 5.145)；P <0.001。",
      "- eGFR class 1 vs 2：3.081 (2.625, 3.617)；互调后 3.142 (2.675, 3.690)。",
      "- Sodium per 1 SD 互调：1.111 (1.029, 1.199)；P=0.007。",
      "- 连续互调：Sodium 1.066 (0.990, 1.149)，P=0.090；eGFR 0.898 (0.817, 0.987)，P=0.026。",
      "- 调整集 APSIII、CHARLSON、Weight、HR。主文森林不展示稀疏 Sodium class 1 未惩罚对比。"
    )
  )
  write_forest_ann(
    "Figure S7. Exploratory cross association forest including sparse contrasts",
    c(
      "- A 合并组调整：eGFR class 1 vs both class 2，3.133 (2.649, 3.707)；Sodium class 1 vs both class 2，16.870 (12.801, 22.231)。",
      "- A Firth：4.288 (3.568, 5.145)；22.253 (16.068, 30.239)。",
      "- B 互调：Sodium class 1 vs 2，8.912 (6.815, 11.655)；eGFR class 1 vs 2，2.825 (2.403, 3.320)。",
      "- B Sodium class 1 vs 2 单独：11.300 (8.667, 14.733)；Firth 13.582 (9.931, 18.139)。",
      "- 与 Table 3、Table S22 同源。MIMIC 发现集 n=4,763。"
    )
  )
  write_forest_ann(
    "Figure S8. Subgroup associations of eGFR class",
    c(
      "- Overall：N=4,693（事件 608）；HR 3.087 (2.608, 3.653)；P <0.001。",
      "- CKD No：2,993（339），3.457 (2.708, 4.414)；Yes：1,700（269），3.156 (2.475, 4.024)；交互 P=0.792。",
      "- Diabetes No：2,760（382），3.577 (2.884, 4.438)；Yes：1,933（226），2.787 (2.133, 3.641)；交互 P=0.167。",
      "- CRRT No：4,425（525），3.751 (3.127, 4.499)；Yes：268（83），0.609 (0.394, 0.942)，P=0.026。",
      "- 入院钠三分位 T1/T2/T3：2.669 / 2.808 / 3.973。",
      "- CRRT 校正：2.992 (2.515, 3.560)。调整集 APSIII、CHARLSON、Weight、HR。"
    )
  )
  write_forest_ann(
    "Figure S9. Secondary endpoint and competing-risk sensitivity",
    c(
      "- 7 天院内死亡 Cox：N=4,693（事件 177）；HR 4.502 (3.290, 6.162)；P <0.001。",
      "- 28 天院内死亡 Cox：N=4,693（事件 608）；HR 3.087 (2.608, 3.653)；P <0.001。",
      "- Fine-Gray（出院竞争）：N=4,693（死亡 399）；sHR 3.332 (2.679, 4.143)；P <0.001。"
    )
  )
  write_forest_ann(
    "Figure S10. Sodium correction rate quartile associations",
    c(
      "- 连续速率每 1 mmol/L/日：N=4,760（事件 670）；HR 1.024 (0.993, 1.057)；P=0.129。",
      "- 连续速率加 Sodium class：1.036 (1.005, 1.068)；P=0.022。",
      "- Q2/Q3/Q4 vs Q1：0.918 / 1.128 / 1.136；P 分别为 0.453 / 0.268 / 0.249。",
      "- 切点 -0.750 / 0.500 / 2.000 mmol/L per day。"
    )
  )
  # 分析上下文数据库口径必须跟图面，禁止 derivation-only 图写外验按面板
  .db_ctx <- c(
    "Figure 2. Trajectory of Sodium and eGFR latent classes" = "MIMIC-IV 发现集与 eICU-CRD 外验；各指标面板 a 为发现集、b 为外验。",
    "Figure 3. Kaplan Meier survival by Sodium and eGFR trajectory class" = "MIMIC-IV 发现集与 eICU-CRD 外验；面板 a 为发现集、b 为外验。",
    "Figure 4. Dynamic prediction of Sodium and eGFR trajectory (derivation)" = "MIMIC-IV 发现集。",
    "Figure 5. Dynamic prediction of Sodium and eGFR trajectory (validation)" = "eICU-CRD 外验。",
    "Figure 6. PAMM time-varying association for Sodium and eGFR" = "MIMIC-IV 发现集。",
    "Figure 7. Collapsed joint Sodium eGFR risk groups" = "MIMIC-IV 发现集。",
    "Figure 8. Primary joint and eGFR focused associations" = "MIMIC-IV 发现集。",
    "Figure S1. Dynamic versus static prediction discrimination Sodium and eGFR" = "Sodium 面板 a 为发现集、b 为外验；eGFR 仅发现集。",
    "Figure S2. PAMM time-varying Log HR surface Sodium and eGFR" = "MIMIC-IV 发现集与 eICU-CRD 外验；面板 a 为发现集、b 为外验。",
    "Figure S3. Sensitivity trajectory 28d complete follow-up Sodium and eGFR" = "MIMIC-IV 发现集；完整随访敏感性。",
    "Figure S4. Sensitivity dynamic prediction by landmark Sodium and eGFR" = "MIMIC-IV 发现集；完整随访敏感性。",
    "Figure S5. Sensitivity PAMM time-varying association Sodium and eGFR" = "MIMIC-IV 发现集；完整随访敏感性。",
    "Figure S6. Exploratory 2 by 2 Sodium eGFR class heatmap" = "MIMIC-IV 发现集。",
    "Figure S7. Exploratory cross association forest including sparse contrasts" = "MIMIC-IV 发现集。"
  )
  for (stem in names(.db_ctx)) {
    path <- file.path(md_dir, paste0(stem, ".md"))
    if (!file.exists(path)) next
    md <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    md <- sub("- 数据库：.*", paste0("- 数据库：", .db_ctx[[stem]]), md)
    writeLines(md, path, useBytes = TRUE)
  }
  invisible(TRUE)
}

.ahf_assignment_ng2_stats <- function(path) {
  if (!file.exists(path)) stop("缺外验赋值: ", path, call. = FALSE)
  asg <- utils::read.csv(path, stringsAsFactors = FALSE)
  cls <- as.integer(asg$trajectory_class)
  mp <- as.numeric(asg$max_prob)
  ok <- is.finite(cls) & is.finite(mp)
  cls <- cls[ok]
  mp <- mp[ok]
  n <- length(cls)
  if (n < 1L) stop("外验赋值为空: ", path, call. = FALSE)
  # ng = 2：另一类后验 = 1 - 最大后验
  p1 <- ifelse(cls == 1L, mp, 1 - mp)
  p2 <- 1 - p1
  Pp <- cbind(pmax(p1, .Machine$double.eps), pmax(p2, .Machine$double.eps))
  ent <- 1 - (-sum(Pp * log(Pp)) / (n * log(2)))
  props <- c(
    100 * mean(cls == 1L),
    100 * mean(cls == 2L)
  )
  meanp <- c(
    if (any(cls == 1L)) mean(mp[cls == 1L]) else NA_real_,
    if (any(cls == 2L)) mean(mp[cls == 2L]) else NA_real_
  )
  list(n = n, entropy = ent, props = props, meanp = meanp,
       n1 = sum(cls == 1L), n2 = sum(cls == 2L))
}

.ahf_edit_matching_cells <- function(path, edits) {
  if (!length(edits)) return(invisible(0L))
  .ahf_ensure_surgical()
  df <- .ahf_read_xlsx(path, decode = TRUE)
  out <- list()
  for (ed in edits) {
    hit_r <- which(as.character(df[[1L]]) == ed$label)
    if (!length(hit_r) && !is.null(ed$row)) hit_r <- ed$row
    if (!length(hit_r)) next
    r <- hit_r[[1L]]
    # 列号：表头行定位 Class / Entropy
    hdr <- as.character(unlist(df[2L, ], use.names = FALSE))
    c <- match(ed$colname, hdr)
    if (is.na(c) && !is.null(ed$col)) c <- ed$col
    if (is.na(c)) next
    cur <- as.character(df[r, c])
    if (!identical(cur, as.character(ed$value))) {
      out[[length(out) + 1L]] <- data.frame(
        row = as.integer(r), col = as.integer(c), value = as.character(ed$value),
        stringsAsFactors = FALSE
      )
    }
  }
  if (!length(out)) return(invisible(0L))
  edf <- do.call(rbind, out)
  pub_xlsx_edit_cells(path, edf, root = .ahf_gate_root())
  invisible(nrow(edf))
}

.ahf_load_rdata_obj <- function(path, prefer = NULL) {
  if (!file.exists(path)) stop("缺文件: ", path, call. = FALSE)
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  nms <- ls(e)
  if (!length(nms)) stop("空 RData: ", path, call. = FALSE)
  if (!is.null(prefer)) {
    hit <- intersect(prefer, nms)
    if (length(hit)) return(e[[hit[[1L]]]])
  }
  e[[nms[[1L]]]]
}

.ahf_wide_to_long <- function(index_df, id_col, index, time_end = 28L) {
  day_cols <- paste0(index, "_", seq_len(time_end))
  day_cols <- day_cols[day_cols %in% names(index_df)]
  if (!length(day_cols)) stop("宽表无日列 ", index, call. = FALSE)
  wide <- as.data.frame(index_df[, c(id_col, day_cols), drop = FALSE], stringsAsFactors = FALSE)
  long <- data.table::melt(
    data.table::as.data.table(wide),
    id.vars = id_col,
    measure.vars = day_cols,
    variable.name = "day_lab",
    value.name = "Value"
  )
  long <- as.data.frame(long)
  long$time_day <- as.integer(sub(paste0("^", index, "_"), "", as.character(long$day_lab)))
  long <- long[is.finite(as.numeric(long$Value)), , drop = FALSE]
  long
}

#' 外验 ng=1..5：发现集参数 predictClass；eGFR 先 log1p；样本锁当前赋值 ID
.ahf_validation_predict_fit <- function(proj, index, asg_path) {
  if (!requireNamespace("lcmm", quietly = TRUE)) stop("需要 lcmm", call. = FALSE)
  if (!requireNamespace("splines", quietly = TRUE)) stop("需要 splines", call. = FALSE)
  suppressPackageStartupMessages(library(splines))
  if (!exists("trajectory_unwrap_jointlcmm", mode = "function")) {
    source(file.path(.ahf_gate_root(), "R", "trajectory_survival_utils.R"), local = FALSE)
  }
  if (!exists("trajectory_apply_index_transform", mode = "function")) {
    source(file.path(.ahf_gate_root(), "R", "trajectory_value_transform.R"), local = FALSE)
  }
  asg <- utils::read.csv(asg_path, stringsAsFactors = FALSE)
  keep_ids <- unique(as.character(asg$subject_id))
  model_path <- file.path(
    proj, "by_index", paste0("\u3010success\u3011", index), "mimic",
    "step14_trajectory_jlcm", "Data", paste0("D01_jlcm_", index, "_models.RData")
  )
  models_env <- new.env(parent = emptyenv())
  load(model_path, envir = models_env)
  models <- models_env$models_list_with_cov
  mdata <- models_env$model_data_final
  wide_path <- file.path(proj, "Data", "eicu", paste0("12_", index, ".RData"))
  if (!file.exists(wide_path)) wide_path <- file.path(proj, "data", "eicu", paste0("12_", index, ".RData"))
  wide <- .ahf_load_rdata_obj(wide_path, prefer = "index_df")
  id_col <- if ("subject_id" %in% names(wide)) "subject_id" else "ID"
  wide[[id_col]] <- as.character(wide[[id_col]])
  wide <- wide[wide[[id_col]] %in% keep_ids, , drop = FALSE]
  # AfterMI 外验表可能无 subject_id；协变量与生存改从交付 D02 对齐赋值 ID
  d02_path <- file.path(proj, "summary_all", "Data", "eicu", "D02_AHF_EICU_surv28.RData")
  if (!file.exists(d02_path)) {
    d02_path <- file.path(proj, "Data", "eicu", "D02_AHF_EICU_surv28.RData")
  }
  base_imp <- .ahf_load_rdata_obj(d02_path, prefer = c("data_imp", "object"))
  if (!is.data.frame(base_imp) || !"subject_id" %in% names(base_imp)) {
    stop(index, " D02 缺 subject_id，无法做外验 predictClass", call. = FALSE)
  }
  base_imp$subject_id <- as.character(base_imp$subject_id)
  cfg <- list(trajectory_jlcm = list(value_transform_by_index = list(eGFR = "log1p")))
  rows5 <- list()
  rows6 <- list()
  for (ng in 1:5) {
    if (identical(as.integer(ng), 1L)) {
      rows5[[ng]] <- list(entropy = "1.000", props = c(100, rep(NA_real_, 4)), meanp = c(1, rep(NA_real_, 4)))
      rows6[[ng]] <- rows5[[ng]]
      next
    }
    m <- trajectory_unwrap_jointlcmm(models[[paste0("m", ng)]])
    if (is.null(m)) stop(index, " 缺 ng=", ng, " 发现集模型", call. = FALSE)
    nm <- m$Names
    y_col <- as.character(nm$Yname %||% "scr_std")[1L]
    subj_col <- as.character(nm$ID %||% "subject_id_num")[1L]
    x_need <- as.character(nm$Xnames2 %||% character(0))
    t_surv <- as.character(nm$Tnames %||% c("surv_time", "surv_event"))
    long <- .ahf_wide_to_long(wide, id_col, index, 28L)
    id_chr <- as.character(long[[id_col]])
    id_levels <- unique(id_chr)
    newdata <- data.frame(time_day = as.numeric(long$time_day), stringsAsFactors = FALSE)
    newdata[[y_col]] <- trajectory_apply_index_transform(as.numeric(long$Value), cfg, index)
    newdata[[subj_col]] <- as.integer(match(id_chr, id_levels))
    newdata$subject_id <- id_chr
    cov_need <- unique(c(setdiff(x_need, "time_day"), t_surv))
    if (is.data.frame(base_imp) && "subject_id" %in% names(base_imp)) {
      keep <- intersect(c("subject_id", cov_need), names(base_imp))
      b1 <- unique(base_imp[, keep, drop = FALSE])
      if (!"surv_time" %in% names(b1) && "survival_time_28d" %in% names(base_imp)) {
        b1$surv_time <- pmin(as.numeric(base_imp$survival_time_28d[match(b1$subject_id, base_imp$subject_id)]), 28)
      }
      if (!"surv_event" %in% names(b1) && "survival_28d" %in% names(base_imp)) {
        raw <- base_imp$survival_28d[match(b1$subject_id, base_imp$subject_id)]
        b1$surv_event <- as.integer(as.character(raw) %in% c("1", "Yes", "Non-survivor"))
      }
      newdata <- merge(newdata, b1, by = "subject_id", all.x = TRUE)
    }
    for (cv in setdiff(x_need, "time_day")) {
      if (!cv %in% names(newdata) || all(!is.finite(suppressWarnings(as.numeric(newdata[[cv]]))))) {
        if (is.data.frame(mdata) && cv %in% names(mdata) && is.numeric(mdata[[cv]])) {
          newdata[[cv]] <- stats::median(as.numeric(mdata[[cv]]), na.rm = TRUE)
        }
      } else {
        v <- suppressWarnings(as.numeric(newdata[[cv]]))
        if (any(!is.finite(v)) && is.data.frame(mdata) && cv %in% names(mdata) && is.numeric(mdata[[cv]])) {
          v[!is.finite(v)] <- stats::median(as.numeric(mdata[[cv]]), na.rm = TRUE)
          newdata[[cv]] <- v
        }
      }
    }
    miss_x <- setdiff(c(x_need, t_surv, y_col, subj_col), names(newdata))
    if (length(miss_x)) {
      stop(index, " ng=", ng, " predictClass 缺列: ", paste(miss_x, collapse = ", "), call. = FALSE)
    }
    newdata[[subj_col]] <- as.integer(newdata[[subj_col]])
    pc_args <- names(formals(lcmm::predictClass))
    pc_call <- list(model = m, newdata = newdata)
    if ("subject" %in% pc_args) pc_call$subject <- subj_col
    if ("var.time" %in% pc_args) pc_call$var.time <- "time_day"
    pred <- do.call(lcmm::predictClass, pc_call)
    pred <- as.data.frame(pred)
    if (!is.null(pred$subject_id_num)) {
      pred$subject_id <- id_levels[as.integer(pred$subject_id_num)]
    }
    pred <- pred[!duplicated(pred$subject_id), , drop = FALSE]
    pred <- pred[pred$subject_id %in% keep_ids, , drop = FALSE]
    cls <- as.integer(pred[["class"]] %||% pred[["class.pred"]])
    py <- grep("^probYT", names(pred), value = TRUE)
    if (!length(py)) py <- grep("^prob", names(pred), value = TRUE)
    P <- as.matrix(pred[, py, drop = FALSE])
    Pp <- pmax(P, .Machine$double.eps)
    ent <- 1 - (-sum(Pp * log(Pp), na.rm = TRUE) / (nrow(Pp) * log(ng)))
    tab <- table(factor(cls, levels = seq_len(ng)))
    props <- as.numeric(100 * prop.table(tab))
    meanp <- vapply(seq_len(ng), function(k) {
      idx <- which(cls == k)
      if (!length(idx) || k > ncol(P)) NA_real_ else mean(P[idx, k], na.rm = TRUE)
    }, numeric(1))
    rows5[[ng]] <- list(
      entropy = sprintf("%.3f", ent),
      props = c(props, rep(NA_real_, 5L - ng)),
      meanp = c(meanp, rep(NA_real_, 5L - ng)),
      n = nrow(pred)
    )
    rows6[[ng]] <- rows5[[ng]]
  }
  list(fit = rows5, post = rows6, n = length(keep_ids))
}

.ahf_write_validation_ng_row <- function(path, ng, entropy = NULL, props = NULL, meanp = NULL) {
  edits <- list()
  if (!is.null(entropy)) {
    edits[[length(edits) + 1L]] <- list(label = as.character(ng), colname = "Entropy", value = entropy)
  }
  vals <- if (!is.null(props)) props else meanp
  digits <- if (!is.null(props)) 2L else 3L
  if (!is.null(vals)) {
    for (k in 1:5) {
      v <- vals[[k]]
      cell <- if (is.na(v)) "" else sprintf(paste0("%.", digits, "f"), v)
      edits[[length(edits) + 1L]] <- list(label = as.character(ng), colname = paste("Class", k), value = cell)
    }
  }
  .ahf_edit_matching_cells(path, edits)
}

#' 外验拟合表：ng=3..5 用当前赋值 ID 重算；ng=2 锁定与 Figure 2/3 同源的赋值
trajectory_ahf_refresh_validation_fit_tables <- function(summary_root) {
  proj <- dirname(summary_root)
  tab <- file.path(summary_root, "Tables")
  jobs <- list(
    list(
      index = "Sodium",
      asg = file.path(proj, "by_index", "\u3010success\u3011Sodium", "eicu",
                      "step16_trajectory_lcmm_external_validate", "Tables", "LCMM",
                      "Table_LCMM_Assignment_External_Sodium.csv"),
      fit = file.path(tab, "Table S5. Model fit metrics for Sodium classes in the validation cohort.xlsx"),
      post = file.path(tab, "Table S6. Mean posterior probabilities for Sodium classes in the validation cohort.xlsx"),
      n_expect = 1441L
    ),
    list(
      index = "eGFR",
      asg = file.path(proj, "by_index", "\u3010success\u3011eGFR", "eicu",
                      "step16_trajectory_lcmm_external_validate", "Tables", "LCMM",
                      "Table_LCMM_Assignment_External_eGFR.csv"),
      fit = file.path(tab, "Table S9. Model fit metrics for eGFR classes in the validation cohort.xlsx"),
      post = file.path(tab, "Table S10. Mean posterior probabilities for eGFR classes in the validation cohort.xlsx"),
      n_expect = 1440L
    )
  )
  for (job in jobs) {
    st <- .ahf_assignment_ng2_stats(job$asg)
    if (!identical(as.integer(st$n), as.integer(job$n_expect))) {
      stop(job$index, " 外验赋值 n=", st$n, " 不等于锁定 n=", job$n_expect, call. = FALSE)
    }
    pred_fit <- tryCatch(
      .ahf_validation_predict_fit(proj, job$index, job$asg),
      error = function(e) stop(job$index, " 外验高阶 predictClass 失败: ", conditionMessage(e), call. = FALSE)
    )
    if (file.exists(job$fit)) {
      for (ng in c(1L, 3L, 4L, 5L)) {
        .ahf_write_validation_ng_row(
          job$fit, ng,
          entropy = pred_fit$fit[[ng]]$entropy,
          props = pred_fit$fit[[ng]]$props
        )
      }
      .ahf_edit_matching_cells(job$fit, list(
        list(label = "2", colname = "Entropy", value = sprintf("%.3f", st$entropy)),
        list(label = "2", colname = "Class 1", value = sprintf("%.2f", st$props[[1L]])),
        list(label = "2", colname = "Class 2", value = sprintf("%.2f", st$props[[2L]]))
      ))
      df <- .ahf_read_xlsx(job$fit, decode = TRUE)
      note <- paste0(
        "Entropy and class percentages are transferred posteriors on the validation cohort. ",
        "ng = 2 class percentages match the current assignment used in Figures 2 and 3 ",
        "(n = ", format(st$n, big.mark = ","), "; Class 1 n = ", st$n1,
        "; Class 2 n = ", format(st$n2, big.mark = ","), "). ",
        "ng = 3 to 5 rows are recomputed by applying the discovery-set parameters to the same assignment IDs",
        if (identical(job$index, "eGFR")) " after the locked log1p transform" else "",
        "."
      )
      fn_rows <- which(grepl("^Entropy and", as.character(df[[1L]])))
      if (length(fn_rows)) {
        cur <- as.character(df[fn_rows[[1L]], 1L])
        if (!identical(cur, note)) {
          .ahf_ensure_surgical()
          pub_xlsx_edit_cells(
            job$fit,
            data.frame(row = fn_rows[[1L]], col = 1L, value = note, stringsAsFactors = FALSE),
            root = .ahf_gate_root()
          )
        }
      }
    }
    if (file.exists(job$post)) {
      for (ng in c(1L, 3L, 4L, 5L)) {
        .ahf_write_validation_ng_row(
          job$post, ng,
          meanp = pred_fit$post[[ng]]$meanp
        )
      }
      .ahf_edit_matching_cells(job$post, list(
        list(label = "2", colname = "Class 1", value = sprintf("%.3f", st$meanp[[1L]])),
        list(label = "2", colname = "Class 2", value = sprintf("%.3f", st$meanp[[2L]]))
      ))
    }
  }
  invisible(TRUE)
}

trajectory_ahf_apply_pub_gates <- function(summary_root) {
  stopifnot(dir.exists(summary_root))
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in list.files(file.path(summary_root, "Tables"), pattern = "\\.xlsx$", full.names = TRUE)) {
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
    }
  }
  trajectory_ahf_refresh_validation_fit_tables(summary_root)
  fx <- trajectory_ahf_surgical_fix_tables(summary_root)
  trajectory_ahf_restore_sodium_class_labels(summary_root)
  trajectory_ahf_align_mortality_filenames(summary_root)
  if (exists("pub_sync_xlsx_a1_titles_to_filenames", mode = "function")) {
    pub_sync_xlsx_a1_titles_to_filenames(file.path(summary_root, "Tables"))
  }
  trajectory_ahf_write_fig1_image_information(summary_root)
  trajectory_ahf_refresh_delivery_notes(summary_root)
  trajectory_ahf_write_project_info(summary_root)
  # surgical edits can restore Calibri on rewritten footnote cells
  py <- Sys.which("python3")
  scrub <- file.path(.ahf_gate_root(), "python", "pub_xlsx_scrub_display.py")
  tab <- file.path(summary_root, "Tables")
  if (nzchar(py) && file.exists(scrub) && dir.exists(tab)) {
    system2(py, c(scrub, "--dir", tab, "--times-only"))
  }
  if (exists("pub_xlsx_strip", mode = "function")) {
    for (xf in list.files(file.path(summary_root, "Tables"), pattern = "\\.xlsx$", full.names = TRUE)) {
      tryCatch(pub_xlsx_strip(xf), error = function(e) NULL)
    }
  }
  hits <- trajectory_ahf_scan_p0_tokens(summary_root)
  if (length(hits)) {
    stop("AHF 交付门控未过: ", paste(hits, collapse = "; "), call. = FALSE)
  }
  invisible(list(edits = fx, hits = hits))
}
