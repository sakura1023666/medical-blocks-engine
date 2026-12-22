#!/usr/bin/env Rscript
# Figure S4：AHF 敏感性 JLCM 轨迹（对齐 fcimb Supp Fig4 / COPD WPR）
#
# 主文 = 28 天院内死亡（death_within_hosp_28days）
# 敏感性 = MIMIC 完整随访 28 天死亡（icu_intime→dead_time ≤28，含出院后）
# AHF 分析 subject_id = stay_id（与 survival CSV 的 stay_id 对齐）
#
#   Rscript run/trajectory_prognosis/redraw_ahf_fig_s4_sensitivity_allcause28.R --index Sodium
#   Rscript run/trajectory_prognosis/redraw_ahf_fig_s4_sensitivity_allcause28.R --index eGFR

suppressPackageStartupMessages({
  options(warn = 1)
  library(dplyr)
  library(ggplot2)
  library(data.table)
  library(splines)
  library(survival)
  library(lcmm)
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
source("R/trajectory_value_transform.R")
source("configs/config_trajectory_prognosis_ahf_jlcm_batch.R")

.args <- commandArgs(trailingOnly = TRUE)
.get <- function(flag, default = NULL) {
  i <- match(flag, .args)
  if (is.na(i) || i >= length(.args)) return(default)
  .args[[i + 1L]]
}

proj <- .get(
  "--proj",
  "/mnt/g/02block_result/67_AHF/Prognosis_Trajectory_v2_42558177_intersect_ge3"
)
ix <- .get("--index", "Sodium")
ng <- as.integer(.get("--ng", "2"))
cycle_plot <- 28L

ix_root <- file.path(proj, paste0("by_index/\u3010success\u3011", ix))
mod_path <- file.path(
  ix_root, "mimic/step14_trajectory_jlcm/Data",
  paste0("D01_jlcm_", ix, "_models.RData")
)
stopifnot(file.exists(mod_path))

.surv_cands <- c(
  file.path(proj, "Data/mimic/MIMIC_ICU_survival_1023.csv"),
  file.path(proj, "data/mimic/MIMIC_ICU_survival_1023.csv"),
  file.path(proj, "summary_all/Data/mimic/MIMIC_ICU_survival_1023.csv")
)
.surv_ok <- .surv_cands[file.exists(.surv_cands) & file.info(.surv_cands)$size > 0]
if (!length(.surv_ok)) stop("找不到非空 MIMIC_ICU_survival_1023.csv", call. = FALSE)
surv_csv <- .surv_ok[[1L]]

e_m <- new.env(parent = emptyenv())
load(mod_path, envir = e_m)
m_pri <- e_m$models_list_with_cov[[paste0("m", ng)]]
if (is.null(m_pri)) stop("缺主文 m", ng)
md0 <- e_m$model_data_final
stopifnot(is.data.frame(md0), nrow(md0) > 0)

cols <- c(
  "Class 1" = "#E69F00", "Class 2" = "#0072B2", "Class 3" = "#009E73",
  "Class 4" = "#D55E00", "Class 5" = "#CC79A7", "Class 6" = "#56B4E9"
)
# 与主文 Jointlcmm survival 支路一致
cov_lock <- intersect(c("Weight", "HR", "APSIII", "CHARLSON"), names(md0))
if (!length(cov_lock)) stop("model_data 无 AHF 生存协变量 Weight/HR/APSIII/CHARLSON")

.parse_dt <- function(x) {
  x <- trimws(as.character(x))
  x[!nzchar(x) | x %in% c("NA", "NaT", "NULL", "null")] <- NA_character_
  out <- as.POSIXct(rep(NA_real_, length(x)), origin = "1970-01-01", tz = "UTC")
  fmts <- c(
    "%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M",
    "%d/%m/%Y %H:%M:%S", "%d/%m/%Y %H:%M",
    "%Y-%m-%d", "%d/%m/%Y"
  )
  for (f in fmts) {
    miss <- which(is.na(out) & !is.na(x))
    if (!length(miss)) break
    parsed <- as.POSIXct(x[miss], format = f, tz = "UTC")
    ok <- !is.na(parsed)
    if (any(ok)) out[miss[ok]] <- parsed[ok]
  }
  out
}

.build_allcause28 <- function(md) {
  dt <- unique(data.table::fread(surv_csv), by = "stay_id")
  dt[, stay_id := as.character(stay_id)]
  dt[, icu_in := .parse_dt(icu_intime)]
  dt[, dead := .parse_dt(dead_time)]
  dt[, days_to_dead := as.numeric(difftime(dead, icu_in, units = "days"))]
  dt[, death_28d_ac := as.integer(
    !is.na(dead) & is.finite(days_to_dead) & days_to_dead >= 0 & days_to_dead <= 28
  )]
  dt[, t_ac := data.table::fifelse(
    death_28d_ac == 1L, pmax(0.01, pmin(28, days_to_dead)), 28
  )]
  map <- dt[, .(
    subject_id = stay_id, # AHF 分析 ID = stay_id
    surv_event_ac = death_28d_ac,
    surv_time_ac = as.numeric(t_ac),
    death_hosp28 = as.integer(death_within_hosp_28days == 1L)
  )]

  out <- md
  if (!"subject_id" %in% names(out)) stop("model_data 无 subject_id")
  out$subject_id <- as.character(out$subject_id)
  out <- merge(out, map, by = "subject_id", all.x = TRUE, sort = FALSE)
  miss <- is.na(out$surv_event_ac)
  if (any(miss)) {
    cli::cli_alert_warning("allcause 映射缺失 {sum(miss)} 行 → 回退主文 surv_*")
    out$surv_event_ac[miss] <- as.integer(out$surv_event[miss])
    out$surv_time_ac[miss] <- as.numeric(out$surv_time[miss])
  }
  n_subj <- length(unique(out$subject_id_num))
  u <- out[!duplicated(out$subject_id_num), , drop = FALSE]
  n_hosp <- sum(u$death_hosp28 == 1L, na.rm = TRUE)
  n_ac <- sum(u$surv_event_ac == 1L, na.rm = TRUE)
  n_extra <- sum(u$surv_event_ac == 1L & u$death_hosp28 != 1L, na.rm = TRUE)
  cli::cli_alert_info(
    "MIMIC 完整随访 28d：院内事件={n_hosp}；全因28d={n_ac}；新增（出院后等）={n_extra}；n={n_subj}"
  )
  out$surv_event <- as.integer(out$surv_event_ac)
  out$surv_time <- as.numeric(out$surv_time_ac)
  if ("survival_28d" %in% names(out)) out$survival_28d <- out$surv_event
  if ("survival_time_28d" %in% names(out)) out$survival_time_28d <- out$surv_time
  attr(out, "sens_label") <- "28-day mortality (complete follow-up)"
  attr(out, "sens_tag") <- "allcause28"
  attr(out, "n_extra") <- n_extra
  out
}

.refit_ng <- function(md, tag) {
  cli::cli_h2("AHF 敏感性 JLCM ng={ng} · {tag} · {ix}")
  u <- md[!duplicated(md$subject_id_num), , drop = FALSE]
  n_ev <- sum(u$surv_event == 1L, na.rm = TRUE)
  cli::cli_alert_info(
    "个体 n={nrow(u)}；事件={n_ev} ({sprintf('%.1f', 100 * n_ev / nrow(u))}%)；cov={paste(cov_lock, collapse='+')}"
  )
  if (n_ev < 30L) stop("事件过少")

  .__jlcm_sens_data__ <<- md
  on.exit(rm(list = ".__jlcm_sens_data__", envir = .GlobalEnv), add = TRUE)

  fml_surv <- stats::as.formula(
    paste0("Surv(surv_time, surv_event) ~ ", paste(cov_lock, collapse = " + "))
  )
  B0 <- tryCatch(as.numeric(m_pri$best), error = function(e) NULL)
  args <- list(
    fixed = scr_std ~ ns(time_day, df = 2),
    mixture = ~ ns(time_day, df = 2),
    random = ~ ns(time_day, df = 2),
    subject = "subject_id_num",
    ng = as.integer(ng),
    survival = fml_surv,
    hazard = "Weibull",
    hazardtype = "Specific",
    data = .__jlcm_sens_data__,
    verbose = FALSE,
    maxiter = 100L
  )
  if (!is.null(B0)) args$B <- B0

  m <- tryCatch(do.call(lcmm::Jointlcmm, args), error = function(e) {
    cli::cli_alert_warning("warm-start 失败: {e$message}")
    NULL
  })
  if (is.null(m) || !inherits(m, "Jointlcmm") || !isTRUE(m$conv %in% c(1, 2, 3))) {
    args$B <- NULL
    m <- tryCatch(do.call(lcmm::Jointlcmm, args), error = function(e) NULL)
  }
  if (is.null(m) || !inherits(m, "Jointlcmm")) stop("敏感性 JLCM 未收敛")
  cli::cli_alert_success("收敛 conv={m$conv} loglik={round(m$loglik, 2)}")
  pprob <- tryCatch(m$pprob, error = function(e) NULL)
  if (!is.null(pprob) && "class" %in% names(pprob)) {
    tab <- table(pprob$class)
    cli::cli_alert_info(
      "类人数: {paste(sprintf('C%s=%s', names(tab), as.integer(tab)), collapse = ', ')}"
    )
  }
  m
}

.predict_curves <- function(m, md) {
  pprob <- m$pprob
  cls <- as.integer(pprob$class)
  n_tab <- as.data.frame(table(cls), stringsAsFactors = FALSE)
  names(n_tab) <- c("class_num", "n")
  n_tab$class_num <- as.integer(as.character(n_tab$class_num))
  n_tab$n <- as.integer(n_tab$n)
  n_tab$lab <- sprintf(
    "Class %d (n=%s)", n_tab$class_num,
    format(n_tab$n, big.mark = ",", trim = TRUE)
  )

  need_cov <- intersect(cov_lock, names(md))
  cov_mean <- md %>% summarise(across(all_of(need_cov), ~ mean(as.numeric(.x), na.rm = TRUE)))
  nd <- data.frame(time_day = seq(1, cycle_plot, by = 1))
  for (nm in names(cov_mean)) nd[[nm]] <- cov_mean[[nm]][1L]
  assign("ns", splines::ns, envir = .GlobalEnv)
  pred <- lcmm::predictY(m, newdata = nd, var.time = "time_day", draws = FALSE)
  pred_mat <- as.data.frame(pred$pred)
  time_v <- if (is.data.frame(pred$times)) as.numeric(pred$times[[1L]]) else
    as.numeric(pred$times %||% nd$time_day)
  cn <- names(pred_mat)
  if (!length(cn)) cn <- paste0("V", seq_len(ncol(pred_mat)))

  curve <- lapply(seq_len(ng), function(k) {
    hit <- grep(paste0("(class|_Y)", k, "$"), cn, ignore.case = TRUE, value = TRUE)
    pick <- if (length(hit)) hit[1L] else cn[min(k, length(cn))]
    data.frame(
      time = time_v,
      value = trajectory_backtransform_for_display(
        as.numeric(pred_mat[[pick]]), config, ix
      ),
      class_num = k, stringsAsFactors = FALSE
    )
  }) %>%
    bind_rows() %>%
    left_join(n_tab, by = "class_num") %>%
    mutate(class_lab = lab, col_key = paste("Class", class_num))
  curve <- curve %>%
    group_by(class_num) %>%
    mutate(value = {
      v <- value
      ok <- is.finite(v)
      if (sum(ok) >= 2L && any(!ok)) approx(time[ok], v[ok], xout = time, rule = 2)$y else v
    }) %>%
    ungroup()
  list(curve = curve, n_tab = n_tab)
}

.make_panel <- function(df) {
  df <- df %>%
    mutate(class_lab = factor(class_lab, levels = unique(class_lab[order(class_num)])))
  .font <- tryCatch(resolve_plot_font_family(), error = function(e) "sans")
  ggplot(df, aes(x = time, y = value, color = col_key)) +
    geom_line(linewidth = 1.2) +
    scale_color_manual(
      values = cols[intersect(names(cols), unique(df$col_key))],
      breaks = paste("Class", sort(unique(df$class_num))),
      labels = df %>% distinct(class_num, class_lab) %>% arrange(class_num) %>% pull(class_lab),
      name = NULL
    ) +
    scale_x_continuous(breaks = c(0, 7, 14, 21, 28), limits = c(0, cycle_plot)) +
    labs(x = "Days", y = ix) +
    theme_classic(base_size = 12, base_family = .font) +
    theme(
      legend.position = "right",
      legend.justification = "center",
      legend.background = element_rect(fill = "white", color = NA),
      legend.key.height = grid::unit(1.35, "cm"),
      legend.spacing.y = grid::unit(0.85, "cm"),
      legend.text = element_text(size = 9),
      axis.title = element_text(face = "bold", size = 11),
      axis.text = element_text(size = 10, color = "black"),
      plot.margin = margin(8, 8, 6, 8)
    )
}

# ── 主流程 ──────────────────────────────────────────────────────────────────
md <- .build_allcause28(md0)
tag <- "allcause28"
sens_lab <- attr(md, "sens_label")
file_stem <- "Figure S4. Sensitivity trajectory 28d complete follow-up"

m <- .refit_ng(md, tag)
pred <- .predict_curves(m, md)
curve <- pred$curve
n_tab <- pred$n_tab

sens_dir <- file.path(ix_root, "mimic/sensitivity_jlcm_landmark", tag)
dir.create(file.path(sens_dir, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(sens_dir, "Data"), recursive = TRUE, showWarnings = FALSE)
saveRDS(m, file.path(sens_dir, "Data", paste0("JLCM_", ix, "_ng", ng, "_", tag, ".rds")))
utils::write.csv(n_tab, file.path(sens_dir, "Tables", paste0("Class_n_", ix, "_", tag, ".csv")), row.names = FALSE)
utils::write.csv(curve, file.path(sens_dir, "Tables", paste0("Trajectory_mean_", ix, "_", tag, ".csv")), row.names = FALSE)

p <- .make_panel(curve)
out_pdf <- file.path(ix_root, "summary_results/Figures/pdf", paste0(file_stem, ".pdf"))
dir.create(dirname(out_pdf), recursive = TRUE, showWarnings = FALSE)
.font <- tryCatch(resolve_plot_font_family(), error = function(e) "sans")
grDevices::cairo_pdf(out_pdf, width = 8.0, height = 4.6, family = .font)
print(p)
grDevices::dev.off()

old_s4 <- list.files(
  file.path(ix_root, "summary_results/Figures/pdf"),
  pattern = "^Figure S4\\.", full.names = TRUE
)
old_s4 <- old_s4[basename(old_s4) != basename(out_pdf)]
if (length(old_s4)) unlink(old_s4)

md_path <- file.path(
  ix_root, "summary_results/Figures/image_information",
  paste0(file_stem, ".md")
)
dir.create(dirname(md_path), recursive = TRUE, showWarnings = FALSE)
old_md <- list.files(
  file.path(ix_root, "summary_results/Figures/image_information"),
  pattern = "^Figure S4\\.", full.names = TRUE
)
old_md <- old_md[basename(old_md) != basename(md_path)]
if (length(old_md)) unlink(old_md)

n_extra <- attr(md, "n_extra") %||% NA_integer_
writeLines(c(
  paste0("# ", file_stem),
  "",
  "## 图面说明",
  "",
  "单栏多类均值轨迹叠图（对齐 fcimb Supplementary Figure 4）。",
  paste0("敏感性：", sens_lab, "；主文为 28 天**院内**死亡。"),
  paste0(
    "MIMIC 用 ICU 入科至死亡时间不超过 28 天定义全因死亡（含出院后死亡）；",
    "分析单位为 ICU stay；相对院内终点新增事件约 ", n_extra, " 人。"
  ),
  paste0("重估 JLCM ng=", ng, " 后 predictY；图例外置右侧。横轴 Days 0–28，纵轴 ", ix, "。"),
  "",
  "### 图上标注",
  "",
  paste0("- 类人数：", paste(sprintf("C%d=%s", n_tab$class_num, n_tab$n), collapse = ", ")),
  "",
  "## 分析上下文",
  "",
  paste0("- 暴露：", ix, "；主文结局：28 天院内死亡；敏感性：", sens_lab),
  "- 数据库：MIMIC-IV derivation（急性心衰 / AHF）",
  "- 是否拼图：否（单面板）",
  ""
), md_path)

cli::cli_alert_success("S4 → {.file {out_pdf}}")
cli::cli_alert_info("敏感性模型目录: {.file {sens_dir}}")
