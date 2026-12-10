#!/usr/bin/env Rscript
# AHF：MIMIC 纠钠速率敏感性（日钠序列；交付级 Table S33 + 可选 Figure S10）
#
#   Rscript run/trajectory_prognosis/supplement_ahf_sodium_correction_rate.R
#
# 定义（预先声明、敏感性）：入院后前 48h 内，相对第 1 个可用钠值的最大上升速率
#   rate_48h = max_t∈{2..min(3, available)} (Sodium_t − Sodium_1) / (t − 1)  (mmol/L per day)
# 缺失：无 day1 或无后续日值 → 不入模。不进入主调整集。

suppressPackageStartupMessages({
  options(warn = 1)
  library(survival)
  library(ggplot2)
})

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
source("R/utils.R")
source("R/pub_figure_export.R")

proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
sr <- file.path(proj, "summary_all")
tab_dir <- file.path(sr, "Tables")
fig_pdf <- file.path(sr, "Figures/pdf")
fig_md <- file.path(sr, "Figures/image_information")
internal <- file.path(sr, "_internal")
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)

.cov <- c("APSIII", "CHARLSON", "Weight", "HR")
.font <- tryCatch(resolve_plot_font_family(), error = function(e) "Liberation Serif")

.fmt_hr <- function(hr, lo, hi) {
  if (!all(is.finite(c(hr, lo, hi)))) return("NE")
  sprintf("%.3f (%.3f, %.3f)", hr, lo, hi)
}
.fmt_p <- function(p) {
  p <- suppressWarnings(as.numeric(p)[1])
  if (!is.finite(p)) return("—")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}

.write_tab <- function(df, path, title, footnotes = character()) {
  sci_xlsx_single_header_booktabs(
    filepath = path, title = title, df_body = df, footnotes = footnotes
  )
}

.calc_rate <- function(wide, prefix = "Sodium") {
  wide$subject_id <- as.character(wide$subject_id)
  # day 1–3
  c1 <- paste0(prefix, "_1")
  c2 <- paste0(prefix, "_2")
  c3 <- paste0(prefix, "_3")
  stopifnot(all(c(c1, c2, c3) %in% names(wide)))
  na1 <- suppressWarnings(as.numeric(wide[[c1]]))
  na2 <- suppressWarnings(as.numeric(wide[[c2]]))
  na3 <- suppressWarnings(as.numeric(wide[[c3]]))
  r12 <- (na2 - na1) / 1
  r13 <- (na3 - na1) / 2
  rate <- pmax(r12, r13, na.rm = FALSE)
  # if only one of r12/r13 finite, use that
  rate <- ifelse(is.finite(r12) & is.finite(r13), pmax(r12, r13),
                 ifelse(is.finite(r12), r12, ifelse(is.finite(r13), r13, NA_real_)))
  # require day1
  rate[!is.finite(na1)] <- NA_real_
  data.frame(
    subject_id = wide$subject_id,
    Sodium_day1 = na1,
    Sodium_day2 = na2,
    Sodium_day3 = na3,
    corr_rate_48h = rate,
    stringsAsFactors = FALSE
  )
}

cli::cli_h1("MIMIC 纠钠速率敏感性")

e <- new.env(parent = emptyenv())
load(file.path(sr, "Data/mimic/12_Sodium.RData"), envir = e)
.rate <- .calc_rate(e$index_df)

.cross <- utils::read.csv(file.path(internal, "cross_class_patient_level.csv"), stringsAsFactors = FALSE)
.cross$subject_id <- as.character(.cross$subject_id)

.d <- merge(.cross, .rate, by = "subject_id", all.x = TRUE)
.n_ok <- sum(is.finite(.d$corr_rate_48h))
cli::cli_alert_info("可算纠钠速率 n={(.n_ok)} / {nrow(.d)}")

.d$rate_z <- as.numeric(scale(.d$corr_rate_48h))
qs <- quantile(.d$corr_rate_48h, c(0.25, 0.5, 0.75), na.rm = TRUE)
.d$rate_q <- cut(
  .d$corr_rate_48h,
  breaks = c(-Inf, qs[1], qs[2], qs[3], Inf),
  labels = c("Q1 (slowest/lowest)", "Q2", "Q3", "Q4 (fastest/highest)"),
  include.lowest = TRUE
)

