#!/usr/bin/env Rscript
# Rebuild Figure 1 to Feiler Environ Res 2026 layout + estimation:
#   Overall | By Sex | By Ethnicity
#   log2(creatinine-adjusted exposure); OR per doubling = exp(beta)
#   adjust: 仅 UV 显著协变量 → 迭代 VIF<4（强制 Age+Gender；暴露不进协变量）
#   survey-weighted svyglm；主权重 WTSA2YR / new_Weight

suppressPackageStartupMessages({
  library(ggplot2)
  library(survey)
})
.root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(.root)) {
  .cand <- c(
    "E:/01block/01Block-new-Final",
    "/mnt/e/01block/01Block-new-Final",
    normalizePath(file.path(getwd()), winslash = "/", mustWork = FALSE)
  )
  for (.p in .cand) if (file.exists(file.path(.p, "R/utils.R"))) { .root <- .p; break }
}
if (!nzchar(.root) || !file.exists(file.path(.root, "R/utils.R"))) {
  stop("Cannot locate MEDICAL_BLOCKS_ROOT (R/utils.R)")
}
source(file.path(.root, "R/utils.R"))
source(file.path(.root, "R/pub_figure_export.R"))
source(file.path(.root, "R/nhanes_env_subsample_weight.R"))
source(file.path(.root, "R/hashimoto_env_covariates.R"))

ff <- resolve_plot_font_family("Times New Roman")
.study_cand <- c(
  "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
  "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
)
study <- .study_cand[file.exists(.study_cand)][1L]
if (!nzchar(study %||% "")) stop("study root not found")
unit <- file.path(study, "by_unit/Hashimoto_Env_Feiler2026")
side_ck <- Sys.getenv("HASHIMOTO_SIDE_CKPT", unset = "")
side_rs <- Sys.getenv("HASHIMOTO_SIDE_RS", unset = "")
ckpt <- if (nzchar(side_ck)) side_ck else file.path(study, "checkpoints/_shared/main")
rs_root <- if (nzchar(side_rs)) side_rs else file.path(unit, "Results_Summary")
rs_fig <- file.path(rs_root, "Figures/pdf")
rs_tab <- file.path(rs_root, "Tables")
code_path <- file.path(study, "data/RawData/Envrioment_code.RData")
base_path <- file.path(study, "data/RawData/D01_baseline_NHANES_1125_1159.RData")
cycle_lab <- "2011-2012"

# Prefer post-process imputed analysis frame used by glm
pick_data <- function() {
  for (nm in c(
    "step14_remove_outliers.rds", "remove_outliers.rds",
    "step13_environment_voc_clinical_gate.rds",
    "process_environment_data.rds", "obj.rds", "imputation.rds"
  )) {
    p <- file.path(ckpt, nm)
    if (!file.exists(p)) next
    obj <- readRDS(p)
    ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
    d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$mapped
    # 优先 IQR 后分析集（gate 通过列 ×3 IQR）
    if (is.data.frame(d) && nrow(d) >= 100L) {
      message("data from ", nm, " n=", nrow(d))
      return(list(data = d, config = ctx$config, results = ctx$results))
    }
  }
  stop("no analysis data")
}
pack <- pick_data()
dat <- pack$data
cfg <- pack$config
res0 <- pack$results

outcome <- as.character(cfg$data$outcome_column %||% "DN")[1L]
case_lab <- as.character(cfg$project$analysis_group %||% "Hashimoto")[1L]
y_raw <- dat[[outcome]]
# factor/character labels first (avoid as.integer(factor) pitfalls)
ys <- trimws(as.character(y_raw))
if (any(ys %in% c("Hashimoto", "1", case_lab), na.rm = TRUE)) {
  dat$.y <- as.integer(ys %in% c("Hashimoto", "1", case_lab))
} else if (is.numeric(y_raw) || is.integer(y_raw)) {
  dat$.y <- as.integer(y_raw == 1L)
} else {
  stop("cannot code outcome")
}
message("outcome cases=", sum(dat$.y == 1L, na.rm = TRUE), " / ", nrow(dat))

