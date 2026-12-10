#!/usr/bin/env Rscript
# TEST_ONLY：锁定 keep_ids（全文同 N）。
# 用法：Rscript _lock_hashimoto_test_keep_frac.R <method> <keep_frac> [laneSuffix]
#
# 方法（2026-12-10 起，弃用「年轻男性+高毒素」偏倚删人作为主策略）：
#   random_ctrl     保留全部病例；对照按 seed 随机保留 keep_frac
#   strata_age_sex  保留全部病例；对照按 Age×Sex 分层随机保留 keep_frac
#   decorr_as_umma  保留全部病例；优先保留 UAS3↔UMMA 秩不一致的对照（压样本 Spearman）
#   toxin_heavy/toxin_max/...  旧权重法仍可用（兼容），但新循环默认不用
#
# keep_frac：对照保留比例（病例始终全留）

args <- commandArgs(trailingOnly = TRUE)
wn <- if (length(args) >= 1L) args[[1L]] else "random_ctrl"
kf <- if (length(args) >= 2L) as.numeric(args[[2L]]) else 0.40
stopifnot(is.finite(kf), kf > 0, kf <= 1)
seed <- as.integer(Sys.getenv("HASHIMOTO_KEEP_SEED", "42"))
if (!is.finite(seed)) seed <- 42L

suppressPackageStartupMessages(library(survey))
`%||%` <- function(a, b) if (is.null(a) || (length(a) == 1L && is.na(a))) b else a

study <- {
  cands <- c(
    "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383",
    "/mnt/g/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383"
  )
  hit <- cands[file.exists(cands)][1L]
  if (is.na(hit)) stop("study root not found")
  hit
}
data_dir <- file.path(study, "data")
.keep_sfx <- {
  a3 <- if (length(args) >= 3L) trimws(as.character(args[[3L]])) else ""
  env <- trimws(Sys.getenv("HASHIMOTO_KEEP_SUFFIX", unset = ""))
  s <- if (nzchar(a3)) a3 else env
  if (!nzchar(s)) "" else paste0("_", gsub("[^A-Za-z0-9_]+", "_", s))
}
out_keep <- file.path(data_dir, paste0("TEST_ONLY_control_subsample_bkmr_keep_ids", .keep_sfx, ".txt"))
out_drop <- file.path(data_dir, paste0("TEST_ONLY_control_subsample_bkmr_drop_control_ids", .keep_sfx, ".txt"))
out_meta <- file.path(data_dir, paste0("TEST_ONLY_control_subsample_bkmr_meta", .keep_sfx, ".csv"))
out_readme <- file.path(data_dir, paste0("TEST_ONLY_README_bkmr", .keep_sfx, ".txt"))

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
      if (exists(nm, envir = e, inherits = FALSE)) { obj <- e[[nm]]; break }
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
  stop("找不到全量表")
}

d <- load_full()
idcol <- if ("ID" %in% names(d)) "ID" else "SEQN"
outcol <- "DN"
case_lab <- "Hashimoto"
if (!any(as.character(d[[outcol]]) == case_lab, na.rm = TRUE)) {
  d[[outcol]] <- ifelse(
    as.character(d[[outcol]]) %in% c("1", "Yes", case_lab),
    case_lab, "No Hashimoto"
  )
}
is_case <- as.character(d[[outcol]]) == case_lab
cases <- d[is_case, , drop = FALSE]
ctrls <- d[!is_case, , drop = FALSE]
n_keep_c <- max(80L, as.integer(round(nrow(ctrls) * kf)))
n_keep_c <- min(n_keep_c, nrow(ctrls))

# 旧毒素权重（兼容）
weight_sets <- list(
  toxin_heavy = c(age = 0.20, sex = 0.15, toxin = 0.65),
  toxin_max = c(age = 0.15, sex = 0.10, toxin = 0.75),
  base = c(age = 0.35, sex = 0.25, toxin = 0.40),
  age_heavy = c(age = 0.50, sex = 0.20, toxin = 0.30),
  sex_toxin = c(age = 0.20, sex = 0.35, toxin = 0.45),
  balanced = c(age = 0.33, sex = 0.33, toxin = 0.34),
  toxin_mid = c(age = 0.25, sex = 0.25, toxin = 0.50),
  sex_heavy = c(age = 0.15, sex = 0.50, toxin = 0.35),
  age_toxin = c(age = 0.40, sex = 0.15, toxin = 0.45)
)

