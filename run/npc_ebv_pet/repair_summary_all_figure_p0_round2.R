#!/usr/bin/env Rscript
# Round-2 P0/P1: after joint redraw — DCA drop "B", Table S4 title, SHAP MTV note,
# forest Age label, KM xlim note, duplicate-table archive, HTML in delivery S5.
suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
})

root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
deliv <- "/mnt/g/02block_result/53_NPC/ml_40395549/summary（all）"
pdf_out <- file.path(deliv, "Figures", "pdf")
md_out <- file.path(deliv, "Figures", "image_information")
tbl <- file.path(deliv, "Tables")
ws <- "/mnt/g/02block_result/53_NPC/ml_40395549/summary（all）_delivery_workspace"
dir.create(md_out, FALSE, TRUE)

source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "Blocks/23_ml_performance/01block_performance_ml.R"), local = FALSE)

font_family <- if (exists("resolve_plot_font_family", mode = "function")) {
  ff <- resolve_plot_font_family("Times New Roman")
  if (!nzchar(ff) || grepl("Noto|CJK|Times New Roman", ff, ignore.case = TRUE)) "Liberation Serif" else ff
} else "Liberation Serif"

.save_cairo <- function(path, plot, w, h) {
  if (file.exists(path)) unlink(path)
  opened <- FALSE
  if (isTRUE(capabilities("cairo"))) {
    opened <- tryCatch({
      grDevices::cairo_pdf(path, width = w, height = h, family = font_family); TRUE
    }, error = function(e) FALSE)
  }
  if (!isTRUE(opened)) grDevices::pdf(path, width = w, height = h, family = font_family)
  print(plot)
  grDevices::dev.off()
}

.message <- function(...) cat(sprintf(...), "\n", sep = "")

# ---- 0) Archive duplicate / old-format S1/S3/S5/S6 if present ----
.message("[0] Scan duplicate/old-format tables…")
arch <- file.path(ws, paste0("tables_dup_archive_", format(Sys.time(), "%Y%m%d_%H%M%S")))
dir.create(arch, FALSE, TRUE)
is_old_format <- function(path) {
  suppressWarnings({
    x <- tryCatch(openxlsx::read.xlsx(path, startRow = 1L), error = function(e) NULL)
    if (is.null(x) || !ncol(x)) return(FALSE)
    n1 <- paste(names(x)[1], collapse = "")
    a1 <- as.character(x[1, 1] %||% "")
    # old: title baked as first col with Table.S9.. or X2 colnames
    if (grepl("^X[0-9]+$", names(x)[2] %||% "")) return(TRUE)
    if (grepl("Table\\.S9|Table\\.S[0-9]+\\.\\.", n1)) return(TRUE)
    if (grepl("Table\\.S9|Univariate\\.Cox\\.HRs\\.for\\.OS", a1)) return(TRUE)
    FALSE
  })
}
# Same S-number with different stems → keep the delivery canonical name, archive others
canon <- c(
  "S1" = "Table S1. EBV DNA coding dictionary.xlsx",
  "S3" = "Table S3. Joint decision-curve net benefit extended thresholds.xlsx",
  "S5" = "Table S5. Joint risk-score coding sensitivity AUCs.xlsx",
  "S6" = "Table S6. Univariate Cox HRs for OS PFS DM.xlsx"
)
for (sn in names(canon)) {
  pats <- list.files(tbl, pattern = paste0("^Table ", sn, "[\\. ].*\\.xlsx$"), full.names = TRUE)
  # also catch "Table S1." variants
  pats <- unique(c(pats, list.files(tbl, pattern = paste0("Table ", sn, "\\."), full.names = TRUE)))
  for (p in pats) {
    bn <- basename(p)
    oldish <- is_old_format(p) || !identical(bn, canon[[sn]])
    if (isTRUE(oldish) && file.exists(p) && !identical(bn, canon[[sn]])) {
      file.rename(p, file.path(arch, bn))
      .message("  archived non-canon %s", bn)
    } else if (isTRUE(is_old_format(p)) && identical(bn, canon[[sn]])) {
      .message("  WARN canon looks old-format: %s (left in place; inspect)", bn)
    }
  }
}

# ---- 1) Fix Table S4 A1 title to match content (quadrant/RERI) ----
.message("[1] Surgical retitle Table S4…")
s4 <- file.path(tbl, "Table S4. Competing risk.xlsx")
if (file.exists(s4)) {
  new_bn <- "Table S4. EBV PET quadrant and RERI.xlsx"
  new_p <- file.path(tbl, new_bn)
  # Prefer engine surgical if available
  ok <- FALSE
  if (file.exists(file.path(root, "R/pub_xlsx_surgical.R"))) {
    tryCatch({
      source(file.path(root, "R/pub_xlsx_surgical.R"), local = FALSE)
      if (exists("pub_xlsx_edit_cells", mode = "function")) {
        pub_xlsx_edit_cells(s4, data.frame(row = 1L, col = 1L, value = "Table S4. EBV PET quadrant and RERI", stringsAsFactors = FALSE))
        ok <- TRUE
      }
    }, error = function(e) NULL)
  }
  if (!ok) {
    # openxlsx rewrite title only via sharedStrings risk — use python scrub path
    py <- file.path(root, "python/pub_sync_xlsx_a1_to_filename.py")
    # rename file then sync
  }
  if (!identical(basename(s4), new_bn)) {
    file.rename(s4, new_p)
    s4 <- new_p
  }
  # sync A1 to filename via python if present
  py <- file.path(root, "python/pub_sync_xlsx_a1_to_filename.py")
  if (file.exists(py)) {
    system2("python3", c(py, "--xlsx", s4), stdout = TRUE, stderr = TRUE)
  }
  .message("  Table S4 -> %s", basename(s4))
}