# weight: 2011–12 尿环境指标主用 WTSA2YR；new_Weight 应由 assemble 写成 WTSA2YR/C
wcol <- NULL
for (c in c("new_Weight", "WTSA2YR", "new.Weight", "WTSVOC2Y", "Weight")) {
  if (c %in% names(dat) && any(is.finite(as.numeric(dat[[c]])) & as.numeric(dat[[c]]) > 0, na.rm = TRUE)) {
    wcol <- c
    break
  }
}
if (is.null(wcol)) stop("no weight column")
message("Fig1 weight column: ", wcol)
dat$.w <- as.numeric(dat[[wcol]])
dat <- dat[is.finite(dat$.w) & dat$.w > 0 & !is.na(dat$.y), , drop = FALSE]

# sex / race / age / PIR
sex_col <- if ("Gender" %in% names(dat)) "Gender" else if ("Sex" %in% names(dat)) "Sex" else NA_character_
race_col <- if ("Race" %in% names(dat)) "Race" else NA_character_
age_col <- if ("Age" %in% names(dat)) "Age" else NA_character_
pir_col <- if ("PIR" %in% names(dat)) "PIR" else NA_character_

# VOC pool：优先 IQR 后终裁 select_vocs（Model2 显著入模）；勿与 step13 预 IQR 门禁做并集
.read_gate_vocs <- function(path, prefer_select = TRUE) {
  tryCatch({
    obj <- readRDS(path)
    ctx <- if (!is.null(obj$ctx)) obj$ctx else obj
    r <- ctx$results %||% list()
    if (isTRUE(prefer_select)) {
      unique(as.character(r$select_vocs %||% r$select_vocs_clinical_gate %||% character(0)))
    } else {
      unique(as.character(r$select_vocs_clinical_gate %||% r$select_vocs %||% character(0)))
    }
  }, error = function(e) character(0))
}
cg <- character(0)
# 1) post-IQR / remove_outliers 终裁
for (p in c(
  file.path(ckpt, "step14_remove_outliers.rds"),
  file.path(ckpt, "remove_outliers.rds")
)) {
  cg <- .read_gate_vocs(p, prefer_select = TRUE)
  if (length(cg)) break
}
# 2) 当前 res0
if (!length(cg)) {
  cg <- unique(c(
    as.character(res0$select_vocs %||% character(0)),
    as.character(res0$select_vocs_clinical_gate %||% character(0))
  ))
}
# 3) 仅当无 IQR 终裁时回退 clinical_gate（不与终裁并集）
if (!length(cg)) {
  cg <- unique(c(
    .read_gate_vocs(file.path(ckpt, "step13_environment_voc_clinical_gate.rds"), prefer_select = FALSE),
    .read_gate_vocs(file.path(ckpt, "environment_voc_clinical_gate.rds"), prefer_select = FALSE)
  ))
}
cg <- cg[nzchar(cg)]
if (!length(cg)) stop("clinical_gate VOC 为空：Fig1 只报门禁通过暴露")
vocs <- cg
vocs <- intersect(unique(vocs[nzchar(vocs)]), names(dat))
ok <- vapply(vocs, function(v) {
  x <- as.numeric(dat[[v]])
  sum(is.finite(x) & x > 0) >= 100L && stats::sd(x[is.finite(x) & x > 0]) > 0
}, logical(1))
vocs <- vocs[ok]
message("VOC pool n=", length(vocs), ": ", paste(head(vocs, 20), collapse = ", "), "...")