.fit_rows <- list()
.sub <- .d[is.finite(.d$corr_rate_48h) & complete.cases(.d[, c("surv_time", "surv_event", .cov)]), ]
rhs_cov <- paste(.cov, collapse = " + ")

# continuous per 1 mmol/L/day
f1 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ corr_rate_48h + ", rhs_cov)), data = .sub)
sm <- summary(f1)$coefficients
.fit_rows[[1]] <- data.frame(
  Model = "Continuous correction rate (per 1 mmol/L/day)",
  N = nrow(.sub), Events = sum(.sub$surv_event),
  `HR (95% CI)` = .fmt_hr(exp(sm[1, "coef"]), exp(sm[1, "coef"] - 1.96 * sm[1, "se(coef)"]),
                          exp(sm[1, "coef"] + 1.96 * sm[1, "se(coef)"])),
  P = .fmt_p(sm[1, "Pr(>|z|)"]),
  check.names = FALSE, stringsAsFactors = FALSE
)
# per SD
f2 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ rate_z + ", rhs_cov)), data = .sub)
sm2 <- summary(f2)$coefficients
.fit_rows[[2]] <- data.frame(
  Model = "Continuous correction rate (per 1 SD)",
  N = nrow(.sub), Events = sum(.sub$surv_event),
  `HR (95% CI)` = .fmt_hr(exp(sm2[1, "coef"]), exp(sm2[1, "coef"] - 1.96 * sm2[1, "se(coef)"]),
                          exp(sm2[1, "coef"] + 1.96 * sm2[1, "se(coef)"])),
  P = .fmt_p(sm2[1, "Pr(>|z|)"]),
  check.names = FALSE, stringsAsFactors = FALSE
)
# quartile vs Q1
.sub$rate_q <- factor(.sub$rate_q, levels = levels(.d$rate_q))
f3 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ rate_q + ", rhs_cov)), data = .sub)
sm3 <- summary(f3)$coefficients
for (i in seq_len(nrow(sm3))) {
  .fit_rows[[length(.fit_rows) + 1]] <- data.frame(
    Model = paste0("Quartile: ", rownames(sm3)[i], " vs Q1"),
    N = nrow(.sub), Events = sum(.sub$surv_event),
    `HR (95% CI)` = .fmt_hr(exp(sm3[i, "coef"]), exp(sm3[i, "coef"] - 1.96 * sm3[i, "se(coef)"]),
                            exp(sm3[i, "coef"] + 1.96 * sm3[i, "se(coef)"])),
    P = .fmt_p(sm3[i, "Pr(>|z|)"]),
    check.names = FALSE, stringsAsFactors = FALSE
  )
}
# adjusted for Sodium class
.sub$clsNa1 <- as.integer(as.character(.sub$class_Sodium) == "1")
f4 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ corr_rate_48h + clsNa1 + ", rhs_cov)), data = .sub)
sm4 <- summary(f4)$coefficients
.fit_rows[[length(.fit_rows) + 1]] <- data.frame(
  Model = "Rate per 1 mmol/L/day + Sodium class 1 + covariates",
  N = nrow(.sub), Events = sum(.sub$surv_event),
  `HR (95% CI)` = .fmt_hr(exp(sm4[1, "coef"]), exp(sm4[1, "coef"] - 1.96 * sm4[1, "se(coef)"]),
                          exp(sm4[1, "coef"] + 1.96 * sm4[1, "se(coef)"])),
  P = .fmt_p(sm4[1, "Pr(>|z|)"]),
  check.names = FALSE, stringsAsFactors = FALSE
)

.desc <- data.frame(
  Item = c(
    "Analytic N with computable 48h rate",
    "Excluded (missing day-1 or follow-up Na)",
    "Median rate (IQR), mmol/L per day",
    "Q1 / Q2 / Q3 / Q4 cutpoints"
  ),
  Value = c(
    format(.n_ok, big.mark = ","),
    format(nrow(.d) - .n_ok, big.mark = ","),
    sprintf("%.2f (%.2f, %.2f)", median(.d$corr_rate_48h, na.rm = TRUE),
            as.numeric(qs[1]), as.numeric(qs[3])),
    sprintf("%.2f / %.2f / %.2f", qs[1], qs[2], qs[3])
  ),
  stringsAsFactors = FALSE
)

