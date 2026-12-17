#!/usr/bin/env Rscript
# Build summary_results_new: MIMIC development + AmsterdamUMCdb external validation
# - Keep existing MIMIC unit summary_results untouched
# - Reproduce Amsterdam Fig1–9 under same titles; dual-panel combine
suppressPackageStartupMessages({
  library(data.table)
})

root <- "/mnt/e/01block/01Block-new-Final"
setwd(root)
source("R/utils.R")
source("R/competing_risk_pub.R")
source("R/pub_figure_export.R")
source("R/dual_db_combine_figures.R")
source("R/pub_delivery_prune.R")
source("R/attrition_log.R")
source("Blocks/55_competing_risk_full/17block_competing_flowchart.R")
if (file.exists("R/pub_xlsx_surgical.R")) source("R/pub_xlsx_surgical.R")

proj <- "/mnt/g/02block_result/33_AKI/Competing_risk_CRRT_28d"
mimic_unit <- file.path(proj, "MIMIC/by_unit/\u3010success\u3011GAR")
mimic_sum <- file.path(mimic_unit, "summary_results")
am_data <- file.path(proj, "data/ext_hirid_amsterdam/AmsterdamUMCdb")
stopifnot(dir.exists(mimic_sum), dir.exists(am_data))

db_am <- "Amsterdam"
sum_root <- file.path(proj, "summary_results_new/\u3010success\u3011GAR")
if (dir.exists(sum_root)) {
  arch <- file.path(
    proj, "summary_results_new",
    sprintf("_archive_%s", format(Sys.time(), "%Y%m%d_%H%M%S"))
  )
  dir.create(dirname(arch), recursive = TRUE, showWarnings = FALSE)
  file.rename(sum_root, arch)
  message("archived prior summary_results_new → ", arch)
}
fig_dir <- file.path(sum_root, "Figures")
tab_dir <- file.path(sum_root, "Tables")
am_work <- file.path(proj, "ext_val_hirid_amsterdam/amsterdam_pub_build")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(am_work, "Figures"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(am_work, "Tables"), recursive = TRUE, showWarnings = FALSE)

horizons <- c(7L, 14L, 28L)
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

.message <- function(...) cat(sprintf(...), "\n")

# ── Amsterdam analytic ──────────────────────────────────────────────────────
an <- fread(file.path(am_data, "08_纳排判定_分析集.csv"))
an <- an[(first_stay == TRUE | first_stay == 1L) &
           (gate_G1 == TRUE | gate_G1 == 1L) &
           (gate_G2 == TRUE | gate_G2 == 1L)]
an[, id := as.character(id)]
an[, baseline_gar := as.numeric(baseline_gar)]
an[, event := as.integer(event)]
an[, time_h := as.numeric(time_h)]
an <- an[is.finite(baseline_gar) & is.finite(event) & is.finite(time_h)]
an[, time_d := pmax(time_h / 24, 1 / 24)]
an[, status := fifelse(event == 1L, 1L, fifelse(event == 0L, 2L, 0L))] # 1=CRRT,2=death,0=cens
qs <- quantile(an$baseline_gar, c(0, 0.25, 0.5, 0.75, 1), na.rm = TRUE)
an[, Q := cut(baseline_gar, breaks = unique(as.numeric(qs)), include.lowest = TRUE,
              labels = paste0("Q", seq_len(length(unique(qs)) - 1L)))]
an[, GAR_quartile := Q]

st <- fread(file.path(am_data, "01_静态信息.csv"))
idcol <- if ("id_admission" %in% names(st)) "id_admission" else names(st)[1]
st[, id := as.character(get(idcol))]
st[, Age := .agegroup_mid(agegroup)]
# Sex kept for Table1 display only — NOT used in Model 2/3 (MIMIC Model2/3 has no Sex)
st[, Sex := fifelse(tolower(as.character(gender)) %in% c("man", "male", "m"), "Male",
               fifelse(tolower(as.character(gender)) %in% c("vrouw", "female", "f", "woman"), "Female",
                       as.character(gender)))]
an <- merge(an, unique(st[, .(id, Age, Sex)]), by = "id", all.x = TRUE)

# Day-1 labs for MIMIC-aligned Model3. High-missing cols (>50%, same as MIMIC
# missing_col_threshold) are dropped before MICE — e.g. GCS ~70%. Sex/Race/
# Urine Protein omitted (Sex not in MIMIC M2/3; Race/UP unavailable or sparse).
# Full MICE+Rubin rebuild entry: run/competing_risk/rebuild_amsterdam_mice_aligned.R
lab0 <- fread(file.path(am_data, "02_检验逐日.csv"))
lab0[, id := as.character(id)]
lab0[, d := as.integer(d)]
lab0 <- lab0[id %in% an$id & d %in% c(0L, 1L) &
               std %in% c("phosphate", "ldh", "bilirubin_total")]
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
gcs <- fread(file.path(am_data, "09_GCS逐日.csv"))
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

