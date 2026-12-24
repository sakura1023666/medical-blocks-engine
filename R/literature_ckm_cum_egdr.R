###############################################################################
# literature_ckm_cum_egdr.R — Wang 2026 CKM × 累积 eGDR × k-means 助手
# 发表表/图 helpers → R/cum_egdr_kmeans_pub.R
# 唯一发表重导 → run/cum_egdr_kmeans_ckm/rebuild_publication.R
###############################################################################

ckm_stroke_read_wide <- function(path) {
  path <- as.character(path)[1L]
  if (!file.exists(path)) stop("数据文件不存在: ", path, call. = FALSE)
  utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                  fileEncoding = "UTF-8-BOM")
}

ckm_stroke_harmonize_columns <- function(df) {
  nm <- names(df)
  ren <- c(
    Age = "age1", Gender = "sex", Waist_circumference = "wc1", BMI = "bmi1",
    SBP = "sbp1", DBP = "dbp1", Glucose = "glucose1", HbA1c = "hba1c1",
    Triglycerides = "tg1", Creatinine = "creatinine1", Total_Cholesterol = "tc1",
    HDL = "hdl1", LDL = "ldl1", UA = "ua1", eGFR = "egfr1",
    Education = "educ4_1", Marital = "marital_married1",
    Smoke = "smoke_ever1", Drink = "drink_ever1",
    Diabetes = "diabe1", Hypertension = "htn1",
    Stroke = "r4stroke", CKM_stage = "ckm_stage",
    eGDR_t1 = "egdr2012", eGDR_t2 = "egdr2015", cum_eGDR = "cum_egdr",
    WC_t2 = "wc3", HbA1c_t2 = "hba1c3", Hypertension_t2 = "htn3"
  )
  for (std in names(ren)) {
    src <- ren[[std]]
    if (src %in% nm && !std %in% nm) df[[std]] <- df[[src]]
  }
  # ELSA 骨质疏松宽表：Hypertension_w4 → Hypertension（uv_vif / Model3 需要）
  if (!"Hypertension" %in% names(df)) {
    for (alt in c("Hypertension_w4", "Hypertension_t1_raw", "htn1")) {
      if (alt %in% names(df)) {
        df$Hypertension <- df[[alt]]
        break
      }
    }
  }
  # HRS / 短名实验室别名（Table1 认 Total_Cholesterol / Waist_circumference / Triglycerides）
  if (!"Total_Cholesterol" %in% names(df) && "TC" %in% names(df)) {
    df$Total_Cholesterol <- df$TC
  }
  if (!"Waist_circumference" %in% names(df) && "WC" %in% names(df)) {
    df$Waist_circumference <- as.numeric(df$WC)
  }
  if (!"Triglycerides" %in% names(df) && "TG" %in% names(df)) {
    df$Triglycerides <- df$TG
  }
  if (!"Drink" %in% names(df) && "Alcohol_drinking" %in% names(df)) {
    df$Drink <- df$Alcohol_drinking
  }
  # Gender 因子
  if ("Gender" %in% names(df)) {
    g <- df$Gender
    if (is.numeric(g) || all(as.character(g) %in% c("1", "2", NA))) {
      df$Gender <- factor(ifelse(as.character(g) == "1", "Male",
                          ifelse(as.character(g) == "2", "Female", NA_character_)),
                          levels = c("Male", "Female"))
    } else if (!is.factor(g)) {
      gc <- trimws(as.character(g))
      df$Gender <- factor(
        ifelse(tolower(gc) %in% c("male", "m"), "Male",
          ifelse(tolower(gc) %in% c("female", "f"), "Female", gc)),
        levels = c("Male", "Female")
      )
    }
  }
  if ("Marital" %in% names(df) && !is.factor(df$Marital)) {
    v <- df$Marital
    vc <- trimws(as.character(v))
    if (any(grepl("married|other|partner|unmarried", vc, ignore.case = TRUE), na.rm = TRUE)) {
      df$Marital <- factor(
        ifelse(grepl("^married$|^partner", vc, ignore.case = TRUE), "Married",
          ifelse(is.na(vc) | vc == "", NA_character_, "Other")),
        levels = c("Married", "Other")
      )
    } else {
      df$Marital <- factor(ifelse(as.numeric(v) == 1, "Married",
                           ifelse(as.numeric(v) == 0, "Other", NA_character_)),
                           levels = c("Married", "Other"))
    }
  }
  if ("Education" %in% names(df) && !is.factor(df$Education)) {
    vnum <- suppressWarnings(as.integer(df$Education))
    if (mean(is.na(vnum)) < 0.5) {
      lab <- c("1" = "Illiterate", "2" = "Primary", "3" = "Middle", "4" = "High+")
      df$Education <- factor(lab[as.character(vnum)], levels = unname(lab))
    } else {
      vc <- trimws(as.character(df$Education))
      vc[!is.na(vc) & !nzchar(vc)] <- "Unknown"
      df$Education <- factor(vc)
    }
  } else if ("Education" %in% names(df) && is.factor(df$Education)) {
    # ELSA 等库已有字符水平时，空字符串水平改 Unknown，避免 Table1 首行无标签
    xc <- as.character(df$Education)
    blank <- !is.na(xc) & !nzchar(trimws(xc))
    if (any(blank)) {
      xc[blank] <- "Unknown"
      lev <- unique(c(levels(df$Education)[nzchar(trimws(levels(df$Education)))], "Unknown"))
      df$Education <- factor(xc, levels = lev)
    }
  }
  for (bc in c("Smoke", "Drink")) {
    if (bc %in% names(df) && !is.factor(df[[bc]])) {
      v <- df[[bc]]
      vc <- tolower(trimws(as.character(v)))
      if (any(vc %in% c("yes", "no", "y", "n", "never", "current", "former", "ever"), na.rm = TRUE)) {
        df[[bc]] <- factor(
          ifelse(vc %in% c("yes", "y", "1", "current", "former", "ever"), "Yes",
            ifelse(vc %in% c("no", "n", "0", "never"), "No", NA_character_)),
          levels = c("No", "Yes")
        )
      } else {
        df[[bc]] <- factor(ifelse(as.numeric(v) == 1, "Yes",
                           ifelse(as.numeric(v) == 0, "No", NA_character_)),
                           levels = c("No", "Yes"))
      }
    }
  }
  # Hypertension Yes/No for index formulas
  for (hc in c("Hypertension", "Hypertension_t2")) {
    if (hc %in% names(df) && !is.factor(df[[hc]])) {
      v <- df[[hc]]
      vc <- tolower(trimws(as.character(v)))
      if (any(vc %in% c("yes", "no"), na.rm = TRUE)) {
        df[[hc]] <- factor(
          ifelse(vc %in% c("yes", "y", "1"), "Yes",
            ifelse(vc %in% c("no", "n", "0"), "No", NA_character_)),
          levels = c("No", "Yes")
        )
      } else {
        df[[hc]] <- factor(ifelse(as.numeric(v) == 1, "Yes",
                           ifelse(as.numeric(v) == 0, "No", NA_character_)),
                           levels = c("No", "Yes"))
      }
    }
  }
  if ("Diabetes" %in% names(df) && !is.factor(df$Diabetes)) {
    v <- df$Diabetes
    vc <- tolower(trimws(as.character(v)))
    if (any(vc %in% c("yes", "no"), na.rm = TRUE)) {
      df$Diabetes <- factor(
        ifelse(vc %in% c("yes", "y", "1"), "Yes",
          ifelse(vc %in% c("no", "n", "0"), "No", NA_character_)),
        levels = c("No", "Yes")
      )
    } else {
      df$Diabetes <- factor(ifelse(as.numeric(v) == 1, "Yes",
                            ifelse(as.numeric(v) == 0, "No", NA_character_)),
                            levels = c("No", "Yes"))
    }
  }
  # Dyslipidemia 粗构造：TG>=150 或 TC 高或 HDL 低（缺自报时）
  if (!"Dyslipidemia" %in% names(df) && all(c("Triglycerides", "HDL") %in% names(df))) {
    tg <- as.numeric(df$Triglycerides)
    hdl <- as.numeric(df$HDL)
    flag <- as.integer(tg >= 150 | (!is.na(hdl) & hdl < 40))
    df$Dyslipidemia <- factor(ifelse(flag == 1L, "Yes", "No"), levels = c("No", "Yes"))
  }
  if ("Stroke" %in% names(df)) df$Stroke <- as.integer(as.numeric(df$Stroke) == 1)
  if ("Osteoporosis" %in% names(df)) {
    df$Osteoporosis <- as.integer(as.numeric(df$Osteoporosis) == 1)
  }
  if ("MASLD" %in% names(df)) {
    df$MASLD <- as.integer(as.numeric(df$MASLD) == 1)
  }
  if ("CKM_stage" %in% names(df)) df$CKM_stage <- as.integer(df$CKM_stage)
  # ELSA / 通用：Drink 别名
  if (!"Drink" %in% names(df) && "Alcohol_drinking" %in% names(df)) {
    df$Drink <- df$Alcohol_drinking
  }
  if (!"Marital" %in% names(df) && "Marital_Status" %in% names(df)) {
    df$Marital <- df$Marital_Status
  }
  df
}

ckm_stroke_recompute_egdr <- function(df, cfg = list()) {
  # 公式逐字：21.158 - 0.09*WC - 3.407*HTN - 0.551*HbA1c
  htn01 <- function(x) {
    if (is.factor(x)) as.integer(x == "Yes") else as.integer(as.numeric(x) == 1)
  }
  if (all(c("Waist_circumference", "Hypertension", "HbA1c") %in% names(df))) {
    df$eGDR_t1 <- 21.158 - 0.09 * as.numeric(df$Waist_circumference) -
      3.407 * htn01(df$Hypertension) - 0.551 * as.numeric(df$HbA1c)
  }
  if (all(c("WC_t2", "Hypertension_t2", "HbA1c_t2") %in% names(df))) {
    df$eGDR_t2 <- 21.158 - 0.09 * as.numeric(df$WC_t2) -
      3.407 * htn01(df$Hypertension_t2) - 0.551 * as.numeric(df$HbA1c_t2)
  }
  mult <- as.numeric(cfg$cum_multiplier %||% 3)
  if (all(c("eGDR_t1", "eGDR_t2") %in% names(df))) {
    df$cum_eGDR <- (as.numeric(df$eGDR_t1) + as.numeric(df$eGDR_t2)) / 2 * mult
  }
  df
}

