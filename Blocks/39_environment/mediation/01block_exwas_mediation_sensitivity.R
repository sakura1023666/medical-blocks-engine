###############################################################################
#  exwas_mediation_sensitivity — 中介敏感性曲面（mediation::medsens，Dong 四列版式）
#
#  register_block: "exwas_mediation_sensitivity"
#  典型位置：中介主表之后；每中介一行：ACME0(ρ)|ACME1(ρ)|ACME0(R²)|ACME1(R²)
#  读：ctx$data$imputed|cleaned；ERS_IQR；config 中介名单
#  写：Figure S4 PDF；ctx$results$exwas_medsens
#
#  铁律：中介名单须与主文 Table 中介表一致；禁止静默残留他指标（如 MCH/WHtR）
#
#  config$exwas_mediation_sensitivity = list(
#    mediators = c("TotalProtein", "Albumin"),
#    mediator_labels = c(TotalProtein = "Total protein", Albumin = "Albumin"),
#    treat = "ERS_IQR",
#    outcome = "DN",
#    covars = c("Gender", "Race", "PIR_cat", "Alcohol_drinking", "eGFR"),
#    weight_col = "WTSA2YR",
#    sims = 200L,
#    figure_name = "Figure S4. Mediation sensitivity.pdf"
#  )
###############################################################################

block_exwas_mediation_sensitivity <- function(ctx, ...) {
  root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd())
  source(file.path(root, "R/environment_exwas_core.R"), local = FALSE)
  source(file.path(root, "R/environment_exwas_toxicant_downstream.R"), local = FALSE)
  if (!requireNamespace("mediation", quietly = TRUE)) {
    stop("需要 R 包 mediation", call. = FALSE)
  }

  cfg <- ctx$config$exwas_mediation_sensitivity %||% list()
  df <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(df) || !is.data.frame(df)) stop("缺少 ctx$data$imputed|cleaned", call. = FALSE)
  treat <- cfg$treat %||% "ERS_IQR"
  outcome <- cfg$outcome %||% ctx$results$exwas_outcome %||% "DN"
  meds <- as.character(cfg$mediators %||% character(0))
  if (!length(meds)) stop("config$exwas_mediation_sensitivity$mediators 不能为空", call. = FALSE)
  miss <- setdiff(meds, names(df))
  if (length(miss)) stop("缺中介列: ", paste(miss, collapse = ", "), call. = FALSE)
  if (!treat %in% names(df)) stop("缺处理列 ", treat, call. = FALSE)
  covars <- intersect(as.character(cfg$covars %||% character(0)), names(df))
  wcol <- cfg$weight_col %||% "WTSA2YR"
  sims <- as.integer(cfg$sims %||% 200L)
  lab_map <- cfg$mediator_labels %||% stats::setNames(gsub("_", " ", meds, fixed = TRUE), meds)

  # 复用已有 medsens 对象（若齐全）
  sens_ok <- list()
  cached <- ctx$results$exwas_medsens_objects
  if (is.list(cached)) {
    for (m in meds) if (!is.null(cached[[m]])) sens_ok[[m]] <- cached[[m]]
  }
  for (med in meds) {
    if (!is.null(sens_ok[[med]])) next
    if (!exists("exwas_tox_mediate_one", mode = "function")) {
      stop("缺少 exwas_tox_mediate_one；请 source toxicant_downstream", call. = FALSE)
    }
    res <- exwas_tox_mediate_one(
      df, treat = treat, mediator = med, outcome = outcome,
      covars = covars, weight_col = wcol,
      sims = sims, seed = 123456L + match(med, meds)
    )
    if (is.null(res)) next
    s <- tryCatch(
      mediation::medsens(
        res$mediate, rho.by = 0.1, effect.type = "indirect",
        sims = min(150L, sims)
      ),
      error = function(e) NULL
    )
    if (!is.null(s)) sens_ok[[med]] <- s
  }
  sens_ok <- sens_ok[intersect(meds, names(sens_ok))]
  if (!length(sens_ok)) stop("medsens 全部失败", call. = FALSE)

  out_root <- ctx$config$project$output_dir %||% "Output/exwas"
  fig_dir <- file.path(out_root, "Figures", "pdf")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  fig_bn <- cfg$figure_name %||% "Figure S4. Mediation sensitivity.pdf"
  out_pdf <- file.path(fig_dir, fig_bn)

  .font <- if (exists("resolve_plot_font_family", mode = "function")) {
    resolve_plot_font_family("Times New Roman")
  } else {
    "Liberation Serif"
  }
  n <- length(sens_ok)
  grDevices::cairo_pdf(out_pdf, width = 11, height = max(5.8, 2.5 * n), family = .font)
  op <- par(
    mfrow = c(n, 4L), mar = c(3.6, 3.8, 2.2, 0.6),
    oma = c(0.2, 2.6, 0.4, 0.2), family = .font, ask = FALSE
  )
  on.exit(par(op), add = TRUE)
  row_labs <- character(0)
  for (nm in names(sens_ok)) {
    lab <- if (nm %in% names(lab_map)) lab_map[[nm]] else gsub("_", " ", nm, fixed = TRUE)
    row_labs <- c(row_labs, lab)
    tryCatch(plot(sens_ok[[nm]], sens.par = "rho", ask = FALSE), error = function(e) plot.new())
    tryCatch(
      plot(sens_ok[[nm]], sens.par = "R2", r.type = "total", sign.prod = "positive", ask = FALSE),
      error = function(e) plot.new()
    )
  }
  for (i in seq_along(row_labs)) {
    mtext(row_labs[[i]], side = 2, outer = TRUE, line = 0.7, cex = 0.9, font = 2,
          at = 1 - (i - 0.5) / n)
  }
  grDevices::dev.off()

  ctx$results$exwas_medsens_objects <- sens_ok
  ctx$results$exwas_medsens <- list(figure = out_pdf, mediators = names(sens_ok))
  exwas_log("中介敏感性已写 ", out_pdf, " mediators=", paste(names(sens_ok), collapse = "+"))
  ctx
}

register_block(
  "exwas_mediation_sensitivity",
  block_exwas_mediation_sensitivity,
  "ExWAS 中介敏感性 medsens 图"
)
