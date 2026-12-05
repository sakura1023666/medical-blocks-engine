#!/usr/bin/env Rscript
# Non-PE 发病孕周 → NA；重跑 encode → imputation → Table1/S1
root <- "/mnt/e/01block/01Block"
setwd(root)
source("R/utils.R")
source("R/baseline_dictionary_labels.R")
source("R/pipeline_runner.R")
source("configs/indices/composite_index_vars.R")
source("/mnt/g/02block_result/61_Preeclampsia/configs/config_61_preeclampsia_full_new.R")
source("run/61_preeclampsia/blocks_shell/00block_pe_encode_group3_outcomes.R")

`%||%` <- function(a, b) if (!is.null(a)) a else b
options(warn = 1, cli.hyperlink = FALSE)
Sys.setenv(SMOKE_NO_FEISHU = "1")

out_base <- config$project$output_dir
ck_shared <- pipeline_shared$checkpoint$dir
cfg <- config
cfg$project$output_dir <- file.path(out_base, "_shared")

obj <- readRDS(file.path(ck_shared, "step01_data_clean.rds"))
ctx0 <- if (!is.null(obj$ctx)) obj$ctx else obj
ctx0$config <- cfg

for (f in c(
  "step02_pe_encode_group3_outcomes.rds", "pe_encode_group3_outcomes.rds",
  "step03_imputation.rds", "imputation.rds", "step01_imputation.rds",
  "step04_attrition_flowchart.rds", "attrition_flowchart.rds", "step02_attrition_flowchart.rds",
  "step05_baseline_multiclass.rds", "baseline_multiclass.rds", "step03_baseline_multiclass.rds"
)) {
  p <- file.path(ck_shared, f)
  if (file.exists(p)) file.remove(p)
}

pl <- list(
  name = "pe_onset_table1_fix",
  blocks = c("pe_encode_group3_outcomes", "imputation", "attrition_flowchart", "baseline_multiclass"),
  render_tables_after = c("imputation", "attrition_flowchart", "baseline_multiclass"),
  render_figures_after = c("attrition_flowchart"),
  dual_db = list(enable = FALSE),
  checkpoint = list(enable = TRUE, dir = ck_shared)
)

cli::cli_h1("刷新 onset 规则后的 encode / 插补 / Table1")
run_pipeline(
  root,
  config = cfg,
  pipeline = pl,
  run_opts = list(
    initial_ctx = ctx0,
    only = c("pe_encode_group3_outcomes", "imputation", "attrition_flowchart", "baseline_multiclass")
  )
)

load(file.path(out_base, "_shared/step03_imputation/D01_AfterMI_Data.RData"))
onset <- suppressWarnings(as.numeric(object$Gestational_Week_Onset))
dis <- as.character(object$Disease)
cli::cli_h2("AfterMI onset by Disease")
for (lv in levels(object$Disease)) {
  x <- onset[dis == lv]
  cli::cli_alert_info(
    "{lv}: n={length(x)} nonmiss={sum(is.finite(x))} median={if (any(is.finite(x))) sprintf('%.2f', median(x, na.rm=TRUE)) else 'NA'} n_zero={sum(is.finite(x) & x==0)}"
  )
}
cli::cli_alert_info(
  "Overall nonmiss={sum(is.finite(onset))} median={median(onset, na.rm=TRUE)}"
)

if (!"Apgar5_lt8" %in% names(object) && "APGAR_5min" %in% names(object)) {
  a5 <- suppressWarnings(as.numeric(object$APGAR_5min))
  object$Apgar5_lt8 <- as.integer(is.finite(a5) & a5 < 8)
  save(object, file = file.path(out_base, "_shared/step03_imputation/D01_AfterMI_Data.RData"))
  cli::cli_alert_warning("已回补 Apgar5_lt8")
}

suppressPackageStartupMessages(library(openxlsx))
t1 <- read.xlsx(file.path(
  out_base,
  "_shared/step05_baseline_multiclass/Tables/Table 1-Own. Baseline characteristics of Preeclampsia.xlsx"
))
cli::cli_h2("Table1 onset 行")
print(t1[grepl("onset", t1[[1]], ignore.case = TRUE), 1:min(6L, ncol(t1))])
