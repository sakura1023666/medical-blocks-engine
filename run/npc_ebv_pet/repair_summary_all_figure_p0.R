#!/usr/bin/env Rscript
# Repair summary（all） figure P0-1..6: joint titles/refs/font/rho; PFS cal axes; Age-omit SHAP drop NTR.
suppressPackageStartupMessages({
  library(ggplot2)
  library(patchwork)
})

root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "/mnt/e/01block/01Block-new-Final")
deliv <- "/mnt/g/02block_result/53_NPC/ml_40395549/summary（all）"
joint_src <- "/mnt/g/02block_result/53_NPC/ml_40395549/summary（new）"
arch <- file.path(joint_src, "_archive_pre_pub_20261118", "Tables")
src_tbl <- if (dir.exists(arch)) arch else file.path(joint_src, "Tables")
tmp <- tempfile("npc_joint_figs_")
dir.create(file.path(tmp, "Figures", "pdf"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(tmp, "Figures", "image_information"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(tmp, "Tables"), recursive = TRUE, showWarnings = FALSE)

message("[1/4] Redraw joint Fig2–6 / S1–S3 with delivery numbering…")
# 路径含中文括号/全角符时 system2→sh 易炸；用 ASCII 软链 + 环境变量传参
wb_src <- "/mnt/g/02block_result/53_NPC/ml_40395549/DATA/鼻咽癌EBV_PETCT数据表(1).xlsx"
link_root <- file.path(tempdir(), "npc_p0_links")
dir.create(link_root, FALSE, TRUE)
wb_link <- file.path(link_root, "workbook.xlsx")
src_link <- file.path(link_root, "src_tables")
if (file.exists(wb_link)) unlink(wb_link)
if (file.exists(src_link)) unlink(src_link)
file.symlink(wb_src, wb_link)
file.symlink(src_tbl, src_link)
launcher <- file.path(link_root, "run_consolidate.R")
writeLines(c(
  sprintf("Sys.setenv(NPC_CONSOLIDATE_OUT=%s)", deparse(tmp)),
  sprintf("Sys.setenv(NPC_CONSOLIDATE_SRC_TABLES=%s)", deparse(src_link)),
  sprintf("Sys.setenv(NPC_CONSOLIDATE_WORKBOOK=%s)", deparse(wb_link)),
  "Sys.setenv(NPC_CONSOLIDATE_DELIVERY='1')",
  sprintf("Sys.setenv(MEDICAL_BLOCKS_ROOT=%s)", deparse(root)),
  sprintf("source(%s, local=FALSE)", deparse(file.path(root, "run/npc_ebv_pet/rebuild_pub_consolidate.R")))
), launcher)
rc <- system2(Sys.which("Rscript"), launcher, stdout = TRUE, stderr = TRUE)
writeLines(rc, file.path(tmp, "consolidate_log.txt"))
if (!is.null(attr(rc, "status")) && attr(rc, "status") != 0) {
  print(tail(rc, 80))
  stop("consolidate failed")
}

pdf_tmp <- file.path(tmp, "Figures", "pdf")
md_tmp <- file.path(tmp, "Figures", "image_information")
pdf_out <- file.path(deliv, "Figures", "pdf")
md_out <- file.path(deliv, "Figures", "image_information")
dir.create(pdf_out, FALSE, TRUE)
dir.create(md_out, FALSE, TRUE)

# Map produced stems → delivery filenames (prefer exact stem match)
wanted <- c(
  "Figure 2. EBV DNA LOD-relative coding",
  "Figure 3. EBV-PET correlation and trajectory phenotype",
  "Figure 4. Associations across endpoints",
  "Figure 5. Discrimination cohort A and cohort B OOF",
  "Figure 6. Stratification landmark and temporal holdout",
  "Figure S1. Joint clinical utility sensitivity and cohort boundary",
  "Figure S2. Competing-risk cumulative incidence",
  "Figure S3. Temporal-holdout AUC by endpoint"
)
produced <- list.files(pdf_tmp, pattern = "\\.pdf$", full.names = FALSE)
message("Produced: ", paste(produced, collapse = " | "))
for (stem in wanted) {
  src <- file.path(pdf_tmp, paste0(stem, ".pdf"))
  if (!file.exists(src)) {
    # fuzzy: startswith Figure N
    hit <- produced[startsWith(produced, sub("\\..*$", "", stem)) | grepl(sub("^Figure [^.]+\\. ", "", stem), produced, fixed = TRUE)]
    if (!length(hit)) {
      warning("Missing produced PDF for ", stem)
      next
    }
    src <- file.path(pdf_tmp, hit[[1]])
  }
  dest <- file.path(pdf_out, paste0(stem, ".pdf"))
  file.copy(src, dest, overwrite = TRUE)
  md_s <- file.path(md_tmp, paste0(tools::file_path_sans_ext(basename(src)), ".md"))
  md_d <- file.path(md_out, paste0(stem, ".md"))
  if (file.exists(md_s)) {
    txt <- readLines(md_s, warn = FALSE, encoding = "UTF-8")
    if (length(txt)) txt[[1]] <- paste0("# ", stem)
    writeLines(txt, md_d, useBytes = TRUE)
  }
  message("  copied ", basename(dest))
}

message("[2/4] Redraw Figure 12 PFS calibration axes…")
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "Blocks/23_ml_performance/01block_performance_ml.R"), local = FALSE)
ctx_pfs <- readRDS("/mnt/g/02block_result/53_NPC/ml_40395549_pfs/checkpoints/performance_ml.rds")$ctx
# Prefer live predictions if present
pred <- ctx_pfs$results$ml_predictions_all
# Build validation-wide from saved facet object if needed
font_family <- if (exists("resolve_plot_font_family", mode = "function")) {
  resolve_plot_font_family("Times New Roman")
} else "Liberation Serif"
if (grepl("Times New Roman|Noto|CJK", font_family, ignore.case = TRUE) || !nzchar(font_family)) {
  font_family <- "Liberation Serif"
}

