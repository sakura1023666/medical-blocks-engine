#!/usr/bin/env Rscript
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = normalizePath(getwd(), winslash = "/"))
if (!exists("%||%", mode = "function")) `%||%` <- function(x, y) if (is.null(x)) y else x
if (!exists("register_block", mode = "function")) register_block <- function(...) invisible(NULL)
source(file.path(root, "Blocks/03_index/01block_index.R"), local = FALSE)
source(file.path(root, "R/attrition_log.R"), local = FALSE)

df <- data.frame(
  TCBI = c(1, 2, NA_real_, 4),
  Triglycerides = c(100, NA_real_, 120, 130),
  Total_Cholesterol = c(200, 210, NA_real_, 220),
  Weight = c(60, 61, 62, NA_real_),
  stringsAsFactors = FALSE
)
lab <- attrition_index_component_missing_label(df, "TCBI")
stopifnot(grepl("Triglycerides \\(n = 1\\)", lab))
stopifnot(grepl("Total cholesterol \\(n = 1\\)", lab) || grepl("Total Cholesterol \\(n = 1\\)", lab))
stopifnot(grepl("Weight \\(n = 1\\)", lab))
stopifnot(grepl("Missing TCBI key variables:", lab, fixed = TRUE))

# 成分列已删、只剩指标自身：禁止 “Missing WWI: WWI”
df_self <- data.frame(WWI = c(1, NA_real_, 3), stringsAsFactors = FALSE)
lab_self <- attrition_index_component_missing_label(df_self, "WWI")
stopifnot(identical(lab_self, "Missing WWI (n = 1)"))
stopifnot(!grepl("WWI: WWI", lab_self, fixed = TRUE))

# BRI 公式常数 pi 不得进入排除框
df_bri <- data.frame(
  BRI = c(1, 2, NA_real_),
  Waist_circumference = c(80, NA_real_, 90),
  Height = c(170, 165, NA_real_),
  stringsAsFactors = FALSE
)
lab_bri <- attrition_index_component_missing_label(df_bri, "BRI")
stopifnot(grepl("Waist circumference \\(n = 1\\)", lab_bri))
stopifnot(grepl("Height \\(n = 1\\)", lab_bri))
stopifnot(!grepl("\\bpi\\b", lab_bri, ignore.case = TRUE))

# ePWV：数据列为 NBPS/NBPD 时仍按 SBP/DBP 计缺失
df_epwv <- data.frame(
  ePWV = c(8, NA_real_, 9),
  Age = c(50, 60, 70),
  NBPS = c(120, NA_real_, 130),
  NBPD = c(80, 70, NA_real_),
  stringsAsFactors = FALSE
)
lab_epwv <- attrition_index_component_missing_label(df_epwv, "ePWV")
stopifnot(grepl("Age \\(n = 0\\)", lab_epwv))
stopifnot(grepl("DBP \\(n = 1\\)", lab_epwv))
stopifnot(grepl("SBP \\(n = 1\\)", lab_epwv))

# 全 0 也要出分项
df0 <- data.frame(
  TCBI = 1:3,
  Triglycerides = c(100, 110, 120),
  Total_Cholesterol = c(200, 210, 220),
  Weight = c(60, 61, 62)
)
lab0 <- attrition_index_component_missing_label(df0, "TCBI")
stopifnot(grepl("\\(n = 0\\)", lab0))
stopifnot(grepl("Triglycerides", lab0))

# config_steps_only 不被 log 覆盖
ctx <- list(
  config = list(
    attrition = list(
      config_steps_only = TRUE,
      steps = list(
        list(id = "starting_cohort", label = "Start", source = "fixed", n = 100L),
        list(
          id = "after_age_filter", label = "Age >= 45", source = "fixed",
          n = 80L, exclude_label = "Age < 45 years"
        )
      )
    ),
    data = list(outcome_column = "y"),
    project = list(analysis_group = "1", reference_group = "0")
  ),
  data = list(imputed = data.frame(y = factor(c(0, 1, 0, 1)))),
  results = list(
    attrition = list(log = list(
      list(
        step_id = "after_age_filter", label = "Age filter (excluded 0)",
        n = 80L, kind = "include",
        meta = list(exclude_label = NA_character_)
      ),
      list(
        step_id = "after_data_clean", label = "After data cleaning",
        n = 80L, kind = "include",
        meta = list()
      ),
      list(
        step_id = "after_imputation", label = "After imputation",
        n = 80L, kind = "include",
        meta = list()
      )
    ))
  )
)
rows <- attrition_finalize_rows(ctx, ctx$config)
age <- rows[rows$step_id == "after_age_filter", , drop = FALSE]
stopifnot(nrow(age) == 1L)
stopifnot(identical(as.character(age$exclude_label[1L]), "Age < 45 years"))
stopifnot(identical(as.integer(rows$n[rows$step_id == "starting_cohort"][1L]), 100L))
# config_steps_only：不得追加 cleaning/imputation 噪声步
stopifnot(!any(rows$step_id %in% c("after_data_clean", "after_imputation")))
stopifnot(!any(grepl("^After data cleaning|^After imputation", rows$step)))

## 已有 after_index 笼统 Missing key variables → 升级成分分项
rows0 <- data.frame(
  step = c("Age >= 50", "UA CR calculable"),
  n = c(100L, 90L),
  source = c("fixed", "current"),
  kind = c("include", "include"),
  step_id = c("after_age_filter", "after_index_calculable"),
  exclude_label = c("Age < 50", "Missing UA CR key variables (n = 10)"),
  stringsAsFactors = FALSE
)
ctx_up <- list(
  data = list(
    raw = data.frame(
      Uric_Acid = c(rep(5, 90), rep(NA_real_, 10)),
      Creatinine = rep(1, 100),
      stringsAsFactors = FALSE
    )
  ),
  config = list(`_current_index` = "UA_CR")
)
rows1 <- attrition_append_index_missing_step(rows0, ctx_up, list(`_current_index` = "UA_CR"))
stopifnot(grepl("Uric Acid \\(n = 10\\)", rows1$exclude_label[2L]))
stopifnot(grepl("Creatinine \\(n = 0\\)", rows1$exclude_label[2L]))
stopifnot(grepl("key variables", rows1$exclude_label[2L]))

cat("test_attrition_ml_component_label: OK\n")

# 分项可重叠：须写 unique participants，避免读者把分项 n 相加
df_ov <- data.frame(
  BRI = c(1, NA_real_, NA_real_),
  Waist_circumference = c(80, NA_real_, 90),
  Height = c(170, NA_real_, NA_real_),
  stringsAsFactors = FALSE
)
lab_ov <- attrition_index_component_missing_label(df_ov, "BRI")
stopifnot(grepl("Waist circumference \\(n = 1\\)", lab_ov))
stopifnot(grepl("Height \\(n = 2\\)", lab_ov))
stopifnot(grepl("categories overlap, unique participants n = 2", lab_ov, fixed = TRUE))

cat('OK overlap\n')