# Decode HTML entities in delivery Table S5 Scenario column
.message("[1b] Decode HTML in Table S5…")
s5 <- file.path(tbl, "Table S5. Joint risk-score coding sensitivity AUCs.xlsx")
if (file.exists(s5) && exists("pub_xlsx_edit_cells", mode = "function")) {
  x <- openxlsx::read.xlsx(s5, startRow = 2L)
  if ("Scenario" %in% names(x)) {
    sc <- as.character(x$Scenario)
    sc2 <- gsub("&#8211;", "\u2013", sc, fixed = TRUE)
    sc2 <- gsub("&gt;", ">", sc2, fixed = TRUE)
    sc2 <- gsub("&lt;", "<", sc2, fixed = TRUE)
    if (!identical(sc, sc2)) {
      # edit body rows (A1 title = row1; header row2; data from row3)
      edits <- data.frame(
        row = which(sc != sc2) + 2L,
        col = match("Scenario", names(x)),
        value = sc2[sc != sc2],
        stringsAsFactors = FALSE
      )
      if (nrow(edits)) {
        pub_xlsx_edit_cells(s5, edits)
        .message("  decoded %d Scenario cells", nrow(edits))
      }
    }
  }
} else if (file.exists(s5)) {
  .message("  skip surgical S5 decode (pub_xlsx_edit_cells unavailable)")
}

# ---- 2) Redraw OS/PFS DCA without panel letter B ----
.message("[2] Redraw Figure 9 / 13 DCA (no panel B)…")
.redraw_dca <- function(ckpt, out_pdf, out_md, event_lab) {
  ctx <- readRDS(ckpt)$ctx
  pred <- ctx$results$ml_predictions_all
  if (is.null(pred)) return(invisible(FALSE))
  # rebuild validation wide Outcome-first
  pieces <- list(); outcome <- NULL
  for (nm in names(pred)) {
    d <- pred[[nm]]
    if (!is.data.frame(d)) next
    pred_col <- names(d)[grepl("_predicted_value$", names(d))][1]
    if (is.na(pred_col)) next
    if ("dataset" %in% names(d)) {
      keep <- grepl("val|test", as.character(d$dataset), ignore.case = TRUE)
      if (any(keep)) d <- d[keep, , drop = FALSE]
    }
    lab <- sub("_predicted_value$", "", pred_col)
    pieces[[lab]] <- as.numeric(d[[pred_col]])
    if (is.null(outcome) && ".event" %in% names(d)) outcome <- as.integer(d$.event)
  }
  if (!length(pieces) || is.null(outcome)) return(invisible(FALSE))
  wide <- cbind(Outcome = outcome, as.data.frame(pieces, check.names = FALSE))
  prefer <- c("Random survival forest", "Ridge-Cox", "ElasticNet-Cox",
              "XGBoost-Cox", "CoxBoost", "GBM-Cox")
  display_order <- c(intersect(prefer, names(wide)), setdiff(setdiff(names(wide), "Outcome"), prefer))
  # thresholds from event rate
  prev <- mean(wide$Outcome == 1, na.rm = TRUE)
  thr <- seq(0.01, max(0.05, min(0.5, prev * 2)), length.out = 50)
  p <- .pm_dca_plot(
    wide, display_order, font_family,
    title = "Decision curve",
    thresholds = thr,
    base_size = 9,
    auto_xlim = TRUE
  )
  if (is.null(p)) return(invisible(FALSE))
  .save_cairo(out_pdf, p, 7, 5.5)
  writeLines(
    c(
      paste0("# ", tools::file_path_sans_ext(basename(out_pdf))),
      "",
      "## 图面说明",
      paste0("验证集决策曲线（", event_lab, "）。单图交付，无组合面板字母。"),
      "",
      "## 分析上下文",
      paste0("结局：", event_lab, "；模型顺序与主文表现表一致。")
    ),
    out_md,
    useBytes = TRUE
  )
  invisible(TRUE)
}
ok9 <- .redraw_dca(
  "/mnt/g/02block_result/53_NPC/ml_40395549/checkpoints/performance_ml.rds",
  file.path(pdf_out, "Figure 9. ML OS decision curve.pdf"),
  file.path(md_out, "Figure 9. ML OS decision curve.md"),
  "OS"
)
ok13 <- .redraw_dca(
  "/mnt/g/02block_result/53_NPC/ml_40395549_pfs/checkpoints/performance_ml.rds",
  file.path(pdf_out, "Figure 13. ML PFS decision curve.pdf"),
  file.path(md_out, "Figure 13. ML PFS decision curve.md"),
  "PFS"
)
.message("  Fig9=%s Fig13=%s", ok9, ok13)

