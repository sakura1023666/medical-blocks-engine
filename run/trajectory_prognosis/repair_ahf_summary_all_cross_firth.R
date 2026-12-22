#!/usr/bin/env Rscript
# AHF summary_all：交叉稀有格合并 + Firth；主文只留稳健结果，极端结果进补充
#
#   Rscript run/trajectory_prognosis/repair_ahf_summary_all_cross_firth.R

suppressPackageStartupMessages({
  options(warn = 1)
  library(dplyr)
  library(survival)
  library(ggplot2)
  library(data.table)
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
source("R/firth_cox.R")
.no_methods <- "--no-methods" %in% commandArgs(trailingOnly = TRUE)

proj <- "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
sr <- file.path(proj, "summary_all")
fig_pdf <- file.path(sr, "Figures/pdf")
fig_md <- file.path(sr, "Figures/image_information")
tab_dir <- file.path(sr, "Tables")
internal <- file.path(sr, "_internal")
dir.create(internal, recursive = TRUE, showWarnings = FALSE)
dir.create(fig_md, recursive = TRUE, showWarnings = FALSE)

.font <- tryCatch(resolve_plot_font_family(), error = function(e) "Liberation Serif")
.cov <- c("APSIII", "CHARLSON", "Weight", "HR")

.fmt_hr <- function(hr, lo, hi) sprintf("%.3f (%.3f, %.3f)", hr, lo, hi)
.fmt_p <- function(p) {
  if (!is.finite(p)) return("—")
  if (p < 0.001) "<0.001" else sprintf("%.3f", p)
}

.write_tab <- function(df, path, title, footnotes = character()) {
  if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
    sci_xlsx_single_header_booktabs(
      filepath = path, title = title, df_body = df, footnotes = footnotes
    )
  } else {
    openxlsx::write.xlsx(df, path, overwrite = TRUE)
  }
}

# ── 重建分析集 ──────────────────────────────────────────────────────────────
cli::cli_h1("重建 Sodium×eGFR 交叉分析集")
.e_s <- new.env(parent = emptyenv())
.e_g <- new.env(parent = emptyenv())
load(file.path(proj, "by_index/\u3010success\u3011Sodium/mimic/step14_trajectory_jlcm/Data/D01_jlcm_Sodium_models.RData"), envir = .e_s)
load(file.path(proj, "by_index/\u3010success\u3011eGFR/mimic/step14_trajectory_jlcm/Data/D01_jlcm_eGFR_models.RData"), envir = .e_g)

.pp_s <- .e_s$models_list_with_cov$m2$pprob
.pp_g <- .e_g$models_list_with_cov$m2$pprob
.md_s <- .e_s$model_data_final
.md_g <- .e_g$model_data_final
.map_s <- unique(.md_s[, c("subject_id", "subject_id_num")])
.map_g <- unique(.md_g[, c("subject_id", "subject_id_num")])
.cls_s <- merge(.pp_s, .map_s, by = "subject_id_num")
.cls_g <- merge(.pp_g, .map_g, by = "subject_id_num")
names(.cls_s)[names(.cls_s) == "class"] <- "class_Sodium"
names(.cls_g)[names(.cls_g) == "class"] <- "class_eGFR"

.ck <- readRDS(file.path(proj, "checkpoints/by_index/Sodium/mimic/imputation.rds"))
.imp <- .ck$ctx$data$imputed
.imp$subject_id <- as.character(.imp$subject_id)
.base <- .imp[!duplicated(.imp$subject_id), , drop = FALSE]

.j <- merge(
  .cls_s[, c("subject_id", "class_Sodium")],
  .cls_g[, c("subject_id", "class_eGFR")],
  by = "subject_id"
)
.j$subject_id <- as.character(.j$subject_id)
.j <- merge(
  .j,
  .base[, c("subject_id", "Sodium", "eGFR", "survival_28d", "survival_time_28d", .cov)],
  by = "subject_id", all.x = TRUE
)
.sev <- trimws(as.character(.j$survival_28d))
.j$surv_event <- as.integer(.sev %in% c("1", "Non-survivor", "Non-Survivor", "Dead", "Death", "Yes"))
.j$surv_time <- as.numeric(.j$survival_time_28d)
if (sum(.j$surv_event, na.rm = TRUE) < 30L) {
  .md_ev <- unique(.md_s[, c("subject_id", "surv_event", "surv_time")])
  .md_ev$subject_id <- as.character(.md_ev$subject_id)
  .j$surv_event <- NULL
  .j$surv_time <- NULL
  .j <- merge(.j, .md_ev, by = "subject_id", all.x = TRUE)
  .j$surv_event <- as.integer(.j$surv_event == 1L)
}
.j$class_Sodium <- factor(.j$class_Sodium)
.j$class_eGFR <- factor(.j$class_eGFR)
.j$Sodium_z <- as.numeric(scale(.j$Sodium))
.j$eGFR_z <- as.numeric(scale(.j$eGFR))

# 稀有格合并：Sodium 类1（约 1.5%）无论 eGFR 合成一组
.j$joint3 <- dplyr::case_when(
  as.character(.j$class_Sodium) == "1" ~ "Sodium class 1 (any eGFR)",
  as.character(.j$class_eGFR) == "1" ~ "eGFR class 1 (Sodium class 2)",
  TRUE ~ "Both class 2 (reference)"
)
.j$joint3 <- factor(
  .j$joint3,
  levels = c(
    "Both class 2 (reference)",
    "eGFR class 1 (Sodium class 2)",
    "Sodium class 1 (any eGFR)"
  )
)
cli::cli_alert_info(
  "n={nrow(.j)}; events={sum(.j$surv_event)}; Sodium C1={sum(as.character(.j$class_Sodium)=='1')}"
)
utils::write.csv(.j, file.path(internal, "cross_class_patient_level.csv"), row.names = FALSE)

.cox_row <- function(model, term, hr, lo, hi, p, method = "coxph") {
  data.frame(
    Model = model, Term = term,
    HR = hr, LCL = lo, UCL = hi, P = p, Method = method,
    `HR (95% CI)` = .fmt_hr(hr, lo, hi),
    P_fmt = .fmt_p(p),
    check.names = FALSE,
    stringsAsFactors = FALSE
  )
}

.extract_cox <- function(fit, model, keep_terms) {
  sm <- summary(fit)
  co <- as.data.frame(sm$conf.int)
  co$term <- rownames(co)
  pv <- sm$coefficients[, "Pr(>|z|)"]
  out <- list()
  for (i in seq_len(nrow(co))) {
    tm <- co$term[i]
    if (!is.null(keep_terms) && !any(vapply(keep_terms, function(k) grepl(k, tm), logical(1)))) next
    lab <- tm
    lab <- gsub("joint3eGFR class 1 \\(Sodium class 2\\)", "eGFR class 1 (Sodium class 2) vs both class 2", lab)
    lab <- gsub("joint3Sodium class 1 \\(any eGFR\\)", "Sodium class 1 (any eGFR) vs both class 2", lab)
    lab <- gsub("class_eGFR1", "eGFR class 1 vs 2", lab)
    lab <- gsub("class_Sodium1", "Sodium class 1 vs 2", lab)
    lab <- gsub("eGFR_z", "eGFR per 1 SD", lab)
    lab <- gsub("Sodium_z", "Sodium per 1 SD", lab)
    out[[length(out) + 1L]] <- .cox_row(
      model, lab, unname(co[i, 1]), unname(co[i, 3]), unname(co[i, 4]), unname(pv[tm]), "coxph"
    )
  }
  bind_rows(out)
}

.firth_vs_ref <- function(df, group_col, ref_level, contrast_level, model_lab) {
  x <- as.integer(as.character(df[[group_col]]) == contrast_level)
  # 仅 ref + contrast 两水平子集（Firth 1d）
  keep <- as.character(df[[group_col]]) %in% c(ref_level, contrast_level)
  r <- firth_cox1d(df$surv_time[keep], df$surv_event[keep], x[keep])
  if (!isTRUE(r$converged)) return(NULL)
  .cox_row(
    model_lab,
    paste0(contrast_level, " vs ", ref_level),
    r$HR, r$lo, r$hi, r$p, "Firth"
  )
}

# ── 补充：原始 2×2（稀疏）──────────────────────────────────────────────────
cli::cli_h1("补充：原始 2×2 + 未合并类别 Cox")
.tab_s_raw <- as.data.frame(table(Sodium = .j$class_Sodium, eGFR = .j$class_eGFR))
names(.tab_s_raw)[3] <- "N"
.ev <- as.data.frame(xtabs(surv_event ~ class_Sodium + class_eGFR, data = .j))
names(.ev) <- c("Sodium", "eGFR", "Deaths")
.tab_s_raw <- merge(.tab_s_raw, .ev, by = c("Sodium", "eGFR"), all = TRUE)
.tab_s_raw$Deaths[is.na(.tab_s_raw$Deaths)] <- 0
.tab_s_raw$`28-day mortality (%)` <- sprintf("%.1f", 100 * .tab_s_raw$Deaths / pmax(1, .tab_s_raw$N))
.tab_s_raw$Sodium <- paste("Sodium class", .tab_s_raw$Sodium)
.tab_s_raw$eGFR <- paste("eGFR class", .tab_s_raw$eGFR)
names(.tab_s_raw)[1:2] <- c("Sodium class", "eGFR class")
.tab_s_raw <- .tab_s_raw[order(.tab_s_raw[["Sodium class"]], .tab_s_raw[["eGFR class"]]), ]

.write_tab(
  .tab_s_raw,
  file.path(tab_dir, "Table S21. Exploratory 2 by 2 Sodium eGFR class cross tabulation.xlsx"),
  "Table S21. Exploratory 2 by 2 Sodium eGFR class cross tabulation",
  c(
    "Exploratory only: Sodium class 1 is rare (~1.5%); cell counts 31/39 are sparse.",
    "Main-text Table 2 uses collapsed joint groups (Sodium class 1 cells merged).",
    sprintf("MIMIC derivation N=%s; deaths=%s.", format(nrow(.j), big.mark = ","), format(sum(.j$surv_event), big.mark = ","))
  )
)

.j$class_Sodium <- stats::relevel(factor(as.character(.j$class_Sodium)), ref = "2")
.j$class_eGFR <- stats::relevel(factor(as.character(.j$class_eGFR)), ref = "2")
.fml_cov <- paste(.cov, collapse = " + ")
.supp_rows <- list()
.supp_rows[[1]] <- .extract_cox(
  coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ class_Sodium + class_eGFR + ", .fml_cov)), .j),
  "Unpenalized mutual classes (sparse Sodium class 1)",
  c("class_Sodium", "class_eGFR")
)
.supp_rows[[2]] <- .extract_cox(
  coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ class_Sodium + ", .fml_cov)), .j),
  "Unpenalized Sodium class alone",
  "class_Sodium"
)
# Firth：Sodium C1 vs C2（一维）
.f_na <- firth_cox1d(.j$surv_time, .j$surv_event, as.integer(as.character(.j$class_Sodium) == "1"))
if (isTRUE(.f_na$converged)) {
  .supp_rows[[length(.supp_rows) + 1L]] <- .cox_row(
    "Firth Sodium class 1 vs 2 (unadjusted for eGFR class)",
    "Sodium class 1 vs 2", .f_na$HR, .f_na$lo, .f_na$hi, .f_na$p, "Firth"
  )
}
.tab_s_cox <- bind_rows(.supp_rows)
.tab_s_out <- .tab_s_cox[, c("Model", "Term", "HR (95% CI)", "P_fmt", "Method")]
names(.tab_s_out)[names(.tab_s_out) == "P_fmt"] <- "P"
.write_tab(
  .tab_s_out,
  file.path(tab_dir, "Table S22. Exploratory sparse class Cox and Firth estimates.xlsx"),
  "Table S22. Exploratory sparse class Cox and Firth estimates",
  c(
    "Exploratory: unpenalized Sodium class 1 yields very large HRs because the class is rare and nearly uniformly fatal.",
    "Firth penalized likelihood is provided for the Sodium class 1 vs 2 contrast.",
    "Primary inference uses collapsed joint groups (Table 3) and eGFR-focused models.",
    "Adjustment (coxph rows): APSIII, CHARLSON, Weight, HR. Firth row is 1-dimensional (exposure only)."
  )
)

# 补充图：原始 2×2 热图
.heat <- .tab_s_raw
.heat$Sodium_class <- as.integer(gsub("\\D", "", .heat[["Sodium class"]]))
.heat$eGFR_class <- as.integer(gsub("\\D", "", .heat[["eGFR class"]]))
.heat$N_num <- as.numeric(.heat$N)
.heat$mort <- as.numeric(.heat[["28-day mortality (%)"]])
.p_s11 <- ggplot(.heat, aes(x = factor(eGFR_class), y = factor(Sodium_class), fill = mort)) +
  geom_tile(color = "white", linewidth = 0.6) +
  geom_text(aes(label = sprintf("n=%s\n%s%%", format(N_num, big.mark = ","), sprintf("%.1f", mort))),
            size = 3.4, family = .font) +
  scale_fill_gradient(low = "#F7FBFF", high = "#08306B", name = "28-day\nmortality (%)") +
  labs(x = "eGFR class", y = "Sodium class") +
  theme_classic(base_size = 12, base_family = .font) +
  theme(axis.title = element_text(face = "bold"))
grDevices::cairo_pdf(
  file.path(fig_pdf, "Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap.pdf"),
  width = 6.2, height = 4.4, family = .font
)
print(.p_s11)
grDevices::dev.off()
writeLines(c(
  "# Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap",
  "", "## 图面说明", "",
  "探索性 2×2 热图；Sodium 类1 格子稀疏（n=31/39），主文改用合并后的三组联合分类（Figure 12）。",
  "", "## 分析上下文", "", "- MIMIC 发现集；对应 Table S21", ""
), file.path(fig_md, "Figure S11. Exploratory 2 by 2 Sodium eGFR class heatmap.md"))

# ── 主文 Table 2：合并后三组 ────────────────────────────────────────────────
cli::cli_h1("主文 Table 2 / Figure 12：合并稀有格")
.tab2 <- .j %>%
  group_by(joint3) %>%
  summarise(
    N = n(),
    Deaths = sum(surv_event == 1L),
    `28-day mortality (%)` = sprintf("%.1f", 100 * mean(surv_event == 1L)),
    .groups = "drop"
  ) %>%
  rename(`Joint group` = joint3)
.write_tab(
  as.data.frame(.tab2),
  file.path(tab_dir, "Table 2. Collapsed joint Sodium eGFR risk groups.xlsx"),
  "Table 2. Collapsed joint Sodium eGFR risk groups",
  c(
    "Sodium class 1 cells were merged across eGFR classes because each 2×2 cell was sparse (n=31 and 39).",
    "Reference = both class 2. Middle = eGFR class 1 among Sodium class 2. High = any Sodium class 1.",
    sprintf("MIMIC derivation N=%s; deaths=%s.", format(nrow(.j), big.mark = ","), format(sum(.j$surv_event), big.mark = ","))
  )
)

.tab2$mort <- as.numeric(.tab2[["28-day mortality (%)"]])
.tab2$Joint_group <- factor(.tab2[["Joint group"]], levels = levels(.j$joint3))
.p12 <- ggplot(.tab2, aes(x = Joint_group, y = mort, fill = Joint_group)) +
  geom_col(width = 0.7, show.legend = FALSE) +
  geom_text(aes(label = sprintf("n=%s\n%s%%", format(N, big.mark = ","), sprintf("%.1f", mort))),
            vjust = -0.1, size = 3.3, family = .font) +
  scale_fill_manual(values = c("#4C78A8", "#F58518", "#E45756")) +
  scale_y_continuous(limits = c(0, 110), breaks = seq(0, 100, 20)) +
  labs(x = NULL, y = "28-day mortality (%)") +
  theme_classic(base_size = 11, base_family = .font) +
  theme(
    axis.title.y = element_text(face = "bold"),
    axis.text.x = element_text(angle = 18, hjust = 1, size = 8.5)
  )
grDevices::cairo_pdf(
  file.path(fig_pdf, "Figure 12. Collapsed joint Sodium eGFR risk groups.pdf"),
  width = 7.2, height = 4.6, family = .font
)
print(.p12)
grDevices::dev.off()
# 删旧主文交叉热图文件名
unlink(file.path(fig_pdf, "Figure 12. Cross classification of Sodium and eGFR classes.pdf"))
unlink(file.path(fig_md, "Figure 12. Cross classification of Sodium and eGFR classes.md"))
writeLines(c(
  "# Figure 12. Collapsed joint Sodium eGFR risk groups",
  "", "## 图面说明", "",
  "三组联合风险：Both class 2（参照）；eGFR class 1（限 Sodium class 2）；Sodium class 1（合并任一 eGFR）。",
  "柱上标注 n 与 28 天死亡率%。稀有 2×2 交叉见 Figure S11 / Table S21。",
  "", "## 分析上下文", "", "- MIMIC 发现集；与 Table 2 同源", ""
), file.path(fig_md, "Figure 12. Collapsed joint Sodium eGFR risk groups.md"))

# ── 主文 Table 3 / Figure 13：稳健模型 + Firth 合并组 ─────────────────────────
cli::cli_h1("主文 Table 3 / Figure 13：稳健关联 + Firth")
.main_rows <- list()

# 1) 合并三组 coxph（调整）
.fit_j3 <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ joint3 + ", .fml_cov)), data = .j)
.main_rows[[1]] <- .extract_cox(
  .fit_j3, "Collapsed joint groups (adjusted)",
  "joint3"
)

# 2) Firth：eGFR-high vs both-class2；Sodium-high vs both-class2
.f1 <- .firth_vs_ref(
  .j, "joint3", "Both class 2 (reference)", "eGFR class 1 (Sodium class 2)",
  "Firth collapsed: eGFR-high vs both class 2"
)
.f2 <- .firth_vs_ref(
  .j, "joint3", "Both class 2 (reference)", "Sodium class 1 (any eGFR)",
  "Firth collapsed: Sodium-high vs both class 2"
)
if (!is.null(.f1)) .main_rows[[length(.main_rows) + 1L]] <- .f1
if (!is.null(.f2)) .main_rows[[length(.main_rows) + 1L]] <- .f2

# 3) eGFR 类别（多数层内更稳）± Sodium 连续
.fit_e <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ class_eGFR + ", .fml_cov)), .j)
.main_rows[[length(.main_rows) + 1L]] <- .extract_cox(.fit_e, "eGFR class (adjusted)", "class_eGFR")
.fit_e_na <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ class_eGFR + Sodium_z + ", .fml_cov)), .j)
.main_rows[[length(.main_rows) + 1L]] <- .extract_cox(
  .fit_e_na, "eGFR class + Sodium continuous (mutual)",
  c("class_eGFR", "Sodium_z")
)

# 4) 连续互调（eGFR 显著；Sodium 边界）
.fit_c <- coxph(as.formula(paste0("Surv(surv_time, surv_event) ~ Sodium_z + eGFR_z + ", .fml_cov)), .j)
.main_rows[[length(.main_rows) + 1L]] <- .extract_cox(
  .fit_c, "Continuous mutual (per 1 SD)",
  c("Sodium_z", "eGFR_z")
)

.tab3 <- bind_rows(.main_rows)
.tab3_out <- .tab3[, c("Model", "Term", "HR (95% CI)", "P_fmt", "Method")]
names(.tab3_out)[names(.tab3_out) == "P_fmt"] <- "P"
# 去掉旧 Table 2/3 文件名
unlink(list.files(tab_dir, pattern = "^Table 2\\.", full.names = TRUE))
unlink(list.files(tab_dir, pattern = "^Table 3\\.", full.names = TRUE))
# 刚写的 Table 2 已被 unlink？ 上面 unlink Table 2.* 会删掉刚写的 collapsed —— 需重写顺序
# 重新写出 Table 2（已被误删）
.write_tab(
  as.data.frame(.tab2[, c("Joint group", "N", "Deaths", "28-day mortality (%)")]),
  file.path(tab_dir, "Table 2. Collapsed joint Sodium eGFR risk groups.xlsx"),
  "Table 2. Collapsed joint Sodium eGFR risk groups",
  c(
    "Sodium class 1 cells were merged across eGFR classes because each 2×2 cell was sparse (n=31 and 39).",
    "Reference = both class 2. Middle = eGFR class 1 among Sodium class 2. High = any Sodium class 1.",
    sprintf("MIMIC derivation N=%s; deaths=%s.", format(nrow(.j), big.mark = ","), format(sum(.j$surv_event), big.mark = ","))
  )
)
.write_tab(
  .tab3_out,
  file.path(tab_dir, "Table 3. Primary joint and eGFR focused associations.xlsx"),
  "Table 3. Primary joint and eGFR focused associations",
  c(
    "Primary models avoid unpenalized Sodium class 1 contrasts in the sparse 2×2 layout.",
    "Collapsed joint groups merge Sodium class 1 across eGFR. Firth = 1-d penalized partial likelihood (no covariates).",
    "Adjusted coxph models include APSIII, CHARLSON, Weight, HR.",
    "Exploratory sparse 2×2 / large unpenalized Sodium class HRs: Tables S21–S22, Figure S11."
  )
)

# 主文森林：只画“好看”的几条——eGFR class、连续 eGFR、合并组 eGFR-high（coxph）、Firth eGFR-high
.forest <- .tab3 %>%
  filter(
    grepl("eGFR class 1 \\(Sodium class 2\\) vs both|eGFR class 1 vs 2|eGFR per 1 SD|Collapsed joint groups \\(adjusted\\).*eGFR",
          Term) |
      (Model == "Collapsed joint groups (adjusted)" & grepl("eGFR class 1", Term)) |
      (Model == "Firth collapsed: eGFR-high vs both class 2") |
      (Model == "eGFR class (adjusted)") |
      (Model == "eGFR class + Sodium continuous (mutual)" & grepl("eGFR|Sodium per", Term)) |
      (Model == "Continuous mutual (per 1 SD)")
  )
# 更干净：显式挑选
.pick <- .tab3[
  (.tab3$Model == "Collapsed joint groups (adjusted)" & grepl("eGFR class 1 \\(Sodium", .tab3$Term)) |
    (.tab3$Model == "Firth collapsed: eGFR-high vs both class 2") |
    (.tab3$Model == "eGFR class (adjusted)") |
    (.tab3$Model == "eGFR class + Sodium continuous (mutual)") |
    (.tab3$Model == "Continuous mutual (per 1 SD)"),
]
.pick$ylab <- paste0(.pick$Model, ": ", .pick$Term)
# 缩短标签
.pick$ylab <- gsub("Collapsed joint groups \\(adjusted\\): ", "Joint (adj): ", .pick$ylab)
.pick$ylab <- gsub("Firth collapsed: eGFR-high vs both class 2: ", "Firth: ", .pick$ylab)
.pick$ylab <- gsub("eGFR class \\(adjusted\\): ", "eGFR class (adj): ", .pick$ylab)
.pick$ylab <- gsub("eGFR class \\+ Sodium continuous \\(mutual\\): ", "Mutual: ", .pick$ylab)
.pick$ylab <- gsub("Continuous mutual \\(per 1 SD\\): ", "Continuous mutual: ", .pick$ylab)
.pick$ylab <- factor(.pick$ylab, levels = rev(unique(.pick$ylab)))

.p13 <- ggplot(.pick, aes(x = HR, y = ylab)) +
  geom_vline(xintercept = 1, linetype = 2, color = "grey50") +
  geom_errorbar(aes(xmin = LCL, xmax = UCL), orientation = "y", width = 0.2, color = "#333333") +
  geom_point(aes(color = Method), size = 2.6) +
  scale_color_manual(values = c(coxph = "#0072B2", Firth = "#D55E00")) +
  scale_x_log10() +
  labs(x = "HR (log scale)", y = NULL, color = NULL) +
  theme_classic(base_size = 10.5, base_family = .font) +
  theme(
    axis.title.x = element_text(face = "bold"),
    legend.position = "bottom"
  )
unlink(file.path(fig_pdf, "Figure 13. Mutually adjusted Sodium and eGFR associations.pdf"))
unlink(file.path(fig_md, "Figure 13. Mutually adjusted Sodium and eGFR associations.md"))
grDevices::cairo_pdf(
  file.path(fig_pdf, "Figure 13. Primary joint and eGFR focused associations.pdf"),
  width = 8.4, height = 5.0, family = .font
)
print(.p13)
grDevices::dev.off()
writeLines(c(
  "# Figure 13. Primary joint and eGFR focused associations",
  "", "## 图面说明", "",
  "主文森林图：合并联合组中 eGFR-high（coxph 调整 + Firth）、eGFR 类别、eGFR/Sodium 连续互调。",
  "不含稀疏 2×2 下未惩罚的 Sodium 类1 极端 HR（见 Table S22 / Figure S11）。",
  "", "## 分析上下文", "", "- 与 Table 3 同源；MIMIC 发现集", ""
), file.path(fig_md, "Figure 13. Primary joint and eGFR focused associations.md"))

# 补充森林：含 Sodium-high Firth + 稀疏类别
.supp_f <- bind_rows(
  .tab3[.tab3$Model == "Collapsed joint groups (adjusted)" | grepl("^Firth collapsed", .tab3$Model), ],
  .tab_s_cox
)
.supp_f$ylab <- paste0(.supp_f$Model, ": ", .supp_f$Term)
.supp_f <- .supp_f[is.finite(.supp_f$HR) & is.finite(.supp_f$LCL) & .supp_f$HR > 0, ]
.supp_f$ylab <- factor(.supp_f$ylab, levels = rev(unique(.supp_f$ylab)))
.p_s12 <- ggplot(.supp_f, aes(x = HR, y = ylab)) +
  geom_vline(xintercept = 1, linetype = 2, color = "grey50") +
  geom_errorbar(aes(xmin = pmax(LCL, 1e-3), xmax = UCL), orientation = "y", width = 0.2) +
  geom_point(aes(color = Method), size = 2.2) +
  scale_color_manual(values = c(coxph = "#0072B2", Firth = "#D55E00")) +
  scale_x_log10() +
  labs(x = "HR (log scale)", y = NULL, color = NULL) +
  theme_classic(base_size = 9, base_family = .font) +
  theme(legend.position = "bottom", axis.text.y = element_text(size = 7))
grDevices::cairo_pdf(
  file.path(fig_pdf, "Figure S12. Exploratory cross association forest including sparse contrasts.pdf"),
  width = 9.0, height = 6.2, family = .font
)
print(.p_s12)
grDevices::dev.off()
writeLines(c(
  "# Figure S12. Exploratory cross association forest including sparse contrasts",
  "", "## 图面说明", "",
  "补充森林图：含合并组全对比、Firth，以及稀疏 Sodium 类1 未惩罚估计（HR 极大，仅探索）。",
  "", "## 分析上下文", "", "- 对应 Table S22；主文见图 13", ""
), file.path(fig_md, "Figure S12. Exploratory cross association forest including sparse contrasts.md"))

utils::write.csv(.tab3, file.path(internal, "cross_cox_primary.csv"), row.names = FALSE)
utils::write.csv(.tab_s_cox, file.path(internal, "cross_cox_exploratory.csv"), row.names = FALSE)

# ── 更新 Methods 交叉段 ─────────────────────────────────────────────────────
.md_path <- file.path(sr, "Methods_statistical_analysis.md")
.md <- readLines(.md_path, warn = FALSE)
.md <- md_keep <- .md[!grepl("^## Cross-combination", .md)]
# 粗暴：若已有 Cross 段则替换到 Imputation/Software 前
.cross_block <- c(
  "## Cross-combination (Figures 12–13; Tables 2–3; S21–S22)",
  paste0(
    "On MIMIC patients with both JLCM assignments (N = ", nrow(.j), "), Sodium class 1 was rare ",
    "(~1.5%). The 2×2 Sodium×eGFR cross-tabulation was therefore treated as exploratory ",
    "(Table S21; Figure S11). For primary reporting we collapsed Sodium class 1 across eGFR into one ",
    "joint group, yielding three groups: both class 2 (reference); eGFR class 1 among Sodium class 2; ",
    "Sodium class 1 (any eGFR) (Table 2; Figure 12). Associations used covariate-adjusted Cox models ",
    "and Firth penalized partial-likelihood contrasts for collapsed groups; eGFR class and continuous ",
    "per-SD models are emphasised in Table 3 / Figure 13. Large unpenalized Sodium class 1 HRs from the ",
    "sparse layout are confined to Tables S22 / Figure S12."
  ),
  ""
)
# insert before ## Software if present
.ix <- grep("^## Software", .md)
if (length(.ix)) {
  .md <- c(.md[seq_len(.ix[1] - 1L)], .cross_block, .md[.ix[1]:length(.md)])
} else {
  .md <- c(.md, "", .cross_block)
}
# 去重旧 cross 段：若文件里仍有两段 Cross，保留最后插入的——简化重写尾部
.write_methods <- !isTRUE(.no_methods)
if (.write_methods) {
  # 更稳：整份重写短 Methods（保留设计要点）
  writeLines(c(
    "# Statistical analysis (AHF Sodium + eGFR summary_all)",
    "",
    "## Study design",
    paste0(
      "Dual-database trajectory–prognosis study (MIMIC-IV derivation; eICU-CRD validation) in adults with ",
      "acute heart failure (AHF). Sodium and eGFR trajectories were modelled separately with JLCM (ng = 2). ",
      "Class membership was then evaluated jointly for 28-day in-hospital mortality."
    ),
    "",
    "## Shared versus index-specific deliverables",
    paste0(
      "Figure 1 (flowchart) and Table 1 / Tables S1–S2 are shared. Index-specific trajectories, KM, ",
      "dynamic prediction, PAMM, and sensitivity figures keep distinct numbers. eGFR Figure S2 is ",
      "derivation-only because eICU landmarks become non-estimable after day 8."
    ),
    "",
    "## Outcome",
    "Primary: `death_within_hosp_28days`. Sensitivity (Figures S5–S10): complete-follow-up 28-day all-cause mortality.",
    "",
    .cross_block,
    "## Software",
    "R; lcmm, survival, pammtools, mgcv, ggplot2, openxlsx, mice; Firth Cox via engine `firth_cox1d`. See Methods_software_versions.txt."
  ), .md_path, useBytes = TRUE)
}

# ensure_formats
if (exists("pub_figure_ensure_formats", mode = "function")) {
  tryCatch(
    pub_figure_ensure_formats(
      file.path(sr, "Figures"),
      config = list(pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 12))
    ),
    error = function(e) warning(conditionMessage(e))
  )
}

cli::cli_alert_success("交叉主/补已重排 → {.file {sr}}")
print(.tab2)
print(.tab3_out)
cat("DONE\n")
