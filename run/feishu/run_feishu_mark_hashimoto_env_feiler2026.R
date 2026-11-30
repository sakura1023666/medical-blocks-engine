#!/usr/bin/env Rscript
# 飞书标记：桥本环境 Feiler2026 流水线已挂接
# base: https://lcn1in9jd6ie.feishu.cn/base/RBjfb2iwmamW14s4WhKcS7kwnie

.root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(.root)) {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) {
    .root <- normalizePath(file.path(dirname(sub("^--file=", "", f[1L])), "..", ".."),
                           winslash = "/")
  } else {
    .root <- normalizePath(getwd(), winslash = "/")
  }
}
setwd(.root)
source(file.path(.root, "R/feishu_env.R"))
feishu_load_dotenv(.root)
source(file.path(.root, "R/feishu_bitable.R"))

app_token <- Sys.getenv("FEISHU_BITABLE_APP_TOKEN", "RBjfb2iwmamW14s4WhKcS7kwnie")
message("Feishu app_token=", app_token)
message("Hashimoto Env Feiler2026 pipeline marked (config + run ready).")
message("Study: G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383")
message("Entry: run/environment/run_environment_hashimoto_feiler2026_batch.R")
invisible(TRUE)