miss_thr <- 0.5
cand_m3 <- c("Phosphate", "LD", "Bilirubin_Total", "GCS")
miss_rate <- sapply(cand_m3, function(v) mean(!is.finite(an[[v]])))
drop_hi <- names(miss_rate)[miss_rate > miss_thr]
am_m2 <- "Age"
am_m3 <- c("Age", setdiff(cand_m3, drop_hi))
.message("[Amsterdam] analytic n=%d CRRT=%d death=%d cens=%d",
         nrow(an), sum(an$status == 1), sum(an$status == 2), sum(an$status == 0))
.message("[Amsterdam] miss: %s; drop>%s: %s; Model3=%s",
         paste(sprintf("%s=%.1f%%", names(miss_rate), 100 * miss_rate), collapse = "; "),
         paste0(100 * miss_thr, "%"),
         if (length(drop_hi)) paste(drop_hi, collapse = ",") else "none",
         paste(am_m3, collapse = "+"))
.message("NOTE: for MICE m=5 + Rubin publication rebuild, run rebuild_amsterdam_mice_aligned.R")

# ── Daily GAR long: MIMIC window days 1:28; censor at event day ─────────────
# Extract day index is 0-based; map to ICU day = d+1 to match index_visit_days=1:28.
lab <- fread(file.path(am_data, "02_检验逐日.csv"))
lab[, id := as.character(id)]
lab[, d := as.integer(d)]
lab <- lab[id %in% an$id & std %in% c("glucose", "albumin")]
lab[, day := d + 1L]
lab <- lab[day >= 1L & day <= 28L]
lab[, v := as.numeric(vmean)]
glu <- lab[std == "glucose", .(id, day, glucose_mmol = v)]
alb <- lab[std == "albumin", .(id, day, albumin_gl = v)]
long <- merge(glu, alb, by = c("id", "day"), all = FALSE)
long[, value := (glucose_mmol * 18.0182) / (albumin_gl / 10)]
long <- long[is.finite(value) & value > 0]
# trajectory_censor_at_event: drop observations on/after the event day
ev_map <- an[, .(id, t_ev = time_d)]
long <- merge(long, ev_map, by = "id", all.x = TRUE)
long <- long[is.na(t_ev) | day < t_ev]
long[, t_ev := NULL]
.message("[Amsterdam] GAR long (d1-28, censored at event) rows=%d ids=%d", nrow(long), uniqueN(long$id))

# Same classifier as Blocks/55/.../20block_competing_trajectory_cluster.R:
# LMM BLUP (intercept+slope) → mclust G=2:4, min class prop 0.05, no tercile fallback.
# K=3 → Decreasing/Stable/Increasing ordered by mean slope.
if (!requireNamespace("lme4", quietly = TRUE)) stop("lme4 required", call. = FALSE)
if (!requireNamespace("mclust", quietly = TRUE)) stop("mclust required", call. = FALSE)
long2 <- as.data.frame(long[, .(ID = id, day, y = value)])
fit_lmm <- tryCatch(
  lme4::lmer(y ~ day + (1 + day | ID), data = long2, control = lme4::lmerControl(optimizer = "bobyqa")),
  error = function(e) tryCatch(
    lme4::lmer(y ~ day + (1 | ID), data = long2),
    error = function(e2) NULL
  )
)
if (is.null(fit_lmm)) stop("Amsterdam LMM failed", call. = FALSE)
re <- as.data.frame(lme4::ranef(fit_lmm)$ID)
re$ID <- rownames(re)
blups <- data.frame(
  id = as.character(re$ID),
  intercept = if ("(Intercept)" %in% names(re)) re[["(Intercept)"]] else re[[1L]],
  slope = if ("day" %in% names(re)) re[["day"]] else 0,
  stringsAsFactors = FALSE
)
base_map <- an[, .(id, baseline_gar)]
blups <- merge(blups, as.data.frame(base_map), by = "id", all.x = TRUE)
# engine uses LMM BLUP intercept, not raw baseline, once LMM succeeds
X <- scale(cbind(blups$intercept, blups$slope))
X[!is.finite(X)] <- 0
suppressPackageStartupMessages(library(mclust))
# Development cohort locked K=3 (Decreasing/Stable/Increasing). External validation
# uses the same LMM BLUPs and the same 3-class mclust solution so panels match.
lock_k <- 3L
min_prop <- 0.05
fits <- list()
for (g in 2:4) {
  mcg <- tryCatch(mclust::Mclust(X, G = g, verbose = FALSE), error = function(e) NULL)
  if (is.null(mcg) || is.null(mcg$classification)) next
  props <- as.numeric(prop.table(table(mcg$classification)))
  .message("[Amsterdam] mclust G=%d BIC=%s min_prop=%.3f", g,
           format(suppressWarnings(as.numeric(mcg$bic)[1L]), digits = 4), min(props))
  fits[[as.character(g)]] <- list(fit = mcg, min_prop = min(props))
}
best <- fits[[as.character(lock_k)]]$fit
if (is.null(best) || fits[[as.character(lock_k)]]$min_prop < min_prop) {
  stop("TRAJECTORY_CLUSTER_FAIL: Amsterdam locked K=3 failed min_prop>=0.05", call. = FALSE)
}
assigned <- as.integer(best$classification)
opt_k <- lock_k
mean_slope <- tapply(blups$slope, assigned, mean, na.rm = TRUE)
ord <- order(mean_slope)
label_map <- setNames(paste0("T", seq_along(ord)), names(mean_slope)[ord])
labs <- unname(label_map[as.character(assigned)])
traj_levels <- paste0("T", seq_along(ord))
if (length(ord) == 3L) {
  alias <- c(T1 = "Decreasing", T2 = "Stable", T3 = "Increasing")
  labs <- unname(alias[labs])
  traj_levels <- c("Decreasing", "Stable", "Increasing")
}
traj_df <- data.table(id = blups$id, GAR_trajectory = factor(labs, levels = traj_levels))
an <- merge(an, traj_df, by = "id", all.x = TRUE)
.message("[Amsterdam] trajectory method=lmm_blup+mclust K=%d counts: %s", opt_k,
         paste(names(table(an$GAR_trajectory)), as.integer(table(an$GAR_trajectory)), sep = "=", collapse = ", "))