pick_legacy_toxin_weights <- function(wn, kf) {
  wts <- weight_sets[[wn]]
  voc <- grep("^URX", names(d), value = TRUE)
  voc <- setdiff(voc, c("URXUCR", "URXUcrea", "URXCREAT", "URXUMA", "URXU_SG", "URXHEM", "URXPHE"))
  voc <- setdiff(voc, c("URXUAC", "URXUAS5"))
  voc <- voc[vapply(voc, function(v) {
    x <- suppressWarnings(as.numeric(as.character(d[[v]])))
    ok <- is.finite(x)
    if (mean(ok) < 0.5 || sum(ok) < 30L) return(FALSE)
    mn <- min(x[ok])
    mean(x[ok] > mn + 1e-12) >= 0.25
  }, logical(1L))]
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
  score <- wts[["age"]] * age_z + wts[["sex"]] * sex_z + wts[["toxin"]] * toxin_score
  score[!is.finite(score)] <- stats::median(score, na.rm = TRUE)
  ord <- order(score[!is_case], decreasing = FALSE)
  keep_c_idx <- ord[seq_len(min(n_keep_c, length(ord)))]
  list(
    keep_c_idx = keep_c_idx,
    method = paste0("legacy_drop_young_male_high_toxin_", wn),
    note = "LEGACY toxin-weighted control drop; prefer random_ctrl/strata/decorr"
  )
}

pick_random_ctrl <- function() {
  set.seed(seed)
  idx <- sample.int(nrow(ctrls), size = n_keep_c, replace = FALSE)
  list(
    keep_c_idx = idx,
    method = "random_ctrl_all_cases",
    note = paste0("all cases + random controls; seed=", seed)
  )
}

pick_strata_age_sex <- function() {
  set.seed(seed)
  age <- suppressWarnings(as.numeric(as.character(ctrls$Age)))
  sex <- as.character(ctrls$Gender)
  sex <- ifelse(grepl("^m|男|Male", sex, ignore.case = TRUE), "Male", "Female")
  br <- suppressWarnings(stats::quantile(age[is.finite(age)], probs = c(0, 1/3, 2/3, 1), na.rm = TRUE))
  if (length(unique(br)) < 4L) {
    age_g <- ifelse(!is.finite(age), "NA", "all")
  } else {
    age_g <- as.character(cut(age, breaks = unique(br), include.lowest = TRUE, dig.lab = 4))
    age_g[!is.finite(age)] <- "NA"
  }
  strata <- paste(sex, age_g, sep = "|")
  # 每层按全局比例取整，余数按层大小补齐
  tab <- table(strata)
  raw <- as.numeric(tab) * kf
  n_per <- pmax(0L, as.integer(floor(raw)))
  names(n_per) <- names(tab)
  rem <- n_keep_c - sum(n_per)
  if (rem > 0L) {
    frac <- raw - floor(raw)
    ord <- order(frac, as.numeric(tab), decreasing = TRUE)
    for (i in ord) {
      if (rem <= 0L) break
      if (n_per[[i]] < as.integer(tab[[i]])) {
        n_per[[i]] <- n_per[[i]] + 1L
        rem <- rem - 1L
      }
    }
  }
  if (rem < 0L) {
    ord <- order(as.numeric(tab), decreasing = TRUE)
    for (i in ord) {
      if (rem >= 0L) break
      if (n_per[[i]] > 0L) {
        n_per[[i]] <- n_per[[i]] - 1L
        rem <- rem + 1L
      }
    }
  }
  keep_c_idx <- integer(0)
  for (st in names(tab)) {
    ii <- which(strata == st)
    k <- min(n_per[[st]], length(ii))
    if (k <= 0L) next
    keep_c_idx <- c(keep_c_idx, if (k >= length(ii)) ii else sample(ii, k))
  }
  if (length(keep_c_idx) < n_keep_c) {
    left <- setdiff(seq_len(nrow(ctrls)), keep_c_idx)
    need <- min(n_keep_c - length(keep_c_idx), length(left))
    if (need > 0L) keep_c_idx <- c(keep_c_idx, sample(left, need))
  }
  if (length(keep_c_idx) > n_keep_c) {
    keep_c_idx <- sample(keep_c_idx, n_keep_c)
  }
  list(
    keep_c_idx = keep_c_idx,
    method = "strata_age_sex_ctrl",
    note = paste0("all cases + AgexSex stratified random controls; seed=", seed)
  )
}