# Reconstruct pred_wide from ml_predictions_all (named list of per-model dfs)
.rebuild_val_wide <- function(pred) {
  if (is.null(pred)) return(NULL)
  if (is.data.frame(pred) && "Outcome" %in% names(pred)) return(as.data.frame(pred))
  if (!is.list(pred)) return(NULL)
  pieces <- list()
  outcome <- NULL
  for (nm in names(pred)) {
    d <- pred[[nm]]
    if (!is.data.frame(d)) next
    pred_col <- names(d)[grepl("_predicted_value$|predicted", names(d), ignore.case = TRUE)][1]
    if (is.na(pred_col) || !nzchar(pred_col)) next
    if ("dataset" %in% names(d)) {
      keep <- grepl("val|test", as.character(d$dataset), ignore.case = TRUE)
      if (any(keep)) d <- d[keep, , drop = FALSE]
    }
    lab <- sub("_predicted_value$", "", pred_col)
    if (!nzchar(lab) || identical(lab, pred_col)) {
      lab <- switch(nm,
        xgbsurv = "XGBoost-Cox", coxboost = "CoxBoost", gbmsurv = "GBM-Cox",
        rsf = "Random survival forest", ridge_cox = "Ridge-Cox", enet_cox = "ElasticNet-Cox",
        nm
      )
    }
    pieces[[lab]] <- as.numeric(d[[pred_col]])
    if (is.null(outcome) && ".event" %in% names(d)) outcome <- as.integer(d$.event)
  }
  if (!length(pieces) || is.null(outcome)) return(NULL)
  n <- length(outcome)
  if (any(vapply(pieces, length, 1L) != n)) return(NULL)
  wide <- as.data.frame(pieces, check.names = FALSE)
  # .pm_calibration_facet_plot 固定 cOutcome=1L
  wide <- cbind(Outcome = outcome, wide)
  wide
}

w_facet <- .rebuild_val_wide(pred)
if (is.null(w_facet)) {
  # fallback: use stored grob data if any
  message("  WARN: could not rebuild pred wide; trying mlx path")
  # Scan step dirs for calibration source
  pfs_sum <- "/mnt/g/02block_result/53_NPC/ml_40395549_pfs/summary（PFS）"
  cand <- list.files(pfs_sum, pattern = "calibration|predictions", recursive = TRUE, full.names = TRUE)
  message("  candidates: ", paste(head(basename(cand), 8), collapse = ", "))
}