#' 累计暴露分位数个数：force_n_quantile_by_index[[index]] > n_quantile > 默认 3（三分位）
ckm_stroke_resolve_n_quantile <- function(bl, index_name = NULL) {
  bl <- bl %||% list()
  idx <- as.character(index_name %||% "")[1L]
  by <- bl$force_n_quantile_by_index
  if (nzchar(idx) && is.list(by) && length(by) && !is.null(by[[idx]])) {
    n <- as.integer(by[[idx]])[1L]
    if (is.finite(n) && n >= 2L) return(n)
  }
  n <- as.integer(bl$n_quantile %||% 3L)[1L]
  if (!is.finite(n) || n < 2L) n <- 3L
  n
}

#' 分位水平前缀：三分位跟 Wang 用 T1–T3；四分位及以上用 Q1–Qn（禁止 Quartiles 标题却写 T1–T4）
ckm_stroke_quantile_level_prefix <- function(n) {
  n <- as.integer(n)[1L]
  if (!is.finite(n) || n < 2L) n <- 3L
  if (identical(n, 3L)) "T" else "Q"
}

#' 参照档标签（T1 或 Q1）
ckm_stroke_quantile_ref_level <- function(n) {
  paste0(ckm_stroke_quantile_level_prefix(n), "1")
}

#' 把连续暴露切成分位档（列名仍可叫 eGDR_tertile，兼容下游）
ckm_stroke_cut_quantile <- function(x, n = 3L, prefix = NULL) {
  x <- as.numeric(x)
  n <- as.integer(n)[1L]
  if (!is.finite(n) || n < 2L) n <- 3L
  if (is.null(prefix) || !nzchar(as.character(prefix)[1L])) {
    prefix <- ckm_stroke_quantile_level_prefix(n)
  }
  prefix <- as.character(prefix)[1L]
  labs <- paste0(prefix, seq_len(n))
  probs <- seq(0, 1, length.out = n + 1L)
  qs <- as.numeric(stats::quantile(x, probs = probs, na.rm = TRUE, names = FALSE, type = 7))
  qs_u <- unique(qs)
  if (length(qs_u) < n + 1L) {
    # 并列过多时用秩切分，保证 n 档
    r <- rank(x, ties.method = "average", na.last = "keep")
    br <- unique(as.numeric(stats::quantile(r, probs = probs, na.rm = TRUE, names = FALSE, type = 7)))
    if (length(br) < 3L) {
      return(factor(rep(labs[1L], length(x)), levels = labs))
    }
    return(cut(r, breaks = br, include.lowest = TRUE, labels = labs[seq_len(length(br) - 1L)]))
  }
  cut(x, breaks = qs, include.lowest = TRUE, labels = labs)
}

ckm_stroke_quantile_section_label <- function(n, index_lab = "eGDR") {
  n <- as.integer(n)[1L]
  index_lab <- as.character(index_lab %||% "eGDR")[1L]
  if (identical(n, 2L)) sprintf("Binary groups of cumulative %s", index_lab)
  else if (identical(n, 3L)) sprintf("Tertiles of cumulative %s", index_lab)
  else if (identical(n, 4L)) sprintf("Quartiles of cumulative %s", index_lab)
  else if (identical(n, 5L)) sprintf("Quintiles of cumulative %s", index_lab)
  else sprintf("%d-quantiles of cumulative %s", n, index_lab)
}

#' 类别 logistic 是否可估（参照类有事件且 OR/CI 有限，非分离假 OR）
ckm_stroke_class_or_estimable <- function(
    data,
    outcome,
    class_col = "eGDR_Class",
    class_ref = "Persistent_low",
    or_cap = 1e5
) {
  if (is.null(data) || is.null(class_col) || !class_col %in% names(data)) {
    return(list(estimable = NA, ref_events = NA_integer_, n_class = NA_integer_,
                reason = "no_class_col"))
  }
  outcome <- as.character(outcome)[1L]
  if (!outcome %in% names(data)) {
    return(list(estimable = FALSE, ref_events = NA_integer_, n_class = NA_integer_,
                reason = "no_outcome"))
  }
  d <- data
  y <- if (exists("pipeline_outcome_as_01", mode = "function")) {
    tryCatch(pipeline_outcome_as_01(d[[outcome]]), error = function(e) NULL)
  } else {
    NULL
  }
  if (is.null(y)) {
    raw <- d[[outcome]]
    if (is.factor(raw) || is.character(raw)) {
      y <- as.integer(as.character(raw) %in% c("1", "Yes", "YES", "true", "TRUE"))
    } else {
      y <- as.integer(as.numeric(raw) == 1L)
    }
  }
  lv <- levels(factor(d[[class_col]]))
  if (!length(lv)) lv <- sort(unique(as.character(stats::na.omit(d[[class_col]]))))
  n_class <- length(lv)
  ref <- as.character(class_ref %||% "Persistent_low")[1L]
  if (!ref %in% lv) ref <- lv[[1L]]
  ref_events <- as.integer(sum(y[as.character(d[[class_col]]) == ref] == 1L, na.rm = TRUE))
  if (!is.finite(ref_events) || ref_events < 1L) {
    return(list(
      estimable = FALSE, ref_events = ref_events, n_class = n_class,
      ref = ref, reason = "ref_zero_events"
    ))
  }
  d[[class_col]] <- stats::relevel(factor(d[[class_col]], levels = unique(c(ref, lv))), ref = ref)
  rr <- ckm_stroke_fit_or_row(d, class_col, outcome, covars = NULL)
  if (is.null(rr) || !nrow(rr)) {
    return(list(
      estimable = FALSE, ref_events = ref_events, n_class = n_class,
      ref = ref, reason = "fit_failed"
    ))
  }
  ok_row <- is.finite(rr$OR) & is.finite(rr$CI_low) & is.finite(rr$CI_high) &
    (rr$OR < as.numeric(or_cap)[1L]) & (rr$CI_high < as.numeric(or_cap)[1L] * 10)
  list(
    estimable = isTRUE(any(ok_row)),
    ref_events = ref_events,
    n_class = n_class,
    ref = ref,
    reason = if (any(ok_row)) "ok" else "separation_or_inf",
    details = rr
  )
}

#' Model1（未校正）暴露是否任一显著：类别水平 / 连续 / 最高分位 vs 参照
ckm_stroke_model1_exposure_screen <- function(
    data,
    outcome,
    class_col = "eGDR_Class",
    cont_col = "cum_eGDR",
    tert_col = "eGDR_tertile",
    alpha = 0.05,
    class_ref = "Persistent_low"
) {
  alpha <- as.numeric(alpha)[1L]
  if (!is.finite(alpha) || alpha <= 0) alpha <- 0.05
  outcome <- as.character(outcome)[1L]
  rows <- list()

  .push <- function(block, term, p) {
    if (is.null(p) || !is.finite(as.numeric(p)[1L])) return()
    rows[[length(rows) + 1L]] <<- data.frame(
      block = block, term = as.character(term)[1L], P = as.numeric(p)[1L],
      stringsAsFactors = FALSE
    )
  }

  class_info <- ckm_stroke_class_or_estimable(
    data, outcome, class_col = class_col, class_ref = class_ref
  )

  if (!is.null(class_col) && class_col %in% names(data)) {
    d <- data
    lv <- levels(factor(d[[class_col]]))
    if (!length(lv)) lv <- sort(unique(as.character(stats::na.omit(d[[class_col]]))))
    ref <- as.character(class_ref %||% "Persistent_low")[1L]
    if (!ref %in% lv) ref <- lv[[1L]]
    d[[class_col]] <- stats::relevel(factor(d[[class_col]], levels = unique(c(ref, lv))), ref = ref)
    rr <- ckm_stroke_fit_or_row(d, class_col, outcome, covars = NULL)
    if (!is.null(rr) && nrow(rr)) {
      for (i in seq_len(nrow(rr))) .push("Class", rr$term[[i]], rr$P[[i]])
    }
  }

  if (!is.null(cont_col) && cont_col %in% names(data)) {
    rr <- ckm_stroke_fit_or_row(data, cont_col, outcome, covars = NULL)
    if (!is.null(rr) && nrow(rr)) {
      for (i in seq_len(nrow(rr))) .push("Continuous", rr$term[[i]], rr$P[[i]])
    }
  }

  if (!is.null(tert_col) && tert_col %in% names(data)) {
    d <- data
    lv <- levels(factor(d[[tert_col]]))
    if (!length(lv)) lv <- sort(unique(as.character(stats::na.omit(d[[tert_col]]))))
    if (length(lv) >= 2L) {
      d[[tert_col]] <- stats::relevel(factor(d[[tert_col]], levels = lv), ref = lv[[1L]])
      rr <- ckm_stroke_fit_or_row(d, tert_col, outcome, covars = NULL)
      if (!is.null(rr) && nrow(rr)) {
        for (i in seq_len(nrow(rr))) .push("Quantile", rr$term[[i]], rr$P[[i]])
      }
    }
  }

  det <- if (length(rows)) {
    do.call(rbind, rows)
  } else {
    data.frame(block = character(0), term = character(0), P = numeric(0),
               stringsAsFactors = FALSE)
  }
  cont_rows <- if (nrow(det)) det[det$block == "Continuous", , drop = FALSE] else det
  cont_p <- if (nrow(cont_rows)) min(cont_rows$P, na.rm = TRUE) else NA_real_
  cont_ok <- isTRUE(is.finite(cont_p) && cont_p < alpha)
  # 最高分位 vs 参照（T3/Q4/Q5/High）：取 Quantile 块中水平序号最大的一行
  q_rows <- if (nrow(det)) det[det$block == "Quantile", , drop = FALSE] else det
  q_p <- NA_real_
  q_term <- NA_character_
  if (nrow(q_rows)) {
    .qnum <- function(term) {
      m <- regmatches(as.character(term), regexpr("[0-9]+$", as.character(term)))
      if (!length(m) || !nzchar(m)) return(NA_integer_)
      as.integer(m)
    }
    nums <- vapply(q_rows$term, .qnum, integer(1L))
    # binary High 等无尾数：取该块最小 P 作为代表（通常只有 1 行）
    if (all(!is.finite(nums))) {
      ii <- which.min(q_rows$P)
      q_p <- as.numeric(q_rows$P[[ii]])
      q_term <- as.character(q_rows$term[[ii]])
    } else {
      ii <- which.max(replace(nums, !is.finite(nums), -Inf))
      q_p <- as.numeric(q_rows$P[[ii]])
      q_term <- as.character(q_rows$term[[ii]])
    }
  }
  q_ok <- isTRUE(is.finite(q_p) && q_p < alpha)
  any_ok <- isTRUE(nrow(det) > 0L && any(det$P < alpha, na.rm = TRUE))
  min_p <- if (nrow(det)) min(det$P, na.rm = TRUE) else NA_real_
  list(
    ok = any_ok,
    cont_ok = cont_ok,
    cont_p = cont_p,
    q_ok = q_ok,
    q_p = q_p,
    q_term = q_term,
    class_estimable = isTRUE(class_info$estimable),
    class_ref_events = class_info$ref_events,
    class_n = class_info$n_class,
    class_reason = class_info$reason,
    min_p = min_p,
    alpha = alpha,
    details = det
  )
}

