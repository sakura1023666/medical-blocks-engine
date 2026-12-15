#!/usr/bin/env python3
from pathlib import Path

p = Path("/home/user02/medical-blocks/engine/Blocks/18_subgroup/02block_subgroup_incidence.R")
t = p.read_text(encoding="utf-8")
needle = 'label = "subgroup_incidence"'
block = '''  data_imp <- as.data.frame(data_imp)
  # NHANES / survey-weighted: align subgroup N to Table1 / Fig1 analytic set
  if (!exists("pipeline_align_survey_analytic_rows", mode = "function")) {
    .er <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
    if (!nzchar(.er)) .er <- as.character((cfg$project$root %||% getwd())[1L])
    .p <- file.path(.er, "R", "nhanes_survey_weight.R")
    if (!file.exists(.p)) .p <- file.path(getwd(), "R", "nhanes_survey_weight.R")
    if (file.exists(.p)) suppressWarnings(source(.p, local = FALSE))
  }
  if (exists("pipeline_align_survey_analytic_rows", mode = "function")) {
    data_imp <- pipeline_align_survey_analytic_rows(
      data_imp, ctx = ctx, cfg = cfg, label = "subgroup_incidence"
    )
  }
'''
# Replace from as.data.frame through either existing short patch or blank+log_idx
import re
pat = re.compile(
    r'  data_imp <- as\.data\.frame\(data_imp\)\n'
    r'(?:  # NHANES.*?\n(?:  .*\n)*?)?'
    r'\n*  log_idx <- cfg\$logistic\$index_var',
    re.S,
)
m = pat.search(t)
if not m:
    raise SystemExit("pattern not found")
t2 = pat.sub(block + "\n  log_idx <- cfg$logistic$index_var", t, count=1)
p.write_text(t2, encoding="utf-8")
print("rewrote align block OK")
