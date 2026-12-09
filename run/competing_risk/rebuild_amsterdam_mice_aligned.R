#!/usr/bin/env Rscript
# Amsterdam external validation: same MICE as MIMIC (cart, m=5, maxit=5, seed=1234,
# missing_col_threshold=0.5) + Rubin for Fine-Gray/Cox; rebuild dual summary_results_new.
# High-missing covariates (e.g. GCS ~70%) are dropped before imputation — not patient exclusion.
suppressPackageStartupMessages({
  library(data.table)
})

root <- "/mnt/e/01block/01Block-new-Final"
setwd(root)
source("R/utils.R")
source("R/mi_rubin_pool.R")
source("R/competing_risk_pub.R")
source("R/pub_figure_export.R")
source("R/dual_db_combine_figures.R")
source("R/pub_delivery_prune.R")
source("Blocks/55_competing_risk_full/17block_competing_flowchart.R")
if (file.exists("R/pub_xlsx_surgical.R")) source("R/pub_xlsx_surgical.R")

proj <- "/mnt/g/02block_result/33_AKI/Competing_risk_CRRT_28d"
mimic_sum <- file.path(proj, "MIMIC/by_unit/\u3010success\u3011GAR/summary_results")
am_data <- file.path(proj, "data/ext_hirid_amsterdam/AmsterdamUMCdb")
db_am <- "Amsterdam"
sum_root <- file.path(proj, "summary_results_new/\u3010success\u3011GAR")
am_work <- file.path(proj, "ext_val_hirid_amsterdam/amsterdam_pub_build")
fig_dir <- file.path(sum_root, "Figures")
tab_dir <- file.path(sum_root, "Tables")
dir.create(file.path(am_work, "Figures"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(am_work, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

horizons <- c(7L, 14L, 28L)
miss_thr <- 0.5
mi_m <- 5L
mi_maxit <- 5L
mi_seed <- 1234L
.message <- function(...) cat(sprintf(...), "\n")

.agegroup_mid <- function(x) {
  x <- tolower(trimws(as.character(x)))
  out <- rep(NA_real_, length(x))
  out[grepl("18.?39|18.?40", x)] <- 30
  out[grepl("40.?49|40.?50", x)] <- 45
  out[grepl("50.?59|50.?60", x)] <- 55
  out[grepl("60.?69|60.?70", x)] <- 65
  out[grepl("70.?79|70.?80", x)] <- 75
  out[grepl("80|\\+", x)] <- 85
  out
}

# ── Analytic cohort ─────────────────────────────────────────────────────────
an <- fread(file.path(am_data, "08_\u7eb3\u6392\u5224\u5b9a_\u5206\u6790\u96c6.csv"), encoding = "UTF-8")
# strip BOM on id if present
if (!"id" %in% names(an)) {
  id0 <- names(an)[1]
  setnames(an, id0, "id")
}
an[, id := as.character(id)]
an <- an[(first_stay == TRUE | first_stay == 1L) &
           (gate_G1 == TRUE | gate_G1 == 1L) &
           (gate_G2 == TRUE | gate_G2 == 1L)]
an[, baseline_gar := as.numeric(baseline_gar)]
an[, event := as.integer(event)]
an[, time_h := as.numeric(time_h)]
an <- an[is.finite(baseline_gar) & is.finite(event) & is.finite(time_h)]
an[, time_d := pmax(time_h / 24, 1 / 24)]
an[, status := fifelse(event == 1L, 1L, fifelse(event == 0L, 2L, 0L))]
qs <- quantile(an$baseline_gar, c(0, 0.25, 0.5, 0.75, 1), na.rm = TRUE)
an[, GAR_quartile := cut(baseline_gar, breaks = unique(as.numeric(qs)), include.lowest = TRUE,
                          labels = paste0("Q", seq_len(length(unique(qs)) - 1L)))]

st <- fread(file.path(am_data, "01_\u9759\u6001\u4fe1\u606f.csv"))
idcol <- if ("id_admission" %in% names(st)) "id_admission" else names(st)[1]
st[, id := as.character(get(idcol))]
st[, Age := .agegroup_mid(agegroup)]
st[, Sex := fifelse(tolower(as.character(gender)) %in% c("man", "male", "m"), "Male",
               fifelse(tolower(as.character(gender)) %in% c("vrouw", "female", "f", "woman"), "Female",
                       as.character(gender)))]
an <- merge(an, unique(st[, .(id, Age, Sex)]), by = "id", all.x = TRUE)

lab0 <- fread(file.path(am_data, "02_\u68c0\u9a8c\u9010\u65e5.csv"))
lab0[, id := as.character(id)]
lab0[, d := as.integer(d)]
lab0 <- lab0[id %in% an$id & d %in% c(0L, 1L) & std %in% c("phosphate", "ldh", "bilirubin_total")]
lab0[, day := d + 1L]
.pick_d1 <- function(std_nm, out_nm, unit_scale = 1) {
  sub <- lab0[std == std_nm]
  if (!nrow(sub)) return(data.table(id = character(0)))
  setorder(sub, id, day)
  one <- sub[, .SD[1L], by = id]
  out <- one[, .(id, v = as.numeric(vmean) * unit_scale)]
  setnames(out, "v", out_nm)
  out
}
an <- merge(an, .pick_d1("phosphate", "Phosphate"), by = "id", all.x = TRUE)
an <- merge(an, .pick_d1("ldh", "LD"), by = "id", all.x = TRUE)
an <- merge(an, .pick_d1("bilirubin_total", "Bilirubin_Total", 1 / 17.1), by = "id", all.x = TRUE)

# GCS for missing audit only (likely drop by threshold)
gcs <- fread(file.path(am_data, "09_GCS\u9010\u65e5.csv"))
gcs[, id := as.character(id)]
gcs[, d := as.integer(d)]
gcs <- gcs[id %in% an$id & d %in% c(0L, 1L)]
gcs[, day := d + 1L]
setorder(gcs, id, day)
gcs_w <- dcast(gcs, id + day ~ std, value.var = "smin", fun.aggregate = function(x) as.numeric(x[1]))
for (nm in c("gcs_eye", "gcs_motor", "gcs_verbal")) if (!nm %in% names(gcs_w)) gcs_w[, (nm) := NA_real_]
gcs_w[, GCS := as.numeric(gcs_eye) + as.numeric(gcs_motor) + as.numeric(gcs_verbal)]
setorder(gcs_w, id, day)
gcs1 <- gcs_w[!is.na(GCS), .SD[1L], by = id][, .(id, GCS)]
an <- merge(an, gcs1, by = "id", all.x = TRUE)

cand_m3 <- c("Phosphate", "LD", "Bilirubin_Total", "GCS")
miss_rate <- sapply(cand_m3, function(v) mean(!is.finite(an[[v]])))
drop_hi <- names(miss_rate)[miss_rate > miss_thr]
.message("[Amsterdam] missing rates (threshold=%.0f%%): %s",
         100 * miss_thr,
         paste(sprintf("%s=%.1f%%", names(miss_rate), 100 * miss_rate), collapse = "; "))
.message("[Amsterdam] drop high-missing covariates: %s",
         if (length(drop_hi)) paste(drop_hi, collapse = ", ") else "(none)")
# also never use Sex/Race/Urine Protein in models
am_m2 <- "Age"
am_m3 <- c("Age", setdiff(cand_m3, drop_hi))
.message("[Amsterdam] Model2=%s; Model3=%s", am_m2, paste(am_m3, collapse = "+"))

# ── Trajectory: prefer MIMIC parameter-transfer cache ───────────────────────
# Canonical path: run/competing_risk/rebuild_amsterdam_trajectory_transfer.R
# (LMM BLUP in Amsterdam → MIMIC scale + mclust predict; do NOT re-fit mclust here.)
traj_cache <- file.path(am_work, "Tables/Amsterdam_trajectory_assignment.csv")
lock_path <- file.path(am_work, "Tables/MIMIC_trajectory_lock_model.rds")
lab <- fread(file.path(am_data, "02_\u68c0\u9a8c\u9010\u65e5.csv"))
lab[, id := as.character(id)]
lab[, d := as.integer(d)]
lab <- lab[id %in% an$id & std %in% c("glucose", "albumin")]
lab[, day := d + 1L]
lab <- lab[day >= 1L & day <= 28L]
lab[, v := as.numeric(vmean)]
long <- merge(
  lab[std == "glucose", .(id, day, glucose_mmol = v)],
  lab[std == "albumin", .(id, day, albumin_gl = v)],
  by = c("id", "day"), all = FALSE
)
long[, value := (glucose_mmol * 18.0182) / (albumin_gl / 10)]
long <- long[is.finite(value) & value > 0]
long <- merge(long, an[, .(id, t_ev = time_d)], by = "id", all.x = TRUE)
long <- long[is.na(t_ev) | day < t_ev][, t_ev := NULL]

if (!(file.exists(traj_cache) && file.exists(lock_path))) {
  stop(
    "Amsterdam trajectory must use MIMIC parameter transfer. ",
    "Run: Rscript run/competing_risk/rebuild_amsterdam_trajectory_transfer.R",
    call. = FALSE
  )
}
tr <- fread(traj_cache)
tr[, id := as.character(id)]
if (!all(c("id", "GAR_trajectory") %in% names(tr))) {
  stop("Trajectory cache missing id/GAR_trajectory; re-run transfer script", call. = FALSE)
}
if ("GAR_trajectory" %in% names(an)) an[, GAR_trajectory := NULL]
an <- merge(an, unique(tr[, .(id, GAR_trajectory)]), by = "id", all.x = TRUE)
an[, GAR_trajectory := factor(as.character(GAR_trajectory),
                              levels = c("Decreasing", "Stable", "Increasing"))]
.message("[Amsterdam] reused MIMIC-transfer trajectory cache n=%d; counts: %s",
         sum(!is.na(an$GAR_trajectory)),
         paste(names(table(an$GAR_trajectory)), as.integer(table(an$GAR_trajectory)),
               sep = "=", collapse = ", "))

# ── MICE (MIMIC-aligned) ────────────────────────────────────────────────────
if (!requireNamespace("mice", quietly = TRUE)) stop("mice required", call. = FALSE)
mi_vars <- unique(am_m3) # Age + kept labs; Sex not in models
# ensure columns exist
for (v in mi_vars) if (!v %in% names(an)) stop("missing col ", v, call. = FALSE)
mi_df <- as.data.frame(an[, ..mi_vars])
for (v in names(mi_df)) mi_df[[v]] <- as.numeric(mi_df[[v]])
.message("[Amsterdam] MICE cart m=%d maxit=%d seed=%d on: %s",
         mi_m, mi_maxit, mi_seed, paste(mi_vars, collapse = ", "))
imp <- mice::mice(
  mi_df, method = "cart", m = mi_m, maxit = mi_maxit, seed = mi_seed, printFlag = FALSE
)
an_list <- lapply(seq_len(mi_m), function(k) {
  ck <- mice::complete(imp, k)
  out <- copy(an)
  for (v in mi_vars) out[[v]] <- as.numeric(ck[[v]])
  out
})
an_op <- an_list[[1L]]
n_analytic <- nrow(an_op)
saveRDS(an_op, file.path(am_work, "Tables/Amsterdam_analytic_op.rds"))
.message("[Amsterdam] after MICE complete#1 n=%d; Model3 complete=%d",
         n_analytic, sum(complete.cases(as.data.frame(an_op)[, am_m3, drop = FALSE])))

# ── Fit helpers (Rubin across m) ────────────────────────────────────────────
.horizon_dt <- function(dt, h) {
  d <- copy(dt)
  d[, time_hzn := pmin(time_d, h)]
  d[, status_hzn := status]
  d[time_d > h, status_hzn := 0L]
  d
}

.build_crr_X <- function(d, expo_col, levels_nonref, covs) {
  Xlist <- list()
  term_map <- character(0)
  for (lv in levels_nonref) {
    nm <- paste0(expo_col, lv)
    Xlist[[nm]] <- as.numeric(d[[expo_col]] == lv)
    term_map <- c(term_map, setNames(lv, nm))
  }
  for (cv in intersect(covs, names(d))) {
    if (is.numeric(d[[cv]])) {
      Xlist[[cv]] <- as.numeric(d[[cv]])
      term_map <- c(term_map, setNames(cv, cv))
    } else {
      lev <- levels(factor(d[[cv]]))
      if (length(lev) >= 2L) {
        nm <- paste0(cv, lev[2])
        Xlist[[nm]] <- as.numeric(factor(d[[cv]]) == lev[2])
        term_map <- c(term_map, setNames(nm, nm))
      }
    }
  }
  list(X = do.call(cbind, Xlist), term_map = term_map, n = nrow(d))
}

.fit_crr_raw <- function(dt, expo_col, levels_nonref, horizon, covs = character(0), failcode = 1L) {
  d <- .horizon_dt(dt, horizon)
  d <- d[!is.na(get(expo_col)) & is.finite(time_hzn)]
  covs_use <- intersect(covs, names(d))
  if (length(covs_use)) {
    ok <- complete.cases(as.data.frame(d)[, covs_use, drop = FALSE])
    d <- d[ok]
  }
  if (!nrow(d)) return(NULL)
  d[[expo_col]] <- factor(d[[expo_col]])
  bx <- .build_crr_X(d, expo_col, levels_nonref, covs_use)
  fit <- tryCatch(
    cmprsk::crr(ftime = d$time_hzn, fstatus = d$status_hzn, cov1 = bx$X,
                failcode = failcode, cencode = 0L),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  cf <- fit$coef
  V <- as.matrix(fit$var)
  if (is.null(names(cf))) names(cf) <- colnames(bx$X)
  if (is.null(rownames(V))) dimnames(V) <- list(names(cf), names(cf))
  list(coef = cf, var = V, term_map = bx$term_map, n = bx$n)
}

.fit_cox_raw <- function(dt, expo_col, levels_nonref, horizon, covs = character(0), event_code = 1L) {
  d <- .horizon_dt(dt, horizon)
  d <- d[!is.na(get(expo_col)) & is.finite(time_hzn)]
  covs_use <- intersect(covs, names(d))
  if (length(covs_use)) {
    ok <- complete.cases(as.data.frame(d)[, covs_use, drop = FALSE])
    d <- d[ok]
  }
  if (!nrow(d)) return(NULL)
  d[, evt := as.integer(status_hzn == event_code)]
  d[[expo_col]] <- factor(d[[expo_col]])
  rhs <- paste(c(expo_col, covs_use), collapse = " + ")
  fit <- tryCatch(
    survival::coxph(as.formula(paste0("Surv(time_hzn, evt) ~ ", rhs)), data = as.data.frame(d)),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  cf <- stats::coef(fit)
  V <- as.matrix(stats::vcov(fit))
  list(coef = cf, var = V, n = nrow(d))
}

.rows_from_pooled <- function(pooled, levels_nonref, method, model_id, model_lab, horizon, n_model, term_map = NULL) {
  if (is.null(pooled) || !length(pooled$coef)) return(NULL)
  coef <- pooled$coef
  se <- pooled$se
  rows <- list()
  for (nm in names(coef)) {
    lv <- nm
    if (!is.null(term_map) && nm %in% names(term_map)) lv <- unname(term_map[[nm]])
    # coxph names like GAR_quartileQ2
    for (pref in c("GAR_quartile", "GAR_trajectory")) {
      if (startsWith(nm, pref)) lv <- substring(nm, nchar(pref) + 1L)
    }
    if (!lv %in% levels_nonref) next
    rows[[length(rows) + 1L]] <- data.frame(
      method = method, model = model_lab, model_id = model_id,
      horizon = as.integer(horizon), term = lv, level = lv,
      HR = as.numeric(exp(coef[[nm]])),
      HR_low = as.numeric(exp(coef[[nm]] - 1.96 * se[[nm]])),
      HR_high = as.numeric(exp(coef[[nm]] + 1.96 * se[[nm]])),
      p = as.numeric(2 * stats::pnorm(-abs(coef[[nm]] / se[[nm]]))),
      n_model = as.integer(n_model),
      mi_m = as.integer(pooled$m %||% mi_m),
      mi_pool = "rubin",
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

.fit_fg_rubin <- function(an_list, expo_col, nonref, model_id, model_lab, horizon, covs, failcode = 1L) {
  fits <- list()
  term_map <- NULL
  ns <- integer(0)
  for (k in seq_along(an_list)) {
    raw <- .fit_crr_raw(an_list[[k]], expo_col, nonref, horizon, covs, failcode = failcode)
    if (is.null(raw)) next
    fits[[length(fits) + 1L]] <- list(coef = raw$coef, var = raw$var)
    if (is.null(term_map)) term_map <- raw$term_map
    ns <- c(ns, raw$n)
  }
  pooled <- mi_rubin_pool_estimates(fits)
  n_model <- if (length(ns)) as.integer(round(median(ns))) else NA_integer_
  .rows_from_pooled(pooled, nonref, "competing", model_id, model_lab, horizon, n_model, term_map)
}

.fit_cox_rubin <- function(an_list, expo_col, nonref, model_id, model_lab, horizon, covs, event_code = 1L) {
  fits <- list()
  ns <- integer(0)
  for (k in seq_along(an_list)) {
    raw <- .fit_cox_raw(an_list[[k]], expo_col, nonref, horizon, covs, event_code = event_code)
    if (is.null(raw)) next
    fits[[length(fits) + 1L]] <- list(coef = raw$coef, var = raw$var)
    ns <- c(ns, raw$n)
  }
  pooled <- mi_rubin_pool_estimates(fits)
  n_model <- if (length(ns)) as.integer(round(median(ns))) else NA_integer_
  .rows_from_pooled(pooled, nonref, "standard", model_id, model_lab, horizon, n_model, NULL)
}

.fit_bundle <- function(an_list, expo_col, nonref, for_death = FALSE) {
  out <- list()
  for (h in horizons) {
    if (!for_death) {
      out[[length(out) + 1L]] <- .fit_fg_rubin(an_list, expo_col, nonref, 1L, "Model 1", h, character(0), 1L)
      out[[length(out) + 1L]] <- .fit_fg_rubin(an_list, expo_col, nonref, 2L, "Model 2", h, am_m2, 1L)
      out[[length(out) + 1L]] <- .fit_fg_rubin(an_list, expo_col, nonref, 3L, "Model 3", h, am_m3, 1L)
    } else {
      out[[length(out) + 1L]] <- .fit_fg_rubin(an_list, expo_col, nonref, 1L, "Model 1", h, character(0), 2L)
      out[[length(out) + 1L]] <- .fit_fg_rubin(an_list, expo_col, nonref, 2L, "Model 2", h, am_m2, 2L)
      out[[length(out) + 1L]] <- .fit_fg_rubin(an_list, expo_col, nonref, 3L, "Model 3", h, am_m3, 2L)
      out[[length(out) + 1L]] <- .fit_cox_rubin(an_list, expo_col, nonref, 4L, "Model 4", h, character(0), 2L)
      out[[length(out) + 1L]] <- .fit_cox_rubin(an_list, expo_col, nonref, 5L, "Model 5", h, am_m2, 2L)
      out[[length(out) + 1L]] <- .fit_cox_rubin(an_list, expo_col, nonref, 6L, "Model 6", h, am_m3, 2L)
    }
  }
  rbindlist(out[!vapply(out, is.null, logical(1))], fill = TRUE)
}

.message("Fitting quartile / trajectory models with Rubin (m=%d)...", mi_m)
q_nonref <- c("Q2", "Q3", "Q4")
m123_q <- .fit_bundle(an_list, "GAR_quartile", q_nonref, FALSE)
m123d_q <- .fit_bundle(an_list, "GAR_quartile", q_nonref, TRUE)
tr_lv <- levels(an_op$GAR_trajectory)
tr_nonref <- setdiff(tr_lv, tr_lv[1])
an_list_tr <- lapply(an_list, function(d) d[!is.na(GAR_trajectory)])
m123_tr <- .fit_bundle(an_list_tr, "GAR_trajectory", tr_nonref, FALSE)
m123d_tr <- .fit_bundle(an_list_tr, "GAR_trajectory", tr_nonref, TRUE)

fwrite(m123_q, file.path(am_work, "Tables/FG_quartile_CRRT.csv"))
fwrite(m123d_q, file.path(am_work, "Tables/FG_quartile_death.csv"))
fwrite(m123_tr, file.path(am_work, "Tables/FG_trajectory_CRRT.csv"))
fwrite(m123d_tr, file.path(am_work, "Tables/FG_trajectory_death.csv"))
.message("Model n by model (quartile CRRT): %s",
         paste(sprintf("%s=%s", names(tapply(m123_q$n_model, m123_q$model, function(x) x[1])),
                       as.integer(tapply(m123_q$n_model, m123_q$model, function(x) x[1]))),
               collapse = ", "))

m3_lab <- paste(gsub("_", " ", am_m3), collapse = ", ")
fn_q <- sprintf(
  "Model 1: unadjusted; Model 2: Age; Model 3: %s.",
  m3_lab
)
fn_d <- paste0(fn_q, " Competing = Fine-Gray (death); Standard = cause-specific Cox.")

am_fig <- file.path(am_work, "Figures")

# Fig1
full <- fread(file.path(am_data, "08_\u7eb3\u6392\u5224\u5b9a_\u5206\u6790\u96c6.csv"), encoding = "UTF-8")
if (!"id" %in% names(full)) setnames(full, names(full)[1], "id")
n0 <- nrow(full)
n_first <- sum(full$first_stay == TRUE | full$first_stay == 1L)
n_g1g2 <- sum((full$first_stay == TRUE | full$first_stay == 1L) &
                (full$gate_G1 == TRUE | full$gate_G1 == 1L) &
                (full$gate_G2 == TRUE | full$gate_G2 == 1L))
.competing_flowchart_draw(
  list(
    title = sprintf("Figure 1-%s. Flowchart of patient selection", db_am),
    baseline_label = "Adult patients with AKI in AmsterdamUMCdb (first-stay extract for CRRT competing-risk analysis)",
    baseline_n = n0,
    exclude_items = data.frame(
      label = c("not being the first ICU stay",
                "missing GAR key variables or failing gates G1/G2"),
      n = c(n0 - n_first, n_first - n_g1g2),
      stringsAsFactors = FALSE
    ),
    included_n = nrow(an_op),
    cross_title = "Cross-sectional analysis",
    long_title = "Longitudinal analysis",
    cross_groups = stats::setNames(as.integer(table(an_op$GAR_quartile)), names(table(an_op$GAR_quartile))),
    long_groups = stats::setNames(as.integer(table(an_op$GAR_trajectory)), names(table(an_op$GAR_trajectory)))
  ),
  file.path(am_fig, sprintf("Figure 1-%s. Flowchart of patient selection.pdf", db_am)),
  title = sprintf("Figure 1-%s. Flowchart of patient selection", db_am)
)

.competing_pub_forest_lai(
  as.data.frame(m123_q), sprintf("Figure 2-%s. Association of GAR quartile with CRRT", db_am),
  file.path(am_fig, sprintf("Figure 2-%s. Association of GAR quartile with CRRT.pdf", db_am)),
  horizons = horizons, dual_section = FALSE, footnote = fn_q
)

an_rcs <- as.data.frame(an_op)
an_rcs$event_col <- an_rcs$status
.competing_pub_rcs_grid(
  an_rcs, "baseline_gar", "time_d", "event_col",
  primary = 1L, death = 2L, horizons = horizons, covs = am_m3,
  title = sprintf("Figure 3-%s. RCS dose-response of GAR for CRRT and mortality", db_am),
  outfile = file.path(am_fig, sprintf("Figure 3-%s. RCS dose-response of GAR for CRRT and mortality.pdf", db_am)),
  primary_lab = "CRRT", death_lab = "Mortality", index_lab = "GAR"
)

.competing_pub_cif_with_risk_table(
  as.data.frame(an_op), "time_d", "status", "GAR_quartile", cause = 2L, horizon = 28,
  title = sprintf("Figure 4-%s. CIF of mortality by GAR quartile", db_am),
  outfile = file.path(am_fig, sprintf("Figure 4-%s. CIF of mortality by GAR quartile.pdf", db_am))
)

.competing_pub_forest_lai(
  as.data.frame(m123d_q), sprintf("Figure 5-%s. Association of GAR quartile with mortality", db_am),
  file.path(am_fig, sprintf("Figure 5-%s. Association of GAR quartile with mortality.pdf", db_am)),
  horizons = horizons, dual_section = TRUE, footnote = fn_d
)

fig6 <- file.path(am_fig, sprintf("Figure 6-%s. Trajectory of GAR.pdf", db_am))
.competing_pub_trajectory_curves(
  long = long,
  traj_map = an_op[, .(id, GAR_trajectory)],
  id_col = "id", day_col = "day", value_col = "value", traj_col = "GAR_trajectory",
  index_lab = "GAR",
  title = "",
  outfile = fig6,
  xlab = "Day",
  show_title = FALSE
)
.competing_pub_cif_with_risk_table(
  as.data.frame(an_op[!is.na(GAR_trajectory)]), "time_d", "status", "GAR_trajectory",
  cause = 2L, horizon = 28,
  title = sprintf("Figure 8-%s. CIF of mortality by GAR trajectory", db_am),
  outfile = file.path(am_fig, sprintf("Figure 8-%s. CIF of mortality by GAR trajectory.pdf", db_am))
)

.competing_pub_forest_lai(
  as.data.frame(m123_tr), sprintf("Figure 7-%s. Association of GAR trajectory with CRRT", db_am),
  file.path(am_fig, sprintf("Figure 7-%s. Association of GAR trajectory with CRRT.pdf", db_am)),
  horizons = horizons, term_pat = "Stable|Increasing", dual_section = FALSE, footnote = fn_q
)
.competing_pub_forest_lai(
  as.data.frame(m123d_tr), sprintf("Figure 9-%s. Association of GAR trajectory with mortality", db_am),
  file.path(am_fig, sprintf("Figure 9-%s. Association of GAR trajectory with mortality.pdf", db_am)),
  horizons = horizons, term_pat = "Stable|Increasing", dual_section = TRUE, footnote = fn_d
)

# Tables (operational complete#1)
.med_iqr <- function(x) {
  x <- as.numeric(x); x <- x[is.finite(x)]
  if (!length(x)) return("")
  sprintf("%.1f (%.1f, %.1f)", stats::median(x), stats::quantile(x, 0.25), stats::quantile(x, 0.75))
}
.n_pct <- function(x, lev) {
  sprintf("%d (%.1f)", sum(x == lev, na.rm = TRUE), 100 * mean(x == lev, na.rm = TRUE))
}
.make_baseline <- function(dt, strata, path, title) {
  dt <- as.data.frame(dt)
  dt[[strata]] <- factor(dt[[strata]])
  levs <- levels(dt[[strata]])
  rows <- list()
  add <- function(var, vals) rows[[length(rows) + 1L]] <<- c(var, vals)
  add("Number of patients", c(nrow(dt), vapply(levs, function(l) sum(dt[[strata]] == l), 1L)))
  add("GAR, (median [IQR])", c(.med_iqr(dt$baseline_gar),
    vapply(levs, function(l) .med_iqr(dt$baseline_gar[dt[[strata]] == l]), "")))
  add("Age, (median [IQR])", c(.med_iqr(dt$Age),
    vapply(levs, function(l) .med_iqr(dt$Age[dt[[strata]] == l]), "")))
  add("Female, n (%)", c(.n_pct(dt$Sex, "Female"),
    vapply(levs, function(l) .n_pct(dt$Sex[dt[[strata]] == l], "Female"), "")))
  for (v in setdiff(am_m3, "Age")) {
    add(sprintf("%s, (median [IQR])", gsub("_", " ", v)), c(.med_iqr(dt[[v]]),
      vapply(levs, function(l) .med_iqr(dt[[v]][dt[[strata]] == l]), "")))
  }
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- c("Variables", "Total", as.character(levs))
  .competing_pub_write_xlsx(df, path, title = title)
}
.make_baseline(an_op, "GAR_quartile",
  file.path(am_work, "Tables", sprintf("Table 1-%s. Baseline characteristics by GAR quartile.xlsx", db_am)),
  sprintf("Table 1-%s. Baseline characteristics by GAR quartile", db_am))
.competing_write_cif_mortality_xlsx(
  file.path(am_work, "Tables", sprintf("Table 2-%s. CIF of mortality by GAR quartile.xlsx", db_am)),
  as.data.frame(an_op), "time_d", "status", "GAR_quartile", cause = 2L,
  title = sprintf("Table 2-%s. CIF of mortality by GAR quartile", db_am)
)
.make_baseline(an_op[!is.na(GAR_trajectory)], "GAR_trajectory",
  file.path(am_work, "Tables", sprintf("Table 3-%s. Baseline characteristics by GAR trajectory.xlsx", db_am)),
  sprintf("Table 3-%s. Baseline characteristics by GAR trajectory", db_am))
.competing_write_cif_mortality_xlsx(
  file.path(am_work, "Tables", sprintf("Table 4-%s. CIF of mortality by GAR trajectory.xlsx", db_am)),
  as.data.frame(an_op[!is.na(GAR_trajectory)]), "time_d", "status", "GAR_trajectory", cause = 2L,
  title = sprintf("Table 4-%s. CIF of mortality by GAR trajectory", db_am)
)

cox_q <- rbindlist(lapply(horizons, function(h) {
  rbindlist(list(
    .fit_cox_rubin(an_list, "GAR_quartile", q_nonref, 1L, "Model 1", h, character(0), 1L),
    .fit_cox_rubin(an_list, "GAR_quartile", q_nonref, 2L, "Model 2", h, am_m2, 1L),
    .fit_cox_rubin(an_list, "GAR_quartile", q_nonref, 3L, "Model 3", h, am_m3, 1L)
  ), fill = TRUE)
}), fill = TRUE)
.s_tab <- function(fg_dt, cox_dt, path, title) {
  rows <- list()
  for (lv in unique(c(fg_dt$term, cox_dt$term))) {
    r <- list(Quartile = lv)
    for (mid in 1:3) {
      hit <- fg_dt[term == lv & model_id == mid & horizon == 28]
      r[[paste0("FG_M", mid)]] <- if (nrow(hit)) sprintf("%.2f (%.2f-%.2f)", hit$HR[1], hit$HR_low[1], hit$HR_high[1]) else ""
      hit2 <- cox_dt[term == lv & model_id == mid & horizon == 28]
      r[[paste0("Cox_M", mid)]] <- if (nrow(hit2)) sprintf("%.2f (%.2f-%.2f)", hit2$HR[1], hit2$HR_low[1], hit2$HR_high[1]) else ""
    }
    rows[[length(rows) + 1L]] <- as.data.frame(r, stringsAsFactors = FALSE)
  }
  .competing_pub_write_xlsx(rbindlist(rows, fill = TRUE), path, title = title)
}
.s_tab(as.data.table(m123_q), as.data.table(cox_q),
       file.path(am_work, "Tables", sprintf("Table S2-%s. Standard Cox by quartile (sensitivity).xlsx", db_am)),
       sprintf("Table S2-%s. Standard Cox by quartile (sensitivity)", db_am))
.competing_pub_write_xlsx(
  as.data.frame(m123_q)[, intersect(c("model", "horizon", "term", "HR", "HR_low", "HR_high", "p", "n_model", "mi_pool"), names(m123_q))],
  file.path(am_work, "Tables", sprintf("Table S3-%s. Competing-risk Cox sensitivity (extremes handled).xlsx", db_am)),
  title = sprintf("Table S3-%s. Competing-risk Cox sensitivity (extremes handled)", db_am)
)

# ── Assemble dual summary (stack) ───────────────────────────────────────────
.message("Assemble summary_results_new...")
unlink(list.files(fig_dir, pattern = "\\.pdf$", full.names = TRUE))
if (dir.exists(file.path(fig_dir, "pdf"))) unlink(list.files(file.path(fig_dir, "pdf"), full.names = TRUE))

mimic_pdf_dir <- if (dir.exists(file.path(mimic_sum, "Figures/pdf"))) {
  file.path(mimic_sum, "Figures/pdf")
} else file.path(mimic_sum, "Figures")
for (f in list.files(mimic_pdf_dir, pattern = "^Figure [1-9]\\..*\\.pdf$", full.names = TRUE)) {
  file.copy(f, file.path(fig_dir, sub("^(Figure [1-9])\\.", "\\1-MIMIC.", basename(f))), overwrite = TRUE)
}
for (f in list.files(am_fig, pattern = sprintf("^Figure [1-9]-%s\\..*\\.pdf$", db_am), full.names = TRUE)) {
  file.copy(f, file.path(fig_dir, basename(f)), overwrite = TRUE)
}
for (f in list.files(file.path(mimic_sum, "Tables"), pattern = "\\.xlsx$", full.names = TRUE)) {
  bn <- basename(f)
  out_bn <- if (grepl("^Table [1-4]\\.", bn)) sub("^(Table [1-4])\\.", "\\1-MIMIC.", bn)
  else if (grepl("^Table S[1-6]\\.", bn)) sub("^(Table S[1-6])\\.", "\\1-MIMIC.", bn)
  else next
  file.copy(f, file.path(tab_dir, out_bn), overwrite = TRUE)
}
for (f in list.files(file.path(am_work, "Tables"), pattern = sprintf("-%s\\.", db_am), full.names = TRUE)) {
  if (grepl("\\.xlsx$", f)) file.copy(f, file.path(tab_dir, basename(f)), overwrite = TRUE)
}

cfg <- list(
  project = list(database = "MIMIC", root = root, study_type = "competing_risk"),
  dual_db = list(
    enable = TRUE, databases = c("MIMIC", db_am),
    combine_figures = list(
      enable = TRUE, remove_singles = TRUE,
      layout_by_role = list(
        Figure = "stack", RCS = "stack", Trajectory = "stack", Flowchart = "stack",
        Association = "stack", CIF = "stack"
      )
    )
  ),
  pub_figures = list(export_png = FALSE, export_tiff = FALSE)
)
dual_db_combine_paired_figures(sum_root, cfg, figures_dir = fig_dir)
export_pub_figures(
  fig_dir,
  meta = list(
    exposure = "GAR", outcome = "CRRT / Overall mortality",
    databases = c("MIMIC (development)", "Amsterdam (external validation)"), combined = TRUE
  ),
  config = cfg
)

methods_src <- file.path(mimic_sum, "Methods_statistical_analysis.md")
methods_out <- file.path(sum_root, "Methods_statistical_analysis.md")
lines <- if (file.exists(methods_src)) readLines(methods_src, warn = FALSE) else c("# Statistical analysis", "")
lines <- lines[!grepl("AmsterdamUMCdb|External validation \\(Amsterdam|Adjusted models for Amsterdam|Race was unavailable|Fine-Gray models for Figure 2/7|Model 1: unadjusted; Model 2: Age; Model 3:", lines)]
ext_note <- c(
  "",
  "## External validation (AmsterdamUMCdb)",
  "",
  "External validation used AmsterdamUMCdb analytic stays meeting first-stay and GAR-computable gates (G1/G2).",
  "Primary event: CRRT within 28 days; competing event: death.",
  "Trajectory classes used the same specification as the development cohort: daily GAR on ICU days 1-28, observations on or after the event day removed, linear mixed-model BLUPs (intercept and slope), then a 3-class Gaussian mixture (mclust) locked to the development solution. Classes were labeled Decreasing, Stable, and Increasing by mean slope.",
  sprintf("Model 1: unadjusted; Model 2: Age; Model 3: %s.", m3_lab),
  sprintf(
    "Model 3 covariates were imputed with MICE (CART; m = %d; maxit = %d; seed = %d), matching the development cohort. Operational tables/figures used the first completed dataset; Fine-Gray and cause-specific Cox estimates were pooled across imputations with Rubin's rules (analytic N = %d).",
    mi_m, mi_maxit, mi_seed, n_analytic
  ),
  "MIMIC figures/tables are the primary development results; Amsterdam panels share the same figure numbers.",
  ""
)
lines <- c(lines, ext_note)
writeLines(lines, methods_out)
ver_src <- file.path(mimic_sum, "Methods_software_versions.txt")
if (file.exists(ver_src)) file.copy(ver_src, file.path(sum_root, "Methods_software_versions.txt"), overwrite = TRUE)
if (exists("pub_prune_delivery_root", mode = "function")) try(pub_prune_delivery_root(sum_root), silent = TRUE)

.message("DONE: %s", sum_root)
.message("Model3=%s drop=%s n=%d", paste(am_m3, collapse = "+"), paste(drop_hi, collapse = ","), n_analytic)