if (!is.null(w_facet) && nrow(w_facet) > 5) {
  display_order <- setdiff(names(w_facet), "Outcome")
  # prefer literature order
  prefer <- c("Random survival forest", "Ridge-Cox", "ElasticNet-Cox",
              "XGBoost-Cox", "CoxBoost", "GBM-Cox")
  display_order <- c(intersect(prefer, display_order), setdiff(display_order, prefer))
  colors <- setNames(rep("#2C7FB8", length(display_order)), display_order)
  xlab <- .pm_horizon_axis_label(36, "month", event_lab = "PFS")
  ylab <- .pm_observed_axis_label("PFS")
  p_facet <- .pm_calibration_facet_plot(
    w_facet, display_order, colors,
    title = "A",
    font_family = font_family,
    base_size = 9,
    xlab = xlab,
    ylab = ylab
  )
  if (!is.null(p_facet)) {
    out_pdf <- file.path(pdf_out, "Figure 12. ML PFS calibration.pdf")
    if (file.exists(out_pdf)) unlink(out_pdf)
    opened <- FALSE
    if (isTRUE(capabilities("cairo"))) {
      opened <- tryCatch({
        grDevices::cairo_pdf(out_pdf, width = 10, height = 6.5, family = font_family); TRUE
      }, error = function(e) FALSE)
    }
    if (!isTRUE(opened)) grDevices::pdf(out_pdf, width = 10, height = 6.5, family = font_family)
    print(p_facet)
    grDevices::dev.off()
    writeLines(
      c(
        "# Figure 12. ML PFS calibration",
        "",
        "## 图面说明",
        paste0("分面校准曲线；横轴 ", xlab, "；纵轴 ", ylab, "。"),
        "虚线为理想校准（y=x）。模型顺序与 Table 5 / S27 一致。",
        "",
        "## 分析上下文",
        "暴露：ML PFS 六模型；结局：PFS（非死亡率）；验证集；36 个月时点。"
      ),
      file.path(md_out, "Figure 12. ML PFS calibration.md"),
      useBytes = TRUE
    )
    message("  wrote ", out_pdf)
  } else {
    message("  WARN: calibration plot NULL")
  }
} else {
  message("  WARN: skip Fig12 redraw — no wide predictions")
}

message("[3/4] Redraw Figure S10 SHAP Age-omitted (drop all-NA PET NTR)…")
ctx_na <- readRDS("/mnt/g/02block_result/53_NPC/ml_40395549_death_noage/checkpoints/shap.rds")$ctx
sv <- ctx_na$results$shapviz
if (!is.null(sv) && inherits(sv, "shapviz")) {
  drop <- grepl("NTR", colnames(sv$S), ignore.case = TRUE)
  if (any(drop)) {
    sv$S <- sv$S[, !drop, drop = FALSE]
    sv$X <- sv$X[, !drop, drop = FALSE]
    if (!is.null(sv$S_inter) && is.matrix(sv$S_inter)) {
      # leave interactions if present
    }
  }
  # mean abs for ordering
  ma <- colMeans(abs(sv$S), na.rm = TRUE)
  ord <- names(sort(ma, decreasing = TRUE))
  .model_lab <- function(x) {
    x <- as.character(x %||% "model")[1L]
    map <- c(
      enet_cox = "ElasticNet-Cox", ridge_cox = "Ridge-Cox", rsf = "Random survival forest",
      coxboost = "CoxBoost", xgbsurv = "XGBoost-Cox", gbmsurv = "GBM-Cox",
      "ElasticNet-Cox" = "ElasticNet-Cox", "Ridge-Cox" = "Ridge-Cox"
    )
    if (x %in% names(map)) unname(map[[x]]) else gsub("_", "-", x, fixed = TRUE)
  }
  model_lab <- .model_lab(ctx_na$results$shap_model_tag %||% ctx_na$results$ml_best_model_tag)
  # Build 2x2: importance | beeswarm / waterfall | dependence (top feature)
  if (requireNamespace("shapviz", quietly = TRUE) && requireNamespace("ggplot2", quietly = TRUE)) {
    p_imp <- shapviz::sv_importance(sv, kind = "bar", show_numbers = TRUE) +
      ggplot2::ggtitle(paste0("SHAP importance — ", model_lab)) +
      ggplot2::theme_bw(base_family = font_family, base_size = 9)
    p_bee <- shapviz::sv_importance(sv, kind = "beeswarm") +
      ggplot2::ggtitle(paste0("SHAP bee swarm — ", model_lab)) +
      ggplot2::theme_bw(base_family = font_family, base_size = 9)
    p_wf <- tryCatch(
      shapviz::sv_waterfall(sv, row_id = 1L) +
        ggplot2::ggtitle(paste0("SHAP waterfall, row 1 — ", model_lab)) +
        ggplot2::theme_bw(base_family = font_family, base_size = 9),
      error = function(e) ggplot2::ggplot() + ggplot2::theme_void() + ggplot2::ggtitle("waterfall unavailable")
    )
    top_f <- ord[[1]]
    p_dep <- tryCatch(
      shapviz::sv_dependence(sv, v = top_f) +
        ggplot2::ggtitle(paste0("SHAP dependence: ", top_f)) +
        ggplot2::theme_bw(base_family = font_family, base_size = 9),
      error = function(e) ggplot2::ggplot() + ggplot2::theme_void()
    )
    # second dependence if ≥2 features (symmetric D panel)
    p_dep2 <- if (length(ord) >= 2L) {
      tryCatch(
        shapviz::sv_dependence(sv, v = ord[[2]]) +
          ggplot2::ggtitle(paste0("SHAP dependence: ", ord[[2]])) +
          ggplot2::theme_bw(base_family = font_family, base_size = 9),
        error = function(e) NULL
      )
    } else NULL
    if (!is.null(p_dep2)) {
      p_d <- p_dep | p_dep2
    } else {
      p_d <- p_dep
    }
    fig <- (p_imp | p_bee) / (p_wf | p_d) +
      plot_annotation(
        title = "Figure S10. ML OS SHAP Age-omitted",
        theme = ggplot2::theme(plot.title = ggplot2::element_text(face = "bold", family = font_family, size = 12))
      )
    out_s10 <- file.path(pdf_out, "Figure S10. ML OS SHAP Age-omitted.pdf")
    if (file.exists(out_s10)) unlink(out_s10)
    opened <- FALSE
    if (isTRUE(capabilities("cairo"))) {
      opened <- tryCatch({
        grDevices::cairo_pdf(out_s10, width = 11.5, height = 8.2, family = font_family); TRUE
      }, error = function(e) FALSE)
    }
    if (!isTRUE(opened)) grDevices::pdf(out_s10, width = 11.5, height = 8.2, family = font_family)
    print(fig)
    grDevices::dev.off()
    writeLines(
      c(
        "# Figure S10. ML OS SHAP Age-omitted",
        "",
        "## 图面说明",
        paste0("解释模型：", model_lab, "。"),
        "已剔除 PET NTR：Age-omitted 解释集中该列 100% 缺失（SHAP mean|value|=0，waterfall 曾显示 NTR=NA），与「分析集零缺失」口径冲突故不展示。",
        paste0("面板 D 依存图特征：", paste(ord[seq_len(min(2L, length(ord)))], collapse = " / "), "。"),
        "",
        "## 分析上下文",
        "敏感性：去掉 Age 后重训 OS ML；主文结论仍以含 Age 模型为准（Figure 10）。"
      ),
      file.path(md_out, "Figure S10. ML OS SHAP Age-omitted.md"),
      useBytes = TRUE
    )
    message("  wrote ", out_s10, " features=", paste(ord, collapse = ", "))
  }
} else {
  message("  WARN: shapviz missing")
}

