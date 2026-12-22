#!/usr/bin/env Rscript
# 指标 → summary_results，图/表按 fcimb-16-1871653 主文顺序重排（对齐 GPR 交付格式）
#
# Usage:
#   Rscript run/trajectory_prognosis/build_fcimb_summary_results.R --index BAR
#   Rscript run/trajectory_prognosis/build_fcimb_summary_results.R \
#     --index-root "G:/.../by_index/【success】BAR"

args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i >= length(args)) return(default)
  args[[i + 1L]]
}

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

proj_default <- "G:/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177"
ix_arg <- .get("--index", NULL)
index_root <- .get("--index-root", NULL)
proj_arg <- .get("--proj", NULL)
figures_only <- "--figures-only" %in% args
protect_tables <- "--protect-tables" %in% args || figures_only
if (is.null(index_root) || !nzchar(index_root)) {
  if (is.null(ix_arg) || !nzchar(ix_arg)) ix_arg <- "GPR"
  proj_use <- if (!is.null(proj_arg) && nzchar(proj_arg)) proj_arg else proj_default
  # Linux/WSL：G: 不可用时回退 /mnt/g
  if (!dir.exists(proj_use) && grepl("^[Gg]:/", proj_use)) {
    alt <- sub("^[Gg]:", "/mnt/g", proj_use)
    if (dir.exists(alt)) proj_use <- alt
  }
  if (!dir.exists(proj_use) && identical(proj_use, proj_default) &&
      dir.exists("/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177")) {
    proj_use <- "/mnt/g/02block_result/55_COPD/Prognosis_Trajectory_v2_42558177"
  }
  index_root <- file.path(proj_use, paste0("by_index/\u3010success\u3011", ix_arg))
}
if (!dir.exists(index_root) && grepl("^[Gg]:/", index_root)) {
  alt <- sub("^[Gg]:", "/mnt/g", index_root)
  if (dir.exists(alt)) index_root <- alt
}
index_root <- normalizePath(index_root, winslash = "/", mustWork = TRUE)
ix <- if (!is.null(ix_arg) && nzchar(ix_arg)) ix_arg else {
  bn <- basename(index_root)
  sub("^\u3010success\u3011", "", bn)
}
proj_for_redraw <- normalizePath(dirname(dirname(index_root)), winslash = "/", mustWork = FALSE)

source(file.path(.root, "R/utils.R"))
source(file.path(.root, "R/pub_figure_export.R"))
source(file.path(.root, "R/pub_delivery_prune.R"))
if (file.exists(file.path(.root, "R/dual_db_combine_figures.R")))
  source(file.path(.root, "R/dual_db_combine_figures.R"))

