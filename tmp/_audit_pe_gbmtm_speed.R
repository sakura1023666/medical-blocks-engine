`%||%` <- function(a, b) if (is.null(a)) b else a
base <- "G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/Output/Joint_Trajectory_PE_Batch/by_unit/\u3010success\u3011SII_NLR"
g <- readRDS(file.path(base, "results/trajectories/gbmtm_SII_NLR.rds"))
cat("K_opt=", g$K_opt, "\n")
if (!is.null(g$fit_all)) {
  for (nm in names(g$fit_all)) {
    f <- g$fit_all[[nm]]
    cat(" K", nm,
        " AIC=", f$AIC %||% NA,
        " BIC=", f$BIC %||% NA,
        " ent=", f$entropy %||% NA,
        " min_avepp=", if (!is.null(f$avepp)) round(min(f$avepp, na.rm = TRUE), 3) else NA,
        " min_prop=", f$min_prop %||% NA, "\n")
  }
}

s2 <- list.files(file.path(base, "summary_results/Tables"), pattern = "S2", full.names = TRUE)
cat("S2:", s2, "\n")
if (length(s2) && requireNamespace("openxlsx", quietly = TRUE)) {
  print(openxlsx::read.xlsx(s2[[1]], colNames = TRUE))
}

cls <- read.csv(file.path(base, "results/trajectories/classes_SII_NLR.csv"),
                stringsAsFactors = FALSE)
cat("\nUnique class summary:\n")
print(unique(cls[, c("label", "n", "prop", "event_rate")]))

cox <- read.csv(file.path(base, "results/cox/cox_all_models.csv"), stringsAsFactors = FALSE)
cat("\nCox:\n"); print(cox)

sg <- read.csv(file.path(base, "results/subgroups/subgroup_forest.csv"),
               stringsAsFactors = FALSE)
cat("\nSubgroup nrow=", nrow(sg), "\n"); print(sg)

e <- new.env()
load("G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/data/master_wide.rds",
     envir = e)
df <- e$master
covs <- c("Age", "Primiparity", "Chronic_HTN", "CKD_history", "Autoimmune", "IVF",
          "Aspirin_adherence", "BMI", "Obesity", "MAP")
cat("\nMissing model covs:\n")
print(colSums(is.na(df[, covs, drop = FALSE])))
cat("Any NA whole df:", sum(is.na(df)), " ncol=", ncol(df), " nrow=", nrow(df), "\n")

# long obs count
if (!is.null(g$long)) cat("GBMTM long nrow=", nrow(g$long),
                          " ids=", length(unique(g$long$id)), "\n")