.s33 <- dplyr::bind_rows(
  data.frame(Section = "Distribution", Model = .desc$Item, N = NA, Events = NA,
             `HR (95% CI)` = .desc$Value, P = "—", check.names = FALSE),
  cbind(Section = "Cox associations (28-day in-hospital death)", dplyr::bind_rows(.fit_rows))
)
.write_tab(
  .s33,
  file.path(tab_dir, "Table S33. Sodium correction rate sensitivity in the derivation cohort.xlsx"),
  "Table S33. Sodium correction rate sensitivity in the derivation cohort",
  footnotes = c(
    "Sensitivity only; not part of the primary adjustment set.",
    "Correction rate (48h): maximum of (Sodium_day2−Sodium_day1)/1 and (Sodium_day3−Sodium_day1)/2 when available; requires day-1 Sodium.",
    "Covariates: APSIII, CHARLSON, Weight, HR. Endpoint: admission-anchored 28-day in-hospital death.",
    "eICU not analysed in this table pending the same day-window / missingness rule lock used here."
  )
)
utils::write.csv(.d[, c("subject_id", "Sodium_day1", "Sodium_day2", "Sodium_day3", "corr_rate_48h", "rate_q")],
                 file.path(internal, "sodium_correction_rate_mimic.csv"), row.names = FALSE)

# simple forest of quartile HRs
.qrows <- dplyr::bind_rows(.fit_rows)
.qrows <- .qrows[grepl("^Quartile", .qrows$Model), ]
.parse <- function(s) {
  m <- regmatches(s, regexec("([0-9.]+) \\(([0-9.]+), ([0-9.]+)\\)", s))[[1]]
  if (length(m) < 4) return(c(NA, NA, NA))
  as.numeric(m[2:4])
}
if (nrow(.qrows)) {
  hv <- t(vapply(.qrows$`HR (95% CI)`, .parse, numeric(3)))
  .qrows$HR <- hv[, 1]; .qrows$lo <- hv[, 2]; .qrows$hi <- hv[, 3]
  .qrows$lab <- gsub("^Quartile: | vs Q1$", "", .qrows$Model)
  p <- ggplot(.qrows, aes(x = HR, y = reorder(lab, HR))) +
    geom_vline(xintercept = 1, linetype = 2, colour = "grey50") +
    geom_errorbar(aes(xmin = lo, xmax = hi), orientation = "y", width = 0.15, colour = "#1f4e79") +
    geom_point(size = 2.2, colour = "#1f4e79") +
    scale_x_log10() +
    labs(
      title = "Figure S10. Sodium correction-rate quartile HRs (MIMIC)",
      subtitle = "Q2–Q4 vs Q1; covariates APSIII + CHARLSON + Weight + HR",
      x = "HR (95% CI), log scale", y = NULL
    ) +
    theme_bw(base_family = .font) +
    theme(plot.title = element_text(size = 11, face = "bold"), panel.grid.minor = element_blank())
  ggsave(file.path(fig_pdf, "Figure S10. Sodium correction rate quartile associations.pdf"),
         p, width = 8.5, height = 3.8, device = grDevices::cairo_pdf, family = .font)
  writeLines(c(
    "# Figure S10. Sodium correction rate quartile associations",
    "",
    "## 图面说明",
    "MIMIC 发现集中，48 小时纠钠速率四分位（Q2–Q4 相对 Q1）与 28 天院内死亡的校正 HR 森林图。",
    paste0("图上标注：", paste(sprintf("%s HR=%.3f", .qrows$lab, .qrows$HR), collapse = "; "), "。"),
    "",
    "## 分析上下文",
    "- 暴露：纠钠速率四分位（敏感性定义见 Table S33）",
    "- 结局：入院锚定 28 天院内死亡",
    "- 数据库：MIMIC；不进入主调整集"
  ), file.path(fig_md, "Figure S10. Sodium correction rate quartile associations.md"))
}

cli::cli_alert_success("Table S33 / Figure S10 已写入 summary_all")
invisible(TRUE)
