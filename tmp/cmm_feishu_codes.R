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
for (rec in recs) {
  f <- rec$fields
  cat(sprintf("%s | %s | %s | %s\n",
              as.character(f$编号 %||% ""),
              as.character(f$工作模块 %||% ""),
              as.character(f$研究场景 %||% ""),
              as.character(f$当前阶段 %||% "")))
}
# literature table
cfg2 <- cfg
cfg2$app_token <- Sys.getenv("FEISHU_LITERATURE_APP_TOKEN")
cfg2$table_id <- Sys.getenv("FEISHU_LITERATURE_TABLE_ID")
if (nzchar(cfg2$app_token) && nzchar(cfg2$table_id)) {
  recs2 <- tryCatch(.feishu_bitable_list_records(cfg2, cfg2$table_id), error=function(e){message(e$message); list()})
  cat("LIT_N", length(recs2), "\n")
  if (length(recs2)) {
    cat("LIT_FIELDS", paste(names(recs2[[1]]$fields), collapse=" | "), "\n")
    hits <- 0
    for (rec in recs2) {
      blob <- paste(unlist(lapply(rec$fields, as.character)), collapse=" ")
      if (grepl("12933|03467|METS-IR-FI|CMM|喝汤", blob, ignore.case=TRUE)) {
        hits <- hits + 1
        cat("LIT_HIT", substr(blob,1,200), "\n")
      }
    }
    cat("LIT_HITS", hits, "\n")
  }
}
