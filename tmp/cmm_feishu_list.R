root <- "E:/01block/01Block-new-Final"
setwd(root)
source(file.path(root, "R/feishu_env.R")); feishu_load_dotenv(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/feishu_bitable.R"))
cfg <- list(
  app_id = Sys.getenv("FEISHU_APP_ID"),
  app_secret = Sys.getenv("FEISHU_APP_SECRET"),
  app_token = Sys.getenv("FEISHU_WORKPLAN_APP_TOKEN", "RBjfb2iwmamW14s4WhKcS7kwnie"),
  table_id = Sys.getenv("FEISHU_WORKPLAN_TABLE_ID", "tblenCHO3ErYIpYp")
)
recs <- .feishu_bitable_list_records(cfg, cfg$table_id)
cat("N_RECORDS", length(recs), "\n")
if (length(recs)) {
  nms <- unique(unlist(lapply(recs, function(r) names(r$fields))))
  cat("FIELDS", paste(nms, collapse = " | "), "\n")
  for (i in seq_along(recs)) {
    f <- recs[[i]]$fields
    blob <- paste(unlist(lapply(f, function(x) paste(as.character(x), collapse = ","))), collapse = " || ")
    cat(sprintf("%02d %s\n", i, substr(blob, 1, 240)))
  }
}
