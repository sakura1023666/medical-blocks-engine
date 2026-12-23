root <- "E:/01block/01Block-new-Final"
setwd(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/ckm_block_helpers.R"))
.ckm76_source_helpers(root)
ck <- "G:/02block_result/71_CMM/cum_egdr_kmeans_v2/checkpoints/_shared/cmm"
base0 <- readRDS(file.path(ck, "baseline.rds"))
land0 <- readRDS(file.path(ck, "landmark.rds"))
pool <- readRDS(file.path(ck, "pool.rds"))
asg <- cmm_assign_classes(base0, land0, list(seed = 2026, nstart = 25, force_k = 3))
base <- asg$base
land <- asg$land
land <- land[is.finite(land$METS_IR_Class) & is.finite(land$FI_Class) &
               is.finite(land$METS_IR_FI_Class), , drop = FALSE]
land <- land[is.finite(land$time_land) & land$time_land > 0, , drop = FALSE]
base <- base[is.finite(base$time_base) & base$time_base > 0, , drop = FALSE]
cat("analysis base", nrow(base), "events", sum(base$event_base == 1), "\n")
cat("analysis land", nrow(land), "events", sum(land$event_land == 1), "\n")
cov1 <- cmm_model_covars("m1")
cov2 <- cmm_model_covars("m2")
for (lab in c("crude", "m1", "m2")) {
  cov <- cmm_model_covars(lab)
  db <- cmm_complete(base, c("time_base", "event_base", "METS_IR_w1", cov))
  dl <- cmm_complete(land, c("time_land", "event_land", "cum_METS_IR", cov))
  cat(sprintf("base %s N=%d events=%d\n", lab, nrow(db), sum(db$event_base == 1)))
  cat(sprintf("land %s N=%d events=%d\n", lab, nrow(dl), sum(dl$event_land == 1)))
}
# class models
for (lab in c("crude", "m1", "m2")) {
  cov <- cmm_model_covars(lab)
  dl <- cmm_complete(land, c("time_land", "event_land", "METS_IR_FI_Class", cov))
  cat(sprintf("land class %s N=%d events=%d\n", lab, nrow(dl), sum(dl$event_land == 1)))
}
# Table 1 available-case
vars <- c("METS_IR_w3", "FI_w3", "METS_IR_FI_w3", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI")
for (v in vars) {
  cat(sprintf("T1 %s available overall=%d no=%d yes=%d\n", v,
              sum(is.finite(base[[v]])),
              sum(is.finite(base[[v]]) & base$event_base != 1),
              sum(is.finite(base[[v]]) & base$event_base == 1)))
}
cat("FI class missing", sum(is.na(base$FI_Class)), " METS class missing", sum(is.na(base$METS_IR_Class)),
    " joint class missing", sum(is.na(base$METS_IR_FI_Class)), "\n")
cat("paired FI w3", sum(is.finite(base$FI_w1) & is.finite(base$FI_w3)),
    " paired METS", sum(is.finite(base$METS_IR_w1) & is.finite(base$METS_IR_w3)), "\n")
# missing categorical
vars_k <- c("Gender", "Marital", "Residence", "Education", "Smoke", "Drink",
            "Hypertension", "Liver_disease", "Kidney_disease", "Dyslipidemia",
            "Glucose_lowering", "Antihypertensive", "Lipid_lowering")
for (v in vars_k) {
  miss <- sum(is.na(base[[v]]) | as.character(base[[v]]) %in% c("", "NA"))
  cat(sprintf("miss %s %d (%.1f%%)\n", v, miss, 100 * miss / nrow(base)))
}
cat("median FU base", stats::median(base$time_base, na.rm = TRUE), "\n")
cat("median FU land", stats::median(land$time_land, na.rm = TRUE), "\n")
# kmeans N
cat("kmeans land N METS", sum(is.finite(land$METS_IR_w1) & is.finite(land$METS_IR_w3)), "\n")
# Fig3 panel N
m <- merge(base, land[, c("ID", "cum_METS_IR", "cum_FI", "cum_METS_IR_FI",
                          "METS_IR_Class", "FI_Class", "METS_IR_FI_Class")],
           by = "ID", suffixes = c("", "_L"))
for (v in c("cum_METS_IR", "cum_FI", "cum_METS_IR_FI")) {
  if (paste0(v, "_L") %in% names(m)) m[[v]] <- m[[paste0(v, "_L")]]
}
cat("fig3 merge N", nrow(m), "events", sum(m$event_base == 1), "\n")
cat("fig3 wave1 tert METS N", sum(!is.na(cmm_tertile(m$METS_IR_w1))), "\n")
cat("fig3 cum tert METS N", sum(!is.na(cmm_tertile(m$cum_METS_IR))), "\n")
cat("fig3 class METS N", sum(!is.na(m$METS_IR_Class)), "\n")
# FI flag on after box1
flag <- function(x) x %in% c(TRUE, "True", "TRUE", 1, "1")
keep <- !flag(pool$flag_cmm_w1) & !flag(pool$flag_insuff_literal)
cat("pool", nrow(pool), "after box1", sum(keep), "fi insuff after box1",
    sum(keep & flag(pool$flag_fi_insuff)), "\n")
# Model2 missing drivers
for (v in cov2) {
  cat(sprintf("m2 miss base %s %d\n", v, sum(is.na(base[[v]]))))
}
# ROC N
roc_m <- base[is.finite(base$cum_METS_IR_FI) & is.finite(base$METS_IR_w1), ]
cat("roc complete-ish", nrow(roc_m), "events", sum(roc_m$event_base == 1), "\n")
# median cum on landmark vs table1
cat("median cum METS-IR-FI land", stats::median(land$cum_METS_IR_FI, na.rm = TRUE),
    " table1 available", stats::median(base$cum_METS_IR_FI, na.rm = TRUE), "\n")
cat("kmeans class sizes land FI\n")
print(table(land$FI_Class, useNA = "ifany"))
