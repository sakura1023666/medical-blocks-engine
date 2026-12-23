# 双库 ML 不合并：禁止两个 Table 1 / 两个 Table S1；外验主表顺延
root <- normalizePath(".")
if (!file.exists(file.path(root, "R/ml_dual_pub_table_curate.R"))) {
  root <- "/mnt/e/01block/01Block-new-Final"
}
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)
source(file.path(root, "R/ml_dual_pub_table_curate.R"), local = FALSE)
Sys.setenv(MEDICAL_BLOCKS_ROOT = root)

if (!requireNamespace("openxlsx", quietly = TRUE)) {
  cat("SKIP test_ml_dual_unique_table_numbers (no openxlsx)\n")
  quit(save = "no", status = 0)
}

cfg <- list(
  project = list(study_type = "incidence", disease = "Cataract"),
  ml_batch = list(split_mode = "dev_internal_ext"),
  dual_db = list(
    primary = list(name = "NHANES"),
    secondary = list(name = "CHARLS"),
    merge_dual_db_tables = FALSE
  )
)
stopifnot(isTRUE(.ml_ptc_unique_table_numbers(cfg)))
stopifnot(isTRUE(.ml_ptc_unique_table_numbers(
  cfg,
  files = c(
    "Table 1-NHANES. Baseline.xlsx",
    "Table 1-CHARLS. Baseline.xlsx"
  )
)))

td <- tempfile("ml_uniq_")
dir.create(td)
on.exit(unlink(td, recursive = TRUE), add = TRUE)
write_dummy <- function(bn, footnote = NULL) {
  df <- data.frame(x = 1)
  if (!is.null(footnote) && nzchar(footnote)) {
    df <- rbind(df, data.frame(x = footnote))
  }
  openxlsx::write.xlsx(df, file.path(td, bn))
}
write_dummy("Table 1-NHANES. Baseline characteristics by Cataract status.xlsx")
write_dummy("Table 1-CHARLS. Baseline characteristics by Cataract status (external validation cohort).xlsx")
write_dummy(
  "Table 2-NHANES. Logistic regression of WWI quartile.xlsx"
)
write_dummy(
  "Table S2-NHANES. Univariate Regression Analysis.xlsx",
  footnote = "Univariate odds ratios are not required to match survey-weighted Crude OR in Table 2-NHANES."
)
write_dummy("Table 3-NHANES. ML performance wide training.xlsx")
write_dummy("Table 4-NHANES. ML performance wide validation.xlsx")
write_dummy("Table 5-CHARLS. ML performance wide external validation.xlsx")
write_dummy("Table S1-NHANES. Baseline characteristics before and after imputation (training set).xlsx")
write_dummy("Table S1-CHARLS. Baseline characteristics before and after imputation (external validation set).xlsx")
write_dummy("Table S3-CHARLS. Multicollinearity Analysis VIF screen (external validation set).xlsx")
write_dummy("Table S9-NHANES. DeLong tests (external validation set).xlsx")
write_dummy("Table S12-NHANES. NRI and IDI (external validation set).xlsx")
write_dummy("Table S6-NHANES. Log-Loss (training, internal validation, and external validation).xlsx")

incidence_batch_curate_ml_pub_tables(td, cfg)
left <- list.files(td, pattern = "\\.xlsx$")

stopifnot(sum(grepl("^Table 1-", left)) == 1L)
stopifnot(any(grepl("^Table 1-NHANES\\. Baseline", left)))
stopifnot(any(grepl("^Table 2-CHARLS\\. Baseline", left)))
stopifnot(any(grepl("^Table 3-NHANES\\. Logistic", left)))
stopifnot(any(grepl("^Table 4-NHANES\\. ML performance wide training", left)))
stopifnot(any(grepl("^Table 5-NHANES\\. ML performance wide validation", left)))
stopifnot(any(grepl("^Table 6-CHARLS\\. ML performance wide external", left)))
stopifnot(sum(grepl("^Table S1-", left)) == 1L)
stopifnot(any(grepl("^Table S1-NHANES\\. Baseline characteristics before and after imputation \\(training set\\)", left)))
stopifnot(any(grepl("^Table S2-CHARLS\\. Baseline characteristics before and after imputation \\(external validation set\\)", left)))
stopifnot(any(grepl("^Table S[0-9]+-CHARLS\\. DeLong tests \\(external validation set\\)", left)))
stopifnot(any(grepl("^Table S[0-9]+-CHARLS\\. NRI and IDI \\(external validation set\\)", left)))
stopifnot(!any(grepl("DeLong tests \\(external validation set\\)", left) & grepl("-NHANES", left)))
stopifnot(!any(grepl("NRI and IDI \\(external validation set\\)", left) & grepl("-NHANES", left)))
stopifnot(any(grepl("^Table S[0-9]+-NHANES\\. Log-Loss", left)))
s3 <- left[grepl("^Table S3-NHANES\\. Univariate", left)]
stopifnot(length(s3) == 1L)
s3_txt <- paste(unlist(openxlsx::read.xlsx(file.path(td, s3[[1L]]), colNames = FALSE)), collapse = " ")
stopifnot(grepl("Table 3-NHANES", s3_txt, fixed = TRUE))
stopifnot(!grepl("Table 2-NHANES", s3_txt, fixed = TRUE))

main_nos <- as.integer(sub("^Table ([0-9]+)-.*", "\\1", left[grepl("^Table [0-9]+-", left)]))
stopifnot(!any(duplicated(main_nos)))
s_nos <- as.integer(sub("^Table S([0-9]+)-.*", "\\1", left[grepl("^Table S[0-9]+-", left)]))
stopifnot(!any(duplicated(s_nos)))
stopifnot(identical(sort(main_nos), seq_len(max(main_nos))))
stopifnot(identical(sort(s_nos), seq_len(max(s_nos))))

## 再整理一次：外验基线已是 Table 2，仍须识别为基线并保持唯一号
before <- sort(left)
incidence_batch_curate_ml_pub_tables(td, cfg)
after <- sort(list.files(td, pattern = "\\.xlsx$"))
stopifnot(identical(before, after))

## 分库目录只有 CHARLS 表：外验表现仍保持角色号 Table 5
td_sec <- tempfile("ml_uniq_sec_")
dir.create(td_sec)
on.exit(unlink(td_sec, recursive = TRUE), add = TRUE)
openxlsx::write.xlsx(
  data.frame(x = 1),
  file.path(td_sec, "Table 1-CHARLS. Baseline characteristics by Cataract status (external validation cohort).xlsx")
)
openxlsx::write.xlsx(
  data.frame(x = 1),
  file.path(td_sec, "Table 5-CHARLS. ML performance wide external validation.xlsx")
)
stopifnot(!isTRUE(.ml_ptc_unique_table_numbers(cfg, files = list.files(td_sec, full.names = TRUE))))
incidence_batch_curate_ml_pub_tables(td_sec, cfg)
left_sec <- list.files(td_sec, pattern = "\\.xlsx$")
stopifnot(any(grepl("^Table 1-CHARLS\\. Baseline", left_sec)))
stopifnot(any(grepl("^Table 5-CHARLS\\. ML performance wide external", left_sec)))

cat("PASS test_ml_dual_unique_table_numbers\n")
