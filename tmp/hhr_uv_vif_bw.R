Sys.setenv(MEDICAL_BLOCKS_ROOT = "/mnt/e/01block/01Block-new-Final")
suppressPackageStartupMessages({ library(rms) })
source("/mnt/e/01block/01Block-new-Final/R/utils.R")
source("/mnt/e/01block/01Block-new-Final/Blocks/11_logistic/20block_logistic_nomogram.R")

obj_m <- readRDS("/mnt/g/02block_result/36_sepsis/prediction_41194138/checkpoints/by_index/HHR/MIMIC/step30_logistic_nomogram.rds")
obj_e <- readRDS("/mnt/g/02block_result/36_sepsis/prediction_41194138/checkpoints/by_index/HHR/eICU/step30_logistic_nomogram.rds")
ctx <- obj_m$ctx
cfg <- ctx$config
dm <- ctx$data$imputed
de <- obj_e$ctx$data$imputed
ng <- ctx$results$logistic_nomogram
pool45 <- ng$features_full_pool
force_keep <- c("HHR", "SOFA")
vif_thr <- 4

uv_sig_vars <- function(data, event, vars, cfg, alpha = 0.05) {
  y01 <- .logistic_nomogram_y01(data[[event]], cfg)
  keep <- character(0)
  for (v in vars) {
    if (!v %in% names(data)) next
    d <- data.frame(y = y01, x = data[[v]])
    d <- d[is.finite(d$y) & !is.na(d$x), , drop = FALSE]
    if (nrow(d) < 50) next
    if (is.factor(d$x) || is.character(d$x)) {
      if (length(unique(as.character(d$x))) < 2) next
    } else {
      sdx <- sd(as.numeric(d$x), na.rm = TRUE)
      if (!is.finite(sdx) || sdx == 0) next
    }
    g <- tryCatch(glm(y ~ x, data = d, family = binomial()), error = function(e) NULL)
    if (is.null(g)) next
    s <- summary(g)$coefficients
    pv <- suppressWarnings(max(as.numeric(s[-1, 4]), na.rm = TRUE))
    if (is.finite(pv) && pv < alpha) keep <- c(keep, v)
  }
  unique(keep)
}

vif_screen <- function(data, vars, thr = 4, protect = character(0)) {
  vars <- unique(vars[vars %in% names(data)])
  protect <- intersect(protect, vars)
  d <- data[, vars, drop = FALSE]
  for (v in vars) {
    if (is.factor(d[[v]]) || is.character(d[[v]])) {
      d[[v]] <- as.numeric(factor(d[[v]]))
    } else {
      d[[v]] <- as.numeric(d[[v]])
    }
  }
  d <- d[stats::complete.cases(d), , drop = FALSE]
  if (nrow(d) < 50) return(list(keep = vars, dropped = character(0)))
  dropped <- character(0)
  cur <- vars
  repeat {
    if (length(cur) <= 2) break
    d$._y <- rnorm(nrow(d))
    fit <- tryCatch(
      lm(as.formula(paste("._y ~", paste(cur, collapse = "+"))), data = d),
      error = function(e) NULL
    )
    if (is.null(fit)) break
    vf <- tryCatch(car::vif(fit), error = function(e) NULL)
    if (is.null(vf)) {
      ## fallback R2-based
      vifs <- setNames(rep(NA_real_, length(cur)), cur)
      for (v in cur) {
        others <- setdiff(cur, v)
        r2 <- tryCatch({
          summary(lm(as.formula(paste(v, "~", paste(others, collapse = "+"))), data = d))$r.squared
        }, error = function(e) NA_real_)
        vifs[[v]] <- if (is.finite(r2) && r2 < 1) 1 / (1 - r2) else Inf
      }
    } else if (is.matrix(vf)) {
      vifs <- setNames(as.numeric(vf[, "GVIF"]^(1 / (2 * vf[, "Df"]))), rownames(vf))
    } else {
      vifs <- setNames(as.numeric(vf), names(vf))
    }
    cand <- setdiff(names(vifs), protect)
    if (!length(cand)) break
    worst <- cand[which.max(vifs[cand])]
    if (!is.finite(vifs[[worst]]) || vifs[[worst]] < thr) break
    cur <- setdiff(cur, worst)
    dropped <- c(dropped, sprintf("%s(VIF=%.2f)", worst, vifs[[worst]]))
  }
  list(keep = cur, dropped = dropped)
}

run_bw <- function(data, event, pool, force_keep) {
  pool <- unique(c(force_keep, pool))
  pool <- pool[pool %in% names(data)]
  y <- .logistic_nomogram_y01(data[[event]], cfg)
  d <- data.frame(data[, pool, drop = FALSE], check.names = FALSE)
  d[[event]] <- y
  d <- d[is.finite(d[[event]]), , drop = FALSE]
  dd <<- datadist(d[, c(event, pool), drop = FALSE])
  assign("dd", dd, envir = .GlobalEnv)
  options(datadist = "dd")
  fit <- tryCatch(
    lrm(as.formula(paste(event, "~", paste(pool, collapse = "+"))), data = d, x = TRUE, y = TRUE),
    error = function(e) e
  )
  if (inherits(fit, "error")) return(list(error = conditionMessage(fit)))
  list(kept = .logistic_nomogram_backward(fit, d, event, pool, force_keep, 0.05, max_features = NULL))
}

hz <- list(hosp = "fustatus", d30 = "event_d30", d365 = "event_d365")
cat("VIF threshold=", vif_thr, "\n")
cat("流程: pool45 → UV P<0.05 → VIF<", vif_thr, " → backward α=0.05 不封顶\n\n", sep = "")

for (nm in names(hz)) {
  ev <- hz[[nm]]
  uv <- unique(c(force_keep, uv_sig_vars(dm, ev, setdiff(pool45, force_keep), cfg)))
  vs <- vif_screen(dm, uv, thr = vif_thr, protect = force_keep)
  pool_vif <- vs$keep
  bw <- run_bw(dm, ev, pool_vif, force_keep)
  kept <- bw$kept %||% character(0)
  miss <- setdiff(kept, names(de))
  cat(sprintf("==== %s ====\n", nm))
  cat(sprintf(
    "  pool45=%d → UV<0.05=%d → VIF保留=%d (踢%d: %s)\n",
    length(pool45), length(uv), length(pool_vif), length(vs$dropped),
    if (length(vs$dropped)) paste(vs$dropped, collapse = "; ") else "-"
  ))
  cat(sprintf(
    "  backward不封顶 → %d | eICU缺=%d%s\n",
    length(kept), length(miss),
    if (length(miss)) paste0(" (", paste(miss, collapse = ","), ")") else ""
  ))
  cat("  ", paste(kept, collapse = ", "), "\n\n")
}

cat("---- 仅 UV→VIF（不做 backward）----\n")
for (nm in names(hz)) {
  ev <- hz[[nm]]
  uv <- unique(c(force_keep, uv_sig_vars(dm, ev, setdiff(pool45, force_keep), cfg)))
  vs <- vif_screen(dm, uv, thr = vif_thr, protect = force_keep)
  miss <- setdiff(vs$keep, names(de))
  cat(sprintf(
    "%s: UV=%d → VIF=%d | eICU缺=%d%s\n",
    nm, length(uv), length(vs$keep), length(miss),
    if (length(miss)) paste0(" (", paste(miss, collapse = ","), ")") else ""
  ))
}
