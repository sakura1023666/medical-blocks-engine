###############################################################################
#  ers_subgroup_forest — ERS 加权亚组森林（forestploter：绿方点 + 蓝 CI + 交互 P）
#
#  register_block: "ers_subgroup_forest"
#  典型位置：ers_elastic_net → ers_subgroup_forest → （可选）exwas_mediation_sensitivity
#  读：ctx$data$imputed|cleaned；ctx$results$ers_* / ERS 列；Model2 协变量
#  写：Figures/pdf + Tables 亚组 OR；ctx$results$ers_subgroup_forest
#
#  铁律：
#  - 教育二分用 exwas_factor_education_binary（禁 grepl("Higher") 误匹配 Non-higher）
#  - 层内 / 交互默认 survey 加权（WTSA2YR + PSU/strata）；无口腔卫生亚组除非 config 显式开启
#
#  config$ers_subgroup_forest = list(
#    age_cutoff = 65L,
#    survey_weight = "WTSA2YR",
#    survey_psu = "SDMVPSU",
#    survey_strata = "SDMVSTRA_cyc",
#    covars_model2 = c("Gender", "Race", "PIR_cat", "Alcohol_drinking", "eGFR"),
#    include_oral_hygiene = FALSE,
#    figure_name = "Figure S3. ERS subgroup forest.pdf",
#    tight_canvas = TRUE
#  )
###############################################################################

