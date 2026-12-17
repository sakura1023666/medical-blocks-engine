#!/usr/bin/env Rscript
# 批次2+Methods：按确认总单重导图 + 写实 Methods（不重跑主分析）
#   Rscript run/environment_exwas/batch2_pancancer_figures_methods.R
#
ROOT <- "/mnt/e/01block/01Block-new-Final"
BASE <- "/mnt/g/02block_result/58_cancer/environment_41380607"
setwd(ROOT)
source("R/utils.R")
source("R/exwas_pub_digits.R")
suppressPackageStartupMessages({
  library(ggplot2)
  library(grid)
})

fig_pdf <- file.path(BASE, "summary_results/Figures/pdf")
fig_md <- file.path(BASE, "summary_results/Figures/image_information")
src_tab <- file.path(BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/Tables")
src_ds <- file.path(BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/_downstream")
dir.create(fig_pdf, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)

.font <- resolve_plot_font_family("Times New Roman")
message("[batch2] font=", .font)

save_pdf <- function(p, path, w, h) {
  pipeline_pdf_device(path, width = w, height = h, family = "Times New Roman")
  print(p)
  grDevices::dev.off()
  message("wrote ", basename(path))
}
write_md <- function(stem, face, ctx) {
  writeLines(c(paste0("# ", stem), "", "## 图面说明", face, "", "## 分析上下文", ctx),
             file.path(fig_md, paste0(stem, ".md")))
}

code <- utils::read.csv(file.path(BASE, "data/Envrioment_code_realname.csv"), stringsAsFactors = FALSE)
code_map <- stats::setNames(as.character(code$Exposure), as.character(code$Labels))
fam_map <- utils::read.csv(file.path(BASE, "data/toxicant_family_map.csv"), stringsAsFactors = FALSE)
fam_cols <- c(
  "Acrylamide & Glycidamide" = "#1f4e79", "Aromatic Amines" = "#5b9bd5",
  "Arsenics - Speciated" = "#ed7d31", "Ethylene Oxide" = "#70ad47",
  "Formaldehyde" = "#833c0c", "Metals" = "#00b0f0",
  "Nicotine Metabolites" = "#a9d08e",
  "Polycyclic Aromatic Hydrocarbons" = "#7030a0",
  "Volatile Organic Compound Metabolites" = "#c00000", "Other" = "grey50"
)

chem_name <- function(exposure, name = NULL, raw = NULL) {
  if (!is.null(name) && length(name) && any(nzchar(as.character(name)))) {
    out <- as.character(name)
  } else {
    out <- character(length(exposure))
  }
  for (i in seq_along(exposure)) {
    if (!nzchar(out[i])) {
      r <- if (!is.null(raw) && length(raw) >= i && nzchar(as.character(raw[i]))) {
        as.character(raw[i])
      } else {
        sub("_(ln|bin)$", "", as.character(exposure[i]))
      }
      if (r %in% names(code_map)) out[i] <- code_map[[r]] else out[i] <- r
    }
  }
  exwas_display_label(out)
}

# ============================================================================
# Figure 2 + Figure S5 volcano
# ============================================================================
volcano_draw <- function(d, out_pdf, out_md, title_md, label_all_fdr = TRUE,
                         n_force = c("NMOR", "Cesium", "DHBMA")) {
  d$OR <- as.numeric(d$OR)
  d$p <- as.numeric(d$p)
  d$q <- as.numeric(d$q)
  d$logp <- -log10(pmax(d$p, 1e-300))
  d$sig <- is.finite(d$q) & d$q < 0.05
  if (!"family" %in% names(d) || all(is.na(d$family))) {
    raw <- if ("raw" %in% names(d)) d$raw else if ("exposure_raw" %in% names(d)) d$exposure_raw else sub("_(ln|bin)$", "", d$exposure)
    mp <- stats::setNames(fam_map$Family, fam_map$Labels)
    d$family <- unname(mp[raw])
  }
  d$family[is.na(d$family) | !nzchar(as.character(d$family))] <- "Other"
  d$exposure_name <- chem_name(
    d$exposure,
    name = if ("name" %in% names(d)) d$name else if ("exposure_name" %in% names(d)) d$exposure_name else NULL,
    raw = if ("raw" %in% names(d)) d$raw else if ("exposure_raw" %in% names(d)) d$exposure_raw else NULL
  )
  present <- intersect(names(fam_cols), unique(as.character(d$family)))
  d$family <- factor(d$family, levels = present)
  d$lab <- ""
  if (isTRUE(label_all_fdr)) {
    d$lab[d$sig] <- d$exposure_name[d$sig]
  } else {
    idx <- which(d$sig)
    if (length(idx) > 14L) idx <- idx[order(d$q[idx], d$p[idx])][seq_len(14L)]
    d$lab[idx] <- d$exposure_name[idx]
  }
  # force top named signals
  for (nm in n_force) {
    hit <- which(grepl(nm, d$exposure_name, ignore.case = TRUE) |
                   grepl(nm, d$exposure, ignore.case = TRUE))
    if (length(hit)) d$lab[hit[1]] <- d$exposure_name[hit[1]]
  }
  or_rng <- range(d$OR[is.finite(d$OR)], na.rm = TRUE)
  pad <- max(0.03, diff(or_rng) * 0.08)
  xlim <- c(or_rng[1] - pad, or_rng[2] + pad)
  p <- ggplot(d, aes(OR, logp, color = family)) +
    geom_vline(xintercept = 1, linetype = 2, color = "grey55", linewidth = 0.45) +
    geom_hline(yintercept = -log10(0.05), linetype = 2, color = "grey55", linewidth = 0.45) +
    geom_point(size = 2.1, alpha = 0.92) +
    scale_color_manual(values = fam_cols[present], name = NULL, drop = FALSE) +
    scale_x_continuous(limits = xlim, breaks = pretty(xlim, n = 6), expand = c(0.02, 0)) +
    scale_y_continuous(breaks = function(x) pretty(x, n = 5)) +
    labs(x = "Odds ratio (per IQR)", y = expression(-log[10](P))) +
    theme_bw(base_size = 11, base_family = .font) +
    theme(
      legend.position = "top", legend.text = element_text(size = 7.5, family = .font),
      axis.title = element_text(family = .font), axis.text = element_text(family = .font),
      plot.title = element_blank(), plot.subtitle = element_blank(), plot.caption = element_blank()
    ) +
    guides(color = guide_legend(nrow = 3, byrow = TRUE, override.aes = list(size = 2.5)))
  if (requireNamespace("ggrepel", quietly = TRUE) && any(nzchar(d$lab))) {
    p <- p + ggrepel::geom_text_repel(
      data = subset(d, lab != ""), aes(label = lab),
      size = 2.6, family = .font, fontface = "bold", max.overlaps = 60, seed = 42,
      box.padding = 0.2, point.padding = 0.15, show.legend = FALSE
    )
  }
  save_pdf(p, out_pdf, 9.2, 6.8)
  write_md(
    title_md,
    sprintf(
      "火山图；FDR q<0.05 = %d（化学名标注）。横虚线 = 名义 P=0.05。无图面总标题。",
      sum(d$sig, na.rm = TRUE)
    ),
    "泛癌 ExWAS；Model 2；字体 Times 系。"
  )
  invisible(sum(d$sig, na.rm = TRUE))
}

# Fig2 from flat + numeric
flat <- utils::read.csv(file.path(src_tab, "Table 2. ExWAS Model1 Model2 flat.csv"),
                        stringsAsFactors = FALSE, check.names = FALSE)
num <- utils::read.csv(file.path(src_tab, "Table 2. ExWAS toxicant associations_model2_numeric.csv"),
                       stringsAsFactors = FALSE, check.names = FALSE)
d2 <- merge(
  flat[, c("exposure", "raw", "name", "family")],
  num[, c("exposure", "OR", "p", "q")],
  by = "exposure", all.y = TRUE
)
n2 <- volcano_draw(
  d2,
  file.path(fig_pdf, "Figure 2. ExWAS volcano.pdf"),
  file.path(fig_md, "Figure 2. ExWAS volcano.md"),
  "Figure 2. ExWAS volcano",
  label_all_fdr = TRUE
)
message("[batch2] Fig2 FDR hits labeled = ", n2)

# Fig S5 survey-weighted
s7 <- utils::read.csv(file.path(src_tab, "Table S7. ExWAS survey-weighted.csv"),
                      stringsAsFactors = FALSE, check.names = FALSE)
# normalize
if (!"OR" %in% names(s7) && "or" %in% names(s7)) s7$OR <- s7$or
if (!"name" %in% names(s7) && "exposure_name" %in% names(s7)) s7$name <- s7$exposure_name
if (!"raw" %in% names(s7)) s7$raw <- sub("_(ln|bin)$", "", s7$exposure)
n_s5 <- volcano_draw(
  s7,
  file.path(fig_pdf, "Figure S5. ExWAS survey-weighted.pdf"),
  file.path(fig_md, "Figure S5. ExWAS survey-weighted.md"),
  "Figure S5. ExWAS survey-weighted",
  label_all_fdr = TRUE,
  n_force = c("ATC", "HP2MA", "Cesium")
)
message("[batch2] Fig S5 FDR hits = ", n_s5)

# ============================================================================
# Figure 3 stratified
# ============================================================================
draw_strata <- function() {
  s3 <- utils::read.csv(file.path(src_tab, "Table S3. ExWAS stratified by sex.csv"),
                        stringsAsFactors = FALSE, check.names = FALSE)
  s4 <- utils::read.csv(file.path(src_tab, "Table S4. ExWAS stratified by age.csv"),
                        stringsAsFactors = FALSE, check.names = FALSE)
  # long bak preferred if present
  long3 <- file.path(src_tab, "Table S3. ExWAS stratified by sex_long.bak.csv")
  long4 <- file.path(src_tab, "Table S4. ExWAS stratified by age_long.bak.csv")
  if (file.exists(long3)) s3 <- utils::read.csv(long3, stringsAsFactors = FALSE, check.names = FALSE)
  if (file.exists(long4)) s4 <- utils::read.csv(long4, stringsAsFactors = FALSE, check.names = FALSE)

  norm <- function(d, stratum_col = NULL) {
    nm <- names(d)
    if (!"OR" %in% nm) {
      orc <- grep("^OR|M2_OR|or$", nm, ignore.case = TRUE, value = TRUE)[1]
      if (!is.na(orc)) d$OR <- suppressWarnings(as.numeric(d[[orc]]))
    }
    if (!"p" %in% nm) {
      pc <- grep("^p$|M2_p|p_value", nm, ignore.case = TRUE, value = TRUE)[1]
      if (!is.na(pc)) d$p <- suppressWarnings(as.numeric(d[[pc]]))
    }
    if (!"q" %in% nm) {
      qc <- grep("^q$|M2_q|q_value|fdr", nm, ignore.case = TRUE, value = TRUE)[1]
      if (!is.na(qc)) d$q <- suppressWarnings(as.numeric(d[[qc]]))
    }
    if (!"stratum" %in% names(d)) {
      if (!is.null(stratum_col) && stratum_col %in% names(d)) d$stratum <- d[[stratum_col]]
      else if ("Sex" %in% names(d)) d$stratum <- d$Sex
      else if ("Age_group" %in% names(d)) d$stratum <- d$Age_group
      else if ("group" %in% names(d)) d$stratum <- d$group
    }
    d$exposure_name <- chem_name(
      d$exposure,
      name = if ("name" %in% names(d)) d$name else if ("exposure_name" %in% names(d)) d$exposure_name else NULL,
      raw = if ("raw" %in% names(d)) d$raw else if ("exposure_raw" %in% names(d)) d$exposure_raw else NULL
    )
    if (!"family" %in% names(d) || all(is.na(d$family))) {
      raw <- sub("_(ln|bin)$", "", d$exposure)
      mp <- stats::setNames(fam_map$Family, fam_map$Labels)
      d$family <- unname(mp[raw])
      d$family[is.na(d$family)] <- "Other"
    }
    d$OR <- as.numeric(d$OR); d$p <- as.numeric(d$p); d$q <- as.numeric(d$q)
    d$logp <- -log10(pmax(d$p, 1e-300))
    d$sig <- is.finite(d$q) & d$q < 0.05
    d
  }
  s3 <- norm(s3); s4 <- norm(s4)
  # map stratum labels + n
  map_sex <- function(x) {
    x <- as.character(x)
    ifelse(grepl("Female|女|^F$", x, ignore.case = TRUE), "Female (n = 5,641)",
           ifelse(grepl("Male|男|^M$", x, ignore.case = TRUE), "Male (n = 5,457)", x))
  }
  map_age <- function(x) {
    x <- as.character(x)
    ifelse(grepl("lt65|Age_lt|<\\s*65", x, ignore.case = TRUE), "Age < 65 (n = 8,487)",
           ifelse(grepl("ge65|Age_ge|≥\\s*65|>=\\s*65", x, ignore.case = TRUE), "Age ≥ 65 (n = 2,611)", x))
  }
  if (!"stratum" %in% names(s3)) stop("S3 missing stratum")
  if (!"stratum" %in% names(s4)) stop("S4 missing stratum")
  s3$panel <- map_sex(s3$stratum)
  s4$panel <- map_age(s4$stratum)
  d <- rbind(
    cbind(s3[, intersect(c("exposure", "exposure_name", "family", "OR", "p", "q", "logp", "sig", "panel"), names(s3))]),
    cbind(s4[, intersect(c("exposure", "exposure_name", "family", "OR", "p", "q", "logp", "sig", "panel"), names(s4))])
  )
  d$panel <- factor(d$panel, levels = c(
    "Male (n = 5,457)", "Female (n = 5,641)",
    "Age < 65 (n = 8,487)", "Age ≥ 65 (n = 2,611)"
  ))
  present <- intersect(names(fam_cols), unique(as.character(d$family)))
  d$family <- factor(d$family, levels = present)
  d$lab <- ""
  d$lab[d$sig] <- d$exposure_name[d$sig]
  p <- ggplot(d, aes(OR, logp, color = family)) +
    geom_vline(xintercept = 1, linetype = 2, color = "grey55", linewidth = 0.4) +
    geom_hline(yintercept = -log10(0.05), linetype = 2, color = "grey55", linewidth = 0.4) +
    geom_point(size = 1.7, alpha = 0.9) +
    facet_wrap(~panel, nrow = 2) +
    scale_color_manual(values = fam_cols[present], name = NULL, drop = FALSE) +
    labs(x = "Odds ratio (per IQR)", y = expression(-log[10](P))) +
    theme_bw(base_size = 10, base_family = .font) +
    theme(
      legend.position = "top",
      legend.text = element_text(size = 6.5, family = .font),
      strip.text = element_text(family = .font, face = "bold", size = 9),
      axis.title = element_text(family = .font),
      axis.text = element_text(family = .font),
      plot.title = element_blank()
    ) +
    guides(color = guide_legend(nrow = 3, byrow = TRUE, override.aes = list(size = 2)))
  if (requireNamespace("ggrepel", quietly = TRUE)) {
    p <- p + ggrepel::geom_text_repel(
      data = subset(d, lab != ""), aes(label = lab),
      size = 2.2, family = .font, fontface = "bold", max.overlaps = 40, seed = 42,
      show.legend = FALSE
    )
  }
  save_pdf(p, file.path(fig_pdf, "Figure 3. Stratified ExWAS by sex and age.pdf"), 11, 8.2)
  write_md(
    "Figure 3. Stratified ExWAS by sex and age",
    "四面板分层火山（Male/Female/Age<65/Age≥65）；各面板标题含层样本量；y 轴 −log10(P)；化学名标注 FDR 命中。",
    "Model 2；N=11,098。"
  )
}
tryCatch(draw_strata(), error = function(e) message("[batch2] Fig3 skip: ", conditionMessage(e)))

# ============================================================================
# Figure S7 WQS (47)
# ============================================================================
wqs <- file.path(src_ds, "Table_WQS_weights.csv")
wt <- utils::read.csv(wqs, stringsAsFactors = FALSE, check.names = FALSE)
wt$lab <- chem_name(wt$mix_name, name = wt$exposure_name, raw = wt$exposure_raw)
ord <- order(-as.numeric(wt$mean_weight))
wt$lab <- factor(wt$lab[ord], levels = rev(unique(wt$lab[ord])))
wt$w <- as.numeric(wt$mean_weight)[ord]
# reorder frame
wt <- wt[ord, , drop = FALSE]
wt$lab <- factor(as.character(wt$lab), levels = rev(unique(as.character(wt$lab))))
h <- max(8.5, 0.15 * nrow(wt) + 1.6)
p7 <- ggplot(wt, aes(w, lab, fill = w)) +
  geom_col(width = 0.85) +
  scale_fill_gradientn(colours = c("#DEEBF7", "#9ECAE1", "#4292C6", "#2171B5", "#08306B"), guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.05))) +
  labs(x = "Weight", y = NULL) +
  theme_bw(base_size = 9, base_family = .font) +
  theme(
    panel.grid.major.y = element_blank(),
    axis.text.y = element_text(size = 6.8, family = .font),
    plot.title = element_blank()
  )
