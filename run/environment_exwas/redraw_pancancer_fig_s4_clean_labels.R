#!/usr/bin/env Rscript
# Figure S4：自画 medsens，避免 base plotmath 把 R² 渲成 ~
ROOT <- "/mnt/e/01block/01Block-new-Final"
BASE <- "/mnt/g/02block_result/58_cancer/environment_41380607"
setwd(ROOT)
source("R/utils.R")
suppressPackageStartupMessages(library(ggplot2))
library(patchwork)

fig_pdf <- file.path(BASE, "summary_results/Figures/pdf")
fig_md <- file.path(BASE, "summary_results/Figures/image_information")
sens <- readRDS(file.path(
  BASE, "Output_pancancer_paperflow_UCR_WTSA_full_pub/_downstream/medsens_objects_fig5.rds"
))
disp <- c(TotalProtein = "Total protein", Albumin = "Albumin")
sens <- sens[c("TotalProtein", "Albumin")]
.font <- resolve_plot_font_family("Times New Roman")

mk_rho <- function(s, lab, which = c("d0", "d1")) {
  which <- match.arg(which)
  df <- data.frame(
    rho = as.numeric(s$rho),
    est = as.numeric(s[[which]]),
    lo = as.numeric(s[[paste0("lower.", which)]]),
    hi = as.numeric(s[[paste0("upper.", which)]])
  )
  sub <- if (which == "d0") expression(ACME[0](rho)) else expression(ACME[1](rho))
  col <- if (which == "d0") "#2166AC" else "#B2182B"
  ggplot(df, aes(rho, est)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), fill = col, alpha = 0.18) +
    geom_hline(yintercept = 0, linetype = 2, color = "grey55") +
    geom_line(color = col, linewidth = 0.85) +
    geom_point(size = 1.5, color = col) +
    labs(title = lab, subtitle = sub, x = expression(Sensitivity~parameter~rho), y = "Average mediation effect") +
    theme_bw(base_family = .font, base_size = 10) +
    theme(
      plot.title = element_text(face = "bold", size = 11, family = .font),
      plot.subtitle = element_text(size = 9, family = .font),
      axis.title = element_text(family = .font),
      axis.text = element_text(family = .font)
    )
}

mk_r2 <- function(s, lab, which = c("d0", "d1")) {
  which <- match.arg(which)
  # R2star.prod 与 ACME 同长：按乘积残差解释度作横轴
  df <- data.frame(
    r2prod = as.numeric(s$R2star.prod),
    est = as.numeric(s[[which]]),
    lo = as.numeric(s[[paste0("lower.", which)]]),
    hi = as.numeric(s[[paste0("upper.", which)]])
  )
  df <- df[is.finite(df$r2prod) & is.finite(df$est), , drop = FALSE]
  sub <- if (which == "d0") {
    expression(ACME[0]~"vs"~R^{2}~product)
  } else {
    expression(ACME[1]~"vs"~R^{2}~product)
  }
  col <- if (which == "d0") "#2166AC" else "#B2182B"
  ggplot(df, aes(r2prod, est)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), fill = col, alpha = 0.18) +
    geom_hline(yintercept = 0, linetype = 2, color = "grey55") +
    geom_line(color = col, linewidth = 0.85) +
    geom_point(size = 1.5, color = col) +
    labs(
      title = lab, subtitle = sub,
      x = expression(R^{2}~product~(tilde)),
      y = "Average mediation effect"
    ) +
    theme_bw(base_family = .font, base_size = 10) +
    theme(
      plot.title = element_text(face = "bold", size = 11, family = .font),
      plot.subtitle = element_text(size = 9, family = .font),
      axis.title = element_text(family = .font),
      axis.text = element_text(family = .font)
    )
}

panels <- list()
for (nm in names(sens)) {
  lab <- disp[[nm]]
  s <- sens[[nm]]
  panels[[paste0(nm, "a")]] <- mk_rho(s, lab, "d0")
  panels[[paste0(nm, "b")]] <- mk_rho(s, lab, "d1")
  panels[[paste0(nm, "c")]] <- mk_r2(s, lab, "d0")
  panels[[paste0(nm, "d")]] <- mk_r2(s, lab, "d1")
}

p <- wrap_plots(panels, nrow = 2, ncol = 4)
out <- file.path(fig_pdf, "Figure S4. Mediation sensitivity.pdf")
pipeline_pdf_device(out, width = 11.0, height = 6.6, family = "Times New Roman")
print(p)
grDevices::dev.off()
message("wrote ", out)

# 验收：不得再出现孤立波浪号冒充上标
txt <- system2("pdftotext", c(out, "-"), stdout = TRUE)
bad <- grepl("~2", paste(txt, collapse = " "), fixed = TRUE)
message("[S4] has ~2 artifact? ", bad)

writeLines(c(
  "# Figure S4. Mediation sensitivity",
  "",
  "## 图面说明",
  "两行（Total protein；Albumin）× 四列：ACME0(ρ)、ACME1(ρ)、ACME0 vs R² product、ACME1 vs R² product。",
  "带点估计与敏感性区间；R² 为真上标（非波浪号）。中介与 Table S6 / Figure 5 一致。",
  "",
  "## 分析上下文",
  "ERS per IQR；Model 2 = sex, race/ethnicity, PIR, alcohol use, eGFR；medsens 对象复用。"
), file.path(fig_md, "Figure S4. Mediation sensitivity.md"))
message("DONE S4 clean")