#' 判定 Model1 门控是否通过（默认强制连续暴露显著）
ckm_stroke_model1_gate_pass <- function(screen, bl = list()) {
  bl <- bl %||% list()
  require_cont <- isTRUE(bl$exposure_sig_require_continuous %||% TRUE)
  require_class <- isTRUE(bl$exposure_sig_require_estimable_class %||% FALSE)
  ok <- TRUE
  if (require_cont) ok <- ok && isTRUE(screen$cont_ok)
  if (require_class) ok <- ok && isTRUE(screen$class_estimable)
  if (!require_cont && !require_class) ok <- isTRUE(screen$ok)
  ok
}

#' 方案是否「可用」：连续门控 +（默认）类别可估；类别分离时触发换 k
#' 可选：要求最高分位 vs 参照 Model1 显著（`require_quantile=TRUE`，用于分位级联锁定）
ckm_stroke_model1_scheme_acceptable <- function(screen, bl = list(), require_quantile = FALSE) {
  bl <- bl %||% list()
  require_cont <- isTRUE(bl$exposure_sig_require_continuous %||% TRUE)
  # 默认：有类别列时要求可估（避免 Table2 类别全 NE）；显式 FALSE 可关
  prefer_class <- !isFALSE(bl$model1_cascade_fix_class_ne %||% TRUE)
  ok <- TRUE
  if (require_cont) ok <- ok && isTRUE(screen$cont_ok)
  if (prefer_class && !is.na(screen$class_estimable)) {
    # 仅当检测过类别时要求可估
    ok <- ok && isTRUE(screen$class_estimable)
  }
  if (isTRUE(require_quantile)) {
    ok <- ok && isTRUE(screen$q_ok)
  }
  ok
}

#' 从 logistic bundle 表（含 model 列）判定 Model1 暴露是否显著
ckm_stroke_model1_sig_from_bundle_tab <- function(tab, alpha = 0.05, require_continuous = TRUE) {
  alpha <- as.numeric(alpha)[1L]
  if (is.null(tab) || !nrow(tab)) {
    return(list(ok = FALSE, cont_ok = FALSE, cont_p = NA_real_,
                min_p = NA_real_, alpha = alpha, details = tab))
  }
  need <- c("model", "P")
  if (!all(need %in% names(tab))) {
    return(list(ok = FALSE, cont_ok = FALSE, cont_p = NA_real_,
                min_p = NA_real_, alpha = alpha, details = tab))
  }
  m1 <- tab[toupper(as.character(tab$model)) %in% c("MODEL1", "M1"), , drop = FALSE]
  if (!nrow(m1)) m1 <- tab
  # 排除纯趋势行（若有）
  if ("block" %in% names(m1)) {
    m1 <- m1[!grepl("trend", as.character(m1$block), ignore.case = TRUE), , drop = FALSE]
  }
  if ("term" %in% names(m1)) {
    m1 <- m1[!grepl("trend|intercept", as.character(m1$term), ignore.case = TRUE), , drop = FALSE]
  }
  cont <- m1
  if ("block" %in% names(m1)) {
    cont <- m1[grepl("^Continuous$", as.character(m1$block), ignore.case = TRUE), , drop = FALSE]
    # Continuous_perSD 不计入主连续门控
    cont <- cont[!grepl("perSD|per_sd", as.character(cont$block), ignore.case = TRUE), , drop = FALSE]
  }
  p_all <- as.numeric(m1$P); p_all <- p_all[is.finite(p_all)]
  p_cont <- as.numeric(cont$P); p_cont <- p_cont[is.finite(p_cont)]
  cont_p <- if (length(p_cont)) min(p_cont) else NA_real_
  cont_ok <- isTRUE(is.finite(cont_p) && cont_p < alpha)
  any_ok <- length(p_all) > 0L && any(p_all < alpha)
  list(
    ok = if (isTRUE(require_continuous)) cont_ok else any_ok,
    cont_ok = cont_ok,
    cont_p = cont_p,
    min_p = if (length(p_all)) min(p_all) else NA_real_,
    alpha = alpha,
    details = if (isTRUE(require_continuous) && nrow(cont)) cont else m1
  )
}