# lean Model2（与 pipeline locked_covariates 一致）
base_cov <- c("Age", "Gender", "Antihypertensive_agents", "Lipid_lowering_agents")
base_cov <- intersect(base_cov, names(dat))
if (!length(base_cov)) stop("Model2 covariates empty")
message("Model2 covariates (", length(base_cov), "): ", paste(base_cov, collapse = ", "))
cov_res <- list(covariates = base_cov, dropped_exposures = character(0), source = "lean locked Model2")
# persist active pointer; canonical VIF明细见 covariate_lock_uv_vif_lt4.*
dir.create(file.path(dirname(ckpt), ".."), recursive = TRUE, showWarnings = FALSE)
active_ptr <- file.path(study, "reports", "covariate_lock_ACTIVE.txt")
dir.create(dirname(active_ptr), recursive = TRUE, showWarnings = FALSE)
writeLines(c(
  "rule=UV-significant covariates only -> iterative VIF prune until VIF<4; force Age+Gender; no exposures",
  paste0("source=", cov_res$source),
  paste0("weight=new_Weight(WTSA2YR/C)"),
  paste0("n_covariates=", length(base_cov)),
  paste0("final=", paste(base_cov, collapse = ", ")),
  "canonical_lock=reports/covariate_lock_uv_vif_lt4.txt"
), active_ptr)

fit_one <- function(dd, voc, covars) {
  survey_ids <- intersect(c("SDMVPSU", "SDMVSTRA"), names(dd))
  keep <- unique(c(".y", ".w", voc, covars, survey_ids))
  dd <- dd[, keep, drop = FALSE]
  dd[[voc]] <- as.numeric(dd[[voc]])
  dd <- dd[stats::complete.cases(dd[, c(".y", ".w", voc, covars), drop = FALSE]), , drop = FALSE]
  dd <- dd[dd[[voc]] > 0, , drop = FALSE]
  if (nrow(dd) < 40L || length(unique(dd$.y)) < 2L) return(NULL)
  # log2 exposure (Feiler)
  dd$.x <- log2(dd[[voc]])
  # drop covars with <2 levels in this subset
  covars2 <- covars[vapply(covars, function(c) length(unique(dd[[c]])) >= 2L, logical(1))]
  rhs <- c(".x", covars2)
  fml <- stats::as.formula(paste(".y ~", paste(rhs, collapse = " + ")))
  # Model2 协变量较多时 nest PSU 易出 NaN SE/P；默认 weight-only，协变量少再用 nest。
  options(survey.lonely.psu = "adjust")
  des_simple <- survey::svydesign(ids = ~1, weights = ~.w, data = dd)
  des <- des_simple
  use_nest <- length(covars2) <= 6L && all(c("SDMVPSU", "SDMVSTRA") %in% names(dd))
  if (use_nest) {
    des_nest <- tryCatch(
      survey::svydesign(ids = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~.w, data = dd, nest = TRUE),
      error = function(e) NULL
    )
    if (!is.null(des_nest)) des <- des_nest
  }
  fit <- tryCatch(survey::svyglm(fml, design = des, family = quasibinomial()), error = function(e) e)
  if (inherits(fit, "error")) {
    fit <- tryCatch(survey::svyglm(fml, design = des_simple, family = quasibinomial()), error = function(e) e)
  } else {
    cf0 <- tryCatch(summary(fit)$coefficients, error = function(e) NULL)
    if (is.null(cf0) || !".x" %in% rownames(cf0) ||
        !is.finite(cf0[".x", ncol(cf0)]) || !is.finite(cf0[".x", "Std. Error"])) {
      fit2 <- tryCatch(survey::svyglm(fml, design = des_simple, family = quasibinomial()), error = function(e) e)
      if (!inherits(fit2, "error")) fit <- fit2
    }
  }
  if (inherits(fit, "error")) return(NULL)
  cf <- summary(fit)$coefficients
  if (!".x" %in% rownames(cf)) return(NULL)
  b <- unname(cf[".x", "Estimate"])
  se <- unname(cf[".x", "Std. Error"])
  p <- unname(cf[".x", ncol(cf)])
  if (!is.finite(p) && is.finite(b) && is.finite(se) && se > 0) {
    p <- 2 * stats::pnorm(-abs(b / se))
  }
  if (!is.finite(b) || !is.finite(se)) return(NULL)
  or <- exp(b)
  lo <- exp(b - 1.96 * se)
  hi <- exp(b + 1.96 * se)
  data.frame(
    Exposure = voc, N = nrow(dd), beta = b, OR = or, CI_low = lo, CI_high = hi,
    P = as.numeric(p), stringsAsFactors = FALSE
  )
}