save_pdf(p7, file.path(fig_pdf, "Figure S7. WQS weights.pdf"), 7.4, h)
write_md(
  "Figure S7. WQS weights",
  sprintf(
    "gWQS 相对权重条形图；输入组分 = %d（非 63 全面板）；化学名展示；权重和 = 1。",
    nrow(wt)
  ),
  "q=4；bootstrap=1000；协变量同 Model 2。"
)

# ============================================================================
# Figure S1 DAG — colored Model2 nodes + wording
# ============================================================================
nodes <- data.frame(
  id = c("sex", "race", "PIR", "Alcohol", "eGFR", "Toxicants", "Cancer"),
  label = c("sex", "race/ethnicity", "PIR", "alcohol use", "eGFR",
            "Environmental toxicants", "prevalent cancer"),
  role = c("cov", "cov", "cov", "cov", "cov", "exp", "out"),
  x = c(0.12, 0.12, 0.22, 0.38, 0.88, 0.48, 0.58),
  y = c(0.82, 0.48, 0.18, 0.12, 0.55, 0.78, 0.48),
  lx = c(-0.02, -0.02, 0.00, 0.00, 0.06, 0.00, 0.00),
  ly = c(0.08, 0.08, -0.08, -0.08, 0.00, 0.08, -0.09),
  stringsAsFactors = FALSE
)
edges <- rbind(
  data.frame(from = "sex", to = "Toxicants"),
  data.frame(from = "sex", to = "Cancer"),
  data.frame(from = "race", to = "Toxicants"),
  data.frame(from = "race", to = "Cancer"),
  data.frame(from = "PIR", to = "Toxicants"),
  data.frame(from = "PIR", to = "Cancer"),
  data.frame(from = "PIR", to = "Alcohol"),
  data.frame(from = "Alcohol", to = "Cancer"),
  data.frame(from = "eGFR", to = "Cancer"),
  data.frame(from = "Toxicants", to = "Cancer"),
  data.frame(from = "Toxicants", to = "eGFR")
)
pos <- setNames(lapply(seq_len(nrow(nodes)), function(i) c(nodes$x[i], nodes$y[i])), nodes$id)
ed <- edges
ed$x <- vapply(ed$from, function(z) pos[[z]][1], numeric(1))
ed$y <- vapply(ed$from, function(z) pos[[z]][2], numeric(1))
ed$xend <- vapply(ed$to, function(z) pos[[z]][1], numeric(1))
ed$yend <- vapply(ed$to, function(z) pos[[z]][2], numeric(1))
r_node <- 0.024
for (i in seq_len(nrow(ed))) {
  dx <- ed$xend[i] - ed$x[i]; dy <- ed$yend[i] - ed$y[i]
  len <- sqrt(dx * dx + dy * dy)
  if (is.finite(len) && len > 1e-6) {
    ux <- dx / len; uy <- dy / len
    ed$x[i] <- ed$x[i] + ux * r_node
    ed$y[i] <- ed$y[i] + uy * r_node
    ed$xend[i] <- ed$xend[i] - ux * r_node
    ed$yend[i] <- ed$yend[i] - uy * r_node
  }
}
nodes$tx <- nodes$x + nodes$lx
nodes$ty <- nodes$y + nodes$ly
col_map <- c(cov = "#2166AC", exp = "#B2182B", out = "#4D4D4D")
p_s1 <- ggplot() +
  geom_segment(
    data = ed, aes(x = x, y = y, xend = xend, yend = yend),
    arrow = arrow(type = "closed", length = unit(0.10, "inches"), angle = 16),
    linewidth = 0.35, color = "grey25"
  ) +
  geom_point(data = nodes, aes(x, y, color = role), shape = 16, size = 6.2) +
  geom_point(data = nodes, aes(x, y), shape = 1, size = 6.8, color = "grey20", stroke = 0.6) +
  geom_text(data = nodes, aes(tx, ty, label = label), size = 3.5, family = .font) +
  scale_color_manual(
    values = col_map,
    breaks = c("cov", "exp", "out"),
    labels = c("Model 2 covariates", "Exposure", "Outcome"),
    name = NULL
  ) +
  coord_cartesian(xlim = c(0, 1), ylim = c(0, 1), expand = FALSE) +
  theme_void(base_family = .font) +
  theme(
    legend.position = c(0.82, 0.92),
    legend.text = element_text(size = 9, family = .font),
    plot.margin = margin(8, 8, 8, 8),
    plot.background = element_rect(fill = "white", color = NA)
  )
