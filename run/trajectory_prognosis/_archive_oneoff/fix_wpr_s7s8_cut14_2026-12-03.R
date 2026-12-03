#!/usr/bin/env Rscript
# One-off: align S7/S8 + piecewise CSV to derivation-optimal cut=14 (loglik scan).
suppressPackageStartupMessages({
  library(survival)
  library(dplyr)
})
root <- "/mnt/e/01block/01Block-new-Final"
setwd(root)
source("R/utils.R")
`%||%` <- function(a, b) if (is.null(a)) b else a

ix_root <- "/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177/by_index/\u3010success\u3011WPR"
tab_out <- file.path(ix_root, "summary_results/Tables")
proj_ck <- "/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177/checkpoints/by_index/WPR"

.sci <- NULL
for (nm in c("sci_xlsx_double_header_booktabs", ".sci_xlsx_double_header_booktabs")) {
  if (exists(nm, mode = "function", inherits = TRUE)) {
    .sci <- get(nm, mode = "function", inherits = TRUE)
    break
  }
}
if (!is.function(.sci)) stop("missing sci_xlsx_double_header_booktabs")

# --- S7 from MIMIC checkpoint (optimal cut=14) ---
m <- readRDS(file.path(proj_ck, "mimic/trajectory_piecewise_cox.rds"))
hr_m <- m$ctx$results$trajectory_piecewise_cox$tables$WPR
stopifnot(!is.null(hr_m), identical(as.integer(hr_m$cut[1]), 14L))
utils::write.csv(hr_m, file.path(ix_root, "mimic/Tables/Table_Piecewise_Cox_By_Class.csv"), row.names = FALSE)

cut_v <- 14L
ref_v <- 1L
lab_early <- "(0,14]"
lab_late <- "(14,28]"
s7 <- data.frame(
  `Trajectory class` = c("Class 1 (Reference)", as.character(hr_m$class_label)),
  check.names = FALSE, stringsAsFactors = FALSE
)
s7[[lab_early]] <- c("1 (Reference)", as.character(hr_m[[lab_early]]))
s7[[lab_late]] <- c("1 (Reference)", as.character(hr_m[[lab_late]]))
.h1 <- c("Trajectory class", "HR (95% CI)", "HR (95% CI)")
.h2 <- c("", lab_early, lab_late)
.sci(
  filepath = file.path(tab_out, "Table S7. Time-dependent HR for trajectory classes in the derivation cohort.xlsx"),
  title = "Table S7. Time-dependent HR for trajectory classes in the derivation cohort",
  df_body = s7, h1 = .h1, h2 = .h2,
  footnotes = c(
    "Piecewise Cox on derivation cohort; cut selected by maximum partial log-likelihood scan (days 2-27).",
    sprintf(
      "Locked cutpoint = %s days; reference = Class %s; outcome = admission-anchored 28-day mortality.",
      cut_v, ref_v
    )
  )
)
message("S7 OK cut=", cut_v)