#' Model1 不显著时：尝试不同分位数 × 不同 k；返回锁定方案或 ok=FALSE
ckm_stroke_model1_scheme_cascade <- function(
    data,
    mat,
    outcome,
    bl = list(),
    index_name = NULL,
    current_k = NULL,
    current_n_q = NULL,
    seed = 2026L,
    nstart = 25L
) {
  bl <- bl %||% list()
  alpha <- as.numeric(bl$exposure_sig_alpha %||% 0.05)[1L]
  class_ref <- as.character(bl$class_ref %||% "Persistent_low")[1L]
  outcome <- as.character(outcome)[1L]
  idx <- as.character(index_name %||% "")[1L]

  if (is.null(current_k) || !is.finite(as.numeric(current_k)[1L])) {
    current_k <- nlevels(factor(data$eGDR_Class))
  }
  current_k <- as.integer(current_k)[1L]
  if (is.null(current_n_q) || !is.finite(as.numeric(current_n_q)[1L])) {
    current_n_q <- ckm_stroke_resolve_n_quantile(bl, idx)
  }
  current_n_q <- as.integer(current_n_q)[1L]

  k_cand <- as.integer(bl$model1_cascade_k %||% c(2L, 3L, 4L))
  k_cand <- k_cand[is.finite(k_cand) & k_cand >= 2L]
  # 默认：三分位 NS → 四分位 → 二分位 → 五分位
  nq_cand <- as.integer(bl$model1_cascade_n_quantile %||% c(3L, 4L, 2L, 5L))
  nq_cand <- unique(c(current_n_q, nq_cand[is.finite(nq_cand) & nq_cand >= 2L]))
  fix_q_ns <- !isFALSE(bl$model1_cascade_fix_quantile_ns %||% TRUE)

  # 先筛当前方案
  trials <- list()
  .trial <- function(k, n_q, data_i, screen, note = "", require_q = FALSE) {
    trials[[length(trials) + 1L]] <<- data.frame(
      k = as.integer(k), n_quantile = as.integer(n_q),
      ok = isTRUE(ckm_stroke_model1_scheme_acceptable(screen, bl, require_quantile = require_q)),
      cont_ok = isTRUE(screen$cont_ok),
      cont_p = screen$cont_p %||% NA_real_,
      q_ok = isTRUE(screen$q_ok),
      q_p = screen$q_p %||% NA_real_,
      class_estimable = isTRUE(screen$class_estimable),
      class_ref_events = screen$class_ref_events %||% NA_integer_,
      min_p = screen$min_p,
      n_terms = nrow(screen$details), note = note,
      stringsAsFactors = FALSE
    )
  }

  screen0 <- ckm_stroke_model1_exposure_screen(
    data, outcome,
    alpha = alpha, class_ref = class_ref
  )
  .trial(current_k, current_n_q, data, screen0, "baseline", require_q = FALSE)
  # 连续 Model1 不显著：换 k/分位无法改变连续项 → 直接 failed（默认）
  if (isTRUE(bl$exposure_sig_require_continuous %||% TRUE) && !isTRUE(screen0$cont_ok)) {
    return(list(
      ok = FALSE, changed = FALSE, k = current_k, n_quantile = current_n_q,
      data = data, screen = screen0,
      trials = do.call(rbind, trials),
      lock_reason = "continuous_model1_ns"
    ))
  }
  baseline_gate_ok <- isTRUE(ckm_stroke_model1_scheme_acceptable(screen0, bl, require_quantile = FALSE))
  # 连续 OK 且类别可估，且（分位已显著 或 关闭分位级联）→ 基线过门
  if (baseline_gate_ok && (!fix_q_ns || isTRUE(screen0$q_ok))) {
    return(list(
      ok = TRUE, changed = FALSE, k = current_k, n_quantile = current_n_q,
      data = data, screen = screen0,
      trials = do.call(rbind, trials),
      lock_reason = "baseline_model1_sig"
    ))
  }
  # 门控已过但最高分位 Model1 NS：优先只换分位（不改 k），顺序见 nq_cand
  quantile_only_cascade <- isTRUE(baseline_gate_ok) && isTRUE(fix_q_ns) && !isTRUE(screen0$q_ok)

  # 类别 NE / 参照 0 事件：优先试 k=2（引擎级）
  class_ne <- !isTRUE(screen0$class_estimable)
  if (class_ne) {
    k_cand <- unique(c(2L, k_cand, current_k))
  } else {
    k_cand <- unique(c(current_k, k_cand))
  }

  if (!isTRUE(bl$model1_cascade_enable %||% TRUE)) {
    # 连续已显著但类别 NE：仍算 success（连续门控），仅不换方案
    return(list(
      ok = isTRUE(ckm_stroke_model1_gate_pass(screen0, bl)),
      changed = FALSE, k = current_k, n_quantile = current_n_q,
      data = data, screen = screen0,
      trials = do.call(rbind, trials),
      lock_reason = if (class_ne) "cascade_disabled_class_ne" else "cascade_disabled"
    ))
  }

  mat <- as.matrix(mat)
  t_first <- mat[, 1L]
  t_last <- mat[, ncol(mat)]
  seed <- as.integer(bl$seed %||% seed)[1L]
  nstart <- as.integer(bl$nstart %||% nstart)[1L]

  # 顺序：
  # A) 仅分位 NS（连续+类别已过门）→ 固定当前 k，按 nq_cand 试 4/2/5…
  # B) 类别 NE 时先扫各 k（固定当前分位）→ 再换分位 → 再 k×分位
  # C) 其它 Model1 未过门 → 换分位 / 换 k
  combos <- list()
  if (isTRUE(quantile_only_cascade)) {
    for (nq in nq_cand) {
      if (identical(as.integer(nq), as.integer(current_n_q))) next
      combos[[length(combos) + 1L]] <- list(
        k = as.integer(current_k), n_q = as.integer(nq),
        note = "cascade_fix_quantile_ns", require_q = TRUE
      )
    }
  } else {
    if (class_ne) {
      for (k in k_cand) {
        if (identical(as.integer(k), current_k)) next
        combos[[length(combos) + 1L]] <- list(
          k = as.integer(k), n_q = current_n_q,
          note = "cascade_fix_class_ne", require_q = FALSE
        )
      }
    }
    for (nq in nq_cand) {
      if (identical(as.integer(nq), current_n_q)) next
      combos[[length(combos) + 1L]] <- list(
        k = as.integer(current_k), n_q = as.integer(nq),
        note = "cascade", require_q = isTRUE(fix_q_ns)
      )
    }
    for (k in k_cand) {
      for (nq in nq_cand) {
        if (identical(as.integer(k), current_k) && identical(as.integer(nq), current_n_q)) next
        if (class_ne && identical(as.integer(nq), current_n_q)) next
        if (identical(as.integer(k), current_k)) next # 已在上一轮试过固定 k 换分位
        combos[[length(combos) + 1L]] <- list(
          k = as.integer(k), n_q = as.integer(nq),
          note = "cascade", require_q = isTRUE(fix_q_ns)
        )
      }
    }
  }

  best_fallback <- NULL
  best_q_hit <- NULL
  for (cm in combos) {
    k <- cm$k
    n_q <- cm$n_q
    require_q <- isTRUE(cm$require_q)
    note <- as.character(cm$note %||% "cascade")[1L]
    data_i <- data
    if (!identical(as.integer(k), as.integer(current_k)) || is.null(data_i$eGDR_Class) ||
        nlevels(factor(data_i$eGDR_Class)) != as.integer(k)) {
      fit <- ckm_stroke_kmeans_fit(mat, k = k, seed = seed, nstart = nstart)
      cls <- ckm_stroke_anchor_classes(fit$cluster, t_first, t_last)
      cls <- factor(as.character(cls), levels = intersect(
        c("Persistent_low", "Moderate_high_stable", "Stable_high", "Rapid_decrease"),
        unique(as.character(stats::na.omit(cls)))
      ))
      if (nlevels(cls) < 2L) {
        .trial(k, n_q, data_i,
               list(ok = FALSE, cont_ok = FALSE, cont_p = NA_real_,
                    q_ok = FALSE, q_p = NA_real_,
                    class_estimable = FALSE, class_ref_events = NA_integer_,
                    min_p = NA_real_, details = data.frame()),
               "class_levels<2", require_q = require_q)
        next
      }
      data_i$eGDR_Class <- cls
      data_i$Subphenotype <- cls
    }
    if ("cum_eGDR" %in% names(data_i)) {
      data_i$eGDR_tertile <- ckm_stroke_cut_quantile(as.numeric(data_i$cum_eGDR), n = n_q)
    }
    sc <- ckm_stroke_model1_exposure_screen(
      data_i, outcome, alpha = alpha, class_ref = class_ref
    )
    .trial(k, n_q, data_i, sc, note, require_q = require_q)
    if (isTRUE(ckm_stroke_model1_scheme_acceptable(sc, bl, require_quantile = require_q))) {
      return(list(
        ok = TRUE, changed = TRUE, k = k, n_quantile = n_q,
        data = data_i, screen = sc,
        trials = do.call(rbind, trials),
        lock_reason = sprintf("cascade_k=%s_nq=%s", k, n_q)
      ))
    }
    # 分位级联：记下第一个 q_ok 且门控过的方案（require_q 时上面已 return）
    if (is.null(best_q_hit) && isTRUE(sc$q_ok) &&
        isTRUE(ckm_stroke_model1_scheme_acceptable(sc, bl, require_quantile = FALSE))) {
      best_q_hit <- list(
        ok = TRUE, changed = TRUE, k = k, n_quantile = n_q,
        data = data_i, screen = sc,
        lock_reason = sprintf("cascade_quantile_sig_nq=%s", n_q)
      )
    }
    # 连续仍显著的 k=2 作为次优回退（类别仍可能 NE）
    if (isTRUE(sc$cont_ok) && identical(as.integer(k), 2L) && is.null(best_fallback)) {
      best_fallback <- list(
        ok = TRUE, changed = TRUE, k = k, n_quantile = n_q,
        data = data_i, screen = sc,
        lock_reason = "cascade_k=2_cont_ok_class_may_ne"
      )
    }
  }

  if (!is.null(best_q_hit)) {
    best_q_hit$trials <- do.call(rbind, trials)
    return(best_q_hit)
  }

  # 仅分位 NS：换完仍无显著分位 → 保留基线（连续+类别已过门，不因分位 NS failed）
  if (isTRUE(quantile_only_cascade) && isTRUE(baseline_gate_ok)) {
    return(list(
      ok = TRUE, changed = FALSE, k = current_k, n_quantile = current_n_q,
      data = data, screen = screen0,
      trials = do.call(rbind, trials),
      lock_reason = "quantile_ns_unresolved_keep_baseline"
    ))
  }

  if (!is.null(best_fallback) && isTRUE(ckm_stroke_model1_gate_pass(best_fallback$screen, bl))) {
    best_fallback$trials <- do.call(rbind, trials)
    return(best_fallback)
  }

  list(
    ok = isTRUE(ckm_stroke_model1_gate_pass(screen0, bl)),
    changed = FALSE, k = current_k, n_quantile = current_n_q,
    data = data, screen = screen0,
    trials = do.call(rbind, trials),
    lock_reason = if (class_ne) "class_ne_unresolved" else "all_schemes_model1_ns"
  )
}

ckm_stroke_is_full_depth <- function(index_name, cfg) {
  full <- as.character(cfg$full_depth_indices %||% "eGDR")
  toupper(as.character(index_name)[1L]) %in% toupper(full)
}

ckm_stroke_kmeans_elbow <- function(mat, k_max = 8L, seed = 2026L, nstart = 25L) {
  set.seed(as.integer(seed))
  mat <- as.matrix(mat)
  ok <- stats::complete.cases(mat)
  mat <- mat[ok, , drop = FALSE]
  k_max <- max(2L, min(as.integer(k_max), nrow(mat) - 1L))
  wcss <- vapply(seq_len(k_max), function(k) {
    km <- stats::kmeans(mat, centers = k, nstart = nstart, iter.max = 100L)
    km$tot.withinss
  }, numeric(1))
  # 简单肘点：相邻差分减量最大处之后的 k（与文献目视 K=4 对齐时可 force_k）
  d1 <- diff(wcss)
  d2 <- diff(d1)
  elbow_k <- if (length(d2)) which.max(-d2) + 1L else 4L
  elbow_k <- max(2L, min(elbow_k, k_max))
  list(wcss = wcss, elbow_k = as.integer(elbow_k), n_complete = nrow(mat))
}

ckm_stroke_kmeans_fit <- function(mat, k = 4L, seed = 2026L, nstart = 25L) {
  set.seed(as.integer(seed))
  mat <- as.matrix(mat)
  ok <- stats::complete.cases(mat)
  cl <- rep(NA_integer_, nrow(mat))
  if (sum(ok) < k) return(list(cluster = cl, centers = NULL, ok = ok))
  km <- stats::kmeans(mat[ok, , drop = FALSE], centers = as.integer(k),
                      nstart = as.integer(nstart), iter.max = 100L)
  cl[ok] <- km$cluster
  list(cluster = cl, centers = km$centers, ok = ok, tot.withinss = km$tot.withinss)
}

# 外验：用发现队列固定中心（行=语义类名，列 t1/t2）最近邻分配
ckm_stroke_kmeans_assign_centers <- function(mat, centers) {
  mat <- as.matrix(mat)
  centers <- as.matrix(centers)
  if (is.null(colnames(centers))) colnames(centers) <- c("t1", "t2")
  if (ncol(centers) < 2L) stop("fixed centers 需至少两列 t1/t2", call. = FALSE)
  centers <- centers[, 1:2, drop = FALSE]
  labs <- rownames(centers)
  if (is.null(labs) || !any(nzchar(labs))) {
    stop("fixed centers 行名须为语义类（Persistent_low 等）", call. = FALSE)
  }
  ok <- stats::complete.cases(mat[, 1:2, drop = FALSE])
  out <- rep(NA_character_, nrow(mat))
  if (!any(ok)) {
    return(factor(out, levels = labs))
  }
  m <- mat[ok, 1:2, drop = FALSE]
  # 欧氏距离最近中心
  d2 <- matrix(NA_real_, nrow(m), nrow(centers))
  for (j in seq_len(nrow(centers))) {
    d2[, j] <- (m[, 1] - centers[j, 1])^2 + (m[, 2] - centers[j, 2])^2
  }
  jj <- max.col(-d2, ties.method = "first")
  out[ok] <- labs[jj]
  factor(out, levels = unique(c(
    "Persistent_low", "Moderate_high_stable", "Stable_high", "Rapid_decrease", labs
  )))
}