block_ers_subgroup_forest <- function(ctx, ...) {
  root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd())
  source(file.path(root, "R/environment_exwas_core.R"), local = FALSE)
  source(file.path(root, "R/environment_exwas_toxicant_downstream.R"), local = FALSE)
  source(file.path(root, "R/environment_exwas_pub.R"), local = FALSE)
  if (!requireNamespace("forestploter", quietly = TRUE)) {
    stop("需要 R 包 forestploter", call. = FALSE)
  }
  if (!requireNamespace("survey", quietly = TRUE)) {
    stop("需要 R 包 survey", call. = FALSE)
  }

  cfg <- ctx$config$ers_subgroup_forest %||% list()
  df <- ctx$data$imputed %||% ctx$data$cleaned
  if (is.null(df) || !is.data.frame(df)) stop("缺少 ctx$data$imputed|cleaned", call. = FALSE)
  if (!"ERS_IQR" %in% names(df) && "ERS" %in% names(df)) {
    iq <- stats::IQR(df$ERS, na.rm = TRUE)
    if (!is.finite(iq) || iq <= 0) iq <- 1
    df$ERS_IQR <- df$ERS / iq
  }
  if (!"ERS_IQR" %in% names(df)) stop("缺少 ERS / ERS_IQR；请先跑 ers_elastic_net", call. = FALSE)
  y <- ctx$results$exwas_outcome %||% "DN"
  if (!y %in% names(df)) stop("缺结局列 ", y, call. = FALSE)

  covars_m2 <- cfg$covars_model2 %||%
    ctx$results$Model2Factors %||%
    c("Gender", "Race", "PIR_cat", "Alcohol_drinking", "eGFR")
  covars_m2 <- intersect(as.character(covars_m2), names(df))
  age_cut <- as.integer(cfg$age_cutoff %||% 65L)
  sw <- list(
    survey_weight = cfg$survey_weight %||% "WTSA2YR",
    survey_psu = cfg$survey_psu %||% "SDMVPSU",
    survey_strata = cfg$survey_strata %||% {
      if ("SDMVSTRA_cyc" %in% names(df)) "SDMVSTRA_cyc" else "SDMVSTRA"
    }
  )
  use <- df
  .mk <- function(x) {
    x <- as.character(x)
    x[is.na(x) | !nzchar(x)] <- NA_character_
    x
  }
  if ("Gender" %in% names(use)) use$sg_sex <- .mk(use$Gender)
  if ("Age" %in% names(use)) {
    use$sg_age <- ifelse(
      exwas_to_num(use$Age) >= age_cut,
      paste0("\u2265", age_cut),
      paste0("<", age_cut)
    )
  }
  if ("Race" %in% names(use)) {
    rr <- .mk(use$Race)
    use$sg_race <- ifelse(rr %in% c("Other Race", "Other Hispanic"), "Other", rr)
  }
  if ("Education" %in% names(use)) {
    use$sg_edu <- exwas_factor_education_binary(use$Education)
  }
  if ("Marital_Status" %in% names(use)) {
    ms <- .mk(use$Marital_Status)
    use$sg_marital <- ifelse(grepl("Married", ms, ignore.case = TRUE), "Married", "Unmarried")
  }
  if ("PIR_cat" %in% names(use)) {
    pr <- .mk(use$PIR_cat)
    pr <- gsub("\u2013", "-", pr)
    pr <- gsub("^1\\.3-3\\.5$", "1.3\u20133.5", pr)
    use$sg_pir <- pr
  }
  if ("BMI_cat" %in% names(use)) {
    bm <- .mk(use$BMI_cat)
    use$sg_bmi <- ifelse(
      grepl("Overweight|Obese", bm, ignore.case = TRUE),
      "Overweight/Obese", "Normal"
    )
  }
  if ("Alcohol_drinking" %in% names(use)) {
    al <- .mk(use$Alcohol_drinking)
    use$sg_alc <- ifelse(grepl("^Yes", al, ignore.case = TRUE), "Yes", "No")
  }

  sg_defs <- list(
    list(title = "Sex", col = "sg_sex",
         levels = c("Female", "Male"), drop = "Gender"),
    list(title = "Age (years)", col = "sg_age",
         levels = c(paste0("\u2265", age_cut), paste0("<", age_cut)), drop = "Age"),
    list(title = "Ethnicity", col = "sg_race",
         levels = c("Non-Hispanic White", "Non-Hispanic Black", "Mexican American", "Other"),
         drop = "Race"),
    list(title = "Education", col = "sg_edu",
         levels = c("Higher education", "Non-higher education"), drop = "Education"),
    list(title = "Marital", col = "sg_marital",
         levels = c("Married", "Unmarried"), drop = "Marital_Status"),
    list(title = "Poverty", col = "sg_pir",
         levels = c(">3.5", "1.3\u20133.5", "<1.3"), drop = "PIR_cat"),
    list(title = "BMI (kg/m\u00b2)", col = "sg_bmi",
         levels = c("Overweight/Obese", "Normal"), drop = "BMI_cat"),
    list(title = "Alcohol use", col = "sg_alc",
         levels = c("Yes", "No"), drop = "Alcohol_drinking")
  )
  if (isTRUE(cfg$include_oral_hygiene)) {
    # 仅当数据列存在且用户显式开启（默认关：非口腔课题）
    for (nm in c("Mouthwash", "Dental_floss", "Dentist_visit")) {
      if (nm %in% names(use)) {
        sg_defs[[length(sg_defs) + 1L]] <- list(
          title = nm, col = nm, levels = unique(stats::na.omit(.mk(use[[nm]]))), drop = nm
        )
      }
    }
  }
  sg_defs <- Filter(function(z) z$col %in% names(use), sg_defs)

  fmt_p <- function(p) {
    if (!is.finite(p)) return("")
    if (p < 0.001) return("<0.001")
    sprintf("%.3f", p)
  }
  fmt_or <- function(or, lo, hi) {
    if (!all(is.finite(c(or, lo, hi)))) return("")
    sprintf("%.3f (%.3f, %.3f)", or, lo, hi)
  }

  .fit_one <- function(sub, drop_vars = character(0)) {
    cv <- setdiff(covars_m2, drop_vars)
    cv_ok <- character(0)
    for (v in cv) {
      if (!v %in% names(sub)) next
      nlev <- length(unique(as.character(sub[[v]][!is.na(sub[[v]])])))
      if (nlev >= 2L) cv_ok <- c(cv_ok, v)
    }
    if (exists("exwas_has_survey", mode = "function") &&
        isTRUE(exwas_has_survey(sub, sw)) &&
        exists(".exwas_tox_svy_or_row", mode = "function")) {
      est <- tryCatch(
        .exwas_tox_svy_or_row(sub, y, "ERS_IQR", cv_ok, sw),
        error = function(e) NULL
      )
      if (!is.null(est)) {
        return(list(OR = est$OR, lo = est$lo, hi = est$hi, p = est$p, n = nrow(sub)))
      }
    }
    one <- exwas_fit_one(sub, y, "ERS_IQR", cv_ok)
    list(OR = one$OR, lo = one$lo, hi = one$hi, p = one$p, n = nrow(sub))
  }

  rows <- list()
  raw_rows <- list()
  for (sg in sg_defs) {
    # 交互 P：全样本 LRT（加权优先）
    pint <- NA_real_
    d <- use[!is.na(use[[sg$col]]) & is.finite(use$ERS_IQR) & !is.na(use[[y]]), , drop = FALSE]
    d$sg <- factor(as.character(d[[sg$col]]))
    if (nlevels(d$sg) >= 2L) {
      cv <- setdiff(covars_m2, c(sg$drop, sg$col))
      cv_ok <- cv[vapply(cv, function(v) {
        v %in% names(d) && length(unique(as.character(d[[v]][!is.na(d[[v]])]))) >= 2L
      }, logical(1))]
      f0 <- stats::as.formula(paste(y, "~", paste(c("ERS_IQR", "sg", cv_ok), collapse = "+")))
      f1 <- stats::as.formula(paste(y, "~", paste(c("ERS_IQR * sg", cv_ok), collapse = "+")))
      if (exists("exwas_has_survey", mode = "function") &&
          isTRUE(exwas_has_survey(d, sw)) &&
          exists("exwas_design", mode = "function")) {
        des <- tryCatch(exwas_design(d, sw), error = function(e) NULL)
        if (!is.null(des)) {
          m0 <- tryCatch(survey::svyglm(f0, design = des, family = quasibinomial()), error = function(e) NULL)
          m1 <- tryCatch(survey::svyglm(f1, design = des, family = quasibinomial()), error = function(e) NULL)
          if (!is.null(m0) && !is.null(m1)) {
            a <- tryCatch(anova(m0, m1, method = "LRT"), error = function(e) NULL)
            if (!is.null(a)) pint <- as.numeric(a[nrow(a), ncol(a)])
          }
        }
      }
      if (!is.finite(pint)) {
        m0 <- tryCatch(stats::glm(f0, data = d, family = binomial()), error = function(e) NULL)
        m1 <- tryCatch(stats::glm(f1, data = d, family = binomial()), error = function(e) NULL)
        if (!is.null(m0) && !is.null(m1)) {
          a <- tryCatch(anova(m0, m1, test = "Chisq"), error = function(e) NULL)
          if (!is.null(a)) pint <- as.numeric(a$`Pr(>Chi)`[2])
        }
      }
    }

    rows[[length(rows) + 1L]] <- data.frame(
      Character = sg$title, `OR (95% CI)` = "", p = "",
      `p for interaction` = fmt_p(pint),
      est = NA_real_, lo = NA_real_, hi = NA_real_, is_header = TRUE,
      check.names = FALSE, stringsAsFactors = FALSE
    )
    raw_rows[[length(raw_rows) + 1L]] <- data.frame(
      character = sg$title, level = NA_character_,
      OR = NA_real_, lo = NA_real_, hi = NA_real_, p = NA_real_,
      p_interaction = pint, n = NA_integer_, is_header = TRUE,
      stringsAsFactors = FALSE
    )
    levs <- sg$levels
    if (is.null(levs) || !length(levs)) {
      levs <- unique(stats::na.omit(as.character(use[[sg$col]])))
    }
    for (lv in levs) {
      sub <- use[as.character(use[[sg$col]]) == lv & is.finite(use$ERS_IQR) & !is.na(use[[y]]), , drop = FALSE]
      if (nrow(sub) < 50L) next
      est <- .fit_one(sub, sg$drop)
      rows[[length(rows) + 1L]] <- data.frame(
        Character = paste0("  ", lv),
        `OR (95% CI)` = fmt_or(est$OR, est$lo, est$hi),
        p = fmt_p(est$p),
        `p for interaction` = "",
        est = est$OR, lo = est$lo, hi = est$hi, is_header = FALSE,
        check.names = FALSE, stringsAsFactors = FALSE
      )
      raw_rows[[length(raw_rows) + 1L]] <- data.frame(
        character = sg$title, level = lv,
        OR = est$OR, lo = est$lo, hi = est$hi, p = est$p,
        p_interaction = pint, n = est$n, is_header = FALSE,
        stringsAsFactors = FALSE
      )
    }
  }
  dt <- do.call(rbind, rows)
  raw <- do.call(rbind, raw_rows)

  out_root <- ctx$config$project$output_dir %||% "Output/exwas"
  fig_dir <- file.path(out_root, "Figures", "pdf")
  tab_dir <- file.path(out_root, "Tables")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(raw, file.path(tab_dir, "Table_ERS_subgroup_adjusted.csv"), row.names = FALSE)

  disp <- dt[, c("Character", "OR (95% CI)", "p", "p for interaction")]
  disp$` ` <- paste(rep(" ", if (isTRUE(cfg$tight_canvas %||% TRUE)) 16L else 24L), collapse = "")
  xlim <- c(0.5, 5)
  lo_draw <- pmax(dt$lo, xlim[1] * 0.999)
  hi_draw <- pmin(dt$hi, xlim[2] * 1.001)
  lo_draw[!is.finite(dt$lo)] <- NA_real_
  hi_draw[!is.finite(dt$hi)] <- NA_real_
  est <- dt$est
  est[!is.finite(est)] <- NA_real_
  tm <- forestploter::forest_theme(
    base_size = 9,
    refline_gp = grid::gpar(lty = "dashed", col = "grey40", lwd = 1),
    ci_pch = 15, ci_col = "#2E75B6", ci_fill = "#70AD47",
    ci_lwd = 1.6, ci_Theight = 0.15,
    xaxis_gp = grid::gpar(fontsize = 8, fontfamily = "serif"),
    core = list(
      fg_params = list(hjust = 0, x = 0.01, fontfamily = "serif", fontsize = 8),
      bg_params = list(fill = c("#FFFFFF", "#F2F2F2"))
    ),
    colhead = list(
      fg_params = list(hjust = 0, x = 0.01, fontface = "bold", fontfamily = "serif", fontsize = 9)
    )
  )
  p <- forestploter::forest(
    disp, est = est, lower = lo_draw, upper = hi_draw, sizes = 0.32,
    ci_column = which(names(disp) == " ")[1L],
    ref_line = 1, xlim = xlim, ticks_at = c(0.5, 1, 2, 3, 4, 5),
    x_trans = "log", theme = tm
  )
  p <- forestploter::edit_plot(p, part = "header", gp = grid::gpar(fontface = "bold"))
  hdr <- which(dt$is_header)
  if (length(hdr)) p <- forestploter::edit_plot(p, row = hdr, gp = grid::gpar(fontface = "bold"))

  fig_bn <- cfg$figure_name %||% "Figure S3. ERS subgroup forest.pdf"
  out_pdf <- file.path(fig_dir, fig_bn)
  n_row <- nrow(disp)
  wh <- tryCatch(forestploter::get_wh(p, unit = "in"), error = function(e) c(9.2, 1 + n_row * 0.24))
  w_in <- min(10, max(8.4, as.numeric(wh[1]) * 0.92))
  h_in <- min(9.5, max(5.8, as.numeric(wh[2]) * 0.95, 0.95 + n_row * 0.22))
  grDevices::cairo_pdf(out_pdf, width = w_in, height = h_in, family = "serif")
  grid::grid.newpage()
  grid::grid.draw(p)
  grDevices::dev.off()

  ctx$results$ers_subgroup_forest <- list(table = raw, figure = out_pdf, weighted = TRUE)
  exwas_log("ERS 亚组森林已写 ", out_pdf, " rows=", n_row)
  ctx
}

register_block(
  "ers_subgroup_forest",
  block_ers_subgroup_forest,
  "ERS 加权亚组森林（forestploter）"
)
