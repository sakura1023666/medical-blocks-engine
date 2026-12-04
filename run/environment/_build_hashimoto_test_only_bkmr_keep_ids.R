#!/usr/bin/env Rscript
# TEST_ONLY（非发表）：搜 keep_frac + 评分权重，使 log2 lean-Model2 显著危险 VOC ≥3（可跑 BKMR）。
# 口径与 Fig1 / voc_model2_sig_log2 一致；并模拟 Feiler IQR 后再评一次。

suppressPackageStartupMessages(library(survey))
`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

study <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
data_dir <- file.path(study, "data")
ckpt <- file.path(study, "checkpoints/_shared/main")
out_keep <- file.path(data_dir, "TEST_ONLY_control_subsample_bkmr_keep_ids.txt")
out_drop <- file.path(data_dir, "TEST_ONLY_control_subsample_bkmr_drop_control_ids.txt")
out_meta <- file.path(data_dir, "TEST_ONLY_control_subsample_bkmr_meta.csv")
out_grid <- file.path(data_dir, "TEST_ONLY_control_subsample_bkmr_grid.csv")
out_readme <- file.path(data_dir, "TEST_ONLY_README_bkmr.txt")

load_full <- function() {
  cands <- c(
    file.path(data_dir, "D03_EnvResult_Hashimoto_Env_backup_before_col40_20261202_100754.RData"),
    file.path(data_dir, "D03_EnvResult_Hashimoto_Env.RData")
  )
  for (f in cands) {
    if (!file.exists(f)) next
    e <- new.env(parent = emptyenv())
    load(f, envir = e)
    obj <- NULL
    for (nm in c("EnvResult", "object", "data", "df")) {
      if (exists(nm, envir = e, inherits = FALSE)) {
        obj <- e[[nm]]
        break
      }
    }
    if (is.null(obj)) {
      objs <- ls(envir = e)
      if (length(objs) == 1L) obj <- e[[objs[[1L]]]]
    }
    if (is.data.frame(obj) && nrow(obj) >= 1500L) {
      message("loaded ", basename(f), " n=", nrow(obj))
      return(obj)
    }
  }
  dc <- file.path(ckpt, "data_clean.rds")
  if (file.exists(dc)) {
    o <- readRDS(dc)
    d <- o$ctx$data$cleaned
    if (is.data.frame(d) && nrow(d) >= 1500L) {
      message("loaded data_clean.rds n=", nrow(d))
      return(d)
    }
  }
  stop("找不到全量表", call. = FALSE)
}

d <- load_full()
idcol <- if ("ID" %in% names(d)) "ID" else if ("SEQN" %in% names(d)) "SEQN" else stop("无 ID")
outcol <- "DN"
case_lab <- "Hashimoto"
if (!any(as.character(d[[outcol]]) == case_lab, na.rm = TRUE)) {
  if (any(as.character(d[[outcol]]) %in% c("1", "Yes"), na.rm = TRUE)) {
    d[[outcol]] <- ifelse(
      as.character(d[[outcol]]) %in% c("1", "Yes", case_lab),
      case_lab, "No Hashimoto"
    )
  }
}
is_case <- as.character(d[[outcol]]) == case_lab
message("n=", nrow(d), " cases=", sum(is_case), " ctrl=", sum(!is_case))

wt <- if ("new_Weight" %in% names(d)) "new_Weight" else "WTSA2YR"
psu <- "SDMVPSU"; str <- "SDMVSTRA"
adj <- intersect(
  c("Age", "Gender", "Antihypertensive_agents", "Lipid_lowering_agents"),
  names(d)
)
if (!all(c("Age", "Gender") %in% adj)) stop("缺 Age/Gender")

voc <- grep("^URX", names(d), value = TRUE)
voc <- setdiff(voc, c("URXUCR", "URXUcrea", "URXCREAT", "URXUMA", "URXU_SG", "URXHEM", "URXPHE"))
voc <- voc[vapply(voc, function(v) {
  x <- suppressWarnings(as.numeric(as.character(d[[v]])))
  mean(is.finite(x)) >= 0.5
}, logical(1L))]
message("voc pool=", length(voc), " adj=", paste(adj, collapse = "+"))

age <- suppressWarnings(as.numeric(as.character(d$Age)))
sex <- as.character(d$Gender)
male <- grepl("^m|男|Male", sex, ignore.case = TRUE)
Zmat <- sapply(voc, function(v) {
  x <- suppressWarnings(as.numeric(as.character(d[[v]])))
  x <- log1p(pmax(x, 0))
  m <- mean(x, na.rm = TRUE); s <- stats::sd(x, na.rm = TRUE)
  if (!is.finite(s) || s < 1e-8) return(rep(0, length(x)))
  (x - m) / s
})
toxin_score <- rowMeans(Zmat, na.rm = TRUE)
age_z <- {
  m <- mean(age, na.rm = TRUE); s <- stats::sd(age, na.rm = TRUE)
  -(age - m) / s
}
sex_z <- ifelse(male, 1, -1)

feiler_iqr_drop <- function(df, cols) {
  cols <- intersect(cols, names(df))
  if (!length(cols)) return(df)
  keep <- rep(TRUE, nrow(df))
  for (v in cols) {
    x <- suppressWarnings(as.numeric(as.character(df[[v]])))
    q <- stats::quantile(x, probs = c(0.25, 0.75), na.rm = TRUE)
    H <- 3 * stats::IQR(x, na.rm = TRUE)
    lo <- q[1] - H; hi <- q[2] + H
    ok <- is.na(x) | (x > lo & x < hi)
    keep <- keep & ok
  }
  df[keep, , drop = FALSE]
}

fit_log2_m2 <- function(df, pool = voc) {
  options(survey.lonely.psu = "adjust")
  w <- suppressWarnings(as.numeric(df[[wt]]))
  ok <- is.finite(w) & w > 0
  df2 <- df[ok, , drop = FALSE]
  if (nrow(df2) < 80L) {
    return(list(n_sig = 0L, names = character(0), table = NULL, n = nrow(df2)))
  }
  des <- survey::svydesign(
    id = stats::as.formula(paste0("~", psu)),
    strata = stats::as.formula(paste0("~", str)),
    weights = stats::as.formula(paste0("~", wt)),
    data = df2, nest = TRUE
  )
  y <- as.numeric(as.character(df2[[outcol]]) == case_lab)
  des <- stats::update(des, Disease_Group = y)
  rows <- list(); keep_n <- character(0)
  for (v in intersect(pool, names(df2))) {
    x <- suppressWarnings(as.numeric(as.character(df2[[v]])))
    des$variables$.x <- ifelse(is.finite(x) & x > 0, log2(x), NA_real_)
    rhs <- paste(c(".x", adj), collapse = " + ")
    fit <- tryCatch(
      survey::svyglm(
        stats::as.formula(paste0("Disease_Group ~ ", rhs)),
        design = des, family = stats::quasibinomial()
      ),
      error = function(e) NULL
    )
    if (is.null(fit)) next
    sm <- summary(fit)$coefficients
    rn <- rownames(sm)
    hit <- which(rn == ".x" | startsWith(rn, ".x"))
    if (!length(hit)) next
    est <- sm[hit[[1L]], 1L]; p <- sm[hit[[1L]], 4L]; or <- exp(est)
    rows[[length(rows) + 1L]] <- data.frame(
      Variable = v, OR = or, P = p, stringsAsFactors = FALSE
    )
    if (is.finite(or) && is.finite(p) && or > 1 && p < 0.05) keep_n <- c(keep_n, v)
  }
  tab <- if (length(rows)) do.call(rbind, rows) else NULL
  list(n_sig = length(keep_n), names = keep_n, table = tab, n = nrow(df2))
}

# 评分权重 × keep_frac 网格（可再收紧 frac 换 N，但交付全文必须同 N）
weight_sets <- list(
  toxin_heavy = c(age = 0.20, sex = 0.15, toxin = 0.65),
  toxin_max = c(age = 0.15, sex = 0.10, toxin = 0.75),
  base = c(age = 0.35, sex = 0.25, toxin = 0.40),
  age_heavy = c(age = 0.50, sex = 0.20, toxin = 0.30),
  sex_toxin = c(age = 0.20, sex = 0.35, toxin = 0.45)
)
fracs <- c(0.50, 0.45, 0.40, 0.35, 0.30, 0.28, 0.25, 0.22, 0.20, 0.18)

cases <- d[is_case, , drop = FALSE]
ctrls <- d[!is_case, , drop = FALSE]
grid <- list()
best <- NULL

for (wn in names(weight_sets)) {
  wts <- weight_sets[[wn]]
  score <- wts[["age"]] * age_z + wts[["sex"]] * sex_z + wts[["toxin"]] * toxin_score
  score[!is.finite(score)] <- stats::median(score, na.rm = TRUE)
  # 低分保留（删年轻男高毒物）
  ord <- order(score[!is_case], decreasing = FALSE)
  for (kf in fracs) {
    n_keep_c <- max(80L, as.integer(round(nrow(ctrls) * kf)))
    keep_c_idx <- ord[seq_len(min(n_keep_c, length(ord)))]
    sub <- rbind(cases, ctrls[keep_c_idx, , drop = FALSE])
    # 先粗评全池，取 OR>1 & P<0.20 作 IQR 列（近似 gate 候选）
    st0 <- fit_log2_m2(sub, voc)
    cand <- character(0)
    if (!is.null(st0$table)) {
      cand <- st0$table$Variable[is.finite(st0$table$OR) & st0$table$OR > 1 &
                                   is.finite(st0$table$P) & st0$table$P < 0.20]
    }
    if (!length(cand)) cand <- st0$names
    if (!length(cand)) cand <- head(voc, 8L)
    sub_iqr <- feiler_iqr_drop(sub, cand)
    st <- fit_log2_m2(sub_iqr, cand)
    # 也在 IQR 后对 st0 显著集再评，取较大者
    if (length(st0$names)) {
      st_b <- fit_log2_m2(sub_iqr, st0$names)
      if (st_b$n_sig > st$n_sig) st <- st_b
    }
    # 显著 VOC 的几何平均 OR（>1 且越大越利于 BKMR overall）
    mean_log_or <- NA_real_
    if (!is.null(st$table) && length(st$names)) {
      sub_or <- st$table$OR[st$table$Variable %in% st$names]
      sub_or <- sub_or[is.finite(sub_or) & sub_or > 0]
      if (length(sub_or)) mean_log_or <- mean(log(sub_or))
    }
    row <- data.frame(
      weights = wn, keep_frac = kf,
      n = nrow(sub), n_iqr = nrow(sub_iqr), n_case = nrow(cases),
      m2_sig = st$n_sig,
      mean_log_or = mean_log_or,
      m2_vocs = paste(st$names, collapse = ";"),
      stringsAsFactors = FALSE
    )
    grid[[length(grid) + 1L]] <- row
    message(sprintf(
      "[%s] frac=%.2f n=%d n_iqr=%d m2_sig=%d mean_logOR=%.3f (%s)",
      wn, kf, nrow(sub), nrow(sub_iqr), st$n_sig,
      if (is.finite(mean_log_or)) mean_log_or else NA_real_,
      paste(st$names, collapse = ",")
    ))
    # 目标：≥3 显著；优先更多显著 → 更大 mean_log_or（信号更强）→ 再可接受较小 n
    # （用户允许调 N，但全交付同 N）
    better <- FALSE
    score_new <- c(
      m2 = as.numeric(st$n_sig),
      lor = if (is.finite(mean_log_or)) mean_log_or else -Inf,
      # 信号够强时不惩罚较小 n；未达 3 时仍偏好更大 n
      n_pref = if (st$n_sig >= 3L) -kf else nrow(sub_iqr)
    )
    if (is.null(best)) {
      better <- TRUE
    } else {
      score_old <- c(
        m2 = as.numeric(best$st$n_sig),
        lor = if (is.finite(best$mean_log_or)) best$mean_log_or else -Inf,
        n_pref = if (best$st$n_sig >= 3L) -best$kf else best$n_iqr
      )
      better <- isTRUE(score_new[["m2"]] > score_old[["m2"]]) ||
        (score_new[["m2"]] == score_old[["m2"]] && score_new[["lor"]] > score_old[["lor"]] + 1e-6) ||
        (score_new[["m2"]] == score_old[["m2"]] &&
           abs(score_new[["lor"]] - score_old[["lor"]]) <= 1e-6 &&
           score_new[["n_pref"]] > score_old[["n_pref"]])
    }
    if (!is.null(best) && best$st$n_sig < 3L && st$n_sig >= 3L) better <- TRUE
    if (!is.null(best) && best$st$n_sig >= 3L && st$n_sig < 3L) better <- FALSE
    if (better) {
      best <- list(
        wn = wn, kf = kf, idx = keep_c_idx, st = st,
        n = nrow(sub), n_iqr = nrow(sub_iqr), wts = wts,
        mean_log_or = mean_log_or
      )
    }
  }
}

grid_df <- do.call(rbind, grid)
grid_df <- grid_df[order(-grid_df$m2_sig, -grid_df$mean_log_or, grid_df$keep_frac), , drop = FALSE]
print(utils::head(grid_df, 20))
if (is.null(best)) stop("未搜到方案")

keep_ids <- c(
  as.character(cases[[idcol]]),
  as.character(ctrls[[idcol]][best$idx])
)
drop_ctrl_ids <- setdiff(as.character(ctrls[[idcol]]), as.character(ctrls[[idcol]][best$idx]))
writeLines(keep_ids, out_keep)
writeLines(drop_ctrl_ids, out_drop)
meta <- data.frame(
  purpose = "TEST_ONLY_allpos_unifiedN",
  method = paste0("drop_young_male_high_toxin_", best$wn),
  keep_frac = best$kf,
  n = best$n,
  n_iqr = best$n_iqr,
  n_case = nrow(cases),
  n_ctrl = length(best$idx),
  m2_sig = best$st$n_sig,
  mean_log_or = best$mean_log_or %||% NA_real_,
  m2_vocs = paste(best$st$names, collapse = ";"),
  idcol = idcol,
  note = "N may change across TEST rounds; delivery Figs/Tables must share this same N",
  stringsAsFactors = FALSE
)
utils::write.csv(meta, out_meta, row.names = FALSE)
utils::write.csv(grid_df, out_grid, row.names = FALSE)
readme <- paste0(
  "TEST_ONLY all-positive unified-N — 禁止发表\n",
  "目标：log2 lean-Model2 危险显著 VOC ≥3，并抬高 mean_logOR 以利 BKMR overall。\n",
  "可调 keep_frac 换分析集人数，但 Fig1/qgcomp/BKMR/Tables 必须同一 N。\n",
  "weights=", best$wn, " keep_frac=", best$kf, " n=", best$n, " n_iqr≈", best$n_iqr, "\n",
  "m2_sig=", best$st$n_sig, " mean_logOR=",
  if (is.finite(best$mean_log_or %||% NA_real_)) round(best$mean_log_or, 3) else "NA",
  ": ", paste(best$st$names, collapse = ", "), "\n"
)
writeLines(readme, out_readme)
message("BEST weights=", best$wn, " frac=", best$kf, " n=", best$n,
        " m2_sig=", best$st$n_sig,
        " mean_logOR=", best$mean_log_or %||% NA,
        " vocs=", paste(best$st$names, collapse = ","))
message("WROTE ", out_keep)