# scrub delivery image_information underscores from joint redraw
s3_md <- file.path(md_out, "Figure S3. Temporal-holdout AUC by endpoint.md")
if (file.exists(s3_md)) {
  writeLines(
    c(
      "# Figure S3. Temporal-holdout AUC by endpoint",
      "",
      "## 图面说明",
      "年代留出五终点×四模型AUC全貌（Table S2）。主文 Figure 6 已展示DM子集与校准。",
      "",
      "## 分析上下文",
      "N train = 215; N test = 176."
    ),
    s3_md,
    useBytes = TRUE
  )
}

message("[4/4] Annotate Fig7/Fig11 identical CI (ROCit)…")
.annotate_ci <- function(stem, note) {
  md <- file.path(md_out, paste0(stem, ".md"))
  if (!file.exists(md)) {
    writeLines(c(paste0("# ", stem), "", "## 图面说明", note, "", "## 分析上下文", "ML performance combined 2×4。"), md, useBytes = TRUE)
    return(invisible(NULL))
  }
  txt <- readLines(md, warn = FALSE, encoding = "UTF-8")
  if (!any(grepl("相同点估计与区间|ROCit|共享", txt))) {
    # insert after 图面说明 header
    i <- grep("^## 图面说明", txt)[1]
    if (is.finite(i)) {
      txt <- append(txt, note, after = i)
    } else {
      txt <- c(txt, "", note)
    }
    writeLines(txt, md, useBytes = TRUE)
  }
  message("  annotated ", stem)
}
.annotate_ci(
  "Figure 7. ML OS performance combined",
  "验证集 ElasticNet-Cox 与 Random survival forest 点估计同为 0.841 时，图例 95%CI 亦同为 (0.691–0.990)：来自 ROCit::ciAUC 在相同 AUC 与相同验证样本量下的区间估计（非图例复制错误）；与 Table 4 点估计一致。"
)
.annotate_ci(
  "Figure 11. ML PFS performance combined",
  "训练集 CoxBoost 与 ElasticNet-Cox 点估计同为 0.664 时，图例 95%CI 亦同为 (0.584–0.744)：来自 ROCit::ciAUC 在相同 AUC 与相同训练样本量下的区间估计（非图例复制错误）；与 Table S19 点估计一致。"
)

message("DONE. tmp=", tmp)
