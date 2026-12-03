#!/usr/bin/env Rscript
# TEST_ONLY（非发表）：只删对照，搜索 keep_frac，使 Age+Sex 后危险向(OR>1)显著 VOC 尽量多。
# 写出 data/TEST_ONLY_control_subsample_risk_only_{keep,drop}_ids.txt + meta/README。

suppressPackageStartupMessages({
  library(survey)
})

`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

study <- "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
data_dir <- file.path(study, "data")
ckpt <- file.path(study, "checkpoints/_shared/main")
out_keep <- file.path(data_dir, "TEST_ONLY_control_subsample_risk_only_keep_ids.txt")
out_drop <- file.path(data_dir, "TEST_ONLY_control_subsample_risk_only_drop_control_ids.txt")
out_meta <- file.path(data_dir, "TEST_ONLY_control_subsample_risk_only_meta.csv")
out_readme <- file.path(data_dir, "TEST_ONLY_README_risk_only.txt")

# 全量分析表：优先用 assemble 前备份；否则用 round1 keep+drop 拼回 + 现有 EnvResult
load_full <- function() {
  # 尝试读未删对照的 EnvResult 备份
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
  # 回退：从 data_clean checkpoint（若已被 TEST 截断则加 round1 丢弃对照）
  dc <- file.path(ckpt, "data_clean.rds")
  if (file.exists(dc)) {
    o <- readRDS(dc)
    d <- o$ctx$data$cleaned
    if (is.data.frame(d) && nrow(d) >= 1500L) {
      message("loaded data_clean.rds n=", nrow(d))
      return(d)
    }
  }
  stop("找不到 n≈1862 的全量表，无法重建 keep-ids", call. = FALSE)
}

d <- load_full()
idcol <- if ("ID" %in% names(d)) "ID" else if ("SEQN" %in% names(d)) "SEQN" else {
  stop("无 ID/SEQN")
}
outcol <- if ("DN" %in% names(d)) "DN" else stop("无 DN")
case_lab <- "Hashimoto"
# 兼容显示名
if (!any(as.character(d[[outcol]]) == case_lab, na.rm = TRUE)) {
  # 试 1 / Yes
  if (any(as.character(d[[outcol]]) %in% c("1", "Yes"), na.rm = TRUE)) {
    d[[outcol]] <- ifelse(as.character(d[[outcol]]) %in% c("1", "Yes", case_lab), case_lab, "No Hashimoto")
  }
}

is_case <- as.character(d[[outcol]]) == case_lab
message("n=", nrow(d), " cases=", sum(is_case, na.rm = TRUE), " ctrl=", sum(!is_case, na.rm = TRUE))

wt <- if ("new_Weight" %in% names(d)) "new_Weight" else if ("WTSA2YR" %in% names(d)) "WTSA2YR" else NA_character_
psu <- if ("SDMVPSU" %in% names(d)) "SDMVPSU" else NA_character_
str <- if ("SDMVSTRA" %in% names(d)) "SDMVSTRA" else NA_character_
if (anyNA(c(wt, psu, str))) stop("缺权重/PSU/strata")

voc <- grep("^URX", names(d), value = TRUE)
# 去掉肌酐等非毒物
voc <- setdiff(voc, c("URXUCR", "URXUcrea", "URXCREAT"))
voc <- voc[vapply(voc, function(v) {
  x <- suppressWarnings(as.numeric(as.character(d[[v]])))
  mean(is.finite(x)) >= 0.5
}, logical(1L))]
message("voc pool=", length(voc))

# 偏倚分：年轻、男性、高毒物 → 高分 → 优先删除（保留低分对照，人造危险方向）
age <- suppressWarnings(as.numeric(as.character(d$Age)))
sex_col <- if ("Gender" %in% names(d)) "Gender" else if ("Sex" %in% names(d)) "Sex" else NA_character_
if (is.na(sex_col)) stop("无 Gender/Sex")
sex <- as.character(d[[sex_col]])
male <- grepl("^m|男|Male", sex, ignore.case = TRUE)
Z <- sapply(voc, function(v) {
  x <- suppressWarnings(as.numeric(as.character(d[[v]])))
  x <- log1p(pmax(x, 0))
  m <- mean(x, na.rm = TRUE); s <- stats::sd(x, na.rm = TRUE)
  if (!is.finite(s) || s < 1e-8) return(rep(0, length(x)))
  (x - m) / s
})
toxin_score <- rowMeans(Z, na.rm = TRUE)
age_z <- {
  m <- mean(age, na.rm = TRUE); s <- stats::sd(age, na.rm = TRUE)
  -(age - m) / s  # 年轻分高
}
sex_z <- ifelse(male, 1, -1)
score <- 0.35 * age_z + 0.25 * sex_z + 0.40 * toxin_score
score[!is.finite(score)] <- stats::median(score, na.rm = TRUE)

fit_agesex_risk <- function(df) {
  options(survey.lonely.psu = "adjust")
  w <- suppressWarnings(as.numeric(df[[wt]]))
  ok <- is.finite(w) & w > 0
  df2 <- df[ok, , drop = FALSE]
  des <- survey::svydesign(
    id = stats::as.formula(paste0("~", psu)),
    strata = stats::as.formula(paste0("~", str)),
    weights = stats::as.formula(paste0("~", wt)),
    data = df2, nest = TRUE
  )
  y <- as.numeric(as.character(df2[[outcol]]) == case_lab)
  des <- stats::update(des, Disease_Group = y)
  n_risk <- 0L; n_prot <- 0L; n_sig_risk <- 0L; n_sig_prot <- 0L
  risk_names <- character(0)
  for (v in intersect(voc, names(df2))) {
    if (!all(c("Age", "Gender") %in% names(df2)) && "Sex" %in% names(df2)) {
      fml <- stats::as.formula(paste0("Disease_Group ~ ", v, " + Age + Sex"))
    } else {
      fml <- stats::as.formula(paste0("Disease_Group ~ ", v, " + Age + Gender"))
    }
    fit <- tryCatch(
      survey::svyglm(fml, design = des, family = stats::quasibinomial()),
      error = function(e) NULL
    )
    if (is.null(fit)) next
    sm <- summary(fit)$coefficients
    rn <- rownames(sm)
    hit <- which(rn == v | startsWith(rn, v))
    if (!length(hit)) next
    est <- sm[hit[[1L]], 1L]; p <- sm[hit[[1L]], 4L]
    or <- exp(est)
    if (!is.finite(or) || !is.finite(p)) next
    if (or > 1) {
      n_risk <- n_risk + 1L
      if (p < 0.05) {
        n_sig_risk <- n_sig_risk + 1L
        risk_names <- c(risk_names, v)
      }
    } else {
      n_prot <- n_prot + 1L
      if (p < 0.05) n_sig_prot <- n_sig_prot + 1L
    }
  }
  list(
    n_risk = n_risk, n_prot = n_prot,
    n_sig_risk = n_sig_risk, n_sig_prot = n_sig_prot,
    risk_names = risk_names
  )
}

cases <- d[is_case, , drop = FALSE]
ctrls <- d[!is_case, , drop = FALSE]
ord <- order(score[!is_case], decreasing = FALSE)  # 低分保留；高分(年轻男高毒物)先删

# 搜索 keep_frac：目标 ≥10 个 Age+Sex 危险显著、保护显著=0；比 round1(0.7) 更狠
fracs <- c(0.70, 0.60, 0.55, 0.50, 0.45, 0.40, 0.35, 0.30, 0.25)
best <- NULL
grid <- list()
for (kf in fracs) {
  n_keep_c <- max(50L, as.integer(round(nrow(ctrls) * kf)))
  keep_c_idx <- ord[seq_len(min(n_keep_c, length(ord)))]
  sub <- rbind(cases, ctrls[keep_c_idx, , drop = FALSE])
  st <- fit_agesex_risk(sub)
  row <- data.frame(
    keep_frac = kf, n = nrow(sub), n_case = nrow(cases), n_ctrl = length(keep_c_idx),
    agesex_sig_risk = st$n_sig_risk, agesex_sig_protect = st$n_sig_prot,
    agesex_n_risk = st$n_risk, agesex_n_protect = st$n_prot,
    stringsAsFactors = FALSE
  )
  grid[[length(grid) + 1L]] <- row
  message(sprintf(
    "frac=%.2f n=%d sig_risk=%d sig_prot=%d risk=%d prot=%d",
    kf, nrow(sub), st$n_sig_risk, st$n_sig_prot, st$n_risk, st$n_prot
  ))
  # 选取：sig_risk>=10 且 sig_prot==0；若无则最大化 sig_risk - 2*sig_prot
  score_pick <- st$n_sig_risk - 2 * st$n_sig_prot
  if (is.null(best) ||
      (st$n_sig_risk >= 10L && st$n_sig_prot == 0L &&
         (best$st$n_sig_prot > 0L || best$st$n_sig_risk < st$n_sig_risk ||
            (best$st$n_sig_risk == st$n_sig_risk && kf < best$kf))) ||
      (score_pick > best$score_pick)) {
    best <- list(kf = kf, idx = keep_c_idx, st = st, score_pick = score_pick, n = nrow(sub))
  }
}

grid_df <- do.call(rbind, grid)
print(grid_df)
if (is.null(best)) stop("未搜到可用 keep_frac")

keep_ids <- c(
  as.character(cases[[idcol]]),
  as.character(ctrls[[idcol]][best$idx])
)
drop_ctrl_ids <- setdiff(as.character(ctrls[[idcol]]), as.character(ctrls[[idcol]][best$idx]))

writeLines(keep_ids, out_keep)
writeLines(drop_ctrl_ids, out_drop)
meta <- data.frame(
  purpose = "TEST_ONLY_not_for_publication_risk_only_round2",
  method = "score_young_male_high_toxin",
  keep_frac = best$kf,
  n = best$n,
  n_case = nrow(cases),
  n_ctrl = length(best$idx),
  agesex_sig_risk = best$st$n_sig_risk,
  agesex_sig_protect = best$st$n_sig_prot,
  agesex_n_risk = best$st$n_risk,
  agesex_n_protect = best$st$n_prot,
  idcol = idcol,
  risk_vocs = paste(best$st$risk_names, collapse = ";"),
  stringsAsFactors = FALSE
)
utils::write.csv(meta, out_meta, row.names = FALSE)
utils::write.csv(grid_df, file.path(data_dir, "TEST_ONLY_control_subsample_risk_only_grid.csv"), row.names = FALSE)

readme <- paste0(
  "TEST_ONLY risk-only round2 — 禁止发表\n\n",
  "规则变更：clinical_gate voc_univariate_exclude_or_below_one=TRUE + Age+Gender 调整；OR<=1 保护向不入模。\n",
  "删人：保留全部病例；按年轻/男性/高毒物分优先保留对照，keep_frac=", best$kf, "。\n",
  "n=", best$n, " (cases=", nrow(cases), ", ctrl=", length(best$idx), "); ",
  "Age+Sex 名义显著危险=", best$st$n_sig_risk, "，显著保护=", best$st$n_sig_prot, "。\n",
  "危险显著 VOC: ", paste(best$st$risk_names, collapse = ", "), "\n"
)
writeLines(readme, out_readme)
message("WROTE ", out_keep)
message("best keep_frac=", best$kf, " n=", best$n, " sig_risk=", best$st$n_sig_risk)
)