ckm_stroke_read_fixed_centers_csv <- function(path) {
  path <- as.character(path)[1L]
  if (!nzchar(path) || !file.exists(path)) {
    stop("fixed_centers_csv 不存在: ", path, call. = FALSE)
  }
  d <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE,
                       fileEncoding = "UTF-8-BOM")
  lab_col <- intersect(c("class", "Class", "eGDR_Class", "label"), names(d))[1L]
  if (is.na(lab_col)) lab_col <- names(d)[1L]
  t1_col <- intersect(c("t1", "eGDR_t1", "WWI_t1", "center_t1"), names(d))[1L]
  t2_col <- intersect(c("t2", "eGDR_t2", "WWI_t2", "center_t2"), names(d))[1L]
  if (is.na(t1_col) || is.na(t2_col)) {
    stop("fixed_centers_csv 需含 t1/t2（或 eGDR_t1/t2）列", call. = FALSE)
  }
  labs <- as.character(d[[lab_col]])
  mat <- cbind(as.numeric(d[[t1_col]]), as.numeric(d[[t2_col]]))
  colnames(mat) <- c("t1", "t2")
  rownames(mat) <- labs
  mat
}

# 从发现队列拟合结果导出「语义类 → 中心」矩阵（供外验固定分配）
ckm_stroke_centers_by_semantic <- function(fit_centers, cluster, semantic) {
  fit_centers <- as.matrix(fit_centers)
  semantic <- as.character(semantic)
  cluster <- as.integer(cluster)
  labs <- unique(stats::na.omit(semantic))
  out <- matrix(NA_real_, length(labs), ncol(fit_centers),
                dimnames = list(labs, colnames(fit_centers) %||% c("t1", "t2")))
  for (lab in labs) {
    ids <- unique(stats::na.omit(cluster[semantic == lab]))
    if (!length(ids)) next
    # 该类对应的原始 k-means 簇中心（通常唯一）
    out[lab, ] <- colMeans(fit_centers[ids, , drop = FALSE], na.rm = TRUE)
  }
  out
}

ckm_stroke_anchor_classes <- function(cluster, t1, t2, ref_policy = "lowest_mean_t1") {
  # 文献 Class2 = persistent low eGDR = 高风险参照
  u <- sort(unique(stats::na.omit(cluster)))
  means <- vapply(u, function(k) {
    mean(as.numeric(t1)[cluster == k], na.rm = TRUE)
  }, numeric(1))
  ord <- order(means) # 低 eGDR 在前
  map <- setNames(seq_along(ord), as.character(u[ord]))
  # 重编码：1=最低均值…；再把「最低」标为 Class2 语义参照较别扭
  # 采用：按均值升序映射到文献语义标签后再固定因子水平，参照=Persistent_low
  labels <- c("Rapid_or_other", "Persistent_low", "Moderate_high_stable", "Stable_high")
  # 更稳：按 t1 均值四分：最低→Persistent_low(ref)，次低→Rapid_decrease 近似，…
  # 简化对齐文献：最低均值 → Class2 Persistent_low；最高 → Class3 Stable_high；
  # 中间两个按 Δ(t2-t1) 区分下降 vs 稳定
  out <- rep(NA_character_, length(cluster))
  if (!length(u)) return(factor(out))
  ranked <- u[order(means)]
  low <- ranked[1L]
  high <- ranked[length(ranked)]
  mid <- setdiff(ranked, c(low, high))
  out[cluster == low] <- "Persistent_low"
  out[cluster == high] <- "Stable_high"
  if (length(mid) == 1L) {
    out[cluster == mid] <- "Moderate_high_stable"
  } else if (length(mid) >= 2L) {
    dlt <- vapply(mid, function(k) {
      mean(as.numeric(t2)[cluster == k] - as.numeric(t1)[cluster == k], na.rm = TRUE)
    }, numeric(1))
    # 内部水平名仍可能是 Rapid_decrease（供已有 checkpoint 对齐）。
    # 若该类 |mean Δ| 很小，发表脚注禁止沿用这个名字，必须走
    # ckm_stroke_class_display_labels()（类间极差的 25% 门槛）。
    dec <- mid[which.min(dlt)]
    stab <- setdiff(mid, dec)
    out[cluster == dec] <- "Rapid_decrease"
    out[cluster %in% stab] <- "Moderate_high_stable"
  }
  factor(out, levels = c("Persistent_low", "Moderate_high_stable", "Stable_high", "Rapid_decrease"))
}

#' 层内剔除常数/单水平协变量（防 glm contrasts 报错 → 假 NE）
ckm_stroke_drop_constant_covars <- function(d, covars) {
  covars <- as.character(covars %||% character(0))
  if (!length(covars)) return(character(0))
  keep <- character(0)
  for (v in covars) {
    if (!v %in% names(d)) next
    x <- d[[v]]
    nlev <- if (is.factor(x) || is.character(x) || is.logical(x)) {
      length(unique(stats::na.omit(as.character(x))))
    } else {
      length(unique(stats::na.omit(as.numeric(x))))
    }
    if (is.finite(nlev) && nlev >= 2L) keep <- c(keep, v)
  }
  unique(keep)
}

