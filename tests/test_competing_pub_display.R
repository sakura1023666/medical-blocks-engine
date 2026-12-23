#!/usr/bin/env Rscript
# 竞争风险发表展示：轨迹配色/图例序、CIF 轴、森林列头、基线单位、禁 CRRT 残留措辞
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", "/mnt/e/01block/01Block-new-Final")
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/competing_risk_pub.R"), local = FALSE)
source(file.path(root, "Blocks/47_competing_risk/14block_competing_baseline_quartile.R"), local = FALSE)

stopifnot(identical(
  .competing_traj_class_order(c("Increasing", "Decreasing", "Stable")),
  c("Decreasing", "Stable", "Increasing")
))
cols <- .competing_traj_class_colors(c("Decreasing", "Stable", "Increasing"))
stopifnot(identical(toupper(cols), c("#E16A86", "#50A315", "#009ADE")))
stopifnot(identical(
  .competing_cif_strata_levels(c("Stable", "Increasing", "Decreasing")),
  c("Decreasing", "Stable", "Increasing")
))
stopifnot(isFALSE(.competing_pub_want_embedded_title()))

stopifnot(identical(
  .competing_baseline_upgrade_row_label("Age, (median [IQR])"),
  "Age, years, (median [IQR])"
))
stopifnot(identical(
  .competing_baseline_upgrade_row_label("APSIII, (median [IQR])"),
  "APS III, points, (median [IQR])"
))
stopifnot(identical(
  .competing_baseline_upgrade_row_label("Platelet Count, K/uL, (median [IQR])"),
  "Platelet Count, K/uL, (median [IQR])"
))
stopifnot(grepl("mmHg", .competing_baseline_var_label("SBP", c(110, 120, 130, 140, 150, 160)), fixed = TRUE))
stopifnot(grepl("APS III", .competing_baseline_display_name("APSIII"), fixed = TRUE))

# 森林列头不再写 HR1/P1
tf <- tempfile(fileext = ".pdf")
on.exit(unlink(tf), add = TRUE)
tab <- data.frame(
  term = rep(c("Q2", "Q3", "Q4"), 3),
  model = rep(paste("Model", 1:3), each = 3),
  model_id = rep(1:3, each = 3),
  horizon = rep(c(7L, 14L, 28L), each = 9)[seq_len(9)],
  HR = 1.2, HR_low = 1.01, HR_high = 1.4, p = 0.03,
  stringsAsFactors = FALSE
)
# 上面 horizon 构造不完整，改为完整网格
tab <- expand.grid(
  term = c("Q2", "Q3", "Q4"),
  model_id = 1:3,
  horizon = c(7L, 14L, 28L),
  stringsAsFactors = FALSE
)
tab$model <- paste("Model", tab$model_id)
tab$HR <- 1.25
tab$HR_low <- 1.05
tab$HR_high <- 1.48
tab$p <- 0.012
.competing_pub_forest_lai(tab, "Figure 2. Association of GAR quartile with CRRT", tf)
txt <- if (nzchar(Sys.which("pdftotext"))) {
  paste(system2("pdftotext", c("-layout", tf, "-"), stdout = TRUE), collapse = "\n")
} else {
  ""
}
if (nzchar(txt)) {
  stopifnot(!grepl("HR1", txt, fixed = TRUE))
  stopifnot(!grepl("\\bP1\\b", txt))
  stopifnot(grepl("HR (95% CI)", txt, fixed = TRUE))
}

# CIF 轴标签 + 默认无内嵌 Figure 标题
set.seed(1)
n <- 80L
cif_dat <- data.frame(
  competing_time_28d = sample(1:28, n, replace = TRUE),
  competing_status_28d = sample(0:2, n, replace = TRUE),
  GAR_quartile = sample(paste0("Q", 1:4), n, replace = TRUE),
  stringsAsFactors = FALSE
)
tf2 <- tempfile(fileext = ".pdf")
on.exit(unlink(tf2), add = TRUE)
.competing_pub_cif_with_risk_table(
  cif_dat, "competing_time_28d", "competing_status_28d", "GAR_quartile",
  cause = 2L, horizon = 28, title = "Figure 4. CIF of mortality by GAR quartile",
  outfile = tf2
)
if (nzchar(Sys.which("pdftotext"))) {
  t2 <- paste(system2("pdftotext", c("-layout", tf2, "-"), stdout = TRUE), collapse = "\n")
  stopifnot(grepl("Days since ICU admission", t2, fixed = TRUE) ||
              (grepl("since ICU admission", t2, fixed = TRUE) && grepl("Days", t2, fixed = TRUE)))
  stopifnot(!grepl("Figure 4.", t2, fixed = TRUE))
  # 轴题不得夹在刻度数字中间（旧图是 "12 Days 16"）
  stopifnot(!grepl("[0-9][[:space:]]+Days[[:space:]]+[0-9]", t2))
}

# LMM BLUP 类均值须接近真随机效应，而不是被极端值拉动的逐人 OLS
if (requireNamespace("lme4", quietly = TRUE)) {
  set.seed(2)
  ids <- sprintf("S%02d", 1:40)
  long_sim <- do.call(rbind, lapply(ids, function(id) {
    day <- 1:8
    y <- 50 + as.numeric(sub("S", "", id)) / 10 - 0.4 * day + stats::rnorm(8, 0, 0.4)
    data.frame(ID = id, day = day, value = y, stringsAsFactors = FALSE)
  }))
  long_sim$value[1] <- 400
  traj_sim <- data.frame(
    ID = ids,
    trajectory = rep(c("Decreasing", "Stable"), each = 20),
    stringsAsFactors = FALSE
  )
  curves <- .competing_lmm_blup_class_curves(
    long_sim, traj_sim, id_col = "ID", day_col = "day",
    value_col = "value", traj_col = "trajectory"
  )
  stopifnot(!is.null(curves), !is.null(curves$Decreasing), !is.null(curves$Stable))
  stopifnot(max(curves$Decreasing$y, na.rm = TRUE) < 80)
  stopifnot(min(curves$Decreasing$y, na.rm = TRUE) > 30)
}

message("PASS test_competing_pub_display")