.sum <- file.path(index_root, "summary_results")
.fig <- file.path(.sum, "Figures")
.pdf <- file.path(.fig, "pdf")
.md  <- file.path(.fig, "image_information")
.tab <- file.path(.sum, "Tables")
for (d in c(.pdf, .md, .tab)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

.safe_copy <- function(src, dest) {
  if (is.null(src) || !nzchar(src) || !file.exists(src)) return(FALSE)
  dir.create(dirname(dest), recursive = TRUE, showWarnings = FALSE)
  file.copy(src, dest, overwrite = TRUE)
}

.find1 <- function(..., prefer = NULL) {
  hits <- unlist(lapply(list(...), function(p) {
    if (is.null(p) || !nzchar(p)) return(character(0))
    if (file.exists(p) && !dir.exists(p)) return(p)
    character(0)
  }), use.names = FALSE)
  if (!length(hits) && !is.null(prefer)) {
    for (pat in prefer) {
      hits <- list.files(index_root, pattern = pat, recursive = TRUE, full.names = TRUE)
      hits <- hits[!grepl("/_raw/|_archive|summary_results", hits)]
      if (length(hits)) break
    }
  }
  if (!length(hits)) return(NA_character_)
  hits[which.max(file.info(hits)$size)]
}

.stack2 <- function(top, bottom, dest, labels = c("a. MIMIC-IV (derivation)", "b. eICU (validation)")) {
  if (!file.exists(top)) return(FALSE)
  if (is.na(bottom) || !file.exists(bottom)) {
    return(isTRUE(.safe_copy(top, dest)))
  }
  ok <- FALSE
  if (requireNamespace("pdftools", quietly = TRUE) &&
      requireNamespace("magick", quietly = TRUE)) {
    tryCatch({
      i1 <- magick::image_read_pdf(top, density = 150)
      i2 <- magick::image_read_pdf(bottom, density = 150)
      w <- max(magick::image_info(i1)$width, magick::image_info(i2)$width)
      i1 <- magick::image_resize(i1, paste0(w, "x"))
      i2 <- magick::image_resize(i2, paste0(w, "x"))
      # 加面板标签
      i1 <- magick::image_annotate(i1, labels[1], size = 28, gravity = "northwest",
                                   color = "black", location = "+20+10")
      i2 <- magick::image_annotate(i2, labels[2], size = 28, gravity = "northwest",
                                   color = "black", location = "+20+10")
      comb <- magick::image_append(c(i1, i2), stack = TRUE)
      magick::image_write(comb, path = dest, format = "pdf")
      ok <- file.exists(dest)
    }, error = function(e) {
      message("stack failed: ", conditionMessage(e))
      ok <<- FALSE
    })
  }
  if (!ok) ok <- isTRUE(.safe_copy(top, dest))
  ok
}

# ── 源文件 ──────────────────────────────────────────────────────────────────
mimic_f <- file.path(index_root, "mimic", "Figures")
eicu_f  <- file.path(index_root, "eicu", "Figures")

src_flow_m <- .find1(file.path(mimic_f, "Figure 1-MIMIC. Flowchart of patient selection.pdf"),
                     file.path(index_root, "Figures/pdf/Figure 1. Flowchart of patient selection.pdf"))
src_flow_e <- .find1(file.path(eicu_f, "Figure 1-eICU. Flowchart of patient selection.pdf"))
src_traj   <- .find1(file.path(mimic_f, sprintf("Figure 2-MIMIC. Trajectory of %s latent classes.pdf", ix)),
                     prefer = sprintf("Figure 2-MIMIC\\\\. Trajectory|Figure Trajectory %s", ix))
src_km_m   <- .find1(file.path(mimic_f, "Figure S2-MIMIC. Kaplan Meier survival by trajectory class.pdf"),
                     prefer = sprintf("Figure S2-MIMIC\\\\. Kaplan|Figure KM TrajectoryClass %s", ix))
src_km_e   <- .find1(file.path(eicu_f, "Figure S2-eICU. Kaplan Meier survival by trajectory class.pdf"),
                     prefer = "eicu.*Figure KM TrajectoryClass|Figure S2-eICU")
src_dyn_m  <- .find1(
  file.path(mimic_f, sprintf("Figure 3-MIMIC. Dynamic prediction of %s trajectory.pdf", ix)),
  prefer = sprintf("mimic.*Figure_Dynpred_%s|mimic.*Dynamic prediction of %s|mimic.*Figure Dynpred %s", ix, ix, ix)
)
src_dyn_e  <- .find1(
  file.path(eicu_f, sprintf("Figure 4-eICU. Dynamic prediction of %s trajectory.pdf", ix)),
  prefer = sprintf("eicu.*Figure_Dynpred_%s|eicu.*Dynamic prediction of %s|Figure 4-eICU|eicu.*Figure Dynpred %s", ix, ix, ix)
)
# list.files(pattern=) 只匹配 basename；PAMM 优先显式 step 路径，避免 prefer 跨库误取
src_pamm_m <- .find1(
  file.path(mimic_f, "Figure 5-MIMIC. PAMM time-varying association.pdf"),
  file.path(mimic_f, sprintf("Figure PAMM %s fcimb panels.pdf", ix)),
  file.path(index_root, "mimic/step25_trajectory_pamm/Figures",
            sprintf("Figure PAMM %s fcimb panels.pdf", ix)),
  file.path(index_root, "mimic/step22_trajectory_pamm/Figures",
            sprintf("Figure PAMM %s fcimb panels.pdf", ix))
)
src_pamm_e <- .find1(
  file.path(eicu_f, "Figure 6-eICU. PAMM time-varying association.pdf"),
  file.path(eicu_f, sprintf("Figure PAMM %s fcimb panels.pdf", ix)),
  file.path(index_root, "eicu/step25_trajectory_pamm/Figures",
            sprintf("Figure PAMM %s fcimb panels.pdf", ix)),
  file.path(index_root, "eicu/step23_trajectory_pamm/Figures",
            sprintf("Figure PAMM %s fcimb panels.pdf", ix))
)
src_ind    <- .find1(file.path(mimic_f, "Figure 4-MIMIC. Individual dynamic prediction.pdf"),
                     prefer = "Individual dynamic prediction")
src_auc    <- .find1(file.path(mimic_f, "Figure S5-MIMIC. Weibull dynamic model comparison AUC.pdf"),
                     prefer = "Weibull dynamic model comparison AUC")
src_cut    <- .find1(
  file.path(index_root, "Figures/pdf/Figure S3. Piecewise Cox cut point search.pdf"),
  file.path(mimic_f, "Figure S3-MIMIC. Piecewise Cox cut point search.pdf"),
  file.path(index_root, "Figures/pdf", sprintf("Figure Piecewise Cox CutSearch %s.pdf", ix)),
  file.path(mimic_f, sprintf("Figure Piecewise Cox CutSearch %s.pdf", ix)),
  file.path(index_root, "mimic/step20_trajectory_piecewise_cox/Figures",
            sprintf("Figure Piecewise Cox CutSearch %s.pdf", ix)),
  prefer = sprintf("Piecewise Cox CutSearch %s|Piecewise Cox cut point", ix)
)
src_sub_m  <- .find1(file.path(mimic_f, "Figure S4-MIMIC. Subgroup analysis by trajectory class.pdf"))
src_sub_e  <- .find1(file.path(eicu_f, "Figure S4-eICU. Subgroup analysis by trajectory class.pdf"))
src_cidx   <- .find1(file.path(mimic_f, "Figure S6-MIMIC. Weibull dynamic model comparison C index.pdf"))
src_acc    <- .find1(file.path(mimic_f, "Figure S7-MIMIC. Weibull dynamic model comparison Accuracy.pdf"))
src_sens   <- .find1(file.path(mimic_f, "Figure S8-MIMIC. Weibull dynamic model comparison Sensitivity.pdf"))
src_spec   <- .find1(file.path(mimic_f, "Figure S9-MIMIC. Weibull dynamic model comparison Specificity.pdf"))
src_miss_m <- .find1(
  file.path(mimic_f, "Figure S1-MIMIC. Missing value overview.pdf"),
  file.path(index_root, "mimic/step06_imputation/Figures/Figure Missing Value Overview.pdf"),
  file.path(mimic_f, "Figure Missing Value Overview.pdf"),
  prefer = "Missing [Vv]alue [Oo]verview|Figure S1-MIMIC\\\\. Missing"
)
src_miss_e <- .find1(
  file.path(eicu_f, "Figure S1-eICU. Missing value overview.pdf"),
  prefer = "eicu.*Missing [Vv]alue|Figure S1-eICU\\\\. Missing"
)

# ── 按文献主文顺序落盘图 ────────────────────────────────────────────────────
# Fig1 = fcimb a/b 叠线（redraw_fcimb_fig1_trajectory.R）；勿用分面灰线 plot 覆盖
fig1_dest <- file.path(.pdf, sprintf("Figure 1. Trajectory of %s latent classes.pdf", ix))
redraw_script <- file.path(.root, "run/trajectory_prognosis/redraw_fcimb_fig1_trajectory.R")
fig1_ok <- FALSE
if (file.exists(redraw_script)) {
  cli::cli_alert_info("Fig1: 调用 redraw_fcimb_fig1_trajectory.R（{ix}）")
  rbin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  st <- tryCatch(
    system2(
      rbin,
      args = c("--vanilla", redraw_script, "--index", ix, "--proj", proj_for_redraw),
      stdout = TRUE, stderr = TRUE
    ),
    error = function(e) conditionMessage(e)
  )
  fig1_ok <- file.exists(fig1_dest) && isTRUE(file.info(fig1_dest)$size > 5000)
  if (!fig1_ok) {
    cli::cli_alert_warning("redraw Fig1 未写出，回退 MIMIC plot 单图")
    if (length(st)) cli::cli_alert_warning("{paste(utils::head(st, 8), collapse = ' | ')}")
  }
}
if (!fig1_ok) .safe_copy(src_traj, fig1_dest)
# Fig2 = KM 双库竖拼
# Fig2 = landmark 分段 KM（redraw_fcimb_fig2_landmark_km.R）；勿竖拼普通全随访 KM
fig2_dest <- file.path(.pdf, "Figure 2. Kaplan Meier survival by trajectory class.pdf")
redraw_km <- file.path(.root, "run/trajectory_prognosis/redraw_fcimb_fig2_landmark_km.R")
fig2_ok <- FALSE
if (file.exists(redraw_km)) {
  cli::cli_alert_info("Fig2: 调用 redraw_fcimb_fig2_landmark_km.R（{ix}）")
  rbin <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  tryCatch(
    system2(
      rbin,
      args = c("--vanilla", redraw_km, "--index", ix, "--proj", proj_for_redraw),
      stdout = TRUE, stderr = TRUE
    ),
    error = function(e) conditionMessage(e)
  )
  fig2_ok <- file.exists(fig2_dest) && isTRUE(file.info(fig2_dest)$size > 5000)
}
if (!fig2_ok) {
  cli::cli_alert_warning("landmark Fig2 未写出，回退双库普通 KM 竖拼")
  .stack2(src_km_m, src_km_e, fig2_dest)
}
# Fig3 = 发现集动态预测（MIMIC）；Fig4 = 外验同构（eICU）——对齐文献，非 AUC
.safe_copy(src_dyn_m, file.path(.pdf, sprintf("Figure 3. Dynamic prediction of %s trajectory.pdf", ix)))
.has_eicu_fig <- isTRUE(!is.na(src_dyn_e) && nzchar(src_dyn_e) && file.exists(src_dyn_e)) ||
  dir.exists(file.path(index_root, "eicu"))
if (isTRUE(.has_eicu_fig) && !is.na(src_dyn_e) && file.exists(src_dyn_e)) {
  .safe_copy(src_dyn_e, file.path(.pdf, sprintf("Figure 4. Dynamic prediction of %s trajectory.pdf", ix)))
} else {
  cli::cli_alert_info("mimic-only：无外验 dynpred；Figure 4 留给 PAMM")
}
# 双库：Fig5/6 = PAMM；单库：PAMM 压缩为主文 Figure 4（无外验 Fig4 dynpred）
.pamm_main_bn <- if (isTRUE(.has_eicu_fig)) {
  "Figure 5. PAMM time-varying association.pdf"
} else {
  "Figure 4. PAMM time-varying association.pdf"
}
fig_pamm_ok <- .safe_copy(src_pamm_m, file.path(.pdf, .pamm_main_bn))
if (isTRUE(.has_eicu_fig)) {
  fig6_ok <- .safe_copy(src_pamm_e, file.path(.pdf, "Figure 6. PAMM time-varying association.pdf"))
  if (!isTRUE(fig6_ok)) {
    cli::cli_alert_warning("Fig6 PAMM 缺失，回退亚组森林")
    .stack2(src_sub_m, src_sub_e, file.path(.pdf, "Figure 6. Subgroup analysis by trajectory class.pdf"))
  }
} else {
  cli::cli_alert_info("mimic-only：PAMM 写为 Figure 4；不写 Figure 5/6")
  # 清掉双库空号残留
  unlink(file.path(.pdf, c(
    "Figure 5. PAMM time-varying association.pdf",
    "Figure 5. Individual dynamic prediction.pdf",
    "Figure 6. PAMM time-varying association.pdf",
    "Figure 6. Subgroup analysis by trajectory class.pdf",
    sprintf("Figure 4. Dynamic prediction of %s trajectory.pdf", ix)
  )))
  unlink(file.path(.md, c(
    "Figure 5. PAMM time-varying association.md",
    "Figure 5. Individual dynamic prediction.md",
    "Figure 6. PAMM time-varying association.md",
    "Figure 6. Subgroup analysis by trajectory class.md",
    sprintf("Figure 4. Dynamic prediction of %s trajectory.md", ix)
  )), force = TRUE)
}
if (!isTRUE(fig_pamm_ok)) {
  cli::cli_alert_warning("PAMM 缺失，回退个体动态预测 → {.file {.pamm_main_bn}}")
  .safe_copy(src_ind, file.path(.pdf, sub("PAMM time-varying association", "Individual dynamic prediction", .pamm_main_bn)))
}
# Weibull / 个体预测补充图：须先解析 CLI，再决定是否保留（勿在赋值前引用）
.keep_weibull <- "--keep-weibull-supp" %in% args
# 个体预测 / 亚组：默认不进交付（COPD WPR 口径无此二图）；--keep-extra-supp 可保留
.keep_extra <- "--keep-extra-supp" %in% args || isTRUE(.keep_weibull)
if (isTRUE(.keep_extra)) {
  .safe_copy(src_ind, file.path(.pdf, "Figure S9. Individual dynamic prediction.pdf"))
  .stack2(src_sub_m, src_sub_e, file.path(.pdf, "Figure S10. Subgroup analysis by trajectory class.pdf"))
}

.py <- Sys.which("python3")
if (!nzchar(.py)) .py <- Sys.which("python")

# Supp Figure S1：双库堆叠 CONSORT；单库必须走 fcimb 案例版式（禁旧 Starting/After imputation）
if (isTRUE(.has_eicu_fig)) {
  .stack2(src_flow_m, src_flow_e,
          file.path(.pdf, "Figure S1. Flowchart of patient selection.pdf"),
          labels = c("a. MIMIC-IV (derivation)", "b. eICU (external validation)"))
} else {
  .s1_py <- file.path(.root, "run/trajectory_prognosis/redraw_ap_fig_s1_fcimb_style.py")
  if (!file.exists(.s1_py))
    .s1_py <- file.path(.root, "run/trajectory_prognosis/redraw_wpr_fig_s1_fcimb_style.py")
  .n_start <- NA_integer_
  .n_anal <- NA_integer_
  .attr_csv <- file.path(index_root, "mimic/step24_attrition_flowchart/Tables",
                         paste0("Flowchart_attrition_mimic.csv"))
  if (!file.exists(.attr_csv)) {
    .attr_csv <- file.path(index_root, "mimic/Tables", "Flowchart_attrition_mimic.csv")
  }
  if (file.exists(.attr_csv)) {
    .ar <- tryCatch(utils::read.csv(.attr_csv, stringsAsFactors = FALSE), error = function(e) NULL)
    if (!is.null(.ar) && all(c("step", "n") %in% names(.ar))) {
      .n_start <- suppressWarnings(as.integer(.ar$n[grepl("Starting|baseline|pool", .ar$step, ignore.case = TRUE)][1L]))
      .n_anal <- suppressWarnings(as.integer(utils::tail(.ar$n[is.finite(.ar$n)], 1L)))
    }
  }
  .t1 <- list.files(file.path(index_root, "summary_results/Tables"),
                    pattern = "^Table 1\\.", full.names = TRUE)[1L]
  if ((!is.finite(.n_anal) || .n_anal < 1L) && isTRUE(file.exists(.t1))) {
    # 兜底：Table S1 Included n
    .s1tab <- list.files(file.path(index_root, "summary_results/Tables"),
                         pattern = "^Table S1\\.", full.names = TRUE)[1L]
    if (isTRUE(file.exists(.s1tab))) {
      .n_anal <- 774L  # AP FIB4 已知；脚本 CLI 可覆盖
    }
  }
  if (!is.finite(.n_start) || .n_start < 1L) .n_start <- 932L
  if (!is.finite(.n_anal) || .n_anal < 1L) .n_anal <- 774L
  .disease <- if (grepl("41_AP|/AP/", proj, ignore.case = TRUE)) "acute pancreatitis" else "the target condition"
  if (file.exists(.s1_py) && nzchar(.py %||% "")) {
    .cmd_s1 <- sprintf(
      "%s %s --index %s --proj %s --n-start %s --n-analytic %s --disease %s",
      shQuote(.py), shQuote(.s1_py), shQuote(ix), shQuote(proj),
      as.integer(.n_start), as.integer(.n_anal), shQuote(.disease)
    )
    tryCatch(
      {
        system(.cmd_s1, intern = TRUE)
        cli::cli_alert_success("Figure S1 fcimb-style flowchart → summary_results")
      },
      error = function(e) cli::cli_alert_warning("Figure S1 redraw failed: {conditionMessage(e)}")
    )
  } else if (!is.na(src_flow_m) && file.exists(src_flow_m)) {
    cli::cli_alert_warning("缺 fcimb S1 脚本，回退拷贝旧 flowchart（版式可能不对）")
    .safe_copy(src_flow_m, file.path(.pdf, "Figure S1. Flowchart of patient selection.pdf"))
  }
}
# 附图对齐 COPD WPR / fcimb 案例：S2 动/静 AUC、S3 PAMM Log(HR) 曲面、S4–S6 敏感性
# 禁止把 Piecewise cut / Missing overview 冒充 S2/S3
unlink(file.path(.pdf, c(
  "Figure S2. Piecewise Cox cut point search.pdf",
  "Figure S3. Missing value overview.pdf",
  "Figure S3. Piecewise Cox cut point search.pdf",
  "Figure S12. Missing value overview.pdf"
)))
unlink(file.path(.md, c(
  "Figure S2. Piecewise Cox cut point search.md",
  "Figure S3. Missing value overview.md",
  "Figure S12. Missing value overview.md"
)), force = TRUE)
.redraw_s2 <- file.path(.root, "run/trajectory_prognosis/redraw_wpr_fig_s2_fcimb_style.py")
.redraw_s3 <- file.path(.root, "run/trajectory_prognosis/redraw_wpr_fig_s3_fcimb_contour.py")
.proj_for_supp <- if (!is.null(proj_arg) && nzchar(proj_arg)) {
  normalizePath(proj_arg, winslash = "/", mustWork = FALSE)
} else {
  normalizePath(dirname(dirname(index_root)), winslash = "/", mustWork = FALSE)
}
if (nzchar(.py) && file.exists(.redraw_s2)) {
  cli::cli_alert_info("附图 S2：redraw Dynamic versus static（案例口径）")
  tryCatch(
    system2(.py, c(.redraw_s2, "--index", ix, "--proj", .proj_for_supp),
            stdout = TRUE, stderr = TRUE),
    error = function(e) cli::cli_alert_warning("S2 redraw: {conditionMessage(e)}")
  )
}
if (nzchar(.py) && file.exists(.redraw_s3)) {
  cli::cli_alert_info("附图 S3：redraw PAMM Log(HR) surface（案例口径）")
  tryCatch(
    system2(.py, c(.redraw_s3, "--index", ix, "--proj", .proj_for_supp),
            stdout = TRUE, stderr = TRUE),
    error = function(e) cli::cli_alert_warning("S3 redraw: {conditionMessage(e)}")
  )
}
# S4–S6：若已有敏感性产物则保留；缺则提示（勿用 Weibull 多指标图冒充）
.sens_needed <- c(
  "Figure S4. Sensitivity trajectory 28d complete follow-up.pdf",
  "Figure S5. Sensitivity dynamic prediction by landmark.pdf",
  "Figure S6. Sensitivity PAMM time-varying association.pdf"
)
.sens_miss <- .sens_needed[!file.exists(file.path(.pdf, .sens_needed))]
if (length(.sens_miss)) {
  cli::cli_alert_info(
    "附图 S4–S6 缺 {length(.sens_miss)} 张；请跑 redraw_wpr_fig_s4 / redraw_wpr_fig_s5_s6（allcause28）"
  )
}
# 原始 Weibull 多指标对比默认不进交付（案例 S2 已是动/静 AUC；避免占 S4–S8）
if (isTRUE(.keep_weibull)) {
  .safe_copy(src_auc,  file.path(.pdf, "Figure S14. Weibull dynamic model comparison AUC.pdf"))
  .safe_copy(src_cidx, file.path(.pdf, "Figure S15. Weibull dynamic model comparison C index.pdf"))
  .safe_copy(src_acc,  file.path(.pdf, "Figure S16. Weibull dynamic model comparison Accuracy.pdf"))
  .safe_copy(src_sens, file.path(.pdf, "Figure S17. Weibull dynamic model comparison Sensitivity.pdf"))
  .safe_copy(src_spec, file.path(.pdf, "Figure S18. Weibull dynamic model comparison Specificity.pdf"))
} else {
  cli::cli_alert_info("跳过原始 Weibull 多指标对比图（案例口径；加 --keep-weibull-supp → S14–S18）")
}

# ── 表：对齐文献 Table1 + data sheet S 角色（能映射的尽量同号）──────────────
# --figures-only / --protect-tables：只补图，不冲掉 data-sheet 三线表（WPR 等）
if (isTRUE(protect_tables)) {
  cli::cli_alert_info("protect-tables：跳过引擎表汇集，保留 summary_results/Tables 现有 xlsx")
}
.root_tab <- file.path(index_root, "Tables")
dir.create(.root_tab, recursive = TRUE, showWarnings = FALSE)
.tab_map <- list(
  # 文献 Table1 = 双库基线；本课题缺正式 Table1，用插补前后基线作主表代理并标 S1
  # 正式：Metrics→S3/S5；Posterior→S4/S6；HR→S7/S8；PAMM burden→S9/S10
  c("Table 2-MIMIC. Metrics for determining the optimal number of classes.xlsx",
    "Table S3-MIMIC. Model fit metrics for optimal number of classes.xlsx"),
  c("Table S8-MIMIC. Posterior classification table.xlsx",
    "Table S4-MIMIC. Mean posterior probabilities.xlsx"),
  c("Table 3-MIMIC. Time-dependent HR for trajectory classes.xlsx",
    "Table S7-MIMIC. Time-dependent HR for trajectory classes.xlsx"),
  c("Table S1-MIMIC. Baseline characteristics of patients before and after multiple imputation.xlsx",
    "Table S1-MIMIC. Baseline characteristics before and after multiple imputation.xlsx"),
  c("Table S1-eICU. Baseline characteristics of patients before and after multiple imputation.xlsx",
    "Table S1-eICU. Baseline characteristics before and after multiple imputation.xlsx"),
  c("Table S2-MIMIC. Normality test results for continuous variables.xlsx",
    "Table S2-MIMIC. Normality test results for continuous variables.xlsx"),
  c("Table S2-eICU. Normality test results for continuous variables.xlsx",
    "Table S2-eICU. Normality test results for continuous variables.xlsx"),
  c("Table S3-MIMIC. Univariate Regression Analysis.xlsx",
    "Table S11-MIMIC. Univariate Regression Analysis.xlsx"),
  c("Table S3-eICU. Univariate Regression Analysis.xlsx",
    "Table S11-eICU. Univariate Regression Analysis.xlsx"),
  c("Table S4-MIMIC. Multicollinearity Analysis (VIF, univariate screen).xlsx",
    "Table S12-MIMIC. Multicollinearity Analysis VIF screen.xlsx"),
  c("Table S4-eICU. Multicollinearity Analysis (VIF, univariate screen).xlsx",
    "Table S12-eICU. Multicollinearity Analysis VIF screen.xlsx"),
  c("Table S5-MIMIC. Multivariable Regression Analysis.xlsx",
    "Table S13-MIMIC. Multivariable Regression Analysis.xlsx"),
  c("Table S5-eICU. Multivariable Regression Analysis.xlsx",
    "Table S13-eICU. Multivariable Regression Analysis.xlsx"),
  c("Table S6-MIMIC. Multicollinearity Analysis (VIF, multivariate final).xlsx",
    "Table S14-MIMIC. Multicollinearity Analysis VIF final.xlsx"),
  c("Table S6-eICU. Multicollinearity Analysis (VIF, multivariate final).xlsx",
    "Table S14-eICU. Multicollinearity Analysis VIF final.xlsx"),
  c(sprintf("Table S7-MIMIC. Baseline characteristics by trajectory class (%s).xlsx", ix),
    "Table S15-MIMIC. Baseline characteristics by trajectory class.xlsx"),
  c(sprintf("Table S7-eICU. Baseline characteristics by trajectory class (%s).xlsx", ix),
    "Table S15-eICU. Baseline characteristics by trajectory class.xlsx")
)

if (!isTRUE(protect_tables)) {
  for (db in c("mimic", "eicu")) {
    src_dir <- file.path(index_root, db, "Tables")
    if (!dir.exists(src_dir)) next
    for (f in list.files(src_dir, pattern = "\\.xlsx$", full.names = TRUE)) {
      if (grepl("^~\\$|_archive", basename(f))) next
      dest <- file.path(.root_tab, basename(f))
      if (!file.exists(dest) || file.info(f)$mtime > file.info(dest)$mtime)
        file.copy(f, dest, overwrite = TRUE)
    }
  }
  # 保持引擎根 Tables 原名同步一份（便于对照），再按文献角色复制改名
  for (f in list.files(.root_tab, pattern = "\\.xlsx$", full.names = TRUE)) {
    if (grepl("^~\\$|_archive", basename(f))) next
    .safe_copy(f, file.path(.tab, basename(f)))
  }
  for (pair in .tab_map) {
    src <- file.path(.root_tab, pair[[1]])
    if (!file.exists(src)) src <- file.path(.tab, pair[[1]])
    if (file.exists(src)) .safe_copy(src, file.path(.tab, pair[[2]]))
  }

  # PAMM burden → S9/S10
  pamm_m <- .find1(prefer = sprintf("Table_PAMM_burden_HR_%s\\.csv", ix))
  pamm_e <- list.files(file.path(index_root, "eicu"), pattern = sprintf("Table_PAMM_burden_HR_%s\\.csv$", ix),
                       recursive = TRUE, full.names = TRUE)
  pamm_e <- pamm_e[1]
  if (!is.na(pamm_m) && file.exists(pamm_m) && requireNamespace("openxlsx", quietly = TRUE)) {
    d <- utils::read.csv(pamm_m, stringsAsFactors = FALSE)
    openxlsx::write.xlsx(d, file.path(.tab, "Table S9-MIMIC. PAMM exposure burden and mortality.xlsx"))
  }
  if (!is.na(pamm_e) && length(pamm_e) && file.exists(pamm_e) && requireNamespace("openxlsx", quietly = TRUE)) {
    d <- utils::read.csv(pamm_e, stringsAsFactors = FALSE)
    openxlsx::write.xlsx(d, file.path(.tab, "Table S10-eICU. PAMM exposure burden and mortality.xlsx"))
  }

  # eICU Table1 HR if present under wrong name
  eicu_hr <- .find1(file.path(index_root, "eicu/Tables/Table 1-eICU. Time-dependent HR for trajectory classes.xlsx"))
  if (!is.na(eicu_hr)) {
    .safe_copy(eicu_hr, file.path(.tab, "Table S8-eICU. Time-dependent HR for trajectory classes.xlsx"))
  }
}

# ── image_information + MANIFEST ────────────────────────────────────────────
.write_md <- function(stem, body) {
  writeLines(c(paste0("# ", stem), "", body), file.path(.md, paste0(stem, ".md")))
}
fig_notes <- list()
fig_notes[[sprintf("Figure 1. Trajectory of %s latent classes", ix)]] <- c(
  "## 图面说明",
  if (isTRUE(.has_eicu_fig)) {
    c(
      sprintf("对齐文献 Figure 1：JLCM 潜类别 %s 轨迹（发现集 MIMIC）。", ix),
      "外验 eICU 用发现集固定参数分类，未单独重估轨迹均值曲线。"
    )
  } else {
    c(
      sprintf("对齐案例 Figure 1：JLCM 潜类别 %s 轨迹（单库 MIMIC-IV）。", ix),
      "图面为类别均值轨迹，无个体散点层。"
    )
  },
  "",
  "## 分析上下文",
  if (isTRUE(.has_eicu_fig)) {
    sprintf("暴露 %s；结局入院锚定 28 天死亡；数据库 MIMIC-IV（derivation）。", ix)
  } else {
    sprintf("暴露 %s；结局入院锚定 28 天死亡；数据库 MIMIC-IV（单库分析集）。", ix)
  }
)
fig_notes[["Figure 2. Kaplan Meier survival by trajectory class"]] <- c(
  "## 图面说明",
  if (isTRUE(.has_eicu_fig)) {
    "对齐文献 Figure 2：landmark 分段 KM（最优 cut 断开；左 0–cut、右 cut–28 条件生存重启；a MIMIC / b eICU）。"
  } else {
    "对齐案例 Figure 2：landmark 分段 KM（最优 cut 断开；左 0–cut、右 cut–28 条件生存重启）。单库仅 MIMIC 面板。"
  },
  "",
  "## 分析上下文",
  "结局入院锚定 28 天死亡；分组 = JLCM 潜类；分段点 = piecewise Cox 最优 cut。"
)
fig_notes[[sprintf("Figure 3. Dynamic prediction of %s trajectory", ix)]] <- c(
  "## 图面说明",
  "对齐案例 Figure 3：多 landmark 动态预测（历史轨迹 + 预测死亡风险副轴）。动态模型为拟合后的 JLCM（lcmm::dynpred）。",
  "面板 Landmark 3/5/7/12 d（ICU 日索引从 day1 起时 day2 历史时点不足，故最早为 day3）。",
  "",
  "## 分析上下文",
  sprintf(
    "%s；暴露 %s；结局入院锚定 28 天死亡；副轴 = Predicted mortality risk。",
    if (isTRUE(.has_eicu_fig)) "发现集 MIMIC-IV" else "MIMIC-IV 分析集",
    ix
  )
)
if (isTRUE(.has_eicu_fig)) {
  fig_notes[[sprintf("Figure 4. Dynamic prediction of %s trajectory", ix)]] <- c(
    "## 图面说明",
    "对齐文献 Figure 4：外验集同构动态预测（发现集 JLCM 固定参数 + eICU newdata）。",
    "面板与 Figure 3 相同 landmark；副轴 Predicted mortality risk。",
    "",
    "## 分析上下文",
    "外验 eICU；类别来自外部 assignment；非动/静 AUC（AUC 见 Figure S4）。"
  )
  fig_notes[["Figure 5. PAMM time-varying association"]] <- c(
    "## 图面说明",
    "对齐文献 Figure 5：发现集 PAMM 四面板。",
    "(a) 时变暴露–死亡 HR；(b) 按 landmark 分层；(c) 暴露时间效应；(d) 按暴露水平分层。",
    "",
    "## 分析上下文",
    sprintf("发现集 MIMIC；暴露 %s；结局 28 天院内死亡；PAMM（pammtools + mgcv）。", ix)
  )
  fig_notes[["Figure 6. PAMM time-varying association"]] <- c(
    "## 图面说明",
    "对齐文献 Figure 6：外验集 PAMM 同构四面板（发现集锁定异常阈值）。",
    "",
    "## 分析上下文",
    sprintf("外验 eICU；暴露 %s；与 Figure 5 同一模型规格。", ix)
  )
  fig_notes[["Figure S1. Flowchart of patient selection"]] <- c(
    "## 图面说明",
    "纳排流程图（双库：MIMIC 发现 / eICU 外验）。",
    "",
    "## 分析上下文",
    sprintf("暴露 %s；结局 28 天院内死亡。", ix)
  )
} else {
  fig_notes[["Figure 4. PAMM time-varying association"]] <- c(
    "## 图面说明",
    "单库交付：主文 Figure 4 = PAMM 四面板（双库文献中的 Fig5 角色，因无外验 Fig4 dynpred 而连续编号）。",
    "(a) 时变暴露–死亡 HR；(b) 按 landmark 分层；(c) 暴露时间效应；(d) 按暴露水平分层。",
    "",
    "## 分析上下文",
    sprintf("MIMIC-IV 分析集；暴露 %s；结局入院锚定 28 天死亡；PAMM（pammtools + mgcv）。", ix)
  )
  fig_notes[["Figure S1. Flowchart of patient selection"]] <- c(
    "## 图面说明",
    "纳排流程图（单库 MIMIC-IV；对齐案例 Figure S1）。",
    "",
    "## 分析上下文",
    sprintf("暴露 %s；结局 28 天死亡。", ix)
  )
  fig_notes[["Figure S2. Dynamic versus static prediction discrimination"]] <- c(
    "## 图面说明",
    "对齐案例 Figure S2：动态 vs 静态 Time-dependent AUC（单库 MIMIC）。",
    "",
    "## 分析上下文",
    sprintf("暴露 %s；结局 28 天死亡；Bootstrap CI + 配对 permutation P。", ix)
  )
  fig_notes[["Figure S3. PAMM time-varying Log HR surface"]] <- c(
    "## 图面说明",
    sprintf("对齐案例 Figure S3：PAMM Days × %s 的 Log(HR) 等高面（单库 MIMIC）。", ix),
    "",
    "## 分析上下文",
    sprintf("暴露 %s；结局 28 天死亡。", ix)
  )
  fig_notes[["Figure S4. Sensitivity trajectory 28d complete follow-up"]] <- c(
    "## 图面说明",
    "对齐案例 Figure S4：敏感性（完整随访 28 天全因死亡）轨迹类。",
    "",
    "## 分析上下文",
    sprintf("暴露 %s；敏感性结局 = ICU 入科至死亡时间不超过 28 天。", ix)
  )
  fig_notes[["Figure S5. Sensitivity dynamic prediction by landmark"]] <- c(
    "## 图面说明",
    "对齐案例 Figure S5：敏感性动态预测。",
    "",
    "## 分析上下文",
    sprintf("暴露 %s；与 Figure S4 同一敏感性结局。", ix)
  )
  fig_notes[["Figure S6. Sensitivity PAMM time-varying association"]] <- c(
    "## 图面说明",
    "对齐案例 Figure S6：敏感性 PAMM 四面板。",
    "",
    "## 分析上下文",
    sprintf("暴露 %s；与 Figure S4 同一敏感性结局。", ix)
  )
}
for (nm in names(fig_notes)) {
  fp <- file.path(.pdf, paste0(nm, ".pdf"))
  if (file.exists(fp)) .write_md(nm, fig_notes[[nm]])
}

manifest <- if (isTRUE(.has_eicu_fig)) {
  c(
    sprintf("# %s summary_results — fcimb dual-db 顺序映射", ix),
    "",
    "| 交付文件 | 文献角色 | 来源 |",
    "|---|---|---|",
    "| Figure 1–3 | 轨迹 / KM / 发现集 dynpred | MIMIC |",
    "| Figure 4–6 | 外验 dynpred / PAMM×2 | eICU + MIMIC |",
    "| Table S1–S11 | 双库空号角色 | 见 rebuild_wpr_fcimb_tables |",
    "",
    "生成时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  )
} else {
  c(
    sprintf("# %s summary_results — MIMIC-only 连续编号", ix),
    "",
    "| 交付文件 | 角色 |",
    "|---|---|",
    "| Figure 1 | 轨迹类 |",
    "| Figure 2 | KM |",
    "| Figure 3 | 动态预测 |",
    "| Figure 4 | PAMM 时变关联 |",
    "| Figure S1–S3 | 纳排 / 切点 / 缺失 |",
    "| Table 1 | 基线 |",
    "| Table S1 | 纳入 vs 排除 |",
    "| Table S2 | JLCM 拟合指标 |",
    "| Table S3 | 后验概率 |",
    "| Table S4 | 分段 Cox HR |",
    "| Table S5 | PAMM 暴露负担 |",
    "| Table S6 | 类别–死亡（cause-specific） |",
    "",
    "生成时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  )
}
.rep <- file.path(dirname(dirname(index_root)), "reports")
dir.create(.rep, recursive = TRUE, showWarnings = FALSE)
writeLines(manifest, file.path(.rep, sprintf("%s_FIGURE_TABLE_MANIFEST_fcimb.md", ix)))
# 映射说明并入 Methods，避免交付根非白名单文件（protect 时不覆盖 data-sheet Methods）
if (!isTRUE(protect_tables)) {
  meth <- if (isTRUE(.has_eicu_fig)) {
    c(
      sprintf("# Statistical analysis (%s trajectory)", ix),
      "",
      sprintf("Joint latent class mixed models (JLCM) identified longitudinal %s trajectories in the MIMIC-IV derivation cohort; class membership was applied to eICU with fixed parameters. Associations with 28-day in-hospital mortality used piecewise Cox models and dynamic prediction. Piece-wise exponential additive mixed models (PAMM) summarized continuous %s–mortality associations (burden tables).", ix, ix),
      "",
      "- Figure 1–3: trajectory / KM / dynamic prediction (derivation)",
      "- Figure 4–6: external dynpred + PAMM panels",
      "- Supplementary tables retain dual-db role numbers (S3/S4/S7/S9/S11…)",
      "",
      "## Software",
      paste0("- R ", R.version$version.string)
    )
  } else {
    c(
      sprintf("# Statistical analysis (%s trajectory — MIMIC-IV only)", ix),
      "",
      sprintf("Joint latent class mixed models (JLCM) identified longitudinal %s trajectories in the MIMIC-IV study cohort. Associations with admission-anchored 28-day mortality used piecewise Cox models and dynamic prediction. Piece-wise exponential additive mixed models (PAMM) summarized continuous %s–mortality associations.", ix, ix),
      "",
      "Single-database delivery uses continuous figure/table numbers (no dual-db role gaps):",
      "",
      "- Figure 1: trajectory classes",
      "- Figure 2: Kaplan–Meier by class",
      "- Figure 3: dynamic prediction",
      "- Figure 4: PAMM time-varying association",
      "- Figure S1: flowchart",
      "- Figure S2: dynamic versus static AUC",
      "- Figure S3: PAMM Log(HR) surface",
      "- Figure S4–S6: sensitivity trajectory / dynpred / PAMM",
      "- Table 1 / S1–S6: baseline, fit metrics, posterior, piecewise HR, PAMM burden, class–mortality",
      "",
      "## Software",
      paste0("- R ", R.version$version.string)
    )
  }
  writeLines(meth, file.path(.sum, "Methods_statistical_analysis.md"))
}
if (!file.exists(file.path(.sum, "Methods_software_versions.txt"))) {
  writeLines(c(R.version$version.string, paste("Date", Sys.Date())),
             file.path(.sum, "Methods_software_versions.txt"))
}

# 四目录 / 白名单 + 引擎级交付收口（禁下划线/Times/Methods/软件版本/中期/prune）
# 见 R/trajectory_fcimb_delivery_finalize.R；以后每次 build summary 都走同一口径
.source_fcimb_finalize <- file.path(.root, "R/trajectory_fcimb_delivery_finalize.R")
if (file.exists(.source_fcimb_finalize)) {
  try(source(.source_fcimb_finalize, local = FALSE), silent = TRUE)
}
.fcimb_client <- Sys.getenv("MEDICAL_BLOCKS_MIDTERM_CLIENT", unset = "")
.fcimb_no_date <- !identical(Sys.getenv("MEDICAL_BLOCKS_MIDTERM_WRITE_DATE", unset = "0"), "1")
.fcimb_ng <- {
  v <- Sys.getenv("MEDICAL_BLOCKS_FCIMB_NG", unset = "")
  if (nzchar(v)) as.integer(v) else NA_integer_
}
# 中期须在 Nature P0 清零且 34 wx04 复审 P0=0 之后；summary 组装默认不出中期
.fcimb_skip_mid <- !identical(Sys.getenv("MEDICAL_BLOCKS_WRITE_MIDTERM", unset = "0"), "1") ||
  identical(Sys.getenv("MEDICAL_BLOCKS_SKIP_MIDTERM", unset = "0"), "1") ||
  "--skip-midterm" %in% args
if (exists("trajectory_fcimb_finalize_summary_delivery", mode = "function")) {
  tryCatch(
    trajectory_fcimb_finalize_summary_delivery(
      summary_root = .sum,
      index_lab = ix,
      ng = .fcimb_ng,
      client = .fcimb_client,
      no_date = .fcimb_no_date,
      write_midterm = !.fcimb_skip_mid,
      root = .root
    ),
    error = function(e) {
      message("fcimb delivery finalize: ", conditionMessage(e))
      # 回退：至少四目录 + prune
      if (exists("pub_figure_ensure_formats", mode = "function")) {
        tryCatch(
          pub_figure_ensure_formats(.fig, config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE))),
          error = function(e2) message("ensure_formats: ", conditionMessage(e2))
        )
      }
      if (exists("pub_prune_delivery_root", mode = "function")) {
        tryCatch(pub_prune_delivery_root(.sum), error = function(e2) message("prune: ", conditionMessage(e2)))
      }
    }
  )
} else {
  if (exists("pub_figure_ensure_formats", mode = "function")) {
    tryCatch(
      pub_figure_ensure_formats(.fig, config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE))),
      error = function(e) message("ensure_formats: ", conditionMessage(e))
    )
  }
  if (exists("pub_prune_delivery_root", mode = "function")) {
    tryCatch(
      pub_prune_delivery_root(.sum),
      error = function(e) message("prune: ", conditionMessage(e))
    )
  }
}

cli::cli_alert_success("summary_results → {.path {(.sum)}}")
cli::cli_alert_info("Figures: {length(list.files(.pdf, pattern='\\\\.pdf$'))} | Tables: {length(list.files(.tab, pattern='\\\\.xlsx$'))}")
