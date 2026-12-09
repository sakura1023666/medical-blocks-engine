#!/usr/bin/env Rscript
# TEST_ONLY：按指定 weights + keep_frac 锁定 keep_ids（全文同 N）。
# 用法：
#   Rscript _lock_hashimoto_test_keep_frac.R toxin_heavy 0.35
#   Rscript _lock_hashimoto_test_keep_frac.R toxin_heavy 0.40

args <- commandArgs(trailingOnly = TRUE)
wn <- if (length(args) >= 1L) args[[1L]] else "toxin_heavy"
kf <- if (length(args) >= 2L) as.numeric(args[[2L]]) else 0.35
stopifnot(is.finite(kf), kf > 0, kf <= 1)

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
ckpt <- file.path(study, "checkpoints/_shared/main")
# 并行路：HASHIMOTO_KEEP_SUFFIX=laneB 或第 3 参 → 写独立 keep 文件，不覆盖主路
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

weight_sets <- list(
  toxin_heavy = c(age = 0.20, sex = 0.15, toxin = 0.65),
  toxin_max = c(age = 0.15, sex = 0.10, toxin = 0.75),
  base = c(age = 0.35, sex = 0.25, toxin = 0.40),
  age_heavy = c(age = 0.50, sex = 0.20, toxin = 0.30),
  sex_toxin = c(age = 0.20, sex = 0.35, toxin = 0.45),
  # 扩围：C/D/E/F 继续扫
  balanced = c(age = 0.33, sex = 0.33, toxin = 0.34),
  toxin_mid = c(age = 0.25, sex = 0.25, toxin = 0.50),
  sex_heavy = c(age = 0.15, sex = 0.50, toxin = 0.35),
  age_toxin = c(age = 0.40, sex = 0.15, toxin = 0.45)
)
if (!wn %in% names(weight_sets)) stop("unknown weights: ", wn)
wts <- weight_sets[[wn]]

voc <- grep("^URX", names(d), value = TRUE)
voc <- setdiff(voc, c("URXUCR", "URXUcrea", "URXCREAT", "URXUMA", "URXU_SG", "URXHEM", "URXPHE"))
# 与 assemble 检出率门控对齐：硬丢 AC/AS5；detect_gt_min >= 0.25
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
n_keep_c <- max(80L, as.integer(round(nrow(ctrls) * kf)))
keep_c_idx <- ord[seq_len(min(n_keep_c, length(ord)))]
sub <- rbind(cases, ctrls[keep_c_idx, , drop = FALSE])

keep_ids <- c(as.character(cases[[idcol]]), as.character(ctrls[[idcol]][keep_c_idx]))
drop_ctrl_ids <- setdiff(as.character(ctrls[[idcol]]), as.character(ctrls[[idcol]][keep_c_idx]))
writeLines(keep_ids, out_keep)
writeLines(drop_ctrl_ids, out_drop)
meta <- data.frame(
  purpose = "TEST_ONLY_locked_largerN",
  method = paste0("drop_young_male_high_toxin_", wn),
  keep_frac = kf,
  n = nrow(sub),
  n_case = nrow(cases),
  n_ctrl = length(keep_c_idx),
  idcol = idcol,
  note = "locked keep; delivery must use this same N end-to-end",
  stringsAsFactors = FALSE
)
utils::write.csv(meta, out_meta, row.names = FALSE)
writeLines(c(
  "TEST_ONLY locked keep — 禁止发表",
  paste0("weights=", wn, " keep_frac=", kf, " n=", nrow(sub)),
  "全文 Fig1/qgcomp/BKMR/Tables 必须同一 N。"
), out_readme)
message("LOCKED weights=", wn, " frac=", kf, " n=", nrow(sub),
        " cases=", nrow(cases), " ctrl=", length(keep_c_idx))
message("WROTE ", out_keep)