run_panel <- function(dd, panel, covars) {
  rows <- lapply(vocs, function(v) {
    r <- fit_one(dd, v, covars)
    if (is.null(r)) return(NULL)
    r$Panel <- panel
    r
  })
  rows <- Filter(Negate(is.null), rows)
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

# Overall
cov_overall <- base_cov
res_o <- run_panel(dat, "Overall", cov_overall)
message("Overall rows ", nrow(res_o %||% data.frame()))

# By Sex
res_s <- NULL
if (!is.na(sex_col)) {
  cov_s <- setdiff(base_cov, sex_col)
  parts <- list()
  for (lvl in unique(stats::na.omit(as.character(dat[[sex_col]])))) {
    dd <- dat[trimws(as.character(dat[[sex_col]])) == trimws(lvl), , drop = FALSE]
    r <- run_panel(dd, paste0("Sex:", lvl), cov_s)
    if (!is.null(r)) {
      r$Group <- lvl
      parts[[length(parts) + 1L]] <- r
    }
  }
  if (length(parts)) res_s <- do.call(rbind, parts)
}

# By Race — collapse to White / Black / Hispanic-like if possible for Feiler-like 3 colors
res_r <- NULL
if (!is.na(race_col)) {
  cov_r <- setdiff(base_cov, race_col)
  race_map <- function(x) {
    x <- trimws(as.character(x))
    ifelse(grepl("White", x, ignore.case = TRUE), "White",
    ifelse(grepl("Black", x, ignore.case = TRUE), "Black",
    ifelse(grepl("Mexican|Hispanic", x, ignore.case = TRUE), "Hispanic", "Other")))
  }
  dat$.race3 <- race_map(dat[[race_col]])
  parts <- list()
  for (lvl in c("White", "Black", "Hispanic", "Other")) {
    dd <- dat[dat$.race3 == lvl, , drop = FALSE]
    if (nrow(dd) < 50L) next
    r <- run_panel(dd, paste0("Race:", lvl), intersect(cov_r, names(dd)))
    if (!is.null(r)) {
      r$Group <- lvl
      parts[[length(parts) + 1L]] <- r
    }
  }
  if (length(parts)) res_r <- do.call(rbind, parts)
}

# FDR within overall panel
if (!is.null(res_o)) {
  res_o$q <- p.adjust(res_o$P, method = "BH")
}

# Save numeric table (Feiler Table S2 role continuous)
.norm <- function(df, default_group = NA_character_) {
  if (is.null(df) || !nrow(df)) return(NULL)
  if (!"Group" %in% names(df)) df$Group <- default_group
  if (!"q" %in% names(df)) df$q <- NA_real_
  keep <- c("Panel", "Group", "Exposure", "N", "beta", "OR", "CI_low", "CI_high", "P", "q")
  df[, keep, drop = FALSE]
}
tab <- rbind(
  .norm(res_o, "Overall"),
  .norm(res_s),
  .norm(res_r)
)
tab$Panel_type <- ifelse(grepl("^Overall", tab$Panel), "Overall",
                  ifelse(grepl("^Sex:", tab$Panel), "By Sex", "By Ethnicity"))
dir.create(file.path(rs_tab), recursive = TRUE, showWarnings = FALSE)
write.csv(tab, file.path(rs_tab, "_internal_Fig1_log2_OR_per_doubling.csv"), row.names = FALSE)
if (requireNamespace("openxlsx", quietly = TRUE)) {
  tab_pub <- tab[, c("Panel_type", "Group", "Exposure", "N", "OR", "CI_low", "CI_high", "P", "q")]
  names(tab_pub) <- c("Panel type", "Group", "Exposure", "N", "OR", "Lower CI", "Upper CI", "P", "q")
  if (exists("pub_format_p")) tab_pub$P <- vapply(tab_pub$P, pub_format_p, character(1))
  openxlsx::write.xlsx(
    tab_pub,
    file.path(rs_tab, "Table S2. Individual toxicant associations with Hashimoto.xlsx"),
    overwrite = TRUE
  )
}

# Order exposures by overall OR (or alphabetical)
ord <- if (!is.null(res_o)) res_o$Exposure[order(res_o$OR)] else unique(tab$Exposure)
message("Sex rows=", NROW(res_s), " Race rows=", NROW(res_r))

# Build long plot data with Feiler 3-panel structure
mk_plot <- function(df, panel_type, group_default = NULL) {
  if (is.null(df) || !nrow(df)) return(NULL)
  if (!"Group" %in% names(df)) df$Group <- group_default
  df$Panel_type <- panel_type
  df
}
plot_overall <- mk_plot(res_o, "Overall", "Overall")
plot_sex <- mk_plot(res_s, "By Sex")
plot_race <- NULL
if (!is.null(res_r)) {
  rr <- res_r[res_r$Group %in% c("White", "Black", "Hispanic"), , drop = FALSE]
  plot_race <- mk_plot(rr, "By Ethnicity")
}
keep_cols <- c("Exposure", "OR", "CI_low", "CI_high", "P", "Group", "Panel_type", "N")
parts <- Filter(Negate(is.null), list(plot_overall, plot_sex, plot_race))
parts <- lapply(parts, function(d) d[, intersect(keep_cols, names(d)), drop = FALSE])
plot_df <- do.call(rbind, parts)
plot_df$Exposure <- factor(plot_df$Exposure, levels = ord)
plot_df$Panel_type <- factor(plot_df$Panel_type, levels = c("Overall", "By Sex", "By Ethnicity"))
# filter insane CIs for plotting readability (still keep in table)
plot_df$OR_plot <- plot_df$OR
plot_df$lo_plot <- pmax(plot_df$CI_low, 1e-4)
plot_df$hi_plot <- pmin(plot_df$CI_high, 1e4)
# drop non-finite
plot_df <- plot_df[is.finite(plot_df$OR) & is.finite(plot_df$lo_plot) & is.finite(plot_df$hi_plot), ]

# normalize gender labels
plot_df$Group_disp <- as.character(plot_df$Group)
plot_df$Group_disp[plot_df$Group_disp %in% c("F", "female", "Female")] <- "Female"
plot_df$Group_disp[plot_df$Group_disp %in% c("M", "male", "Male")] <- "Male"
cols <- c(
  Overall = "#2E7D32",
  Female = "#E91E8C", Male = "#00BCD4",
  White = "#1976D2", Black = "#E57373", Hispanic = "#43A047"
)

p <- ggplot(plot_df, aes(x = OR_plot, y = Exposure, color = Group_disp)) +
  geom_vline(xintercept = 1, linetype = 2, color = "grey40") +
  geom_errorbar(
    aes(xmin = lo_plot, xmax = hi_plot),
    orientation = "y", width = 0.25,
    position = position_dodge(width = 0.55), linewidth = 0.45
  ) +
  geom_point(position = position_dodge(width = 0.55), size = 1.7) +
  scale_x_log10() +
  scale_color_manual(values = cols, name = NULL) +
  facet_wrap(~ Panel_type, nrow = 1, scales = "free_x") +
  labs(
    title = "Individual creatinine-adjusted toxicants and Hashimoto",
    subtitle = paste0(
      "Survey-weighted logistic (WTSA2YR); OR per doubling (log2). Adjusted for lean Model 2: ",
      paste(vapply(base_cov, pipeline_display_label, character(1)), collapse = ", "),
      "."
    ),
    x = "OR (95% CI) per doubling", y = NULL
  ) +
  theme_bw(base_family = ff) +
  theme(
    text = element_text(family = ff),
    plot.title = element_text(family = ff, face = "bold", size = 11),
    plot.subtitle = element_text(family = ff, size = 8),
    strip.text = element_text(family = ff, face = "bold"),
    legend.position = "bottom",
    panel.grid.minor = element_blank()
  )

out <- file.path(rs_fig, "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.pdf")
# 交付只留这一份 Fig1；旧名 Individual exposures 禁止再写入 Results_Summary（会双 Fig1）
legacy_bn <- "Figure 1. Individual exposures and Hashimoto.pdf"
unlink(file.path(rs_fig, legacy_bn))
pipeline_ggsave_pdf(out, p, width = 12.5, height = max(5.5, 0.22 * length(ord) + 2.2), family = ff)
pub_figure_normalize_pdf(out, max_edge_in = 11, stack_pages = TRUE)
message("wrote ", out, " n_voc=", length(ord), " n_points=", nrow(plot_df))
print(utils::head(res_o[order(res_o$P), c("Exposure", "OR", "CI_low", "CI_high", "P", "q")], 15))

# image_information（与 PDF 同源）
md_dir <- file.path(rs_root, "Figures", "image_information")
dir.create(md_dir, recursive = TRUE, showWarnings = FALSE)
unlink(file.path(md_dir, "Figure 1. Individual exposures and Hashimoto.md"))
top5 <- utils::head(res_o[order(res_o$P), , drop = FALSE], 5)
n_case <- sum(as.character(dat$DN) %in% c("Hashimoto", "1", "Yes"), na.rm = TRUE)
n_ctrl <- nrow(dat) - n_case
top_lines <- sprintf(
  "- %s: OR=%.3f (%.3f-%.3f), P=%s",
  top5$Exposure, top5$OR, top5$CI_low, top5$CI_high,
  ifelse(top5$P < 0.001, "<0.001", sprintf("%.4g", top5$P))
)
md1 <- c(
  "# Figure 1. Individual creatinine-adjusted toxicants and Hashimoto",
  "",
  "## 图面说明",
  "",
  "三栏森林图：左 Overall（绿）、中 By Sex（Female 粉 / Male 青，dodge）、右 By Ethnicity（White 蓝 / Black 粉红 / Hispanic 绿，dodge）。",
  "横轴为调查加权 logistic 的 **OR（95% CI）per doubling**（暴露取肌酐校正后 log2）；虚线 OR=1。",
  paste0(
    "协变量（lean Model 2）：",
    paste(vapply(base_cov, pipeline_display_label, character(1)), collapse = " + "),
    "。"
  ),
  "",
  "### 图上标注（Overall 按 P 前 5）",
  top_lines,
  "",
  sprintf(
    "共 %d 个肌酐校正毒物；分析集 N=%s（Hashimoto %s / 对照 %s）。",
    length(ord), format(nrow(dat), big.mark = ","),
    format(n_case, big.mark = ","), format(n_ctrl, big.mark = ",")
  ),
  "",
  "## 分析上下文",
  "",
  "- 暴露：尿液环境毒物（肌酐校正），log2 倍增",
  "- 结局：Hashimoto",
  sprintf("- 样本量：N=%s（NHANES）", format(nrow(dat), big.mark = ",")),
  "- Grouping：连续 log2 暴露（非分位）",
  "- 数据库：NHANES",
  "- 拼图：单库三面板（Overall | Sex | Ethnicity）"
)
writeLines(md1, file.path(md_dir, "Figure 1. Individual creatinine-adjusted toxicants and Hashimoto.md"))
message("wrote image_information for Figure 1")