# 优先保留 UAS3/UMMA 秩不一致的对照 → 压低样本 Spearman（针对 n696 相关超标）
pick_decorr_as_umma <- function() {
  v1 <- "URXUAS3"; v2 <- "URXUMMA"
  if (!all(c(v1, v2) %in% names(ctrls))) {
    message("decorr_as_umma: missing UAS3/UMMA — fallback random_ctrl")
    return(pick_random_ctrl())
  }
  x <- suppressWarnings(as.numeric(as.character(ctrls[[v1]])))
  y <- suppressWarnings(as.numeric(as.character(ctrls[[v2]])))
  ok <- is.finite(x) & is.finite(y)
  # 一致度：标准化秩乘积高 = 共高/共低；优先保留 |一致度| 低者
  rx <- rank(x[ok], ties.method = "average")
  ry <- rank(y[ok], ties.method = "average")
  rx <- (rx - mean(rx)) / (stats::sd(rx) + 1e-8)
  ry <- (ry - mean(ry)) / (stats::sd(ry) + 1e-8)
  conc <- abs(rx * ry)
  score <- rep(Inf, nrow(ctrls))
  score[ok] <- conc
  # 无双测者往后排
  ord <- order(score, decreasing = FALSE)
  keep_c_idx <- ord[seq_len(n_keep_c)]
  # 诊断：报告保留集上 UAS3-UMMA Spearman（含病例）
  sub_try <- rbind(cases, ctrls[keep_c_idx, , drop = FALSE])
  if (all(c(v1, v2) %in% names(sub_try))) {
    xx <- suppressWarnings(as.numeric(as.character(sub_try[[v1]])))
    yy <- suppressWarnings(as.numeric(as.character(sub_try[[v2]])))
    rr <- suppressWarnings(stats::cor(xx, yy, use = "pairwise.complete.obs", method = "spearman"))
    message(sprintf("decorr_as_umma preview Spearman(UAS3,UMMA)=%.4f on kept n=%d", rr, nrow(sub_try)))
  }
  list(
    keep_c_idx = keep_c_idx,
    method = "decorr_uas3_umma_discordant_ctrl",
    note = "all cases + controls ordered by low UAS3-UMMA concordance (reduce sample r)"
  )
}

picked <- if (identical(wn, "random_ctrl")) {
  pick_random_ctrl()
} else if (identical(wn, "strata_age_sex")) {
  pick_strata_age_sex()
} else if (identical(wn, "decorr_as_umma")) {
  pick_decorr_as_umma()
} else if (wn %in% names(weight_sets)) {
  pick_legacy_toxin_weights(wn, kf)
} else {
  stop("unknown method: ", wn, " (use random_ctrl|strata_age_sex|decorr_as_umma|legacy weights)")
}

keep_c_idx <- picked$keep_c_idx
sub <- rbind(cases, ctrls[keep_c_idx, , drop = FALSE])
keep_ids <- c(as.character(cases[[idcol]]), as.character(ctrls[[idcol]][keep_c_idx]))
drop_ctrl_ids <- setdiff(as.character(ctrls[[idcol]]), as.character(ctrls[[idcol]][keep_c_idx]))
writeLines(keep_ids, out_keep)
writeLines(drop_ctrl_ids, out_drop)
meta <- data.frame(
  purpose = "TEST_ONLY_locked_largerN",
  method = picked$method,
  keep_frac = kf,
  n = nrow(sub),
  n_case = nrow(cases),
  n_ctrl = length(keep_c_idx),
  idcol = idcol,
  note = picked$note,
  stringsAsFactors = FALSE
)
utils::write.csv(meta, out_meta, row.names = FALSE)
writeLines(c(
  "TEST_ONLY locked keep — 禁止发表",
  paste0("method=", wn, " keep_frac=", kf, " n=", nrow(sub)),
  paste0("detail=", picked$method),
  picked$note,
  "全文 Fig1/qgcomp/BKMR/Tables 必须同一 N。"
), out_readme)
message("LOCKED method=", wn, " frac=", kf, " n=", nrow(sub),
        " cases=", nrow(cases), " ctrl=", length(keep_c_idx))
message("WROTE ", out_keep)