# --- S8: refit eICU locked to cut=14 ---
.asg_cands <- c(
  file.path(ix_root, "eicu/step16_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_WPR.csv"),
  file.path(ix_root, "eicu/step15_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_WPR.csv"),
  file.path(ix_root, "eicu/step14_trajectory_lcmm_external_validate/Tables/LCMM/Table_LCMM_Assignment_External_WPR.csv")
)
.asg_cands <- .asg_cands[file.exists(.asg_cands)]
stopifnot(length(.asg_cands) > 0)
.sc <- vapply(.asg_cands, function(f) {
  a <- tryCatch(utils::read.csv(f, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(a) || !"trajectory_class" %in% names(a)) return(-Inf)
  mx <- suppressWarnings(max(as.integer(a$trajectory_class), na.rm = TRUE))
  base <- as.numeric(file.mtime(f))
  if (is.finite(mx) && identical(as.integer(mx), 4L)) base + 1e12 else base
}, numeric(1))
.asg_path <- .asg_cands[[which.max(.sc)]]
asg <- utils::read.csv(.asg_path, stringsAsFactors = FALSE)
asg$subject_id <- as.character(asg$subject_id)
asg <- asg[is.finite(asg$trajectory_class), , drop = FALSE]
message("assignment=", .asg_path, " n=", nrow(asg), " max class=", max(asg$trajectory_class))

e_ck <- readRDS(file.path(proj_ck, "eicu/trajectory_piecewise_cox.rds"))
.e <- e_ck$ctx$data$imputed %||% e_ck$ctx$data$cleaned
stopifnot(is.data.frame(.e))
idc <- if ("subject_id" %in% names(.e)) "subject_id" else if ("ID" %in% names(.e)) "ID" else names(.e)[1]
.e$subject_id <- as.character(.e[[idc]])
# drop stale class column so assignment CSV wins (avoid .x/.y / NULL collision)
if ("trajectory_class" %in% names(.e)) .e$trajectory_class <- NULL
.event01 <- function(x) {
  xs <- trimws(as.character(x))
  dplyr::case_when(
    xs %in% c("1", "Non-survivor", "Dead", "dead", "Yes", "TRUE") ~ 1L,
    xs %in% c("0", "Survivor", "Alive", "alive", "No", "FALSE") ~ 0L,
    TRUE ~ suppressWarnings(as.integer(xs))
  )
}
.e2 <- merge(.e, asg[, c("subject_id", "trajectory_class")], by = "subject_id")
.e2$event <- .event01(.e2$survival_28d)
.e2$time <- if ("survival_time_28d" %in% names(.e2)) {
  pmin(as.numeric(.e2$survival_time_28d), 28)
} else {
  28
}
.e2 <- .e2[is.finite(.e2$time) & .e2$time > 0 & !is.na(.e2$trajectory_class), ]
.e2$trajectory_class <- as.integer(.e2$trajectory_class)
.e2 <- .e2[is.finite(.e2$trajectory_class), ]
.e2$class <- factor(.e2$trajectory_class, levels = sort(unique(.e2$trajectory_class)))
if (!"1" %in% levels(.e2$class)) {
  stop("S8: Class 1 absent after merge; levels=", paste(levels(.e2$class), collapse = ","))
}
.e2$class <- stats::relevel(.e2$class, ref = "1")
message("S8 class levels=", paste(levels(.e2$class), collapse = ","), " n=", nrow(.e2))
d1 <- .e2
d1$event1 <- as.integer(d1$event == 1L & d1$time <= cut_v)
d1$time1 <- pmin(d1$time, cut_v)
d2 <- .e2[.e2$time > cut_v, ]
d2$event2 <- d2$event
d2$time2 <- d2$time - cut_v
fit1 <- coxph(Surv(time1, event1) ~ class, data = d1)
fit2 <- coxph(Surv(time2, event2) ~ class, data = d2)
.fmt_hr <- function(hr, lo, hi) sprintf("%.2f (%.2f, %.2f)", hr, lo, hi)
.cell <- function(fit, cl) {
  co <- summary(fit)$conf.int
  rn <- grep(paste0("class", cl, "$"), rownames(co))
  if (!length(rn)) return("NE")
  .fmt_hr(co[rn, 1], co[rn, 3], co[rn, 4])
}
lev <- setdiff(levels(.e2$class), "1")
s8 <- do.call(rbind, lapply(lev, function(cl) {
  data.frame(
    `Trajectory class` = paste0("Class ", cl, " (ref = Class 1)"),
    a = .cell(fit1, cl),
    b = .cell(fit2, cl),
    check.names = FALSE, stringsAsFactors = FALSE
  )
}))
names(s8) <- c("Trajectory class", lab_early, lab_late)
.ref8 <- data.frame(`Trajectory class` = "Class 1 (Reference)", check.names = FALSE, stringsAsFactors = FALSE)
.ref8[[lab_early]] <- "1 (Reference)"
.ref8[[lab_late]] <- "1 (Reference)"
s8 <- rbind(.ref8, s8)

hr_e <- data.frame(
  Index = "WPR",
  class = lev,
  class_label = paste0("Class ", lev, " (ref = Class 1)"),
  dataset = "eICU-CRD",
  cut = cut_v,
  ref_class = 1L,
  check.names = FALSE,
  stringsAsFactors = FALSE
)
hr_e[[lab_early]] <- vapply(lev, function(cl) .cell(fit1, cl), character(1))
hr_e[[lab_late]] <- vapply(lev, function(cl) .cell(fit2, cl), character(1))
utils::write.csv(hr_e, file.path(ix_root, "eicu/Tables/Table_Piecewise_Cox_By_Class.csv"), row.names = FALSE)

.sci(
  filepath = file.path(tab_out, "Table S8. Time-dependent HR for trajectory classes in the validation cohort.xlsx"),
  title = "Table S8. Time-dependent HR for trajectory classes in the validation cohort",
  df_body = s8, h1 = .h1, h2 = .h2,
  footnotes = c(
    sprintf("Cutpoint locked to derivation (%s d); reference = Class 1.", cut_v),
    sprintf(
      "n = %s; events = %s; outcome = admission-anchored 28-day mortality.",
      format(nrow(.e2), big.mark = ","), sum(.e2$event == 1L)
    )
  )
)
message("S8 OK n=", nrow(.e2), " events=", sum(.e2$event == 1L))
print(s7)
print(s8)
