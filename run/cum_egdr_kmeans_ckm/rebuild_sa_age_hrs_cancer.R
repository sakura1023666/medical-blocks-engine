#!/usr/bin/env Rscript
# -----------------------------------------------------------------------------
# HRS cancer：Age 校正敏感性 CLI（薄封装）
# 方法本体：Blocks/40_sensitivity/08block_ckm_age_adjustment_sensitivity.R
# 引擎导出：R/cum_egdr_kmeans_pub.R → ckm_stroke_export_age_adjustment_sensitivity
#
# 用法：
#   Rscript run/cum_egdr_kmeans_ckm/rebuild_sa_age_hrs_cancer.R \
#     --project /mnt/g/02block_result/58_cancer/cum_egdr_kmeans_hrs_cancer \
#     [--index ABSI]
# -----------------------------------------------------------------------------

args <- commandArgs(trailingOnly = TRUE)
.proj <- NA_character_
.index <- "ABSI"
i <- 1L
while (i <= length(args)) {
  if (identical(args[[i]], "--project") && i < length(args)) {
    .proj <- args[[i + 1L]]; i <- i + 2L
  } else if (identical(args[[i]], "--index") && i < length(args)) {
    .index <- args[[i + 1L]]; i <- i + 2L
  } else {
    i <- i + 1L
  }
}
if (!nzchar(.proj) || is.na(.proj)) {
  .proj <- Sys.getenv(
    "CKM_HRS_CANCER_PROJECT",
    unset = "/mnt/g/02block_result/58_cancer/cum_egdr_kmeans_hrs_cancer"
  )
}
stopifnot(dir.exists(.proj))

.repo <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = Sys.getenv("BLOCK_REPO_ROOT", unset = ""))
if (!nzchar(.repo) || !dir.exists(.repo) ||
    !file.exists(file.path(.repo, "R/cum_egdr_kmeans_pub.R"))) {
  .repo <- "/mnt/e/01block/01Block-new-Final"
}
Sys.setenv(MEDICAL_BLOCKS_ROOT = .repo, BLOCK_REPO_ROOT = .repo)
source(file.path(.repo, "R/utils.R"), local = FALSE)
source(file.path(.repo, "R/literature_ckm_cum_egdr.R"), local = FALSE)
source(file.path(.repo, "R/cum_egdr_kmeans_pub.R"), local = FALSE)
source(
  file.path(.repo, "Blocks/40_sensitivity/08block_ckm_age_adjustment_sensitivity.R"),
  local = FALSE
)

.index_root <- file.path(.proj, "by_index", paste0("\u3010success\u3011", .index))
if (!dir.exists(.index_root)) .index_root <- file.path(.proj, "by_index", .index)
stopifnot(dir.exists(.index_root))

.unit_ck <- file.path(.proj, "by_unit", paste0("\u3010success\u3011", .index), "checkpoints")
.ck_candidates <- c(
  file.path(.unit_ck, "logistic_cum_index_bundle.rds"),
  file.path(.unit_ck, "step05_logistic_cum_index_bundle.rds"),
  file.path(.unit_ck, "ckm_pub_finalize.rds")
)
.ck <- .ck_candidates[file.exists(.ck_candidates)][1L]
if (!length(.ck) || is.na(.ck)) stop("No checkpoint for ", .index)

obj <- readRDS(.ck)
data0 <- obj$ctx$data$cleaned %||% obj$ctx$data$imputed
stopifnot(is.data.frame(data0))

# 构造最小 ctx，走正式 block（勿在本 CLI 复制导出逻辑）
ctx <- list(
  config = list(
    project = list(
      root = .repo,
      output_dir = file.path(.proj, "by_unit", paste0("\u3010success\u3011", .index))
    ),
    study_batch = list(output_base = .proj),
    incidence = list(index_var = .index),
    data = list(outcome_column = if ("Cancer" %in% names(data0)) "Cancer" else "Stroke"),
    cum_egdr_kmeans = list(
      current_index = .index,
      covariate_mode = "uv_vif",
      force_adjust_by_index = list(
        ABSI = list(
          Model2 = c("Gender", "Marital"),
          Model3 = c(
            "Gender", "Marital", "Education", "Smoke", "Drink",
            "Diabetes", "Hypertension"
          )
        )
      ),
      age_adjustment_sensitivity = list(
        enable = TRUE,
        write_to_summary = TRUE,
        sidecar_subdir = "sensitivity_age",
        outcome = if ("Cancer" %in% names(data0)) "Cancer" else NULL
      )
    )
  ),
  data = list(cleaned = data0),
  results = list()
)

message("========== age_adjustment_sensitivity via Blocks/40_sensitivity/08 ==========")
ctx2 <- block_age_adjustment_sensitivity(ctx)
message("Done. See summary_results/Tables Table S5/S6.")
invisible(ctx2)
