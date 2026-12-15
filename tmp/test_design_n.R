ae <- readRDS("/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/checkpoints/by_index/LAP/NHANES/step06_analysis_exclusion.rds")
d <- ae$ctx$data$mapped
if (is.null(d)) d <- ae$ctx$data$cleaned
cat("n=", nrow(d), "\n")
for (nm in c("SDMVPSU", "SDMVSTRA", "new_Weight", "WTMEC2YR", "WTSAF2YR")) {
  if (nm %in% names(d)) {
    x <- d[[nm]]
    if (is.numeric(x) || is.integer(x)) {
      cat(nm, "finite>0:", sum(is.finite(as.numeric(x)) & as.numeric(x) > 0),
          " NA:", sum(is.na(x)), "\n")
    } else {
      cat(nm, "non-NA:", sum(!is.na(x)), "\n")
    }
  } else cat(nm, "MISSING\n")
}
# design complete with WTMEC
ok <- is.finite(as.numeric(d$WTMEC2YR)) & as.numeric(d$WTMEC2YR) > 0
if ("SDMVPSU" %in% names(d)) ok <- ok & !is.na(d$SDMVPSU)
if ("SDMVSTRA" %in% names(d)) ok <- ok & !is.na(d$SDMVSTRA)
cat("WTMEC+design:", sum(ok), "\n")

# Look at Flowchart again and Table1 - maybe 45035 from a different intermediate
# Check if there's a saved design in CHARLS/NHANES step outputs
paths <- list.files(
  "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/by_index/【success】LAP/NHANES",
  pattern = "design|svy|Weight", recursive = TRUE, full.names = TRUE
)
print(head(paths, 20))

# Read attrition CSV for exact labels
att <- read.csv(
  "/home/user02/medical-blocks/P_BLOCK/studies/07_Diabetes_ml/by_index/【success】LAP/NHANES/step49_attrition_flowchart/Tables/Flowchart_attrition_nhanes.csv"
)
print(att)
