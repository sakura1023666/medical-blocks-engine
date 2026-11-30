#!/usr/bin/env Rscript
# Rebuild Figure 1 to Feiler Environ Res 2026 layout + estimation:
#   Overall | By Sex | By Ethnicity
#   log2(creatinine-adjusted exposure); OR per doubling = exp(beta)
#   adjust: Age + Gender + Race + PIR (drop stratum var when stratified)
#   survey-weighted svyglm when weights available

suppressPackageStartupMessages({
  library(ggplot2)
  library(survey)
})
source("/mnt/e/01block/01Block-new-Final/R/utils.R")
source("/mnt/e/01block/01Block-new-Final/R/pub_figure_export.R")

ff <- resolve_plot_font_family("Times New Roman")
unit <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/by_unit/Hashimoto_Env_Feiler2026"
ckpt <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_shared/main"
rs_fig <- file.path(unit, "Results_Summary/Figures/pdf")
rs_tab <- file.path(unit, "Results_Summary/Tables")

# Prefer post-process imputed analysis frame used by glm
pick_data <- function() {
  for (nm in c(
    "glm_environment_quartile.rds", "remove_outliers.rds",
    "process_environment_data.rds", "obj.rds", "imputation.rds"
  )) {
    p <- file.path(ckpt, nm)
    if (!file.exists(p)) next
    ctx <- readRDS(p)$ctx
    d <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$mapped
    if (is.data.frame(d) && nrow(d) >= 1000) {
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
# case label
case_lab <- as.character(cfg$project$analysis_group %||% "1")[1L]
# binary 0/1
y_raw <- dat[[outcome]]
if (is.numeric(y_raw) || is.integer(y_raw)) {
  dat$.y <- as.integer(y_raw)
} else {
  # display labels Hashimoto / No Hashimoto or 1/0
  ys <- trimws(as.character(y_raw))
  if (any(ys %in% c("Hashimoto", "1", case_lab))) {
    dat$.y <- as.integer(ys %in% c("Hashimoto", "1", case_lab))
  } else {
    stop("cannot code outcome")
  }
}

# weight
wcol <- NULL
for (c in c("new_Weight", "new.Weight", "Weight", "WTSVOC2Y")) {
  if (c %in% names(dat)) { wcol <- c; break }
}
if (is.null(wcol)) stop("no weight column")
dat$.w <- as.numeric(dat[[wcol]])
dat <- dat[is.finite(dat$.w) & dat$.w > 0 & !is.na(dat$.y), , drop = FALSE]

# sex / race / age / PIR
sex_col <- if ("Gender" %in% names(dat)) "Gender" else if ("Sex" %in% names(dat)) "Sex" else NA_character_
race_col <- if ("Race" %in% names(dat)) "Race" else NA_character_
age_col <- if ("Age" %in% names(dat)) "Age" else NA_character_
pir_col <- if ("PIR" %in% names(dat)) "PIR" else NA_character_

# VOC pool: prefer glm select pool before final gate, else environment_voc_cols
vocs <- unique(c(
  as.character(res0$select_vocs %||% character(0)),
  as.character(res0$environment_voc_cols %||% character(0)),
  as.character(pack$results$select_vocs %||% character(0))
))
# from process checkpoint
pr <- tryCatch(readRDS(file.path(ckpt, "process_environment_data.rds"))$ctx$results, error = function(e) NULL)
if (!is.null(pr$environment_voc_cols)) vocs <- unique(c(vocs, pr$environment_voc_cols))
if (!is.null(pr$voc_columns)) vocs <- unique(c(vocs, pr$voc_columns))
vocs <- intersect(unique(vocs[nzchar(vocs)]), names(dat))
# keep chemicals with enough finite positive values
ok <- vapply(vocs, function(v) {
  x <- as.numeric(dat[[v]])
  sum(is.finite(x) & x > 0) >= 100L && stats::sd(x[is.finite(x) & x > 0]) > 0
}, logical(1))
vocs <- vocs[ok]
message("VOC pool n=", length(vocs), ": ", paste(head(vocs, 20), collapse = ", "), "...")

# Feiler-like adjust set
base_cov <- c(age_col, sex_col, race_col, pir_col)
base_cov <- base_cov[!is.na(base_cov) & nzchar(base_cov)]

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
  # Prefer NHANES nested design; lonely-PSU strata (common in race/sex subsets)
  # fall back to weight-only design so panels are not silently empty.
  options(survey.lonely.psu = "adjust")
  des_simple <- survey::svydesign(ids = ~1, weights = ~.w, data = dd)
  des <- des_simple
  if (all(c("SDMVPSU", "SDMVSTRA") %in% names(dd))) {
    des_nest <- tryCatch(
      survey::svydesign(ids = ~SDMVPSU, strata = ~SDMVSTRA, weights = ~.w, data = dd, nest = TRUE),
      error = function(e) NULL
    )
    if (!is.null(des_nest)) des <- des_nest
  }
  fit <- tryCatch(survey::svyglm(fml, design = des, family = quasibinomial()), error = function(e) e)
  if (inherits(fit, "error")) {
    fit <- tryCatch(survey::svyglm(fml, design = des_simple, family = quasibinomial()), error = function(e) e)
  }
  if (inherits(fit, "error")) return(NULL)
  cf <- summary(fit)$coefficients
  if (!".x" %in% rownames(cf)) return(NULL)
  b <- cf[".x", "Estimate"]
  se <- cf[".x", "Std. Error"]
  p <- cf[".x", "Pr(>|t|)"]
  if (is.na(p)) p <- cf[".x", ncol(cf)]
  or <- exp(b)          # OR per doubling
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
  openxlsx::write.xlsx(
    tab[, c("Panel_type", "Group", "Exposure", "N", "OR", "CI_low", "CI_high", "P", "q")],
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
    title = "Individual creatinine-adjusted toxicants and Hashimoto (DN)",
    subtitle = "Survey-weighted logistic; OR per doubling of exposure (log2). Adjusted for Age, Gender, Race, PIR (stratum variable omitted when stratified).",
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

out <- file.path(rs_fig, "Figure 1. Individual exposures and Hashimoto.pdf")
pipeline_ggsave_pdf(out, p, width = 12.5, height = max(5.5, 0.22 * length(ord) + 2.2), family = ff)
pub_figure_normalize_pdf(out, max_edge_in = 11, stack_pages = TRUE)
message("wrote ", out, " n_voc=", length(ord), " n_points=", nrow(plot_df))
print(utils::head(res_o[order(res_o$P), c("Exposure", "OR", "CI_low", "CI_high", "P", "q")], 15))