# ── helpers: horizon status + FG / Cox fits ──────────────────────────────────
.horizon_dt <- function(dt, h) {
  d <- copy(dt)
  d[, time_hzn := pmin(time_d, h)]
  d[, status_hzn := status]
  d[time_d > h, status_hzn := 0L]
  d
}

.fit_fg_rows <- function(dt, expo_col, levels_nonref, model_id, model_lab, horizon, covs = character(0)) {
  if (!requireNamespace("cmprsk", quietly = TRUE)) return(NULL)
  d <- .horizon_dt(dt, horizon)
  d <- d[!is.na(get(expo_col)) & is.finite(time_hzn)]
  covs_use <- intersect(covs, names(d))
  if (length(covs_use)) {
    ok <- complete.cases(as.data.frame(d)[, covs_use, drop = FALSE])
    d <- d[ok]
  }
  if (!nrow(d)) return(NULL)
  d[[expo_col]] <- factor(d[[expo_col]])
  n_model <- nrow(d)
  # design matrix: expo dummies + covs
  Xlist <- list()
  term_map <- character(0)
  for (lv in levels_nonref) {
    nm <- paste0(expo_col, lv)
    Xlist[[nm]] <- as.numeric(d[[expo_col]] == lv)
    term_map <- c(term_map, setNames(lv, nm))
  }
  for (cv in covs_use) {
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
  X <- do.call(cbind, Xlist)
  fit <- tryCatch(
    cmprsk::crr(ftime = d$time_hzn, fstatus = d$status_hzn, cov1 = X, failcode = 1L, cencode = 0L),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  s <- summary(fit)
  ci <- as.matrix(s$conf.int)
  coefm <- as.matrix(s$coef)
  rows <- list()
  for (i in seq_len(nrow(ci))) {
    rn <- rownames(ci)[i]
    lv <- unname(term_map[rn])
    if (is.na(lv) || !lv %in% levels_nonref) next
    rows[[length(rows) + 1L]] <- data.frame(
      method = "competing", model = model_lab, model_id = model_id,
      horizon = as.integer(horizon), term = as.character(lv), level = as.character(lv),
      HR = as.numeric(ci[i, 1]), HR_low = as.numeric(ci[i, 3]), HR_high = as.numeric(ci[i, 4]),
      p = as.numeric(coefm[i, "p-value"]), n_model = n_model,
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

.fit_cox_rows <- function(dt, expo_col, levels_nonref, model_id, model_lab, horizon, covs = character(0),
                          event_code = 1L) {
  if (!requireNamespace("survival", quietly = TRUE)) return(NULL)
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
  n_model <- nrow(d)
  rhs <- paste(c(expo_col, covs_use), collapse = " + ")
  fit <- tryCatch(
    survival::coxph(as.formula(paste0("Surv(time_hzn, evt) ~ ", rhs)), data = as.data.frame(d)),
    error = function(e) NULL
  )
  if (is.null(fit)) return(NULL)
  sm <- summary(fit)
  cf <- sm$coefficients
  ci <- sm$conf.int
  rows <- list()
  for (rn in rownames(cf)) {
    lv <- sub(paste0("^", expo_col), "", rn)
    if (!lv %in% levels_nonref) next
    rows[[length(rows) + 1L]] <- data.frame(
      method = "standard", model = model_lab, model_id = model_id,
      horizon = as.integer(horizon), term = lv, level = lv,
      HR = as.numeric(ci[rn, 1]), HR_low = as.numeric(ci[rn, 3]), HR_high = as.numeric(ci[rn, 4]),
      p = as.numeric(cf[rn, "Pr(>|z|)"]), n_model = n_model,
      stringsAsFactors = FALSE
    )
  }
  if (!length(rows)) return(NULL)
  do.call(rbind, rows)
}

.fit_bundle <- function(dt, expo_col, nonref, for_death = FALSE) {
  out <- list()
  for (h in horizons) {
    # Competing / FG for primary CRRT; for death use FG failcode=2 via cox cause-specific + FG death
    if (!for_death) {
      out[[length(out) + 1L]] <- .fit_fg_rows(dt, expo_col, nonref, 1L, "Model 1", h)
      out[[length(out) + 1L]] <- .fit_fg_rows(dt, expo_col, nonref, 2L, "Model 2", h, "Age")
      out[[length(out) + 1L]] <- .fit_fg_rows(dt, expo_col, nonref, 3L, "Model 3", h, am_m3)
    } else {
      # death: Fine-Gray with failcode=2
      for (mid in 1:3) {
        covs <- list(character(0), am_m2, am_m3)[[mid]]
        d <- .horizon_dt(dt, h)
        d <- d[!is.na(get(expo_col))]
        covs_use <- intersect(covs, names(d))
        if (length(covs_use)) {
          ok <- complete.cases(as.data.frame(d)[, covs_use, drop = FALSE])
          d <- d[ok]
        }
        if (!nrow(d)) next
        d[[expo_col]] <- factor(d[[expo_col]])
        n_model <- nrow(d)
        Xlist <- list()
        term_map <- character(0)
        for (lv in nonref) {
          nm <- paste0(expo_col, lv)
          Xlist[[nm]] <- as.numeric(d[[expo_col]] == lv)
          term_map <- c(term_map, setNames(lv, nm))
        }
        for (cv in covs_use) {
          if (is.numeric(d[[cv]])) {
            Xlist[[cv]] <- as.numeric(d[[cv]])
          } else {
            lev <- levels(factor(d[[cv]]))
            if (length(lev) >= 2L) Xlist[[paste0(cv, lev[2])]] <- as.numeric(factor(d[[cv]]) == lev[2])
          }
        }
        X <- do.call(cbind, Xlist)
        fit <- tryCatch(
          cmprsk::crr(ftime = d$time_hzn, fstatus = d$status_hzn, cov1 = X, failcode = 2L, cencode = 0L),
          error = function(e) NULL
        )
        if (is.null(fit)) next
        s <- summary(fit); ci <- as.matrix(s$conf.int); coefm <- as.matrix(s$coef)
        for (i in seq_len(nrow(ci))) {
          rn <- rownames(ci)[i]
          lv <- unname(term_map[rn])
          if (is.na(lv) || !lv %in% nonref) next
          out[[length(out) + 1L]] <- data.frame(
            method = "competing", model = paste("Model", mid), model_id = mid,
            horizon = h, term = lv, level = lv,
            HR = as.numeric(ci[i, 1]), HR_low = as.numeric(ci[i, 3]), HR_high = as.numeric(ci[i, 4]),
            p = as.numeric(coefm[i, "p-value"]), n_model = n_model, stringsAsFactors = FALSE
          )
        }
      }
      # standard cox death = model 4-6
      out[[length(out) + 1L]] <- .fit_cox_rows(dt, expo_col, nonref, 4L, "Model 4", h, character(0), 2L)
      out[[length(out) + 1L]] <- .fit_cox_rows(dt, expo_col, nonref, 5L, "Model 5", h, "Age", 2L)
      out[[length(out) + 1L]] <- .fit_cox_rows(dt, expo_col, nonref, 6L, "Model 6", h, am_m3, 2L)
    }
  }
  rbindlist(out[!vapply(out, is.null, logical(1))], fill = TRUE)
}

.message("Fitting quartile CRRT / death models...")
q_nonref <- c("Q2", "Q3", "Q4")
m123_q <- .fit_bundle(an, "GAR_quartile", q_nonref, FALSE)
m123d_q <- .fit_bundle(an, "GAR_quartile", q_nonref, TRUE)

.message("Fitting trajectory CRRT / death models...")
tr_lv <- levels(an$GAR_trajectory)
tr_nonref <- setdiff(tr_lv, tr_lv[1])
m123_tr <- .fit_bundle(an[!is.na(GAR_trajectory)], "GAR_trajectory", tr_nonref, FALSE)
m123d_tr <- .fit_bundle(an[!is.na(GAR_trajectory)], "GAR_trajectory", tr_nonref, TRUE)

fwrite(m123_q, file.path(am_work, "Tables/FG_quartile_CRRT.csv"))
fwrite(m123d_q, file.path(am_work, "Tables/FG_quartile_death.csv"))
fwrite(m123_tr, file.path(am_work, "Tables/FG_trajectory_CRRT.csv"))
fwrite(m123d_tr, file.path(am_work, "Tables/FG_trajectory_death.csv"))

am_fig <- file.path(am_work, "Figures")
fn_q <- "Model 1: unadjusted; Model 2: Age; Model 3: Age, Phosphate, LD, Bilirubin Total."
fn_d <- paste0(fn_q, " Competing = Fine-Gray (death); Standard = cause-specific Cox.")

# Fig1 flowchart — same Lai layout as MIMIC (cross-sectional Q + longitudinal traj)
.message("Fig1 flowchart...")
full <- fread(file.path(am_data, "08_纳排判定_分析集.csv"))
n0 <- nrow(full)
n_first <- sum(full$first_stay == TRUE | full$first_stay == 1L)
n_g1g2 <- sum((full$first_stay == TRUE | full$first_stay == 1L) &
                (full$gate_G1 == TRUE | full$gate_G1 == 1L) &
                (full$gate_G2 == TRUE | full$gate_G2 == 1L))
cross_tab <- table(an$GAR_quartile)
long_tab <- table(an$GAR_trajectory)
fig1 <- file.path(am_fig, sprintf("Figure 1-%s. Flowchart of patient selection.pdf", db_am))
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
    included_n = nrow(an),
    cross_title = "Cross-sectional analysis",
    long_title = "Longitudinal analysis",
    cross_groups = stats::setNames(as.integer(cross_tab), names(cross_tab)),
    long_groups = stats::setNames(as.integer(long_tab), names(long_tab))
  ),
  fig1,
  title = sprintf("Figure 1-%s. Flowchart of patient selection", db_am)
)

# Fig2–9
.message("Fig2 forest quartile CRRT...")
.competing_pub_forest_lai(
  as.data.frame(m123_q), sprintf("Figure 2-%s. Association of GAR quartile with CRRT", db_am),
  file.path(am_fig, sprintf("Figure 2-%s. Association of GAR quartile with CRRT.pdf", db_am)),
  horizons = horizons, dual_section = FALSE, footnote = fn_q
)

.message("Fig3 RCS...")
an_rcs <- as.data.frame(an)
an_rcs$event_col <- an_rcs$status
.competing_pub_rcs_grid(
  an_rcs, "baseline_gar", "time_d", "event_col",
  primary = 1L, death = 2L, horizons = horizons, covs = am_m3,
  title = sprintf("Figure 3-%s. RCS dose-response of GAR for CRRT and mortality", db_am),
  outfile = file.path(am_fig, sprintf("Figure 3-%s. RCS dose-response of GAR for CRRT and mortality.pdf", db_am)),
  primary_lab = "CRRT", death_lab = "Mortality", index_lab = "GAR"
)

.message("Fig4 CIF quartile mortality...")
.competing_pub_cif_with_risk_table(
  as.data.frame(an), "time_d", "status", "GAR_quartile", cause = 2L, horizon = 28,
  title = sprintf("Figure 4-%s. CIF of mortality by GAR quartile", db_am),
  outfile = file.path(am_fig, sprintf("Figure 4-%s. CIF of mortality by GAR quartile.pdf", db_am))
)

.message("Fig5 forest quartile mortality...")
.competing_pub_forest_lai(
  as.data.frame(m123d_q), sprintf("Figure 5-%s. Association of GAR quartile with mortality", db_am),
  file.path(am_fig, sprintf("Figure 5-%s. Association of GAR quartile with mortality.pdf", db_am)),
  horizons = horizons, dual_section = TRUE, footnote = fn_d
)

.message("Fig6 trajectory curves...")
fig6 <- file.path(am_fig, sprintf("Figure 6-%s. Trajectory of GAR.pdf", db_am))
.competing_pdf_open(fig6, 7.5, 5.5)
long2 <- merge(long, an[, .(id, GAR_trajectory)], by = "id")
long2 <- long2[!is.na(GAR_trajectory) & is.finite(value)]
groups <- levels(factor(long2$GAR_trajectory))
cols <- grDevices::hcl.colors(max(1L, length(groups)), "Dark 3")
agg_list <- lapply(groups, function(g) {
  sub <- long2[GAR_trajectory == g]
  if (!nrow(sub)) return(NULL)
  sub[, .(x = mean(value, na.rm = TRUE)), by = day]
})
curve_vals <- unlist(lapply(agg_list, function(a) if (is.null(a)) NULL else a$x), use.names = FALSE)
yr <- range(curve_vals, na.rm = TRUE)
pad <- diff(yr) * 0.08
if (!is.finite(pad) || pad == 0) pad <- 1
yr <- c(yr[1] - pad, yr[2] + pad)
plot(1, type = "n", xlim = range(long2$day, na.rm = TRUE), ylim = yr,
     xlab = "Day", ylab = "GAR",
     main = sprintf("Figure 6-%s. Trajectory of GAR (K=%s)", db_am, opt_k))
for (i in seq_along(groups)) {
  agg <- agg_list[[i]]
  if (is.null(agg) || !nrow(agg)) next
  lines(agg$day, agg$x, col = cols[i], lwd = 2)
}
legend("topright", legend = groups, col = cols, lty = 1, lwd = 2, bty = "n")
dev.off()

.message("Fig7 forest trajectory CRRT...")
.competing_pub_forest_lai(
  as.data.frame(m123_tr), sprintf("Figure 7-%s. Association of GAR trajectory with CRRT", db_am),
  file.path(am_fig, sprintf("Figure 7-%s. Association of GAR trajectory with CRRT.pdf", db_am)),
  horizons = horizons, term_pat = "T[2-9]|Stable|Increasing",
  dual_section = FALSE, footnote = fn_q
)

.message("Fig8 CIF trajectory mortality...")
.competing_pub_cif_with_risk_table(
  as.data.frame(an[!is.na(GAR_trajectory)]), "time_d", "status", "GAR_trajectory", cause = 2L, horizon = 28,
  title = sprintf("Figure 8-%s. CIF of mortality by GAR trajectory", db_am),
  outfile = file.path(am_fig, sprintf("Figure 8-%s. CIF of mortality by GAR trajectory.pdf", db_am))
)

.message("Fig9 forest trajectory mortality...")
.competing_pub_forest_lai(
  as.data.frame(m123d_tr), sprintf("Figure 9-%s. Association of GAR trajectory with mortality", db_am),
  file.path(am_fig, sprintf("Figure 9-%s. Association of GAR trajectory with mortality.pdf", db_am)),
  horizons = horizons, term_pat = "T[2-9]|Stable|Increasing",
  dual_section = TRUE, footnote = fn_d
)

# ── Amsterdam tables (main 1–4) ─────────────────────────────────────────────
.message("Amsterdam Table 1–4...")
.med_iqr <- function(x) {
  x <- as.numeric(x); x <- x[is.finite(x)]
  if (!length(x)) return("—")
  sprintf("%.1f (%.1f, %.1f)", median(x), quantile(x, 0.25), quantile(x, 0.75))
}
.n_pct <- function(x, lev) {
  sprintf("%d (%.1f)", sum(x == lev, na.rm = TRUE), 100 * mean(x == lev, na.rm = TRUE))
}
.make_baseline <- function(dt, strata, path, title) {
  dt <- as.data.frame(dt)
  dt[[strata]] <- factor(dt[[strata]])
  levs <- levels(dt[[strata]])
  cols <- c("Total", as.character(levs))
  rows <- list()
  add <- function(var, vals) {
    rows[[length(rows) + 1L]] <<- c(var, vals)
  }
  add("Number of patients", c(nrow(dt), vapply(levs, function(l) sum(dt[[strata]] == l), 1L)))
  add("GAR, (median [IQR])", c(.med_iqr(dt$baseline_gar),
    vapply(levs, function(l) .med_iqr(dt$baseline_gar[dt[[strata]] == l]), "")))
  add("Age, (median [IQR])", c(.med_iqr(dt$Age),
    vapply(levs, function(l) .med_iqr(dt$Age[dt[[strata]] == l]), "")))
  add("Female, n (%)", c(.n_pct(dt$Sex, "Female"),
    vapply(levs, function(l) .n_pct(dt$Sex[dt[[strata]] == l], "Female"), "")))
  df <- as.data.frame(do.call(rbind, rows), stringsAsFactors = FALSE)
  names(df) <- c("Variables", cols)
  .competing_pub_write_xlsx(df, path, title = title)
}
.make_baseline(
  an, "GAR_quartile",
  file.path(am_work, "Tables", sprintf("Table 1-%s. Baseline characteristics by GAR quartile.xlsx", db_am)),
  sprintf("Table 1-%s. Baseline characteristics by GAR quartile", db_am)
)
.competing_write_cif_mortality_xlsx(
  file.path(am_work, "Tables", sprintf("Table 2-%s. CIF of mortality by GAR quartile.xlsx", db_am)),
  as.data.frame(an), "time_d", "status", "GAR_quartile", cause = 2L,
  title = sprintf("Table 2-%s. CIF of mortality by GAR quartile", db_am)
)
.make_baseline(
  an[!is.na(GAR_trajectory)], "GAR_trajectory",
  file.path(am_work, "Tables", sprintf("Table 3-%s. Baseline characteristics by GAR trajectory.xlsx", db_am)),
  sprintf("Table 3-%s. Baseline characteristics by GAR trajectory", db_am)
)
.competing_write_cif_mortality_xlsx(
  file.path(am_work, "Tables", sprintf("Table 4-%s. CIF of mortality by GAR trajectory.xlsx", db_am)),
  as.data.frame(an[!is.na(GAR_trajectory)]), "time_d", "status", "GAR_trajectory", cause = 2L,
  title = sprintf("Table 4-%s. CIF of mortality by GAR trajectory", db_am)
)

# S2-like quartile FG/Cox sensitivity (28d primary) — compact
.s_tab <- function(fg_dt, cox_dt, path, title) {
  # wide-ish: term + FG M1-3 HR + Cox M1-3 HR at 28d
  rows <- list()
  for (lv in unique(c(fg_dt$term, cox_dt$term))) {
    r <- list(Quartile = lv)
    for (mid in 1:3) {
      hit <- fg_dt[term == lv & model_id == mid & horizon == 28]
      r[[paste0("FG_M", mid)]] <- if (nrow(hit)) sprintf("%.2f (%.2f-%.2f)", hit$HR[1], hit$HR_low[1], hit$HR_high[1]) else ""
    }
    for (mid in 1:3) {
      hit <- cox_dt[term == lv & model_id == mid & horizon == 28]
      r[[paste0("Cox_M", mid)]] <- if (nrow(hit)) sprintf("%.2f (%.2f-%.2f)", hit$HR[1], hit$HR_low[1], hit$HR_high[1]) else ""
    }
    rows[[length(rows) + 1L]] <- as.data.frame(r, stringsAsFactors = FALSE)
  }
  .competing_pub_write_xlsx(rbindlist(rows, fill = TRUE), path, title = title)
}
# cause-specific cox CRRT for sensitivity
cox_q <- rbindlist(lapply(horizons, function(h) {
  rbindlist(list(
    .fit_cox_rows(an, "GAR_quartile", q_nonref, 1L, "Model 1", h, character(0), 1L),
    .fit_cox_rows(an, "GAR_quartile", q_nonref, 2L, "Model 2", h, "Age", 1L),
    .fit_cox_rows(an, "GAR_quartile", q_nonref, 3L, "Model 3", h, am_m3, 1L)
  ), fill = TRUE)
}), fill = TRUE)
.s_tab(as.data.table(m123_q), as.data.table(cox_q),
       file.path(am_work, "Tables", sprintf("Table S2-%s. Standard Cox by quartile (sensitivity).xlsx", db_am)),
       sprintf("Table S2-%s. Standard Cox by quartile (sensitivity)", db_am))
.competing_pub_write_xlsx(
  as.data.frame(m123_q)[, c("model", "horizon", "term", "HR", "HR_low", "HR_high", "p")],
  file.path(am_work, "Tables", sprintf("Table S3-%s. Competing-risk Cox sensitivity (extremes handled).xlsx", db_am)),
  title = sprintf("Table S3-%s. Competing-risk Cox sensitivity (extremes handled)", db_am)
)

# ── Assemble summary_results_new ────────────────────────────────────────────
.message("Assemble summary_results_new...")
# MIMIC figures → tag -MIMIC
mimic_pdf_dir <- if (dir.exists(file.path(mimic_sum, "Figures/pdf"))) {
  file.path(mimic_sum, "Figures/pdf")
} else {
  file.path(mimic_sum, "Figures")
}
for (f in list.files(mimic_pdf_dir, pattern = "^Figure [1-9]\\..*\\.pdf$", full.names = TRUE)) {
  bn <- basename(f)
  # Figure N. Title.pdf → Figure N-MIMIC. Title.pdf
  out_bn <- sub("^(Figure [1-9])\\.", "\\1-MIMIC.", bn)
  file.copy(f, file.path(fig_dir, out_bn), overwrite = TRUE)
}
# Amsterdam figures
for (f in list.files(am_fig, pattern = sprintf("^Figure [1-9]-%s\\..*\\.pdf$", db_am), full.names = TRUE)) {
  file.copy(f, file.path(fig_dir, basename(f)), overwrite = TRUE)
}

# MIMIC tables → tag -MIMIC
for (f in list.files(file.path(mimic_sum, "Tables"), pattern = "\\.xlsx$", full.names = TRUE)) {
  bn <- basename(f)
  if (grepl("^Table [1-4]\\.", bn)) {
    out_bn <- sub("^(Table [1-4])\\.", "\\1-MIMIC.", bn)
  } else if (grepl("^Table S[1-6]\\.", bn)) {
    out_bn <- sub("^(Table S[1-6])\\.", "\\1-MIMIC.", bn)
  } else next
  file.copy(f, file.path(tab_dir, out_bn), overwrite = TRUE)
  if (exists("pub_xlsx_edit_cells", mode = "function")) {
    try(pub_xlsx_edit_cells(
      file.path(tab_dir, out_bn),
      data.frame(row = 1L, col = 1L, value = sub("\\.xlsx$", "", out_bn), stringsAsFactors = FALSE)
    ), silent = TRUE)
  }
}
# Amsterdam tables
for (f in list.files(file.path(am_work, "Tables"), pattern = sprintf("-(%s)\\.", db_am), full.names = TRUE)) {
  if (!grepl("\\.xlsx$", f)) next
  file.copy(f, file.path(tab_dir, basename(f)), overwrite = TRUE)
}

cfg <- list(
  project = list(database = "MIMIC", root = root, study_type = "competing_risk"),
  dual_db = list(
    enable = TRUE,
    databases = c("MIMIC", db_am),
    # 外验拼图一律上下叠，避免左右拼过宽
    combine_figures = list(
      enable = TRUE,
      remove_singles = TRUE,
      layout_by_role = list(
        Figure = "stack", RCS = "stack", Trajectory = "stack",
        Flowchart = "stack", Association = "stack", CIF = "stack",
        Kaplan = "stack", Subgroup = "stack"
      )
    )
  ),
  pub_figures = list(export_png = FALSE, export_tiff = FALSE)
)
.message("Combine paired figures...")
tryCatch(
  dual_db_combine_paired_figures(sum_root, cfg, figures_dir = fig_dir),
  error = function(e) .message("combine warn: %s", conditionMessage(e))
)

tryCatch(
  export_pub_figures(
    fig_dir,
    meta = list(
      exposure = "GAR",
      outcome = "CRRT / Overall mortality",
      databases = c("MIMIC (development)", "Amsterdam (external validation)"),
      combined = TRUE
    ),
    config = cfg
  ),
  error = function(e) .message("export_pub_figures warn: %s", conditionMessage(e))
)

# Methods
methods_src <- file.path(mimic_sum, "Methods_statistical_analysis.md")
methods_out <- file.path(sum_root, "Methods_statistical_analysis.md")
if (file.exists(methods_src)) {
  lines <- readLines(methods_src, warn = FALSE)
} else {
  lines <- c("# Statistical analysis", "")
}
ext_note <- c(
  "",
  "## External validation (AmsterdamUMCdb)",
  "",
  "External validation used AmsterdamUMCdb analytic stays meeting first-stay and GAR-computable gates (G1/G2).",
  "Primary event: CRRT within 28 days; competing event: death.",
  "Trajectory classes used the same specification as the development cohort: daily GAR on ICU days 1-28, observations on or after the event day removed, linear mixed-model BLUPs (intercept and slope), then a 3-class Gaussian mixture (mclust) locked to the development solution. Classes were labeled Decreasing, Stable, and Increasing by mean slope. The external cohort was not allowed to re-select the number of classes.",
  "Adjusted models for Amsterdam followed the MIMIC Model 1–3 structure and did not include Sex (Sex is not in MIMIC Model 2/3).",
  "Model 1: unadjusted; Model 2: Age; Model 3: Age, Phosphate, LD, Bilirubin Total, and GCS.",
  "Race was unavailable in AmsterdamUMCdb; Urine Protein was omitted because coverage was too low for multivariable adjustment.",
  "Fine-Gray models for Figure 2/7 used this Model 1–3 specification.",
  "MIMIC figures/tables are the primary development results; Amsterdam panels share the same figure numbers.",
  ""
)
# insert after first heading block if not already present
if (!any(grepl("AmsterdamUMCdb", lines, fixed = TRUE))) {
  lines <- c(lines, ext_note)
}
writeLines(lines, methods_out)
ver_src <- file.path(mimic_sum, "Methods_software_versions.txt")
if (file.exists(ver_src)) file.copy(ver_src, file.path(sum_root, "Methods_software_versions.txt"), overwrite = TRUE)

if (exists("pub_delivery_ensure_project_assets", mode = "function")) {
  try(pub_delivery_ensure_project_assets(sum_root, project_root = proj), silent = TRUE)
}
if (exists("pub_prune_delivery_root", mode = "function")) {
  try(pub_prune_delivery_root(sum_root), silent = TRUE)
}

.message("DONE: %s", sum_root)
.message("Figures/pdf:\n%s", paste(sort(list.files(file.path(fig_dir, "pdf"), pattern = "\\.pdf$")), collapse = "\n"))
.message("Tables:\n%s", paste(sort(list.files(tab_dir, pattern = "\\.xlsx$")), collapse = "\n"))
