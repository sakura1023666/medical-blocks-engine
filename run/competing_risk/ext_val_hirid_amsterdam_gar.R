#!/usr/bin/env Rscript
# 探索性外验：HiRID / AmsterdamUMCdb × GAR → 28d CRRT（竞争死亡）
# 不改动 MIMIC 【success】GAR / summary_results；结果写入项目 ext_val_* 目录
#
# 口径对齐提取 README：
#   gate_G1 & gate_G2；AM 另限 first_stay=1
#   event: 1=CRRT, 0=死亡, -1=删失；time_h 小时；截尾 28*24
#   HiRID 死亡时刻≈出科（区间删失近似）

suppressPackageStartupMessages({
  library(data.table)
  library(survival)
})
if (!requireNamespace("cmprsk", quietly = TRUE)) {
  stop("need cmprsk", call. = FALSE)
}

root <- "/mnt/e/01block/01Block-new-Final"
setwd(root)
source("R/utils.R", local = FALSE)
source("R/competing_risk_pub_finalize.R", local = FALSE)
pipeline_apply_pub_digits(list(pub_digits = competing_lai_pub_digits()))

proj <- "/mnt/g/02block_result/33_AKI/Competing_risk_CRRT_28d"
data_root <- file.path(proj, "data/ext_hirid_amsterdam")
out_root <- file.path(proj, "ext_val_hirid_amsterdam")
dir.create(file.path(out_root, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(out_root, "reports"), recursive = TRUE, showWarnings = FALSE)

H28 <- 28 * 24

.agegroup_mid <- function(x) {
  x <- as.character(x)
  # e.g. 60-69, 70-79, 18-39, 80+
  mid <- rep(NA_real_, length(x))
  m <- regexec("^([0-9]+)\\s*[-–]\\s*([0-9]+)", x)
  for (i in seq_along(x)) {
    hit <- regmatches(x[i], m[i])[[1]]
    if (length(hit) >= 3) {
      mid[i] <- (as.numeric(hit[2]) + as.numeric(hit[3])) / 2
    } else if (grepl("\\+$", x[i])) {
      mid[i] <- as.numeric(sub("\\+$", "", x[i])) + 5
    }
  }
  mid
}

.prepare_analytic <- function(db) {
  p08 <- file.path(data_root, db, "08_\u7eb3\u6392\u5224\u5b9a_\u5206\u6790\u96c6.csv")
  p01 <- file.path(data_root, db, "01_\u9759\u6001\u4fe1\u606f.csv")
  dt <- fread(p08, encoding = "UTF-8")
  setnames(dt, names(dt), gsub("^\ufeff", "", names(dt)))
  dt[, gate_G1 := as.integer(gate_G1)]
  dt[, gate_G2 := as.integer(gate_G2)]
  if ("first_stay" %in% names(dt)) {
    dt <- dt[as.integer(first_stay) == 1L]
  }
  dt <- dt[gate_G1 == 1L & gate_G2 == 1L]
  dt[, baseline_gar := as.numeric(baseline_gar)]
  dt <- dt[is.finite(baseline_gar)]
  # competing status at 28d from event/time_h (author coding)
  dt[, time_h := as.numeric(time_h)]
  dt[, event_raw := as.integer(event)]
  # clip
  dt[is.na(time_h) | time_h < 0, time_h := 0]
  dt[, time28 := pmin(time_h, H28)]
  # status: 1 CRRT, 2 death, 0 censor
  dt[, status := 0L]
  dt[event_raw == 1L & time_h <= H28, status := 1L]
  dt[event_raw == 0L & time_h <= H28, status := 2L]
  # if CRRT after 28d but coded event=1 → censor at 28
  dt[event_raw == 1L & time_h > H28, `:=`(status = 0L, time28 = H28)]
  dt[event_raw == 0L & time_h > H28, `:=`(status = 0L, time28 = H28)]
  dt[event_raw == -1L, `:=`(status = 0L, time28 = pmin(time_h, H28))]
  dt[, time_d := pmax(time28 / 24, 1 / 24)]
  # quartiles on analytic set
  qs <- quantile(dt$baseline_gar, probs = c(0, 0.25, 0.5, 0.75, 1), na.rm = TRUE, type = 7)
  dt[, Q := cut(baseline_gar, breaks = unique(qs), include.lowest = TRUE, labels = c("Q1", "Q2", "Q3", "Q4"))]
  # age
  st <- tryCatch(fread(p01, encoding = "UTF-8"), error = function(e) NULL)
  if (!is.null(st)) {
    setnames(st, names(st), gsub("^\ufeff", "", names(st)))
    if (identical(db, "HiRID") && "patientid" %in% names(st) && "id" %in% names(dt)) {
      st[, Age := as.numeric(age)]
      st[, Sex := as.character(sex)]
      dt[, id_chr := as.character(id)]
      st[, id_chr := as.character(patientid)]
      dt <- merge(dt, unique(st[, .(id_chr, Age, Sex)]), by = "id_chr", all.x = TRUE)
    } else if (identical(db, "AmsterdamUMCdb")) {
      idcol <- if ("id_admission" %in% names(st)) "id_admission" else "patientid"
      st[, Age := .agegroup_mid(agegroup)]
      st[, Sex := as.character(gender)]
      dt[, id_chr := as.character(id)]
      st[, id_chr := as.character(get(idcol))]
      dt <- merge(dt, unique(st[, .(id_chr, Age, Sex)]), by = "id_chr", all.x = TRUE)
    }
  }
  dt[, db := db]
  dt
}

.fit_fg_quartile <- function(dt, label) {
  d <- as.data.frame(dt[!is.na(Q) & is.finite(time_d)])
  d$Q <- factor(d$Q, levels = c("Q1", "Q2", "Q3", "Q4"))
  n <- nrow(d)
  n_crrt <- sum(d$status == 1L)
  n_death <- sum(d$status == 2L)
  rows <- list()
  # Model1 unadjusted
  f1 <- tryCatch(
    cmprsk::crr(ftime = d$time_d, fstatus = d$status, cov1 = model.matrix(~ Q, d)[, -1, drop = FALSE], failcode = 1, cencode = 0),
    error = function(e) e
  )
  # Model2 age
  f2 <- NULL
  if ("Age" %in% names(d) && sum(is.finite(d$Age)) >= 50L) {
    d2 <- d[is.finite(d$Age), , drop = FALSE]
    mm <- model.matrix(~ Q + Age, d2)[, -1, drop = FALSE]
    f2 <- tryCatch(
      cmprsk::crr(ftime = d2$time_d, fstatus = d2$status, cov1 = mm, failcode = 1, cencode = 0),
      error = function(e) e
    )
  }
  .pack <- function(fit, model) {
    if (inherits(fit, "error") || is.null(fit)) {
      return(data.frame(db = label, model = model, term = NA, HR = NA, lo = NA, hi = NA, p = NA,
                        n = n, n_crrt = n_crrt, n_death = n_death, note = conditionMessage(fit),
                        stringsAsFactors = FALSE))
    }
    co <- fit$coef
    se <- sqrt(diag(fit$var))
    nm <- names(co)
    data.frame(
      db = label, model = model, term = nm,
      HR = exp(co), lo = exp(co - 1.96 * se), hi = exp(co + 1.96 * se),
      p = 2 * pnorm(-abs(co / se)),
      n = n, n_crrt = n_crrt, n_death = n_death, note = "",
      stringsAsFactors = FALSE
    )
  }
  rbind(.pack(f1, "Model1_unadj"), .pack(f2, "Model2_Age"))
}

.message_n <- function(dt, label) {
  message(sprintf(
    "[%s] analytic=%d  CRRT28=%d  death28=%d  cens=%d  GAR median=%.1f (IQR %.1f–%.1f)",
    label, nrow(dt),
    sum(dt$status == 1L), sum(dt$status == 2L), sum(dt$status == 0L),
    median(dt$baseline_gar),
    quantile(dt$baseline_gar, 0.25), quantile(dt$baseline_gar, 0.75)
  ))
  print(dt[, .N, by = .(Q, status)][order(Q, status)])
}

am <- .prepare_analytic("AmsterdamUMCdb")
hi <- .prepare_analytic("HiRID")
.message_n(am, "AmsterdamUMCdb")
.message_n(hi, "HiRID")

res <- rbind(
  .fit_fg_quartile(am, "AmsterdamUMCdb"),
  .fit_fg_quartile(hi, "HiRID")
)
# format Lai 2dp
res$HR_fmt <- sprintf("%.2f (%.2f-%.2f)", res$HR, res$lo, res$hi)
res$p_fmt <- ifelse(is.na(res$p), NA_character_,
                    ifelse(res$p < 0.001, "<0.001", sprintf("%.3f", res$p)))

# MIMIC reference (from published Fig2 Model3 / Model1 Q4) for side-by-side
mimic_ref <- data.frame(
  db = "MIMIC_ref",
  model = c("Fig2_M1_Q4_28d", "Fig2_M3_Q4_28d", "Fig7_M3_Increasing_28d"),
  term = c("Q4", "Q4", "Increasing"),
  HR = c(1.35, 1.38, 1.72),
  lo = c(1.13, 1.14, 1.39),
  hi = c(1.63, 1.68, 2.13),
  p = c(0.001, 0.001, 0.001),
  n = 7187L, n_crrt = NA_integer_, n_death = NA_integer_,
  note = "from delivered Fig2/7 (not re-fit here)",
  HR_fmt = c("1.35 (1.13-1.63)", "1.38 (1.14-1.68)", "1.72 (1.39-2.13)"),
  p_fmt = c("0.001", "<0.001", "<0.001"),
  stringsAsFactors = FALSE
)

out_csv <- file.path(out_root, "Tables", "ExtVal_FineGray_GAR_quartile_CRRT28.csv")
fwrite(res, out_csv)
fwrite(mimic_ref, file.path(out_root, "Tables", "MIMIC_reference_HRs.csv"))

# markdown report
lines <- c(
  "# 探索性外验：HiRID / AmsterdamUMCdb（GAR → 28 天 CRRT）",
  "",
  "- 日期：自动生成；**不覆盖** MIMIC `summary_results`",
  "- 数据：`data/ext_hirid_amsterdam/`（自 34 `/home/ps/.../zc/静/out` 同步）",
  "- 分析集：`gate_G1 & gate_G2`；Amsterdam 另限 `first_stay=1`",
  "- 模型：Fine-Gray failcode=CRRT；Model1 未调整；Model2 = Age（Amsterdam 用 agegroup 组中值）",
  "- **未做** Race/完整 Model3（两库无 Race；合并症层缺失）",
  "- HiRID：死亡时刻=出科近似；GAR 可算样本薄（白蛋白覆盖低）",
  "",
  "## 分析集人数",
  "",
  sprintf("- AmsterdamUMCdb：n=%d，CRRT28=%d，death28=%d", nrow(am), sum(am$status == 1), sum(am$status == 2)),
  sprintf("- HiRID：n=%d，CRRT28=%d，death28=%d", nrow(hi), sum(hi$status == 1), sum(hi$status == 2)),
  sprintf("- MIMIC 交付分析集：n=7,187（对照）"),
  "",
  "## Fine-Gray Q4/Q3/Q2 vs Q1（CRRT）",
  "",
  "| db | model | term | HR (95% CI) | P | n | CRRT | death |",
  "|----|-------|------|-------------|---|---|------|-------|"
)
for (i in seq_len(nrow(res))) {
  r <- res[i, ]
  lines <- c(lines, sprintf(
    "| %s | %s | %s | %s | %s | %d | %d | %d |",
    r$db, r$model, r$term, r$HR_fmt, r$p_fmt, r$n, r$n_crrt, r$n_death
  ))
}
lines <- c(
  lines, "",
  "## MIMIC 对照（已交付 Fig2/7，非本脚本重算）",
  "",
  "| ref | HR (95% CI) |",
  "|-----|-------------|",
  "| Fig2 Model1 Q4 28d | 1.35 (1.13-1.63) |",
  "| Fig2 Model3 Q4 28d | 1.38 (1.14-1.68) |",
  "| Fig7 Model3 Increasing 28d | 1.72 (1.39-2.13) |",
  "",
  "## 解读要点",
  "",
  "1. Amsterdam 人数接近中期外验可用；HiRID 四分位每层约几十人，功效弱，阴性/宽 CI 预期内。",
  "2. 若 Amsterdam Q4 HR 与 MIMIC 同向且 CI 不跨 1，可考虑正式挂外验；否则主叙事仍以 MIMIC ± 轨迹为主。",
  "3. 轨迹外验：HiRID 白蛋白稀，README 建议轨迹主要看 Amsterdam；本脚本先报四分位。",
  ""
)
writeLines(enc2utf8(lines), file.path(out_root, "reports", "ext_val_quartile_summary.md"), useBytes = TRUE)

message("wrote ", out_csv)
print(res[, c("db", "model", "term", "HR_fmt", "p_fmt", "n", "n_crrt")])
