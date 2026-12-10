#!/usr/bin/env Rscript
# P1 fixes: LASSO table+Fig10 note; S1 bio subtitle; S4/S7 RCS rows; S5/S8 KM xlim36;
# Fig9 duplicate Decision curve title.
suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
  library(survival)
  library(rms)
})

root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
deliv <- "/mnt/g/02block_result/53_NPC/ml_40395549/summary（all）"
pdf_out <- file.path(deliv, "Figures", "pdf")
md_out <- file.path(deliv, "Figures", "image_information")
tbl_out <- file.path(deliv, "Tables")
dir.create(pdf_out, FALSE, TRUE)
dir.create(md_out, FALSE, TRUE)
dir.create(tbl_out, FALSE, TRUE)

source(file.path(root, "R/utils.R"), local = FALSE)
if (file.exists(file.path(root, "R/pub_xlsx_surgical.R"))) {
  source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)
}

font <- "Liberation Serif"
`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L || (is.character(a) && !nzchar(a[[1]]))) b else a

.save_cairo <- function(path, plot, w, h) {
  if (file.exists(path)) unlink(path)
  grDevices::cairo_pdf(path, width = w, height = h, family = font)
  print(plot)
  grDevices::dev.off()
}

.write_md <- function(stem, face, ctx) {
  writeLines(
    c(paste0("# ", stem), "", "## 图面说明", face, "", "## 分析上下文", ctx),
    file.path(md_out, paste0(stem, ".md")),
    useBytes = TRUE
  )
}

.message <- function(...) cat(sprintf(...), "\n", sep = "")

# ── helpers: RCS panel ──────────────────────────────────────────────
.fmt_p <- function(label, pv) {
  pv <- suppressWarnings(as.numeric(pv)[1L])
  if (!is.finite(pv)) return(paste0(label, " = NA"))
  if (pv < 0.001) return(paste0(label, " < 0.001"))
  paste0(label, " = ", formatC(pv, digits = 3, format = "f"))
}
.extract_p <- function(fit_cox) {
  sm <- tryCatch(summary(fit_cox), error = function(e) NULL)
  if (is.null(sm)) return(list(p_overall = NA_real_, p_nonlinear = NA_real_))
  p_ov <- tryCatch(suppressWarnings(as.numeric(sm$logtest[3L]))[1L], error = function(e) NA_real_)
  p_nl <- tryCatch(suppressWarnings(as.numeric(sm$coefficients[2L, 5L]))[1L], error = function(e) NA_real_)
  list(p_overall = p_ov, p_nonlinear = p_nl)
}
.fit_rcs <- function(d, index, time_col, ev_col, covs = character(0)) {
  covs <- setdiff(intersect(covs, names(d)), index)
  rhs <- if (length(covs)) {
    paste(c(sprintf("rcs(%s, 3)", index), covs), collapse = " + ")
  } else {
    sprintf("rcs(%s, 3)", index)
  }
  f <- as.formula(sprintf("Surv(%s, %s) ~ %s", time_col, ev_col, rhs))
  fit_cph <- cph(f, data = d, x = TRUE, y = TRUE, surv = TRUE)
  fit_cox <- coxph(f, data = d, x = TRUE)
  pe <- .extract_p(fit_cox)
  ref <- stats::median(d[[index]], na.rm = TRUE)
  qs <- stats::quantile(d[[index]], probs = c(0.05, 0.95), na.rm = TRUE, names = FALSE)
  if (is.finite(ref)) ref <- min(max(ref, qs[1]), qs[2])
  grid <- seq(qs[1], qs[2], length.out = 200)
  args <- list(fit_cph)
  args[[index]] <- grid
  args$fun <- exp
  args$ref.zero <- TRUE
  args$conf.int <- 0.95
  pr <- do.call(Predict, args)
  bd <- data.frame(
    x = as.numeric(pr[[index]]),
    HR = as.numeric(pr$yhat),
    lo = as.numeric(pr$lower),
    hi = as.numeric(pr$upper)
  )
  bd <- bd[is.finite(bd$x), , drop = FALSE]
  list(bd = bd, ref = ref, xlim = qs, p_overall = pe$p_overall, p_nonlinear = pe$p_nonlinear)
}
.panel_rcs <- function(res, title, xlab, col_line = "#1b9e77", ylim = c(0, 5)) {
  bd <- res$bd
  y0 <- ylim[1]; y1 <- ylim[2]
  bd$HR[!is.finite(bd$HR) | bd$HR < y0 | bd$HR > y1] <- NA_real_
  bd$lo[!is.finite(bd$lo) | bd$lo < y0 | bd$lo > y1] <- NA_real_
  bd$hi[!is.finite(bd$hi) | bd$hi < y0 | bd$hi > y1] <- NA_real_
  p_lab <- paste(.fmt_p("P-overall", res$p_overall), .fmt_p("P-non-linear", res$p_nonlinear), sep = "\n")
  p <- ggplot(bd, aes(x = .data$x)) +
    geom_hline(yintercept = 1, linetype = 3, linewidth = 0.45, color = "grey40") +
    geom_line(aes(y = .data$lo), linetype = 2, linewidth = 0.5, color = "black", na.rm = TRUE) +
    geom_line(aes(y = .data$hi), linetype = 2, linewidth = 0.5, color = "black", na.rm = TRUE) +
    geom_line(aes(y = .data$HR), linewidth = 0.8, color = col_line, na.rm = TRUE) +
    scale_x_continuous(limits = res$xlim, expand = expansion(mult = c(0.02, 0.02))) +
    scale_y_continuous(limits = c(y0, y1), expand = c(0, 0)) +
    coord_cartesian(ylim = c(y0, y1), clip = "on") +
    labs(x = xlab, y = "HR (95% CI)", title = title) +
    annotate("text", x = Inf, y = Inf, label = p_lab, hjust = 1.08, vjust = 1.25,
             size = 2.6, lineheight = 1.05, family = font) +
    theme_bw(base_size = 9, base_family = font) +
    theme(
      plot.title = element_text(face = "bold", size = 9.5, hjust = 0.5, family = font),
      panel.grid.minor = element_blank(),
      plot.margin = margin(3, 6, 3, 4)
    )
  if (is.finite(res$ref) && res$ref >= res$xlim[1] && res$ref <= res$xlim[2]) {
    p <- p + annotate("point", x = res$ref, y = 1, shape = 16, size = 2.0, color = "black")
  }
  p
}

.build_rcs_grid <- function(d, features, time_col, ev_col, model_defs, fig_title) {
  rows <- list()
  for (ft in features) {
    keep <- is.finite(as.numeric(d[[ft$index]])) & is.finite(as.numeric(d[[time_col]])) &
      !is.na(d[[ev_col]])
    for (cv in unique(unlist(lapply(model_defs, `[[`, "covs")))) {
      if (cv %in% names(d)) keep <- keep & !is.na(d[[cv]])
    }
    dd <- d[keep, , drop = FALSE]
    dd[[ft$index]] <- as.numeric(dd[[ft$index]])
    dist <- datadist(dd)
    assign("dd", dist, envir = .GlobalEnv)
    options(datadist = "dd")
    panels <- list(); hi_all <- numeric(0)
    for (md in model_defs) {
      covs <- setdiff(md$covs, ft$index)
      res <- .fit_rcs(dd, ft$index, time_col, ev_col, covs)
      panels[[md$name]] <- c(res, list(col = md$col, title = md$name, xlab = ft$xlab))
      hi <- res$bd$hi[is.finite(res$bd$hi) & res$bd$hi > 0 & res$bd$hi < 40]
      hi_all <- c(hi_all, hi)
    }
    y_q <- if (length(hi_all)) as.numeric(stats::quantile(hi_all, 0.95, na.rm = TRUE)) else 2
    ylim <- if (y_q <= 4.2) c(0, 5) else c(0, max(5, min(12, y_q * 1.18)))
    row_plots <- lapply(names(panels), function(nm) {
      .panel_rcs(panels[[nm]], title = nm, xlab = panels[[nm]]$xlab,
                 col_line = panels[[nm]]$col, ylim = ylim)
    })
    rows[[ft$xlab]] <- list(plots = row_plots, xlab = ft$xlab)
    .message("  RCS row %s n=%d ylim=[%.1f,%.1f]", ft$xlab, nrow(dd), ylim[1], ylim[2])
  }
  mk_row <- function(rp) {
    labs_y <- rp$plots[[1]] + labs(y = paste0(rp$xlab, "\nHR (95% CI)"))
    (labs_y | rp$plots[[2]] | rp$plots[[3]]) + plot_layout(widths = c(1, 1, 1))
  }
  combined <- mk_row(rows[[1]])
  if (length(rows) >= 2L) {
    for (i in 2:length(rows)) combined <- combined / mk_row(rows[[i]])
  }
  combined + plot_annotation(
    title = fig_title,
    caption = "Solid: Estimation; dashed: 95% CI. Dot: median reference (HR = 1). Columns: Crude / Model 1 / Model 2.",
    theme = theme(
      plot.title = element_text(face = "bold", family = font, size = 12),
      plot.caption = element_text(size = 8, hjust = 0.5, family = font)
    )
  )
}

# =====================================================================
.message("[1] Table S31 LASSO-Cox selection + Fig10 note…")
ctx_fs <- readRDS("/mnt/g/02block_result/53_NPC/ml_40395549/checkpoints/ml_feature_selection_bundle.rds")$ctx
meta <- ctx_fs$results$feature_selection_lasso_cox_meta
cand <- as.character(meta$candidates %||% character(0))
sel <- as.character(meta$selected %||% ctx_fs$results$feature_selection_lasso_cox %||% character(0))
disp <- function(x) {
  x <- gsub("_", " ", x, fixed = TRUE)
  x <- gsub("PET SUVmax Node Max", "PET SUVmax Node Max", x)
  x
}
lasso_df <- data.frame(
  Feature = disp(cand),
  In_VIF_candidate_pool = ifelse(cand %in% cand, "Yes", "No"),
  Selected_by_LASSO_Cox = ifelse(cand %in% sel, "Yes", "No"),
  stringsAsFactors = FALSE
)
# mark MTV explicitly
lasso_path <- file.path(tbl_out, "Table S31. ML OS LASSO-Cox feature selection.xlsx")
if (exists("sci_xlsx_single_header_booktabs", mode = "function")) {
  # use openxlsx booktabs-ish via export helper if present
}
wb <- openxlsx::createWorkbook()
openxlsx::addWorksheet(wb, "Sheet1")
title <- "Table S31. ML OS LASSO-Cox feature selection"
openxlsx::writeData(wb, "Sheet1", title, startRow = 1, startCol = 1)
openxlsx::writeData(wb, "Sheet1", lasso_df, startRow = 2, startCol = 1)
openxlsx::writeData(
  wb, "Sheet1",
  data.frame(
    Note = paste0(
      "LASSO-Cox (lambda from CV meta) selected ", paste(disp(sel), collapse = ", "),
      ". PET MTV Primary was in the VIF-filtered candidate pool (Table S14) but not selected by LASSO-Cox, ",
      "hence absent from Figure 10 SHAP panels. lambda=",
      format(meta$lambda %||% meta$lambda_1se %||% NA_real_, digits = 4),
      "; n_candidates=", meta$n_candidates %||% length(cand),
      "; n_selected=", meta$n_selected %||% length(sel), "."
    )
  ),
  startRow = nrow(lasso_df) + 4L, startCol = 1
)
openxlsx::saveWorkbook(wb, lasso_path, overwrite = TRUE)
.message("  wrote %s", basename(lasso_path))

# Fig10 md
md10 <- file.path(md_out, "Figure 10. ML OS SHAP.md")
note10 <- paste0(
  "最终入模/SHAP 特征：Age、PET SUVmax Node Max、T Stage、PET SUVmax Primary（Table S31 LASSO-Cox 入选）。",
  "Table S14 VIF 候选含 PET MTV Primary（VIF=1.255），经 LASSO-Cox 剔除，故 Figure 10 不含 MTV。"
)
if (file.exists(md10)) {
  txt <- readLines(md10, warn = FALSE, encoding = "UTF-8")
  txt <- txt[!grepl("PET MTV Primary 经后续|Table S31 LASSO", txt)]
  i <- grep("^## 图面说明", txt)[1]
  if (is.finite(i)) txt <- append(txt, note10, after = i)
  writeLines(txt, md10, useBytes = TRUE)
}

# stamp Fig10 PDF
tryCatch({
  system2("python3", c("-c", sprintf("
import fitz
p=%s
doc=fitz.open(p); page=doc[0]
# remove prior stamp lines if any
t=page.get_text()
note='PET MTV Primary excluded by LASSO-Cox (Table S31)'
if note not in t:
    page.insert_text((36, page.rect.height-18), note, fontsize=8, fontname='times-roman')
    tmp=p+'.tmp'; doc.save(tmp); doc.close()
    import os; os.replace(tmp, p)
    print('stamped Fig10')
else:
    doc.close(); print('Fig10 stamp exists')
", deparse(file.path(pdf_out, "Figure 10. ML OS SHAP.pdf")))),
           stdout = TRUE, stderr = TRUE)
}, error = function(e) .message("  Fig10 stamp skip: %s", conditionMessage(e)))

# =====================================================================
.message("[2] Table S32 bio-relapse + fix S1 subtitle (no wrong S16)…")
bio_src <- "/mnt/g/02block_result/53_NPC/ml_40395549/summary（new）/Tables/Table S16. Biological relapse diagnostics.xlsx"
bio_dst <- file.path(tbl_out, "Table S32. Joint biological relapse diagnostics.xlsx")
if (file.exists(bio_src)) {
  file.copy(bio_src, bio_dst, overwrite = TRUE)
  # retitle A1
  if (exists("pub_xlsx_edit_cells", mode = "function")) {
    tryCatch(
      pub_xlsx_edit_cells(bio_dst, data.frame(
        row = 1L, col = 1L,
        value = "Table S32. Joint biological relapse diagnostics",
        stringsAsFactors = FALSE
      )),
      error = function(e) NULL
    )
  } else {
    system2("python3", c("-c", sprintf("
import openpyxl
p=%s
wb=openpyxl.load_workbook(p); ws=wb.active
ws['A1']='Table S32. Joint biological relapse diagnostics'
wb.save(p)
", deparse(bio_dst))))
  }
  .message("  wrote %s", basename(bio_dst))
}

# Fix consolidate default for future + redraw S1 left subtitle via PDF text replace after consolidate patch
# Patch S1 PDF subtitle with PyMuPDF
system2("python3", c("-c", sprintf("
import fitz, re
p=%s
doc=fitz.open(p); page=doc[0]
# redact wrong Table S16 subtitle spans
red=0
for b in page.get_text('dict')['blocks']:
    if b.get('type')!=0: continue
    for line in b.get('lines',[]):
        for span in line.get('spans',[]):
            t=span.get('text','')
            if 'Table S16' in t or 'Apparent metrics (Table S16)' in t:
                page.add_redact_annot(fitz.Rect(span['bbox']), fill=(1,1,1))
                red+=1
page.apply_redactions()
# insert correct subtitle near Biological relapse title area
page.insert_text((72, 78), 'Apparent metrics (Table S32)', fontsize=9, fontname='times-roman')
tmp=p+'.tmp'; doc.save(tmp); doc.close()
import os; os.replace(tmp, p)
print('S1 subtitle patched, redacted', red)
", deparse(file.path(pdf_out, "Figure S1. Joint clinical utility sensitivity and cohort boundary.pdf")))),
           stdout = TRUE, stderr = TRUE) -> s1_out
.message("  %s", paste(s1_out, collapse = " | "))

.write_md(
  "Figure S1. Joint clinical utility sensitivity and cohort boundary",
  c(
    "左板生物学复发诊断指标（Sens/Spec/PPV/NPV）来自 Table S32 Joint biological relapse diagnostics（非 ML Table S16 时间依赖 AUC）。",
    "数值：Sensitivity 0.247；Specificity 0.928；PPV 0.488；NPV 0.816。",
    "中/右板：敏感性 AUC（Table S5）与两口径判别边界；DCA 见 Table S8/S3。"
  ),
  "联合流补充图；Cohort B。"
)

# Also patch consolidate source for next redraw
cons <- file.path(root, "run/npc_ebv_pet/rebuild_pub_consolidate.R")
if (file.exists(cons)) {
  raw <- readLines(cons, warn = FALSE, encoding = "UTF-8")
  raw <- gsub(
    'Apparent metrics \\(Table S16\\)',
    'Apparent metrics (Table S32)',
    raw
  )
  # if delivery_numbering branch still has S16 string only via unicode escape path — already plain
  writeLines(raw, cons, useBytes = TRUE)
}

# =====================================================================
.message("[3] Redraw Figure S4 OS RCS (+ PET SUVmax Primary)…")
ctx_os <- readRDS("/mnt/g/02block_result/53_NPC/ml_40395549/checkpoints/rcs_prognosis.rds")$ctx
d_os <- ctx_os$data$imputed
d_os$ev <- as.integer(as.character(d_os$Is_Death) == "Death")
m1 <- as.character(ctx_os$results$rcs_prognosis_model1_factors %||% "Gender")
m2 <- as.character(ctx_os$results$rcs_prognosis_model2_factors %||% c("Gender", "AJCC8_Stage", "Induction_Chemo"))
model_defs <- list(
  list(name = "Crude Model", covs = character(0), col = "#009E73"),
  list(name = "Model 1", covs = m1, col = "#0072B2"),
  list(name = "Model 2", covs = m2, col = "#CC79A7")
)
# Align with Table S15 continuous features: Age, Node Max, Primary
feat_os <- list(
  list(index = "Age", xlab = "Age"),
  list(index = "PET_SUVmax_Node_Max", xlab = "PET SUVmax Node Max"),
  list(index = "PET_SUVmax_Primary", xlab = "PET SUVmax Primary")
)
fig_s4 <- .build_rcs_grid(
  d_os, feat_os, "OS_Time", "ev", model_defs,
  "Figure S4. ML OS RCS continuous features"
)
.save_cairo(file.path(pdf_out, "Figure S4. ML OS RCS continuous features.pdf"), fig_s4, 12.5, 10.5)
.write_md(
  "Figure S4. ML OS RCS continuous features",
  "限制性立方样条（3 knots）3×3：行=Age / PET SUVmax Node Max / PET SUVmax Primary（对齐 Table S15 连续特征）；列=Crude / Model 1 / Model 2。",
  paste0("OS；Model1=", paste(m1, collapse = "+"), "；Model2=", paste(m2, collapse = "+"), "。")
)

# =====================================================================
.message("[4] Redraw Figure S7 PFS RCS (+ MTV, NTR)…")
ctx_pfs <- readRDS("/mnt/g/02block_result/53_NPC/ml_40395549_pfs/checkpoints/rcs_prognosis.rds")$ctx
d_pfs <- ctx_pfs$data$imputed
# Is_PFS coding
pfs_lv <- unique(as.character(d_pfs$Is_PFS))
.message("  Is_PFS levels: %s", paste(pfs_lv, collapse = ", "))
# common: event if not 'No' / equals progression labels
d_pfs$ev <- as.integer(!(as.character(d_pfs$Is_PFS) %in% c("No", "no", "0", "Alive", "Censored", "FALSE")))
if (all(d_pfs$ev == 0L) || all(d_pfs$ev == 1L)) {
  # try positive labels
  d_pfs$ev <- as.integer(grepl("Yes|Event|Progress|PFS\\+|1", as.character(d_pfs$Is_PFS), ignore.case = TRUE))
}
.message("  PFS events=%d / %d", sum(d_pfs$ev, na.rm = TRUE), nrow(d_pfs))
m1p <- as.character(ctx_pfs$results$rcs_prognosis_model1_factors %||% "Gender")
m2p <- as.character(ctx_pfs$results$rcs_prognosis_model2_factors %||% c("Gender", "AJCC8_Stage", "Induction_Chemo"))
model_defs_p <- list(
  list(name = "Crude Model", covs = character(0), col = "#009E73"),
  list(name = "Model 1", covs = m1p, col = "#0072B2"),
  list(name = "Model 2", covs = m2p, col = "#CC79A7")
)
# Table S24 continuous: Age, MTV, NTR, Node Max
feat_pfs <- list(
  list(index = "Age", xlab = "Age"),
  list(index = "PET_SUVmax_Node_Max", xlab = "PET SUVmax Node Max"),
  list(index = "PET_MTV_Primary", xlab = "PET MTV Primary"),
  list(index = "PET_NTR", xlab = "PET NTR")
)
fig_s7 <- .build_rcs_grid(
  d_pfs, feat_pfs, "PFS_Time", "ev", model_defs_p,
  "Figure S7. ML PFS RCS continuous features"
)
.save_cairo(file.path(pdf_out, "Figure S7. ML PFS RCS continuous features.pdf"), fig_s7, 12.5, 13.5)
.write_md(
  "Figure S7. ML PFS RCS continuous features",
  "限制性立方样条（3 knots）4×3：行=Age / PET SUVmax Node Max / PET MTV Primary / PET NTR（对齐 Table S24 连续特征）；列=Crude / Model 1 / Model 2。",
  paste0("PFS；Model1=", paste(m1p, collapse = "+"), "；Model2=", paste(m2p, collapse = "+"), "。")
)

# =====================================================================
.message("[5] Redraw Figure S5/S8 KM (xlim 0–36 mo, full legend E)…")
.km_quartile <- function(x, breaks, labels) {
  x <- as.numeric(x)
  cut(x, breaks = breaks, include.lowest = TRUE, right = FALSE, labels = labels)
}
.redraw_km_pair <- function(ckpt, time_col, ev_fun, out_pdf, out_stem, event_lab) {
  ctx <- readRDS(ckpt)$ctx
  d <- ctx$data$imputed
  cuts <- ctx$results$continuous_km_cutpoints
  d$ev <- ev_fun(d)
  d$time <- as.numeric(d[[time_col]])
  # Age Q
  br_a <- cuts$Age$breaks
  lab_a <- paste0("Q", 1:4)
  d$Age_Q <- .km_quartile(d$Age, br_a, lab_a)
  # Node Max Q
  br_n <- cuts$PET_SUVmax_Node_Max$breaks
  d$Node_Q <- .km_quartile(d$PET_SUVmax_Node_Max, br_n, lab_n <- paste0("Q", 1:4))
  # legend labels with N,E
  .lab_ne <- function(fac, prefix) {
    fac <- factor(fac)
    labs <- levels(fac)
    out <- vapply(labs, function(lv) {
      i <- which(fac == lv)
      sprintf("%s %s (N=%d, E=%d)", prefix, lv, length(i), sum(d$ev[i], na.rm = TRUE))
    }, character(1))
    factor(out[as.character(fac)], levels = out)
  }
  d$Age_lab <- .lab_ne(d$Age_Q, "Age")
  d$Node_lab <- .lab_ne(d$Node_Q, "Node")
  .one <- function(strata_col, title) {
    dd <- d[is.finite(d$time) & !is.na(d[[strata_col]]) & !is.na(d$ev), , drop = FALSE]
    fit <- survfit(as.formula(sprintf("Surv(time, ev) ~ %s", strata_col)), data = dd)
    # tidy curves manually for ggplot control
    sdf <- tryCatch({
      broom::tidy(fit)
    }, error = function(e) {
      # fallback
      xx <- summary(fit, times = seq(0, 36, by = 0.5), extend = TRUE)
      data.frame(
        time = xx$time, estimate = xx$surv,
        strata = as.character(xx$strata),
        n.risk = xx$n.risk, n.event = xx$n.event
      )
    })
    if (!"strata" %in% names(sdf)) sdf$strata <- "all"
    # truncate display at 36
    sdf <- sdf[sdf$time <= 36.0001, , drop = FALSE]
    # risk table at 0/12/24/36
    rt_times <- c(0, 12, 24, 36)
    rt <- summary(fit, times = rt_times, extend = TRUE)
    risk_df <- data.frame(
      time = rt$time,
      strata = as.character(rt$strata),
      n.risk = rt$n.risk,
      stringsAsFactors = FALSE
    )
    p_curve <- ggplot(sdf, aes(time, estimate, color = strata)) +
      geom_step(linewidth = 0.7) +
      coord_cartesian(xlim = c(0, 36), ylim = c(0, 1), expand = FALSE) +
      scale_x_continuous(breaks = c(0, 12, 24, 36)) +
      labs(title = title, x = "Months", y = "Survival probability", color = NULL) +
      theme_bw(base_size = 9, base_family = font) +
      theme(
        legend.position = "bottom",
        legend.text = element_text(size = 7, family = font),
        legend.key.width = unit(0.9, "lines"),
        plot.title = element_text(face = "bold", size = 10, family = font)
      ) +
      guides(color = guide_legend(nrow = 2, byrow = TRUE))
    p_risk <- ggplot(risk_df, aes(time, strata, label = n.risk)) +
      geom_text(size = 2.4, family = font, hjust = 0.5) +
      scale_x_continuous(limits = c(0, 36), breaks = rt_times) +
      labs(x = NULL, y = "At risk") +
      theme_void(base_family = font) +
      theme(
        axis.text.y = element_text(size = 6, hjust = 1, family = font),
        plot.margin = margin(0, 8, 4, 40)
      )
    p_curve / p_risk + plot_layout(heights = c(3.2, 1))
  }
  p_a <- .one("Age_lab", paste0(event_lab, " by Age quartile"))
  p_b <- .one("Node_lab", paste0(event_lab, " by PET SUVmax Node Max quartile"))
  fig <- (p_a | p_b) + plot_annotation(
    title = out_stem,
    caption = paste0(
      "X-axis truncated at 36 months (primary analysis horizon). ",
      "Full follow-up may extend beyond 36 mo; tail artifacts after 36 mo omitted. ",
      "Legend shows N and events (E) in the analytic cohort."
    ),
    theme = theme(
      plot.title = element_text(face = "bold", family = font, size = 12),
      plot.caption = element_text(size = 7.5, hjust = 0, family = font)
    )
  )
  .save_cairo(out_pdf, fig, 12.5, 6.8)
  .write_md(
    out_stem,
    c(
      "双面板 KM：Age 四分位 | PET SUVmax Node Max 四分位。",
      "横轴截断至 36 月（主文时点口径）；图注说明全随访更长窗已省略，以避免 >36 月小样本阶梯伪影。",
      "图例含完整 N 与 E（事件数），避免裁切。"
    ),
    paste0("结局：", event_lab, "；分位切点同源 continuous_km_cutpoints。")
  )
  .message("  wrote %s", basename(out_pdf))
}

.redraw_km_pair(
  "/mnt/g/02block_result/53_NPC/ml_40395549/checkpoints/km_continuous_router.rds",
  "OS_Time",
  function(d) as.integer(as.character(d$Is_Death) == "Death"),
  file.path(pdf_out, "Figure S5. ML OS combined KM.pdf"),
  "Figure S5. ML OS combined KM",
  "OS"
)
.redraw_km_pair(
  "/mnt/g/02block_result/53_NPC/ml_40395549_pfs/checkpoints/km_continuous_router.rds",
  "PFS_Time",
  function(d) {
    ev <- as.integer(grepl("Yes|Event|Progress|PFS\\+|1", as.character(d$Is_PFS), ignore.case = TRUE))
    if (sum(ev, na.rm = TRUE) == 0L) {
      ev <- as.integer(!(as.character(d$Is_PFS) %in% c("No", "no", "0", "Alive", "Censored", "FALSE")))
    }
    ev
  },
  file.path(pdf_out, "Figure S8. ML PFS combined KM.pdf"),
  "Figure S8. ML PFS combined KM",
  "PFS"
)

# =====================================================================
.message("[6] Fix Figure 9 duplicate Decision curve title…")
system2("python3", c("-c", sprintf("
import fitz
p=%s
doc=fitz.open(p); page=doc[0]
spans=[]
for b in page.get_text('dict')['blocks']:
    if b.get('type')!=0: continue
    for line in b.get('lines',[]):
        for span in line.get('spans',[]):
            if span.get('text','').strip()=='Decision curve':
                spans.append(span)
print('found', len(spans), 'Decision curve spans')
# keep the topmost; redact the rest
if len(spans)>=2:
    spans=sorted(spans, key=lambda s: s['bbox'][1])
    for span in spans[1:]:
        page.add_redact_annot(fitz.Rect(span['bbox']), fill=(1,1,1))
    page.apply_redactions()
    tmp=p+'.tmp'; doc.save(tmp); doc.close()
    import os; os.replace(tmp, p)
    print('redacted duplicates, kept y0=', spans[0]['bbox'][1])
else:
    doc.close(); print('no duplicate to fix')
", deparse(file.path(pdf_out, "Figure 9. ML OS decision curve.pdf")))),
           stdout = TRUE, stderr = TRUE) -> f9
.message("  %s", paste(f9, collapse = " | "))

.message("DONE P1 repair")
)
