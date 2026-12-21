#!/usr/bin/env Rscript
# Handle vs No-handle: displayed HR strings must separate when raw estimates differ.
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/competing_supp_fit.R"))
source(file.path(root, "R/competing_supp_xlsx.R"))

mk <- function(hr, lo, hi, p = 1e-8) {
  data.frame(
    method = "standard",
    model_id = 3L,
    horizon = 28L,
    term = "LD",
    HR = hr, HR_low = lo, HR_high = hi, p = p,
    stringsAsFactors = FALSE
  )
}

# Default 5-dp display collides; raw values differ.
a <- mk(1.000103075380, 1.000079823659, 1.000126327642)
b <- mk(1.000102167780, 1.000078538853, 1.000125797265)
stopifnot(identical(
  .competing_supp_fmt_hr_ci(a$HR, a$HR_low, a$HR_high),
  .competing_supp_fmt_hr_ci(b$HR, b$HR_low, b$HR_high)
))

sec_a <- .competing_supp_model_section_rows(
  a, method = "standard", model_ids = 3L, horizons = 28L,
  skeleton_vars = "LD", extra_note = "No handle extreme values (main analytic sample)"
)
sec_b <- .competing_supp_model_section_rows(
  b, method = "standard", model_ids = 3L, horizons = 28L,
  skeleton_vars = "LD", extra_note = "Handle extreme values"
)
chunks <- .competing_supp_separate_handle_display(
  list(sec_a, sec_b),
  list(attr(sec_a, "raw_cells"), attr(sec_b, "raw_cells")),
  list(
    list(method = "standard", extra_note = "No handle extreme values (main analytic sample)"),
    list(method = "standard", extra_note = "Handle extreme values")
  )
)
row_a <- chunks[[1]][[length(chunks[[1]])]]
row_b <- chunks[[2]][[length(chunks[[2]])]]
# Model 3 only → HR is column 2
stopifnot(!identical(row_a[[2]], row_b[[2]]))
stopifnot(grepl("^1\\.00010", row_a[[2]]) || grepl("^1\\.000103", row_a[[2]]))

# Identical raw estimates stay identical (no fake separation)
sec_c <- .competing_supp_model_section_rows(
  a, method = "standard", model_ids = 3L, horizons = 28L,
  skeleton_vars = "LD", extra_note = "Handle extreme values"
)
chunks2 <- .competing_supp_separate_handle_display(
  list(sec_a, sec_c),
  list(attr(sec_a, "raw_cells"), attr(sec_c, "raw_cells")),
  list(
    list(method = "standard", extra_note = "No handle extreme values"),
    list(method = "standard", extra_note = "Handle extreme values")
  )
)
ra <- chunks2[[1]][[length(chunks2[[1]])]][[2]]
rb <- chunks2[[2]][[length(chunks2[[2]])]][[2]]
stopifnot(identical(ra, rb))

# Rounding must not make a CI appear to include 1 when the unrounded interval excludes 1.
ci_cross <- .competing_supp_fmt_hr_ci(0.989, 0.986, 0.996)
stopifnot(!grepl("1\\.00\\)", ci_cross))
stopifnot(grepl("0\\.996\\)|0\\.9960\\)", ci_cross) || grepl("-0\\.996", ci_cross))

# Collapsed 2-dp bounds still expand.
ci_flat <- .competing_supp_fmt_hr_ci(1.00008, 1.00006, 1.00011)
stopifnot(!identical(
  sub(".*\\((.*)\\).*", "\\1", ci_flat),
  "1.00-1.00"
))

# P rounding must not cross 0.05 when the unrounded P is below 0.05.
p_edge <- .competing_supp_fmt_p(0.0497)
stopifnot(as.numeric(p_edge) < 0.05)
stopifnot(!identical(p_edge, "0.050"))

cat("OK test_competing_supp_handle_digits\n")
