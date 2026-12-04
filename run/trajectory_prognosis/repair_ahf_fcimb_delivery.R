#!/usr/bin/env Rscript
# AHF Sodium + eGFR 发表面返工：流程图 / Fig S2 / 去 los+WPR 表 / Methods
#   Rscript run/trajectory_prognosis/repair_ahf_fcimb_delivery.R
#   Rscript run/trajectory_prognosis/repair_ahf_fcimb_delivery.R --skip-weibull
#   Rscript run/trajectory_prognosis/repair_ahf_fcimb_delivery.R --index Sodium

suppressPackageStartupMessages({ options(warn = 1) })
.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    d <- dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
    if (basename(d) == "trajectory_prognosis")
      normalizePath(file.path(d, "..", ".."), winslash = "/")
    else normalizePath(getwd(), winslash = "/")
  } else normalizePath(getwd(), winslash = "/")
}
setwd(.root)
Sys.setenv(SMOKE_NO_FEISHU = "1", MEDICAL_BLOCKS_AUTO_PUB_QC = "0", AHF_TRAJ_COHORT = "intersect_ge3")

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}
skip_weibull <- "--skip-weibull" %in% .args
ix_only <- .get("--index", "")
indices <- if (nzchar(ix_only)) ix_only else c("Sodium", "eGFR")
proj <- .get("--proj", "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3")
if (!dir.exists(proj))
  proj <- "G:/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"

rbin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
py <- Sys.which("python3")
.run <- function(cmd, args) {
  cli::cli_h2("{basename(cmd)} {paste(args, collapse=' ')}")
  st <- system2(cmd, args = args, stdout = TRUE, stderr = TRUE)
  if (length(st)) cat(paste(utils::tail(st, 40), collapse = "\n"), "\n")
  invisible(st)
}

for (ix in indices) {
  cli::cli_h1("Repair {ix}")
  ng <- 2L
  out_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))

  if (!isTRUE(skip_weibull)) {
    # MIMIC：补 Day1–2
    .run(rbin, c(
      "--vanilla", file.path(.root, "run/trajectory_prognosis/append_ahf_weibull_landmarks.R"),
      "--index", ix, "--proj", proj, "--db", "mimic", "--landmarks", "1,2", "--ng", as.character(ng)
    ))
    # eICU：全量 1:14（原先常缺 CSV）
    .run(rbin, c(
      "--vanilla", file.path(.root, "run/trajectory_prognosis/append_ahf_weibull_landmarks.R"),
      "--index", ix, "--proj", proj, "--db", "eicu", "--landmarks", "1:14",
      "--ng", as.character(ng), "--full"
    ))
  }

  # 表：去 hosp/icu los + 暴露改本指标
  .run(rbin, c(
    "--vanilla", file.path(.root, "run/trajectory_prognosis/rebuild_wpr_fcimb_tables.R"),
    "--index", ix, "--proj", proj, "--covs", "APSIII,CHARLSON,Weight,HR"
  ))
  .run(rbin, c(
    "--vanilla", file.path(.root, "run/trajectory_prognosis/rebuild_wpr_s7s11_rubin.R"),
    "--index", ix, "--proj", proj, "--covs", "APSIII,CHARLSON,Weight,HR"
  ))

  # 图 S1 / S2 / S3
  if (nzchar(py)) {
    .run(py, c(
      file.path(.root, "run/trajectory_prognosis/redraw_ahf_fig_s1_fcimb_style.py"),
      "--index", ix, "--proj", proj
    ))
    .run(py, c(
      file.path(.root, "run/trajectory_prognosis/redraw_wpr_fig_s2_fcimb_style.py"),
      "--index", ix, "--proj", proj
    ))
    .run(py, c(
      file.path(.root, "run/trajectory_prognosis/redraw_wpr_fig_s3_fcimb_contour.py"),
      "--index", ix, "--proj", proj
    ))
  }

  # 清理错误旧流程图残留名；in-hospital→28-day 表名
  .pdf <- file.path(out_root, "summary_results/Figures/pdf")
  .tab <- file.path(out_root, "summary_results/Tables")
  for (role in c("derivation", "validation")) {
    num <- if (identical(role, "derivation")) "S9" else "S10"
    hosp <- file.path(
      .tab,
      sprintf("Table %s. Associations between %s exposure metrics and in-hospital mortality in the %s cohort.xlsx",
              num, ix, role)
    )
    d28 <- file.path(
      .tab,
      sprintf("Table %s. Associations between %s exposure metrics and 28-day mortality in the %s cohort.xlsx",
              num, ix, role)
    )
    if (file.exists(hosp) && !file.exists(d28)) file.rename(hosp, d28) else if (file.exists(hosp)) unlink(hosp)
  }

  .run(rbin, c(
    "--vanilla", file.path(.root, "run/trajectory_prognosis/finalize_fcimb_summary_delivery.R"),
    "--dir", file.path(out_root, "summary_results"),
    "--index", ix, "--client", "黄世杰", "--no-date", "--ng", as.character(ng)
  ))
}

cli::cli_alert_success("AHF repair 完成：{paste(indices, collapse=', ')}")
