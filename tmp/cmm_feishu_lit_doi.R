root <- "E:/01block/01Block-new-Final"
setwd(root)
source(file.path(root, "R/feishu_env.R")); feishu_load_dotenv(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/feishu_bitable.R"))
cfg <- list(
  app_id = Sys.getenv("FEISHU_APP_ID"),
  app_secret = Sys.getenv("FEISHU_APP_SECRET"),
  app_token = Sys.getenv("FEISHU_LITERATURE_APP_TOKEN"),
  table_id = Sys.getenv("FEISHU_LITERATURE_TABLE_ID")
)
recs <- .feishu_bitable_list_records(cfg, cfg$table_id)
str(recs[[1]]$fields$DOI)
cat("--- year ---\n")
str(recs[[1]]$fields$发表年)
cat("--- status ---\n")
str(recs[[1]]$fields$状态)
cat("--- routine ---\n")
str(recs[[1]]$fields$套路)
