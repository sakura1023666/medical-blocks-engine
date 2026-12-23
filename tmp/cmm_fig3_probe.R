root <- "E:/01block/01Block-new-Final"
setwd(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/ckm_block_helpers.R"))
.ckm76_source_helpers(root)
ck <- "G:/02block_result/71_CMM/cum_egdr_kmeans_v2/checkpoints/_shared/cmm"
base0 <- readRDS(file.path(ck, "baseline.rds"))
land0 <- readRDS(file.path(ck, "landmark.rds"))
asg <- cmm_assign_classes(base0, land0, list(seed = 2026, nstart = 25, force_k = 3))
base <- asg$base
base <- base[is.finite(base$time_base) & base$time_base > 0, , drop = FALSE]
land <- asg$land
land <- land[is.finite(land$time_land) & land$time_land > 0, , drop = FALSE]
cat("base N", nrow(base), "events", sum(base$event_base == 1), "\n")
cat("FU base median", sprintf("%.2f", stats::median(base$time_base)),
    " IQR", sprintf("%.2f-%.2f", stats::quantile(base$time_base, 0.25), stats::quantile(base$time_base, 0.75)), "\n")
cat("FU land median", sprintf("%.2f", stats::median(land$time_land)), "\n")
cat("base cum METS finite", sum(is.finite(base$cum_METS_IR)),
    " events", sum(base$event_base == 1 & is.finite(base$cum_METS_IR)), "\n")
cat("base cum FI finite", sum(is.finite(base$cum_FI)),
    " events", sum(base$event_base == 1 & is.finite(base$cum_FI)), "\n")
cat("base cum joint finite", sum(is.finite(base$cum_METS_IR_FI)),
    " events", sum(base$event_base == 1 & is.finite(base$cum_METS_IR_FI)), "\n")
cat("base METS class", sum(is.finite(base$METS_IR_Class)),
    " FI class", sum(is.finite(base$FI_Class)),
    " joint class", sum(is.finite(base$METS_IR_FI_Class)), "\n")
# Wave 2-3 events among paired
cat("base events wave? first wave col", "cmm_first_wave" %in% names(base), "\n")
if ("cmm_first_wave" %in% names(base)) {
  print(table(base$cmm_first_wave, useNA = "ifany"))
  paired <- is.finite(base$cum_METS_IR_FI)
  cat("W2-3 events among cum joint", sum(base$event_base == 1 & paired & base$cmm_first_wave %in% c(2, 3)), "\n")
  cat("W2-3 events overall", sum(base$event_base == 1 & base$cmm_first_wave %in% c(2, 3)), "\n")
}
cat("land IDs in base", sum(land$ID %in% base$ID), " land N", nrow(land), "\n")
