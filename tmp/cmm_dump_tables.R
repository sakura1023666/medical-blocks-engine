library(openxlsx)
sr <- "G:/02block_result/71_CMM/cum_egdr_kmeans_v2/summary_results/Tables"
dump <- function(fn, n = 12) {
  p <- file.path(sr, fn)
  d <- read.xlsx(p, colNames = FALSE)
  cat("\n==== ", fn, " rows=", nrow(d), " cols=", ncol(d), " ====\n", sep = "")
  print(utils::head(d, n), right = FALSE)
}
dump("Table 1. Baseline characteristics by incident CMM.xlsx", 18)
d1 <- read.xlsx(file.path(sr, "Table 1. Baseline characteristics by incident CMM.xlsx"), colNames = FALSE)
cat("\n-- Table1 tail --\n")
print(utils::tail(d1, 18), right = FALSE)
dump("Table 2. Cox associations of baseline and cumulative indices.xlsx", 8)
dump("Table 3. Cox associations of two-wave profiles.xlsx", 14)
dump("Table 4. Stratified associations of METS-IR-FI.xlsx", 10)
dump("Table 5. Exploratory discrimination and NRI.xlsx", 10)
dump("Table 6. Sensitivity analyses.xlsx", 10)
files <- list.files(sr, pattern = "xlsx$", full.names = TRUE)
for (f in files) {
  d <- read.xlsx(f, colNames = FALSE)
  txt <- paste(unlist(d), collapse = " ")
  m <- gregexpr("[A-Za-z]+_[A-Za-z0-9]+", txt)[[1]]
  if (m[1] != -1) cat("UNDERSCORE", basename(f), "\n")
}
base <- readRDS("G:/02block_result/71_CMM/cum_egdr_kmeans_v2/checkpoints/_shared/cmm/baseline.rds")
base <- base[is.finite(base$time_base) & base$time_base > 0, ]
cat("\nTIME SUMMARY\n")
print(summary(base$time_base))
print(summary(base$time_base[base$event_base == 1]))
cat("events by year bin\n")
print(table(cut(base$time_base[base$event_base == 1], c(0, 2, 4, 6, 7, 8, 10, 20))))
cat("n analysis", nrow(base), " events", sum(base$event_base == 1), "\n")