save_pdf(p_s1, file.path(fig_pdf, "Figure S1. DAG covariates.pdf"), 9.5, 6.2)
write_md(
  "Figure S1. DAG covariates",
  "DAG：Model 2 五节点（sex, race/ethnicity, PIR, alcohol use, eGFR）蓝色；暴露红色；结局 prevalent cancer。",
  "协变量经 UV→VIF→stepwise AIC 选定。"
)

# ============================================================================
# Methods write-up
# ============================================================================
methods <- c(
  "# Methods — Statistical analysis",
  "",
  "## Study population",
  paste0(
    "Adults aged ≥20 years were assembled from multi-cycle NHANES with linkage to environmental toxicant assays. ",
    "Ever cancer was defined by MCQ220 (case = response 1; non-case = response 2). ",
    "The extraction pool after dropping the 2017–2018 cycle file to avoid parallel cycle-file overlap was 114,644 participants ",
    "(123,541 − 8,897); the 2017–2018 and 2017–2020 outcome files in this delivery have disjoint SEQN sets. ",
    "The analysis start set (Figure 1) comprised n = 30,200 participants aged ≥20 years with toxicant linkage ",
    "(cancer cases = 2,732). Participants were then excluded for missing or non-positive urinary creatinine, ",
    "missing or non-positive WTSA2YR, or missingness in more than one-third of the cycle-available toxicant panel. ",
    "The analytic sample comprised n = 11,098 (cancer cases = 1,070). ",
    "Toxicant assay coverage in the source SPSS file extends through approximately 1999–2020.3 ",
    "(no 2021–2023 toxicant measurements), although cancer outcome files include later cycles."
  ),
  "",
  "## Toxicant processing",
  paste0(
    "Up to 63 toxicants across 9 chemical families entered ExWAS after LOD screening ",
    "(drop if missing >40% or under-LOD >90%; binary if under-LOD >30%; otherwise natural-log transform) ",
    "and urinary creatinine adjustment for urine analytes. ",
    "Measured values ≤0 were treated as under-LOD; LOD/√2 substitution was not used. ",
    "For continuous log exposures, non-positive values were set to missing (complete-case for that analyte)."
  ),
  "",
  "## Exposome-wide association study",
  paste0(
    "Primary ExWAS used unweighted logistic regression with odds ratios (ORs) per interquartile range (IQR) for continuous exposures. ",
    "Covariates were multiply imputed (MICE, m = 5, maxit = 5, seed = 123456) with estimates pooled by Rubin's rules. ",
    "Multiple testing was controlled by Benjamini–Hochberg false discovery rate (FDR). ",
    "Model 1 was unadjusted. Model 2 used a literature-informed DAG candidate pool screened by univariate P < 0.05, VIF < 4, and stepwise AIC, yielding: ",
    "sex, race/ethnicity, poverty income ratio, alcohol use, and eGFR ",
    "(CKD-EPI 2021, race-free equation from serum creatinine). ",
    "Alcohol use was the Yes/No field already present in the harmonized baseline table (not re-derived from ALQ items in this pipeline). ",
    "Smoking status was omitted from the main Model 2 and evaluated in sensitivity analyses (additional smoking adjustment; never-smokers). ",
    "Age was used for stratification (cut 65 years), not as a Model 2 adjuster."
  ),
  "",
  "## Environmental risk score and mixtures",
  paste0(
    "An environmental risk score (ERS) was constructed by adaptive elastic-net (gcdnet) with bootstrap inclusion ",
    "(B = 1000; seed = 123456; α = 0.9). ",
    "Survey-weighted logistic models used `survey::svydesign` with ids = SDMVPSU, strata = SDMVSTRA (cycle-aware where constructed), ",
    "weights = WTSA2YR, and nest = TRUE (lonely PSU adjusted) to estimate ERS–cancer associations ",
    "(continuous per IQR and High vs Low by median split) under the same Model 2 set. ",
    "Dose–response used a linear OR curve relative to the median with a nonlinearity check. ",
    "Weighted quantile sum (WQS) regression (gWQS, q = 4, bootstrap = 1000) summarized mixture weights on a ",
    "47-component input panel (not the full 63 screened toxicants); Figure S7 displays those 47 relative weights."
  ),
  "",
  "## Sensitivity and stratified analyses",
  paste0(
    "Survey-weighted ExWAS (same complex design as above), Model 2 plus smoking, never-smoker ExWAS, ",
    "and sex-/age-stratified ExWAS were reported as sensitivity or stratified analyses. ",
    "Table 1 group comparisons used unweighted Wilcoxon rank-sum tests for continuous variables and ",
    "chi-square or Fisher exact tests for categorical variables."
  ),
  "",
  "## Mediation (exploratory)",
  paste0(
    "Exploratory mediation used the R mediation package (B = 1000) on the risk-difference scale with a probit outcome link for medsens surfaces. ",
    "Analyses were restricted to analytic participants with non-missing Total protein or Albumin and complete Model 2 covariates, ERS, outcome, and positive WTSA2YR ",
    "(fitting n ≈ 9,533 / 9,543). Survey weights entered glm/lm as weights normalized to mean 1 (not a full svydesign). ",
    "Mediators retained for reporting were Total protein and Albumin."
  ),
  "",
  "## Numerical reporting",
  paste0(
    "ORs, 95% CIs, E-values, and mediation coefficients are reported to three decimal places; ",
    "P and FDR q values to three decimal places with values <0.001 shown as <0.001; ",
    "descriptive medians/IQRs to at most three decimals (trailing zeros trimmed); mixture weights to three decimals. ",
    "Counts use thousands separators."
  ),
  "",
  "## Software",
  "Analyses were performed in R. Package versions are listed in Methods_software_versions.txt and below.",
  readLines(file.path(BASE, "summary_results/Methods_software_versions.txt"), warn = FALSE)
)
writeLines(methods, file.path(BASE, "summary_results/Methods_statistical_analysis.md"))
message("[batch2] Methods updated")

message("[batch2] core volcano/WQS/S1/Methods done; external redraws next")
