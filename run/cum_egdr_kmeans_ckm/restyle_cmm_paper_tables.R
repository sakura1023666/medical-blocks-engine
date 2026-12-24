#!/usr/bin/env Rscript
# 把 CMM 交付表改成文献三线表。数值来自现有 xlsx 与检查点，不重跑 Cox。

args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args) >= 1L) args[[1]] else "E:/01block/01Block-new-Final"
proj <- if (length(args) >= 2L) args[[2]] else "G:/02block_result/71_CMM/cum_egdr_kmeans_v2"
setwd(root)
source(file.path(root, "R/ckm_block_helpers.R"), local = FALSE)
.ckm76_source_helpers(root)

ck <- file.path(proj, "checkpoints/_shared/cmm")
base <- readRDS(file.path(ck, "baseline.rds"))
land <- readRDS(file.path(ck, "landmark.rds"))
pool <- readRDS(file.path(ck, "pool.rds"))
asg <- cmm_assign_classes(base, land, list())
base <- asg$base
land <- asg$land
land <- land[is.finite(land$METS_IR_Class) & is.finite(land$FI_Class) &
               is.finite(land$METS_IR_FI_Class), , drop = FALSE]
land <- land[is.finite(land$time_land) & land$time_land > 0, , drop = FALSE]
base <- base[is.finite(base$time_base) & base$time_base > 0, , drop = FALSE]

tab <- file.path(proj, "summary_results/Tables")
bak <- file.path(proj, "summary_results_delivery_workspace/tables_before_paper_style")
dir.create(bak, recursive = TRUE, showWarnings = FALSE)
orig <- list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)
for (fp in orig) {
  dest <- file.path(bak, basename(fp))
  if (!file.exists(dest)) file.copy(fp, dest, overwrite = FALSE)
}
# always restyle from the pre-style copies so a second run stays idempotent
for (fp in list.files(bak, pattern = "\\.xlsx$", full.names = TRUE)) {
  file.copy(fp, file.path(tab, basename(fp)), overwrite = TRUE)
}

assign(".cmm_table1_disease", cmm_disease_rows(base), envir = .GlobalEnv)
assign(".cmm_s3_spec", cmm_s3_paper(pool, base, land), envir = .GlobalEnv)

for (fp in list.files(tab, pattern = "\\.xlsx$", full.names = TRUE)) {
  if (grepl("^Table S[56]\\.", basename(fp))) {
    unlink(fp)
    next
  }
  flat <- cmm_read_flat_xlsx(fp)
  cmm_write_xlsx(flat$body, fp, flat$title)
  cat("styled", basename(fp), "\n")
}
cat("base", nrow(base), "land", nrow(land), "\n")
