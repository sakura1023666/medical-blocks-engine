#!/usr/bin/env Rscript
# Amsterdam trajectory: assign classes by MIMIC development LMM-scale + mclust (K=3).
# Does NOT re-fit mclust on Amsterdam or re-label by local mean slope.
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
if (file.exists("R/pub_xlsx_surgical.R")) source("R/pub_xlsx_surgical.R")

.message <- function(...) cat(sprintf(...), "\n")

proj <- "/mnt/g/02block_result/33_AKI/Competing_risk_CRRT_28d"
mimic_ck <- file.path(proj, "MIMIC/by_unit/\u3010success\u3011GAR/checkpoints")
mimic_pdf <- file.path(proj, "MIMIC/by_unit/\u3010success\u3011GAR/summary_results/Figures/pdf")
am_data <- file.path(proj, "data/ext_hirid_amsterdam/AmsterdamUMCdb")
am_work <- file.path(proj, "ext_val_hirid_amsterdam/amsterdam_pub_build")
sum_root <- file.path(proj, "summary_results_new/\u3010success\u3011GAR")
fig_dir <- file.path(sum_root, "Figures")
tab_dir <- file.path(sum_root, "Tables")
am_fig <- file.path(am_work, "Figures")
dir.create(am_fig, recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(am_work, "Tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

db_am <- "Amsterdam"
horizons <- c(7L, 14L, 28L)
miss_thr <- 0.5
mi_m <- 5L
mi_maxit <- 5L
mi_seed <- 1234L
lock_k <- 3L
traj_levels <- c("Decreasing", "Stable", "Increasing")

# ── 1) MIMIC development lock: LMM BLUP → scale → mclust(G=3) → slope labels ─
.message("[MIMIC] rebuild locked trajectory mixture (K=%d)...", lock_k)
if (!requireNamespace("lme4", quietly = TRUE) || !requireNamespace("mclust", quietly = TRUE)) {
  stop("lme4 and mclust required", call. = FALSE)
}
suppressPackageStartupMessages({
  library(lme4)
  library(mclust)
})

lmm_ck <- readRDS(file.path(mimic_ck, "competing_lmm_trajectory.rds"))
long_m <- as.data.frame(lmm_ck$ctx$results$competing_index_long$long)
id_col_m <- lmm_ck$ctx$results$competing_index_long$id_col %||% "ID"
names(long_m)[names(long_m) == id_col_m] <- "ID"
if (!"value" %in% names(long_m) && "y" %in% names(long_m)) long_m$value <- long_m$y
long_m <- long_m[is.finite(long_m$day) & is.finite(long_m$value), , drop = FALSE]
long_m$ID <- as.character(long_m$ID)
long_m2 <- data.frame(ID = long_m$ID, day = as.numeric(long_m$day), y = as.numeric(long_m$value))
fit_lmm_m <- tryCatch(
  lme4::lmer(y ~ day + (1 + day | ID), data = long_m2,
             control = lme4::lmerControl(optimizer = "bobyqa")),
  error = function(e) lme4::lmer(y ~ day + (1 | ID), data = long_m2)
)
re_m <- as.data.frame(lme4::ranef(fit_lmm_m)$ID)
re_m$ID <- rownames(re_m)
blups_m <- data.frame(
  id = as.character(re_m$ID),
  intercept = if ("(Intercept)" %in% names(re_m)) re_m[["(Intercept)"]] else re_m[[1L]],
  slope = if ("day" %in% names(re_m)) re_m[["day"]] else 0,
  stringsAsFactors = FALSE
)
X_m_raw <- cbind(blups_m$intercept, blups_m$slope)
colnames(X_m_raw) <- c("intercept", "slope")
X_m <- scale(X_m_raw)
X_m[!is.finite(X_m)] <- 0
scale_center <- attr(X_m, "scaled:center")
scale_scale <- attr(X_m, "scaled:scale")
mc_m <- mclust::Mclust(X_m, G = lock_k, verbose = FALSE)
if (is.null(mc_m) || is.null(mc_m$classification)) stop("MIMIC mclust K=3 failed", call. = FALSE)
assigned_m <- as.integer(mc_m$classification)
mean_slope_m <- tapply(blups_m$slope, assigned_m, mean, na.rm = TRUE)
ord_m <- order(mean_slope_m)
# component id (as in mclust) -> Decreasing/Stable/Increasing
comp_ids <- as.integer(names(mean_slope_m)[ord_m])
label_by_comp <- setNames(traj_levels[seq_along(comp_ids)], as.character(comp_ids))
labels_m <- unname(label_by_comp[as.character(assigned_m)])
# verify against delivered MIMIC labels when available
d_m <- lmm_ck$ctx$data$imputed
id_data <- lmm_ck$ctx$config$data$id_column %||% "ID"
if ("GAR_trajectory" %in% names(d_m)) {
  cmp <- merge(
    data.frame(id = blups_m$id, lock = labels_m, stringsAsFactors = FALSE),
    data.frame(
      id = as.character(d_m[[id_data]]),
      pub = as.character(d_m$GAR_trajectory),
      stringsAsFactors = FALSE
    ),
    by = "id", all.x = TRUE
  )
  ok <- !is.na(cmp$pub) & !is.na(cmp$lock)
  agree <- if (any(ok)) mean(cmp$lock[ok] == cmp$pub[ok]) else NA_real_
  .message("[MIMIC] lock vs published label agreement: %.1f%% (n=%d)",
           100 * agree, sum(ok))
}
.lock <- list(
  k = lock_k,
  scale_center = as.numeric(scale_center),
  scale_scale = as.numeric(scale_scale),
  mclust = mc_m,
  label_by_comp = label_by_comp,
  mean_slope_by_comp = mean_slope_m,
  method = "mimic_lmm_blup_mclust_transfer",
  labels = traj_levels
)
saveRDS(.lock, file.path(am_work, "Tables/MIMIC_trajectory_lock_model.rds"))
.message("[MIMIC] lock saved; class counts: %s",
         paste(names(table(labels_m)), as.integer(table(labels_m)), sep = "=", collapse = ", "))

.predict_traj <- function(blups_df, lock) {
  X_raw <- cbind(blups_df$intercept, blups_df$slope)
  X <- scale(X_raw, center = lock$scale_center, scale = lock$scale_scale)
  X[!is.finite(X)] <- 0
  pr <- predict(lock$mclust, newdata = X)
  cl <- as.integer(pr$classification)
  lab <- unname(lock$label_by_comp[as.character(cl)])
  data.table(
    id = as.character(blups_df$id),
    GAR_trajectory = factor(lab, levels = lock$labels),
    mclust_comp = cl,
    blup_intercept = blups_df$intercept,
    blup_slope = blups_df$slope
  )
}

# ── 2) Amsterdam analytic + MICE (same as aligned rebuild) ───────────────────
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

an <- fread(file.path(am_data, "08_\u7eb3\u6392\u5224\u5b9a_\u5206\u6790\u96c6.csv"), encoding = "UTF-8")
if (!"id" %in% names(an)) setnames(an, names(an)[1], "id")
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
an <- merge(an, unique(st[, .(id, Age)]), by = "id", all.x = TRUE)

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

cand_m3 <- c("Phosphate", "LD", "Bilirubin_Total", "GCS")
# GCS not needed if previously dropped; keep Model3 without GCS
am_m2 <- "Age"
am_m3 <- c("Age", "Phosphate", "LD", "Bilirubin_Total")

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

.message("[Amsterdam] LMM BLUP then predict with MIMIC mclust...")
long2 <- as.data.frame(long[, .(ID = id, day, y = value)])
fit_lmm_a <- tryCatch(
  lme4::lmer(y ~ day + (1 + day | ID), data = long2,
             control = lme4::lmerControl(optimizer = "bobyqa")),
  error = function(e) tryCatch(
    lme4::lmer(y ~ day + (1 | ID), data = long2),
    error = function(e2) NULL
  )
)
if (is.null(fit_lmm_a)) stop("Amsterdam LMM failed", call. = FALSE)
re_a <- as.data.frame(lme4::ranef(fit_lmm_a)$ID)
re_a$ID <- rownames(re_a)
blups_a <- data.frame(
  id = as.character(re_a$ID),
  intercept = if ("(Intercept)" %in% names(re_a)) re_a[["(Intercept)"]] else re_a[[1L]],
  slope = if ("day" %in% names(re_a)) re_a[["day"]] else 0,
  stringsAsFactors = FALSE
)
traj_df <- .predict_traj(blups_a, .lock)
fwrite(traj_df, file.path(am_work, "Tables/Amsterdam_trajectory_assignment.csv"))
.message("[Amsterdam] transferred class counts: %s",
         paste(names(table(traj_df$GAR_trajectory)), as.integer(table(traj_df$GAR_trajectory)),
               sep = "=", collapse = ", "))
.ms <- tapply(traj_df$blup_slope, traj_df$GAR_trajectory, mean, na.rm = TRUE)
.message("[Amsterdam] mean slope by transferred class: %s",
         paste(sprintf("%s=%.4f", names(.ms), as.numeric(.ms)), collapse = "; "))

if ("GAR_trajectory" %in% names(an)) an[, GAR_trajectory := NULL]
an <- merge(an, traj_df[, .(id, GAR_trajectory)], by = "id", all.x = TRUE)
an[, GAR_trajectory := factor(as.character(GAR_trajectory), levels = traj_levels)]

# MICE
if (!requireNamespace("mice", quietly = TRUE)) stop("mice required", call. = FALSE)
mi_vars <- unique(am_m3)
mi_df <- as.data.frame(an[, ..mi_vars])
for (v in names(mi_df)) mi_df[[v]] <- as.numeric(mi_df[[v]])
imp <- mice::mice(mi_df, method = "cart", m = mi_m, maxit = mi_maxit, seed = mi_seed, printFlag = FALSE)
an_list <- lapply(seq_len(mi_m), function(k) {
  ck <- mice::complete(imp, k)
  out <- copy(an)
  for (v in mi_vars) out[[v]] <- as.numeric(ck[[v]])
  out
})
an_op <- an_list[[1L]]
saveRDS(an_op, file.path(am_work, "Tables/Amsterdam_analytic_op.rds"))
n_analytic <- nrow(an_op)
.message("[Amsterdam] analytic n=%d; with trajectory=%d",
         n_analytic, sum(!is.na(an_op$GAR_trajectory)))

# ── 3) Trajectory Fine-Gray / Cox (Rubin) only ───────────────────────────────
.horizon_dt <- function(dt, h) {
  d <- copy(dt)
  d[, time_hzn := pmin(time_d, h)]
  d[, status_hzn := status]
  d[time_d > h, status_hzn := 0L]
  d
}
.build_crr_X <- function(d, expo_col, levels_nonref, covs) {
  Xlist <- list(); term_map <- character(0)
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
  if (length(covs_use)) d <- d[complete.cases(as.data.frame(d)[, covs_use, drop = FALSE])]
  if (!nrow(d)) return(NULL)
  d[[expo_col]] <- factor(d[[expo_col]], levels = traj_levels)
  bx <- .build_crr_X(d, expo_col, levels_nonref, covs_use)
  fit <- tryCatch(
    cmprsk::crr(ftime = d$time_hzn, fstatus = d$status_hzn, cov1 = bx$X,
                failcode = failcode, cencode = 0L),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  cf <- fit$coef; V <- as.matrix(fit$var)
  if (is.null(names(cf))) names(cf) <- colnames(bx$X)
  if (is.null(rownames(V))) dimnames(V) <- list(names(cf), names(cf))
  list(coef = cf, var = V, term_map = bx$term_map, n = bx$n)
}
.fit_cox_raw <- function(dt, expo_col, levels_nonref, horizon, covs = character(0), event_code = 1L) {
  d <- .horizon_dt(dt, horizon)
  d <- d[!is.na(get(expo_col)) & is.finite(time_hzn)]
  covs_use <- intersect(covs, names(d))
  if (length(covs_use)) d <- d[complete.cases(as.data.frame(d)[, covs_use, drop = FALSE])]
  if (!nrow(d)) return(NULL)
  d[, evt := as.integer(status_hzn == event_code)]
  d[[expo_col]] <- factor(d[[expo_col]], levels = traj_levels)
  rhs <- paste(c(expo_col, covs_use), collapse = " + ")
  fit <- tryCatch(
    survival::coxph(as.formula(paste0("Surv(time_hzn, evt) ~ ", rhs)), data = as.data.frame(d)),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  list(coef = stats::coef(fit), var = as.matrix(stats::vcov(fit)), n = nrow(d))
}
.rows_from_pooled <- function(pooled, levels_nonref, method, model_id, model_lab, horizon, n_model, term_map = NULL) {
  if (is.null(pooled) || !length(pooled$coef)) return(NULL)
  coef <- pooled$coef; se <- pooled$se; rows <- list()
  for (nm in names(coef)) {
    lv <- nm
    if (!is.null(term_map) && nm %in% names(term_map)) lv <- unname(term_map[[nm]])
    if (startsWith(nm, "GAR_trajectory")) lv <- substring(nm, nchar("GAR_trajectory") + 1L)
    if (!lv %in% levels_nonref) next
    rows[[length(rows) + 1L]] <- data.frame(
      method = method, model = model_lab, model_id = model_id,
      horizon = as.integer(horizon), term = lv, level = lv,
      HR = as.numeric(exp(coef[[nm]])),
      HR_low = as.numeric(exp(coef[[nm]] - 1.96 * se[[nm]])),
      HR_high = as.numeric(exp(coef[[nm]] + 1.96 * se[[nm]])),
      p = as.numeric(2 * stats::pnorm(-abs(coef[[nm]] / se[[nm]]))),
      n_model = as.integer(n_model), mi_m = as.integer(pooled$m %||% mi_m),
      mi_pool = "rubin", stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}
.fit_fg_rubin <- function(an_list, expo_col, nonref, model_id, model_lab, horizon, covs, failcode = 1L) {
  fits <- list(); term_map <- NULL; ns <- integer(0)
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
  fits <- list(); ns <- integer(0)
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
.fit_bundle_tr <- function(an_list, for_death = FALSE) {
  expo_col <- "GAR_trajectory"
  nonref <- c("Stable", "Increasing")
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

an_list_tr <- lapply(an_list, function(d) d[!is.na(GAR_trajectory)])
.message("[Amsterdam] fitting transferred-trajectory FG/Cox...")
m123_tr <- .fit_bundle_tr(an_list_tr, FALSE)
m123d_tr <- .fit_bundle_tr(an_list_tr, TRUE)
fwrite(m123_tr, file.path(am_work, "Tables/FG_trajectory_CRRT.csv"))
fwrite(m123d_tr, file.path(am_work, "Tables/FG_trajectory_death.csv"))
.message("[Amsterdam] traj CRRT 28d Model3:\n%s",
         paste(capture.output(print(m123_tr[horizon == 28 & model == "Model 3"])), collapse = "\n"))

fn_q <- "Model 1: unadjusted; Model 2: Age; Model 3: Age, Phosphate, LD, Bilirubin Total."
fn_d <- paste0(fn_q, " Competing = Fine-Gray (death); Standard = cause-specific Cox.")

# ── 4) Figs 6–9 + trajectory tables ──────────────────────────────────────────
.competing_pub_trajectory_curves(
  long = long,
  traj_map = an_op[, .(id, GAR_trajectory)],
  index_lab = "GAR",
  title = "",
  outfile = file.path(am_fig, sprintf("Figure 6-%s. Trajectory of GAR.pdf", db_am)),
  group_levels = c("Decreasing", "Increasing", "Stable"),
  xlab = "Day",
  show_title = FALSE  # dual stack: keep "Figure 6. Trajectory of GAR" only on MIMIC panel
)

.competing_pub_forest_lai(
  as.data.frame(m123_tr),
  sprintf("Figure 7-%s. Association of GAR trajectory with CRRT", db_am),
  file.path(am_fig, sprintf("Figure 7-%s. Association of GAR trajectory with CRRT.pdf", db_am)),
  horizons = horizons, term_pat = "Stable|Increasing", dual_section = FALSE, footnote = fn_q
)

.competing_pub_cif_with_risk_table(
  as.data.frame(an_op[!is.na(GAR_trajectory)]), "time_d", "status", "GAR_trajectory",
  cause = 2L, horizon = 28,
  title = sprintf("Figure 8-%s. CIF of mortality by GAR trajectory", db_am),
  outfile = file.path(am_fig, sprintf("Figure 8-%s. CIF of mortality by GAR trajectory.pdf", db_am))
)

.competing_pub_forest_lai(
  as.data.frame(m123d_tr),
  sprintf("Figure 9-%s. Association of GAR trajectory with mortality", db_am),
  file.path(am_fig, sprintf("Figure 9-%s. Association of GAR trajectory with mortality.pdf", db_am)),
  horizons = horizons, term_pat = "Stable|Increasing", dual_section = TRUE, footnote = fn_d
)

.med_iqr <- function(x) {
  x <- as.numeric(x); x <- x[is.finite(x)]
  if (!length(x)) return("—")
  sprintf("%.1f (%.1f, %.1f)", median(x), quantile(x, 0.25), quantile(x, 0.75))
}
dt_tr <- an_op[!is.na(GAR_trajectory)]
tab3 <- data.frame(
  Variable = c("n", "GAR, median (IQR)", "Age, median (IQR)", "CRRT, n (%)", "Death, n (%)"),
  Overall = c(
    as.character(nrow(dt_tr)),
    .med_iqr(dt_tr$baseline_gar),
    .med_iqr(dt_tr$Age),
    sprintf("%d (%.1f)", sum(dt_tr$status == 1L), 100 * mean(dt_tr$status == 1L)),
    sprintf("%d (%.1f)", sum(dt_tr$status == 2L), 100 * mean(dt_tr$status == 2L))
  ),
  stringsAsFactors = FALSE
)
for (l in traj_levels) {
  sub <- dt_tr[GAR_trajectory == l]
  tab3[[l]] <- c(
    as.character(nrow(sub)),
    .med_iqr(sub$baseline_gar),
    .med_iqr(sub$Age),
    sprintf("%d (%.1f)", sum(sub$status == 1L), 100 * mean(sub$status == 1L)),
    sprintf("%d (%.1f)", sum(sub$status == 2L), 100 * mean(sub$status == 2L))
  )
}
out_t3 <- file.path(am_work, "Tables", sprintf("Table 3-%s. Baseline characteristics by GAR trajectory.xlsx", db_am))
openxlsx::write.xlsx(tab3, out_t3, overwrite = TRUE)
.competing_pub_cif_with_risk_table(
  as.data.frame(dt_tr), "time_d", "status", "GAR_trajectory",
  cause = 2L, horizon = 28,
  title = sprintf("Figure 8-%s. CIF of mortality by GAR trajectory", db_am),
  outfile = file.path(am_fig, sprintf("Figure 8-%s. CIF of mortality by GAR trajectory.pdf", db_am))
)

# copy key tables into summary Tables if present
for (bn in c(
  sprintf("Table 3-%s. Baseline characteristics by GAR trajectory.xlsx", db_am),
  sprintf("Table 4-%s. CIF of mortality by GAR trajectory.xlsx", db_am)
)) {
  src <- file.path(am_work, "Tables", bn)
  if (file.exists(src)) file.copy(src, file.path(tab_dir, bn), overwrite = TRUE)
}

# ── 5) Remirror dual figures ────────────────────────────────────────────────
unlink(list.files(fig_dir, pattern = "\\.pdf$", full.names = TRUE))
if (dir.exists(file.path(fig_dir, "pdf"))) unlink(list.files(file.path(fig_dir, "pdf"), full.names = TRUE))
f1m <- file.path(mimic_pdf, "Figure 1. Flowchart of patient selection.pdf")
if (file.exists(f1m)) {
  file.copy(f1m, file.path(fig_dir, "Figure 1-MIMIC. Flowchart of patient selection.pdf"), overwrite = TRUE)
}
for (f in list.files(mimic_pdf, pattern = "^Figure [2-9]\\.", full.names = TRUE)) {
  file.copy(f, file.path(fig_dir, sub("^(Figure [2-9])\\.", "\\1-MIMIC.", basename(f))), overwrite = TRUE)
}
for (f in list.files(am_fig, pattern = sprintf("^Figure [1-9]-%s\\.", db_am), full.names = TRUE)) {
  file.copy(f, file.path(fig_dir, basename(f)), overwrite = TRUE)
}
cfg <- list(
  project = list(database = "MIMIC", root = getwd(), study_type = "competing_risk"),
  dual_db = list(
    enable = TRUE, databases = c("MIMIC", db_am),
    combine_figures = list(
      enable = TRUE, remove_singles = TRUE,
      layout_by_role = list(
        Figure = "stack", Association = "stack", CIF = "stack",
        RCS = "stack", Trajectory = "stack", Flowchart = "stack"
      )
    )
  ),
  pub_figures = list(export_png = FALSE, export_tiff = FALSE, max_edge_in = 22, dual_forest_max_edge_in = 24)
)
dual_db_combine_paired_figures(sum_root, cfg, figures_dir = fig_dir)
export_pub_figures(
  fig_dir,
  meta = list(
    exposure = "GAR", outcome = "CRRT / Overall mortality",
    databases = c("MIMIC", "Amsterdam"), combined = TRUE
  ),
  config = cfg
)

# ── 6) Methods: locked development mixture ───────────────────────────────────
methods_path <- file.path(sum_root, "Methods_statistical_analysis.md")
if (file.exists(methods_path)) {
  lines <- readLines(methods_path, warn = FALSE)
  lines <- lines[!grepl(
    "Trajectory classes used the same specification|locked to the development solution|mclust\\) locked|parameter transfer|development-set mixture",
    lines
  )]
  insert <- c(
    "Trajectory classes in the external cohort were assigned by parameter transfer from the development model: individual linear mixed-model BLUPs (intercept and slope) were standardized with the MIMIC scaling constants and classified with the MIMIC 3-class Gaussian mixture (mclust); class labels Decreasing, Stable, and Increasing followed the development-set component-to-label map (ordered by mean slope in MIMIC). The mixture was not re-estimated in Amsterdam."
  )
  # place after Primary event line under External validation if present
  idx <- grep("^Primary event:", lines)
  if (length(idx)) {
    lines <- append(lines, insert, after = idx[1])
  } else {
    lines <- c(lines, "", insert)
  }
  writeLines(lines, methods_path)
}

.message("DONE transfer rebuild: %s", sum_root)
.message("Class n: %s",
         paste(names(table(an_op$GAR_trajectory)), as.integer(table(an_op$GAR_trajectory)),
               sep = "=", collapse = ", "))