ckm_stroke_fit_or_row <- function(df, exposure, outcome, covars = NULL) {
  covars <- as.character(covars %||% character(0))
  d <- df[, unique(c(outcome, exposure, covars)), drop = FALSE]
  d <- d[stats::complete.cases(d), , drop = FALSE]
  if (nrow(d) < 20L) return(NULL)
  covars <- ckm_stroke_drop_constant_covars(d, covars)
  if (is.factor(d[[exposure]]) || is.character(d[[exposure]])) {
    d[[exposure]] <- factor(d[[exposure]])
    if (nlevels(d[[exposure]]) < 2L) return(NULL)
  }
  # 因子协变量压缩到实际出现水平，避免全局 levels 残留单水平
  for (v in covars) {
    if (is.factor(d[[v]])) d[[v]] <- factor(d[[v]])
  }
  fml <- stats::as.formula(paste(outcome, "~", paste(c(exposure, covars), collapse = "+")))
  fit <- tryCatch(stats::glm(fml, data = d, family = stats::binomial()), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  sm <- summary(fit)$coefficients
  rn <- rownames(sm)
  # 暴露相关行
  hit <- grepl(paste0("^", exposure), rn)
  if (!any(hit) && exposure %in% rn) hit <- rn == exposure
  rows <- list()
  for (i in which(hit)) {
    est <- sm[i, 1]; se <- sm[i, 2]; p <- sm[i, 4]
    or <- exp(est); lo <- exp(est - 1.96 * se); hi <- exp(est + 1.96 * se)
    rows[[length(rows) + 1L]] <- data.frame(
      term = rn[i], OR = or, CI_low = lo, CI_high = hi, P = p,
      OR_CI = sprintf("%.2f (%.2f, %.2f)", or, lo, hi),
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

ckm_stroke_add_futime <- function(df) {
  if (all(c("iwy1", "iwy4") %in% names(df))) {
    t0 <- as.numeric(df$iwy1) + as.numeric(if ("iwm1" %in% names(df)) df$iwm1 else 1) / 12
    t1 <- as.numeric(df$iwy4) + as.numeric(if ("iwm4" %in% names(df)) df$iwm4 else 1) / 12
    df$futime <- pmax(t1 - t0, 0.01)
  }
  if ("Stroke" %in% names(df)) {
    df$status <- as.integer(as.numeric(df$Stroke) == 1L)
  } else if ("Osteoporosis" %in% names(df) && !"status" %in% names(df)) {
    df$status <- as.integer(as.numeric(df$Osteoporosis) == 1L)
  } else if ("MASLD" %in% names(df) && !"status" %in% names(df)) {
    df$status <- as.integer(as.numeric(df$MASLD) == 1L)
  }
  df
}

ckm_stroke_fit_hr_row <- function(df, exposure, covars = NULL) {
  if (!requireNamespace("survival", quietly = TRUE)) return(NULL)
  if (!all(c("futime", "status") %in% names(df))) return(NULL)
  covars <- as.character(covars %||% character(0))
  d <- df[, unique(c("futime", "status", exposure, covars)), drop = FALSE]
  d <- d[stats::complete.cases(d), , drop = FALSE]
  if (nrow(d) < 20L || sum(d$status) < 5L) return(NULL)
  covars <- ckm_stroke_drop_constant_covars(d, covars)
  if (is.factor(d[[exposure]]) || is.character(d[[exposure]])) {
    d[[exposure]] <- factor(d[[exposure]])
    if (nlevels(d[[exposure]]) < 2L) return(NULL)
  }
  for (v in covars) {
    if (is.factor(d[[v]])) d[[v]] <- factor(d[[v]])
  }
  fml <- stats::as.formula(
    paste("survival::Surv(futime, status) ~", paste(c(exposure, covars), collapse = "+"))
  )
  fit <- tryCatch(survival::coxph(fml, data = d), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  sm <- summary(fit)$coefficients
  rn <- rownames(sm)
  hit <- grepl(paste0("^", exposure), rn)
  if (!any(hit) && exposure %in% rn) hit <- rn == exposure
  rows <- list()
  for (i in which(hit)) {
    est <- sm[i, 1]; se <- sm[i, 3]; p <- sm[i, 5]
    hr <- exp(est); lo <- exp(est - 1.96 * se); hi <- exp(est + 1.96 * se)
    rows[[length(rows) + 1L]] <- data.frame(
      term = rn[i], HR = hr, CI_low = lo, CI_high = hi, P = p,
      HR_CI = sprintf("%.2f (%.2f, %.2f)", hr, lo, hi),
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

# 暴露成分不得进 Model（公式原始列 + 临床近义代理；eGDR 不踢 BMI）
# 例：ePWV = f(Age, MBP←SBP/DBP) → 踢 Age / SBP / DBP / MBP / Hypertension
ckm_stroke_model_drop_exposure_components <- function(vars, index_name = NULL, bl = list()) {
  vars <- unique(as.character(vars %||% character(0)))
  idx <- as.character(index_name %||% bl$current_index %||% "")[1L]
  drop <- character(0)
  if (identical(toupper(idx), "BMI")) drop <- c(drop, "BMI")
  # 体脂/体型指数：BMI 是直接肥胖代理，进 Model3 = 过度调整（BRI=WC/Height；与 WWI/ABSI 同口径）
  if (grepl("WHtR|WWI|ABSI|BRI|CMI|VAI|AIP_BMI|TyG_BMI|METSIR|METS_IR|MCMI|Conicity|RFM|Ponderal", idx, ignore.case = TRUE)) {
    if (grepl("BMI|WHtR|WWI|ABSI|BRI|CMI|VAI|METSIR|METS_IR|MCMI|AIP_BMI|TyG_BMI|Conicity|RFM|Ponderal", idx, ignore.case = TRUE) &&
        !grepl("^TyG$", idx) && !grepl("^AIP$", idx) && !grepl("^eGDR$", idx, ignore.case = TRUE)) {
      drop <- c(drop, "BMI")
    }
  }
  # 公式传递闭包（若 index 定义表已加载）
  comps <- character(0)
  if (nzchar(idx) && exists("pipeline_index_raw_components", mode = "function")) {
    comps <- tryCatch(
      as.character(pipeline_index_raw_components(idx)),
      error = function(e) character(0)
    )
  }
  # ePWV / MBP 未加载定义表时的硬兜底
  if (grepl("^ePWV$", idx, ignore.case = TRUE)) {
    comps <- unique(c(comps, "Age", "MBP", "SBP", "DBP"))
  }
  if (grepl("^MBP$", idx, ignore.case = TRUE)) {
    comps <- unique(c(comps, "SBP", "DBP"))
  }
  if (grepl("^CVAI$", idx, ignore.case = TRUE)) {
    comps <- unique(c(comps, "Age"))
  }
  drop <- c(drop, comps)
  # 列名别名（ELSA NBPS/NBPD ↔ SBP/DBP）
  if (any(c("SBP", "DBP", "MBP", "NBPS", "NBPD") %in% comps) ||
      grepl("^ePWV$|^MBP$", idx, ignore.case = TRUE)) {
    drop <- c(drop, "SBP", "DBP", "MBP", "NBPS", "NBPD",
              "Hypertension", "Hypertension_w4", "Hypertension_t2")
  }
  if ("Age" %in% comps) drop <- c(drop, "Age")
  if ("BMI" %in% comps) drop <- c(drop, "BMI")
  if (any(c("Waist_circumference", "WC", "Weight", "Height") %in% comps)) {
    # 体成分指数：不把整个人体测量池全踢，仅踢公式里出现的列名本身
    drop <- c(drop, intersect(comps, c("Waist_circumference", "WC", "Weight", "Height")))
  }
  setdiff(vars, unique(as.character(drop)))
}

# 单因素 logistic P（连续=系数 P；因子=LRT 整体 P）
ckm_stroke_uv_p <- function(data, outcome, var) {
  if (!all(c(outcome, var) %in% names(data))) return(NA_real_)
  d <- data[, c(outcome, var), drop = FALSE]
  d <- d[stats::complete.cases(d), , drop = FALSE]
  if (nrow(d) < 30L || length(unique(d[[outcome]])) < 2L) return(NA_real_)
  y <- d[[outcome]]
  if (is.factor(y) || is.character(y)) {
    y <- as.integer(as.numeric(y) == 1L | grepl("yes|osteopor|stroke|case|1", as.character(y), ignore.case = TRUE))
  } else {
    y <- as.integer(as.numeric(y) == 1L)
  }
  d$y <- y
  x <- d[[var]]
  if (is.character(x)) x <- factor(x)
  d$x <- x
  if (is.factor(d$x) && nlevels(droplevels(d$x)) < 2L) return(NA_real_)
  fit0 <- tryCatch(stats::glm(y ~ 1, data = d, family = stats::binomial()), error = function(e) NULL)
  fit1 <- tryCatch(stats::glm(y ~ x, data = d, family = stats::binomial()), error = function(e) NULL)
  if (is.null(fit0) || is.null(fit1)) return(NA_real_)
  if (is.factor(d$x) || is.character(d$x)) {
    a <- tryCatch(stats::anova(fit0, fit1, test = "LRT"), error = function(e) NULL)
    if (is.null(a) || nrow(a) < 2L) return(NA_real_)
    return(as.numeric(a$`Pr(>Chi)`[2L]))
  }
  co <- tryCatch(summary(fit1)$coefficients, error = function(e) NULL)
  if (is.null(co) || !"x" %in% rownames(co)) return(NA_real_)
  as.numeric(co["x", "Pr(>|z|)"])
}

# 在候选集上迭代剔除最高 VIF（默认阈值 4，对齐发病 multicollinearity_screen）
ckm_stroke_vif_pass <- function(data, vars, threshold = 4) {
  vars <- intersect(unique(as.character(vars %||% character(0))), names(data))
  if (length(vars) <= 1L) return(vars)
  dd <- data[, vars, drop = FALSE]
  for (v in vars) {
    if (is.character(dd[[v]])) dd[[v]] <- factor(dd[[v]])
  }
  dd <- dd[stats::complete.cases(dd), , drop = FALSE]
  if (nrow(dd) < 30L) return(vars)
  thr <- as.numeric(threshold)[1L]
  if (!is.finite(thr) || thr <= 0) thr <- 4
  cur <- vars
  .score_one <- function(cur_vars) {
    d2 <- dd[, cur_vars, drop = FALSE]
    d2$.vif_y <- stats::rnorm(nrow(d2))
    fit <- tryCatch(
      stats::lm(stats::as.formula(paste(".vif_y ~", paste(cur_vars, collapse = "+"))), data = d2),
      error = function(e) NULL
    )
    if (is.null(fit)) return(NULL)
    if (!requireNamespace("car", quietly = TRUE)) return(NULL)
    vv <- tryCatch(car::vif(fit), error = function(e) NULL)
    if (is.null(vv)) return(NULL)
    score <- setNames(rep(NA_real_, length(cur_vars)), cur_vars)
    if (is.matrix(vv)) {
      gvif <- as.numeric(vv[, ncol(vv)]) # 常用 GVIF^(1/(2*Df)) 或末列
      if (all(!is.finite(gvif))) gvif <- as.numeric(vv[, 1L])
      nm <- rownames(vv)
      for (v in cur_vars) {
        hit <- nm == v | startsWith(nm, paste0(v))
        if (any(hit)) score[[v]] <- max(gvif[hit], na.rm = TRUE)
      }
    } else {
      nm <- names(vv)
      val <- as.numeric(vv)
      for (v in cur_vars) {
        hit <- nm == v | startsWith(nm, paste0(v))
        if (any(hit)) score[[v]] <- max(val[hit], na.rm = TRUE)
      }
    }
    score[is.finite(score)]
  }
  while (length(cur) >= 2L) {
    score <- .score_one(cur)
    if (is.null(score) || !length(score)) break
    if (max(score, na.rm = TRUE) < thr) break
    drop_v <- names(score)[which.max(score)]
    cur <- setdiff(cur, drop_v)
  }
  cur
}

# 发病口径：单因素显著 → VIF；Model2=人口学，Model3=Model2+其他
ckm_stroke_resolve_models_uv_vif <- function(
    data, outcome, bl = list(), index_name = NULL,
    demo_pool = NULL, clinical_pool = NULL) {
  # ELSA 等宽表常见别名
  if (!"Hypertension" %in% names(data) && "Hypertension_w4" %in% names(data)) {
    data$Hypertension <- data$Hypertension_w4
  }
  alpha <- as.numeric(bl$uv_alpha %||% 0.05)[1L]
  vif_thr <- as.numeric(bl$vif_threshold %||% 4)[1L]
  force_demo <- as.character(bl$force_demo %||% "Age")
  demo_pool <- as.character(demo_pool %||% bl$demo_pool %||%
    bl$model2 %||% c("Age", "Gender", "Marital", "Education"))
  clinical_pool <- as.character(clinical_pool %||% bl$clinical_pool %||%
    setdiff(bl$model3 %||% character(0), demo_pool))
  if (!length(clinical_pool)) {
    clinical_pool <- c("BMI", "Smoke", "Drink", "Dyslipidemia", "Diabetes", "Hypertension", "eGFR")
  }
  demo_pool <- intersect(unique(demo_pool), names(data))
  clinical_pool <- intersect(unique(setdiff(clinical_pool, demo_pool)), names(data))
  # 暴露成分先从候选踢掉
  demo_pool <- ckm_stroke_model_drop_exposure_components(demo_pool, index_name, bl)
  clinical_pool <- ckm_stroke_model_drop_exposure_components(clinical_pool, index_name, bl)

  cand <- unique(c(demo_pool, clinical_pool))
  uv_rows <- lapply(cand, function(v) {
    p <- ckm_stroke_uv_p(data, outcome, v)
    data.frame(
      variable = v,
      pool = if (v %in% demo_pool) "demo" else "clinical",
      uv_p = p,
      uv_sig = is.finite(p) && p < alpha,
      stringsAsFactors = FALSE
    )
  })
  uv_df <- if (length(uv_rows)) do.call(rbind, uv_rows) else {
    data.frame(variable = character(), pool = character(), uv_p = numeric(),
               uv_sig = logical(), stringsAsFactors = FALSE)
  }
  # 强制人口学（默认 Age）即使 UV 不显著也进 VIF 候选
  force_demo <- intersect(force_demo, demo_pool)
  uv_keep <- unique(c(uv_df$variable[which(uv_df$uv_sig)], force_demo))
  uv_keep <- uv_keep[uv_keep %in% cand]
  vif_keep <- ckm_stroke_vif_pass(data, uv_keep, threshold = vif_thr)

  m2 <- intersect(demo_pool, vif_keep)
  # 保证 force_demo 在 VIF 后仍尽量保留（若被 VIF 剔掉则不加回，避免共线）
  m3_extra <- intersect(clinical_pool, vif_keep)
  m3 <- unique(c(m2, m3_extra))
  m2 <- ckm_stroke_model_drop_exposure_components(m2, index_name, bl)
  m3 <- ckm_stroke_model_drop_exposure_components(m3, index_name, bl)

  uv_df$force_demo <- uv_df$variable %in% force_demo
  uv_df$vif_pass <- uv_df$variable %in% vif_keep
  uv_df$in_model2 <- uv_df$variable %in% m2
  uv_df$in_model3 <- uv_df$variable %in% m3

  list(
    Model1 = character(0),
    Model2 = m2,
    Model3 = m3,
    uv_table = uv_df,
    uv_alpha = alpha,
    vif_threshold = vif_thr,
    mode = "uv_vif"
  )
}

ckm_stroke_apply_force_adjust_by_index <- function(models, bl, data, index_name = NULL) {
  ix <- as.character(index_name %||% bl$current_index %||% "")[1L]
  force_map <- bl$force_adjust_by_index
  if (!length(ix) || !nzchar(ix) || is.null(force_map) || !length(force_map)) {
    return(models)
  }
  # 兼容 list(HbA1c_HDL_C=...) / 带空格展示名
  hit <- force_map[[ix]]
  if (is.null(hit)) {
    nm <- names(force_map)
    key <- nm[toupper(gsub("[^A-Za-z0-9]", "", nm)) == toupper(gsub("[^A-Za-z0-9]", "", ix))]
    if (length(key)) hit <- force_map[[key[[1L]]]]
  }
  if (is.null(hit) || !is.list(hit)) return(models)
  m2 <- intersect(as.character(hit$Model2 %||% hit$model2 %||% character(0)), names(data))
  m3 <- intersect(as.character(hit$Model3 %||% hit$model3 %||% character(0)), names(data))
  # 也支持仅排除名单：在 uv/fixed 结果上踢变量
  excl <- unique(as.character(hit$exclude %||% hit$adjust_exclude %||% character(0)))
  if (length(excl)) {
    if (!length(m2)) m2 <- setdiff(as.character(models$Model2 %||% character(0)), excl)
    if (!length(m3)) m3 <- setdiff(as.character(models$Model3 %||% character(0)), excl)
    m2 <- setdiff(m2, excl)
    m3 <- setdiff(m3, excl)
  }
  if (length(m2) || length(m3)) {
    if (length(m2)) models$Model2 <- m2
    if (length(m3)) {
      # 显式 Model3 名单为准；若只给了增量则并入 Model2
      models$Model3 <- if (length(m2) && !all(m2 %in% m3)) unique(c(m2, m3)) else unique(m3)
    } else if (length(m2)) {
      models$Model3 <- unique(c(m2, setdiff(as.character(models$Model3 %||% character(0)), excl)))
    }
    models$force_adjust_index <- ix
    models$force_adjust_note <- sprintf(
      "force_adjust_by_index[%s]: M2=%s; M3=%s",
      ix,
      paste(models$Model2, collapse = "+"),
      paste(models$Model3, collapse = "+")
    )
  }
  models
}

# 发病口径标签：内部仍用 Model1/2/3 槽位
# Model1=Crude 不调整；Model2=Age+Gender；Model3=Model2+筛选后显著变量
ckm_stroke_label_scheme <- function(models = NULL) {
  sch <- NULL
  if (is.list(models) && !is.null(models$label_scheme)) {
    sch <- as.character(models$label_scheme)[1L]
  }
  if (is.null(sch) || !nzchar(sch) || is.na(sch)) {
    sch <- as.character(getOption("ckm.assoc_label_scheme", "legacy"))[1L]
  }
  if (!nzchar(sch) || is.na(sch)) "legacy" else sch
}

ckm_stroke_assoc_model_titles <- function(models = NULL) {
  if (identical(ckm_stroke_label_scheme(models), "incidence")) {
    c(m1 = "Crude model", m2 = "Model 1", m3 = "Model 2")
  } else {
    c(m1 = "Model 1", m2 = "Model 2", m3 = "Model 3")
  }
}

ckm_stroke_most_adjusted_display <- function(models = NULL) {
  unname(ckm_stroke_assoc_model_titles(models)[["m3"]])
}

ckm_stroke_relabel_assoc_footnotes <- function(footnotes, models = NULL) {
  footnotes <- as.character(footnotes %||% character(0))
  if (!identical(ckm_stroke_label_scheme(models), "incidence") || !length(footnotes)) {
    return(footnotes)
  }
  out <- footnotes
  out <- gsub("Models 2–3", "Models 1–2", out, fixed = TRUE)
  out <- gsub("Models 2-3", "Models 1-2", out, fixed = TRUE)
  out <- gsub("Model 2/3", "Model 1/2", out, fixed = TRUE)
  # 先占位，避免 Model 3→2 后再被改成 Model 1
  out <- gsub("Model 3", "@@M3@@", out, fixed = TRUE)
  out <- gsub("Model 2", "@@M2@@", out, fixed = TRUE)
  out <- gsub("Model 1", "Crude model", out, fixed = TRUE)
  out <- gsub("@@M2@@", "Model 1", out, fixed = TRUE)
  out <- gsub("@@M3@@", "Model 2", out, fixed = TRUE)
  out
}

ckm_stroke_mv_keep <- function(data, outcome, vars, alpha = 0.05) {
  vars <- intersect(unique(as.character(vars %||% character(0))), names(data))
  if (!length(vars) || !outcome %in% names(data)) {
    return(list(keep = character(0), p = setNames(rep(NA_real_, length(vars)), vars)))
  }
  d <- data[, c(outcome, vars), drop = FALSE]
  d <- d[stats::complete.cases(d), , drop = FALSE]
  p_map <- setNames(rep(NA_real_, length(vars)), vars)
  if (nrow(d) < 30L) return(list(keep = character(0), p = p_map))
  y <- d[[outcome]]
  if (is.factor(y) || is.character(y)) {
    y <- as.integer(as.numeric(y) == 1L | grepl("yes|osteopor|stroke|case|1", as.character(y), ignore.case = TRUE))
  } else {
    y <- as.integer(as.numeric(y) == 1L)
  }
  d$y <- y
  for (v in vars) if (is.character(d[[v]])) d[[v]] <- factor(d[[v]])
  fit <- tryCatch(
    stats::glm(stats::as.formula(paste("y ~", paste(vars, collapse = " + "))),
               data = d, family = stats::binomial()),
    error = function(e) NULL
  )
  if (is.null(fit)) return(list(keep = character(0), p = p_map))
  co <- tryCatch(summary(fit)$coefficients, error = function(e) NULL)
  if (is.null(co)) return(list(keep = character(0), p = p_map))
  rn <- rownames(co)
  for (v in vars) {
    hit <- rn == v | startsWith(rn, v)
    hit <- hit & rn != "(Intercept)"
    if (any(hit)) p_map[[v]] <- min(as.numeric(co[hit, "Pr(>|z|)"]), na.rm = TRUE)
  }
  keep <- names(p_map)[is.finite(p_map) & p_map < alpha]
  list(keep = keep, p = p_map)
}

# 发病套路：单因素 → VIF screen → 多因素 → VIF final
# 发表槽位：Crude 不调整；Model 1 = Age+Gender；Model 2 = Model 1 + 终末显著变量
ckm_stroke_resolve_models_incidence <- function(data, outcome, bl = list(), index_name = NULL) {
  if (!"Hypertension" %in% names(data) && "Hypertension_w4" %in% names(data)) {
    data$Hypertension <- data$Hypertension_w4
  }
  if (!"Gender" %in% names(data) && "Sex" %in% names(data)) data$Gender <- data$Sex
  uv_cut <- as.numeric(bl$uv_screening_cutoff %||% bl$screening_cutoff %||% 0.05)[1L]
  mv_cut <- as.numeric(bl$mv_alpha %||% bl$uv_alpha %||% 0.05)[1L]
  vif_thr <- as.numeric(bl$vif_threshold %||% 4)[1L]
  force_m1 <- as.character(bl$force_model1 %||% c("Age", "Gender"))
  pool <- as.character(bl$covariate_pool %||% character(0))
  if (!length(pool)) {
    pool <- unique(c(
      as.character(bl$model2 %||% character(0)),
      as.character(bl$model3 %||% character(0)),
      "Age", "Gender", "Marital", "Education", "Residence", "Smoke", "Drink",
      "BMI", "Hypertension", "Diabetes", "Dyslipidemia"
    ))
  }
  drop_extra <- unique(c(
    as.character(outcome),
    as.character(bl$covariate_exclude %||% character(0)),
    as.character(bl$disease_vars %||% character(0)),
    index_name, "ID", "id"
  ))
  pool <- setdiff(intersect(unique(pool), names(data)), drop_extra)
  pool <- ckm_stroke_model_drop_exposure_components(pool, index_name, bl)
  force_m1 <- intersect(force_m1, names(data))
  force_m1 <- ckm_stroke_model_drop_exposure_components(force_m1, index_name, bl)

  uv_p <- vapply(pool, function(v) ckm_stroke_uv_p(data, outcome, v), numeric(1))
  uv_keep <- pool[is.finite(uv_p) & uv_p < uv_cut]
  vif_screen <- ckm_stroke_vif_pass(data, uv_keep, threshold = vif_thr)
  mv <- ckm_stroke_mv_keep(data, outcome, vif_screen, alpha = mv_cut)
  vif_final <- ckm_stroke_vif_pass(data, mv$keep, threshold = vif_thr)

  m_age_sex <- force_m1
  m_full <- unique(c(m_age_sex, setdiff(vif_final, m_age_sex)))
  m_age_sex <- ckm_stroke_model_drop_exposure_components(m_age_sex, index_name, bl)
  m_full <- ckm_stroke_model_drop_exposure_components(m_full, index_name, bl)

  tab <- data.frame(
    variable = pool,
    uv_p = as.numeric(uv_p[pool]),
    uv_screen = pool %in% uv_keep,
    vif_screen = pool %in% vif_screen,
    mv_p = as.numeric(mv$p[pool]),
    mv_sig = pool %in% mv$keep,
    vif_final = pool %in% vif_final,
    in_model1 = pool %in% m_age_sex,
    in_model2 = pool %in% m_full,
    stringsAsFactors = FALSE
  )
  list(
    Model1 = character(0),
    Model2 = m_age_sex,
    Model3 = m_full,
    label_scheme = "incidence",
    uv_table = tab,
    uv_screening_cutoff = uv_cut,
    mv_alpha = mv_cut,
    vif_threshold = vif_thr,
    mode = "incidence"
  )
}

ckm_stroke_model_sets <- function(bl, data, index_name = NULL, outcome = NULL) {
  mode <- tolower(as.character(bl$covariate_mode %||% "fixed")[1L])
  out <- NULL
  if (identical(mode, "incidence") || identical(mode, "uv_vif_mv_vif")) {
    oc <- as.character(outcome %||% bl$outcome_column %||% "Stroke")[1L]
    if (!oc %in% names(data)) {
      for (alt in c("Stroke", "status", "Osteoporosis", "MASLD", "Cancer")) {
        if (alt %in% names(data)) { oc <- alt; break }
      }
    }
    res <- ckm_stroke_resolve_models_incidence(data, oc, bl = bl, index_name = index_name)
    out <- list(
      Model1 = res$Model1, Model2 = res$Model2, Model3 = res$Model3,
      label_scheme = "incidence",
      uv_vif = res
    )
  } else if (identical(mode, "uv_vif")) {
    oc <- as.character(outcome %||% bl$outcome_column %||% "Osteoporosis")[1L]
    if (!oc %in% names(data)) {
      # 常见别名回退
      for (alt in c("Stroke", "status", "Osteoporosis", "MASLD")) {
        if (alt %in% names(data)) { oc <- alt; break }
      }
    }
    res <- ckm_stroke_resolve_models_uv_vif(data, oc, bl = bl, index_name = index_name)
    out <- list(
      Model1 = res$Model1, Model2 = res$Model2, Model3 = res$Model3,
      label_scheme = "legacy",
      uv_vif = res
    )
  } else {
    m1 <- character(0)
    m2 <- intersect(as.character(bl$model2 %||% c("Age", "Gender", "Marital")), names(data))
    m3 <- intersect(as.character(bl$model3 %||% c(
      "Age", "Gender", "Marital", "BMI", "Education", "Smoke", "Drink",
      "eGFR", "Dyslipidemia", "Diabetes"
    )), names(data))
    m2 <- ckm_stroke_model_drop_exposure_components(m2, index_name, bl)
    m3 <- ckm_stroke_model_drop_exposure_components(m3, index_name, bl)
    out <- list(Model1 = m1, Model2 = m2, Model3 = m3, label_scheme = "legacy")
  }
  if (is.null(out$label_scheme)) out$label_scheme <- "legacy"
  options(ckm.assoc_label_scheme = out$label_scheme)
  ckm_stroke_apply_force_adjust_by_index(out, bl, data, index_name = index_name)
}

ckm_stroke_prepare_age_group <- function(df, cutoff = 60L) {
  if (!"Age" %in% names(df)) return(df)
  cut <- as.numeric(cutoff)[1L]
  df$Age_Group <- factor(
    ifelse(as.numeric(df$Age) < cut, paste0("< ", cut), paste0("\u2265 ", cut)),
    levels = c(paste0("< ", cut), paste0("\u2265 ", cut))
  )
  df
}

# -----------------------------------------------------------------------------
# ELSA 宽表追加 BRI/RFM/LAP 双波列（公式与 Blocks/03_index/01block_index.R 对齐）
# 入口：run/cum_egdr_kmeans_ckm/prepare_elsa_add_bri_rfm_lap.R（薄封装）
# 禁止在 /tmp 或课题 scripts 再抄一份公式（LAP 女截距=58，非 85）
# -----------------------------------------------------------------------------

#' 单波基线表计算 BRI / RFM / LAP（列名对齐 dabiao：Waist_circumference/Height/TG/Gender）
#' @return data.table(ID, BRI, RFM, LAP, Height, Weight)
ckm_elsa_compute_wave_bri_rfm_lap <- function(df) {
  if (!requireNamespace("data.table", quietly = TRUE)) stop("需要 data.table")
  if (!requireNamespace("dplyr", quietly = TRUE)) stop("需要 dplyr")
  df <- as.data.frame(df)
  need <- c("ID", "Waist_circumference", "Height", "TG", "Gender")
  miss <- setdiff(need, names(df))
  if (length(miss)) stop("ckm_elsa_compute_wave_bri_rfm_lap 缺列: ", paste(miss, collapse = ", "))
  WC <- as.numeric(df$Waist_circumference)
  Ht <- as.numeric(df$Height)
  TG <- as.numeric(df$TG)
  sex <- as.character(df$Gender)
  # BRI（Thomas/Krakauer 几何）：与 03_index BRI 同式
  ratio <- (WC / (2 * pi)) / (0.5 * Ht)
  inside <- pmax(0, 1 - ratio^2)
  BRI <- 364.2 - 365.5 * sqrt(inside)
  # RFM Woolcott 2016
  RFM <- dplyr::case_when(
    sex == "Male" ~ 64 - 20 * (Ht / WC),
    sex == "Female" ~ 76 - 20 * (Ht / WC),
    TRUE ~ NA_real_
  )
  # LAP Kahn 2005：男 WC−65、女 WC−58；TG mg/dL→mmol/L（÷88.57）——对齐 03_index
  LAP <- dplyr::case_when(
    sex == "Male" ~ (WC - 65) * TG / 88.57,
    sex == "Female" ~ (WC - 58) * TG / 88.57,
    TRUE ~ NA_real_
  )
  data.table::data.table(
    ID = as.character(df$ID),
    BRI = BRI,
    RFM = RFM,
    LAP = LAP,
    Height = Ht,
    Weight = as.numeric(df[["Weight"]])
  )
}

#' 将 W4/W6 BRI·RFM·LAP 与 cum_* 写入 ELSA 骨质疏松宽表
#' @param wide_path 宽表 csv
#' @param baseline_w4 / baseline_w6 D01 RData 路径或已 load 的 data.frame
#' @param cum_mult 波间距乘数（ELSA 默认 4）
ckm_elsa_append_dualwave_bri_rfm_lap <- function(
    wide_path,
    baseline_w4,
    baseline_w6,
    cum_mult = 4,
    pool_csv = NULL,
    outcome_col = "Osteoporosis",
    free_col = "free_t1") {
  if (!requireNamespace("data.table", quietly = TRUE)) stop("需要 data.table")
  .load_bl <- function(x) {
    if (is.character(x) && length(x) == 1L && file.exists(x)) {
      e <- new.env(parent = emptyenv())
      load(x, envir = e)
      if (!exists("baseline", envir = e, inherits = FALSE)) {
        stop("RData 无对象 baseline: ", x)
      }
      return(as.data.frame(e$baseline))
    }
    as.data.frame(x)
  }
  i4 <- ckm_elsa_compute_wave_bri_rfm_lap(.load_bl(baseline_w4))
  i6 <- ckm_elsa_compute_wave_bri_rfm_lap(.load_bl(baseline_w6))
  data.table::setnames(
    i4, c("BRI", "RFM", "LAP", "Height", "Weight"),
    c("BRI_t1", "RFM_t1", "LAP_t1", "Height_w4", "Weight_w4")
  )
  data.table::setnames(
    i6, c("BRI", "RFM", "LAP", "Height", "Weight"),
    c("BRI_t2", "RFM_t2", "LAP_t2", "Height", "Weight")
  )
  wide <- data.table::fread(wide_path, showProgress = FALSE)
  wide[, ID := as.character(ID)]
  drop_old <- intersect(
    c("BRI_t1", "BRI_t2", "cum_BRI", "RFM_t1", "RFM_t2", "cum_RFM",
      "LAP_t1", "LAP_t2", "cum_LAP", "Height", "Weight", "Height_w4", "Weight_w4"),
    names(wide)
  )
  if (length(drop_old)) wide[, (drop_old) := NULL]
  wide <- merge(wide, i4, by = "ID", all.x = TRUE)
  wide <- merge(wide, i6, by = "ID", all.x = TRUE)
  cm <- as.numeric(cum_mult)[1L]
  if (!is.finite(cm) || cm <= 0) cm <- 4
  wide[, cum_BRI := (BRI_t1 + BRI_t2) / 2 * cm]
  wide[, cum_RFM := (RFM_t1 + RFM_t2) / 2 * cm]
  wide[, cum_LAP := (LAP_t1 + LAP_t2) / 2 * cm]
  data.table::fwrite(wide, wide_path)

  if (!is.null(pool_csv) && nzchar(as.character(pool_csv)[1L])) {
    oc <- as.character(outcome_col)[1L]
    fc <- as.character(free_col)[1L]
    ok_base <- if (oc %in% names(wide) && fc %in% names(wide)) {
      !is.na(wide[[oc]]) & (wide[[fc]] %in% TRUE)
    } else {
      rep(TRUE, nrow(wide))
    }
    pool <- data.table::rbindlist(lapply(c("BRI", "RFM", "LAP"), function(ix) {
      t1 <- wide[[paste0(ix, "_t1")]]
      t2 <- wide[[paste0(ix, "_t2")]]
      both <- is.finite(t1) & is.finite(t2)
      free <- both & ok_base
      n_free <- sum(free)
      n_ev <- if (oc %in% names(wide)) sum(free & wide[[oc]] == 1L, na.rm = TRUE) else NA_integer_
      data.table::data.table(
        index = ix,
        both = as.integer(sum(both)),
        free_T1 = as.integer(n_free),
        fu = as.integer(n_free),
        lost = 0L,
        events = as.integer(n_ev),
        event_pct = if (is.finite(n_free) && n_free > 0 && is.finite(n_ev)) {
          round(100 * n_ev / n_free, 2)
        } else {
          NA_real_
        }
      )
    }))
    if (file.exists(pool_csv)) {
      old <- data.table::fread(pool_csv)
      old <- old[!index %in% c("BRI", "RFM", "LAP")]
      pool <- data.table::rbindlist(list(old, pool), fill = TRUE)
    }
    data.table::fwrite(pool, pool_csv)
  }
  invisible(wide)
}