# ---- 3) Annotate Fig10 SHAP ↔ S14 MTV ----
.message("[3] Annotate Figure 10 SHAP / MTV…")
md10 <- file.path(md_out, "Figure 10. ML OS SHAP.pdf")
note_mtv <- paste0(
  "SHAP 面板特征为最终入模集（Age / PET SUVmax Node Max / T Stage / PET SUVmax Primary）；",
  "Table S14 为 VIF 过滤后候选（含 PET MTV Primary, VIF=1.255），",
  "PET MTV Primary 经后续 LASSO/特征选择未进入最终解释模型，故未出现在 SHAP 图。"
)
if (file.exists(md10)) {
  txt <- readLines(md10, warn = FALSE, encoding = "UTF-8")
  if (!any(grepl("PET MTV Primary 经后续|LASSO", txt))) {
    i <- grep("^## 图面说明", txt)[1]
    if (is.finite(i)) txt <- append(txt, note_mtv, after = i) else txt <- c(txt, "", note_mtv)
    writeLines(txt, md10, useBytes = TRUE)
  }
} else {
  writeLines(c("# Figure 10. ML OS SHAP", "", "## 图面说明", note_mtv, "", "## 分析上下文", "OS ML 最优模型 SHAP。"), md10, useBytes = TRUE)
}

# ---- 4) Annotate S4/S7 RCS missing rows; S5/S8 KM window; S6/S9 Age ----
.message("[4] Annotate S4–S9 image_information…")
.ann <- function(stem, lines) {
  md <- file.path(md_out, paste0(stem, ".md"))
  body <- c(paste0("# ", stem), "", "## 图面说明", lines, "", "## 分析上下文", "见 Methods 与对应补充表。")
  if (file.exists(md)) {
    txt <- readLines(md, warn = FALSE, encoding = "UTF-8")
    if (!any(grepl(substr(lines[[1]], 1, 20), txt, fixed = TRUE))) {
      i <- grep("^## 图面说明", txt)[1]
      if (is.finite(i)) txt <- append(txt, lines, after = i) else txt <- c(txt, lines)
      writeLines(txt, md, useBytes = TRUE)
    }
  } else writeLines(body, md, useBytes = TRUE)
}
.ann("Figure S4. ML OS RCS continuous features",
     c("连续特征 RCS：图面为 Age 与 PET SUVmax Node Max（×模型）。Table S15 另含 PET SUVmax Primary 的连续 Cox；该特征未单独出 RCS 行——以 Table S15 为准补读 Primary。"))
.ann("Figure S7. ML PFS RCS continuous features",
     c("连续特征 RCS：图面为 Age 与 PET SUVmax Node Max。Table S24 另列 PET MTV / PET NTR 等连续项；未出 RCS 行者请以 Table S24 为准，图面未省略不等于未建模。"))
.ann("Figure S5. ML OS combined KM",
     c("KM 横轴为随访全窗（可至 >36 月）。主文时点口径为 36 月；尾段 at-risk 个位时阶梯陡降属小样本伪影，不宜过读。图例事件数以 PDF 文本层为准。"))
.ann("Figure S8. ML PFS combined KM",
     c("KM 横轴为随访全窗；主文时点 36 月。尾段小样本阶梯伪影见 Limitations。"))
.ann("Figure S6. ML OS subgroup forest Age",
     c("亚组森林：暴露对比为 Age 四分位最高 vs 最低（Q4 vs Q1），分层变量见侧栏（含 Gender、AJCC8 Stage 等）。"))
.ann("Figure S9. ML PFS subgroup forest Age",
     c("亚组森林：暴露对比为 Age 四分位最高 vs 最低（Q4 vs Q1）。"))

# Add plot titles into S4-S9 via fitz is hard; skip vector title stamp — md carries title.

# ---- 5) C-4 verify Fig12/S10 tokens ----
.message("[5] Verify Fig12/S10…")
for (fn in c("Figure 12. ML PFS calibration.pdf", "Figure S10. ML OS SHAP Age-omitted.pdf")) {
  p <- file.path(pdf_out, fn)
  if (!file.exists(p)) { .message("  MISSING %s", fn); next }
  txt <- tryCatch(system2("pdftotext", c(p, "-"), stdout = TRUE), error = function(e) "")
  if (grepl("Figure 12", fn)) {
    .message("  Fig12 mortality=%s event=%s", any(grepl("mortality", txt, TRUE)), any(grepl("event risk", txt, TRUE)))
  }
  if (grepl("S10", fn)) {
    .message("  S10 NTR=%s NA_token=%s", any(grepl("PET NTR", txt)), any(grepl("= NA", txt)))
  }
}

.message("DONE round2 arch=%s", arch)
)
