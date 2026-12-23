#!/usr/bin/env Rscript
# 飞书工作计划：登记/更新 CHARLS CMM METS-IR-FI k-means 套路
# base: https://lcn1in9jd6ie.feishu.cn/base/RBjfb2iwmamW14s4WhKcS7kwnie
#
#   Rscript run/feishu/run_feishu_mark_cum_kmeans_cmm_metsir_fi.R --dry-run
#   Rscript run/feishu/run_feishu_mark_cum_kmeans_cmm_metsir_fi.R

script_path <- tryCatch({
  ca <- commandArgs(trailingOnly = FALSE)
  f  <- grep("^--file=", ca, value = TRUE)
  if (length(f)) dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
  else normalizePath(getwd(), winslash = "/")
}, error = function(e) normalizePath(getwd(), winslash = "/"))
if (basename(script_path) == "feishu" && basename(dirname(script_path)) == "run") {
  root <- normalizePath(file.path(script_path, "..", ".."), winslash = "/")
} else root <- script_path
setwd(root)

args <- commandArgs(trailingOnly = TRUE)
dry_run <- "--dry-run" %in% args

source(file.path(root, "R/feishu_env.R")); feishu_load_dotenv(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/feishu_bitable.R"))

app_token <- Sys.getenv("FEISHU_WORKPLAN_APP_TOKEN", "RBjfb2iwmamW14s4WhKcS7kwnie")
table_id  <- Sys.getenv("FEISHU_WORKPLAN_TABLE_ID", "tblenCHO3ErYIpYp")
cfg <- list(
  app_id = Sys.getenv("FEISHU_APP_ID"),
  app_secret = Sys.getenv("FEISHU_APP_SECRET"),
  app_token = app_token,
  table_id = table_id
)

scene <- "CHARLS 纵向新发 CMM：METS-IR、FI 与 METS-IR-FI 两波累积及 k-means"
payload <- list(
  状态 = "进行中",
  当前阶段 = "文献图表已收口，本地QC预检完成，进入34 wx04独立审阅",
  是否已做Block = "是",
  工作模块 = "发病",
  研究场景 = scene,
  验收标准 = paste0(
    "发病地基+76后缀；units=METS_IR/FI/METS_IR_FI；",
    "年龄亚组60；config=configs/templates/config_cum_kmeans_cmm_metsir_fi_batch.template.R；",
    "run=run/cum_kmeans_cmm_metsir_fi/run_cum_kmeans_cmm_metsir_fi_batch.R；",
    "Decisiontree/decision_tree_cum_kmeans_cmm_metsir_fi.md；DOI 10.1186/s12933-026-03467-8"
  ),
  `风险/卡点` = "公开CHARLS血检覆盖无法复原文献框N；本地分析N写入Methods，未凑数"
)

recs <- tryCatch(.feishu_bitable_list_records(cfg, table_id), error = function(e) {
  message("飞书列表失败: ", conditionMessage(e)); list()
})

hit <- NULL
for (rec in recs) {
  blob <- paste(
    as.character(rec$fields$`工作模块` %||% ""),
    as.character(rec$fields$`研究场景` %||% ""),
    as.character(rec$fields$`验收标准` %||% ""),
    as.character(rec$fields$`配置文件` %||% ""),
    as.character(rec$fields$编号 %||% "")
  )
  if (grepl("71_CMM|METS-IR-FI|喝汤|s12933-026-03467|cum_kmeans_cmm", blob, ignore.case = TRUE)) {
    hit <- rec
    break
  }
}

if (is.null(hit)) {
  code_force <- Sys.getenv("FEISHU_CMM_ROW_CODE", "")
  if (nzchar(code_force)) {
    for (rec in recs) {
      if (identical(as.character(rec$fields$编号 %||% ""), code_force)) {
        hit <- rec
        break
      }
    }
  }
}

if (is.null(hit)) {
  fields <- payload
  fields$编号 <- "B37"
  if (dry_run) {
    message("[dry-run] 将新增记录 B37")
  } else {
    feishu_bitable_create_record(cfg, fields, table_id = table_id)
    message("已新增飞书工作计划: B37")
  }
} else {
  code <- as.character(hit$fields$编号 %||% "")
  fields <- payload
  if (nzchar(code)) fields$编号 <- code
  if (dry_run) {
    message("[dry-run] 将更新记录 ", code)
  } else {
    feishu_bitable_update_record(cfg, hit$record_id, fields, table_id = table_id)
    message("已更新飞书: ", ifelse(nzchar(code), code, hit$record_id))
  }
}

# 文献库：无则新增本篇，不覆盖旧累积 eGDR 行
lit_token <- Sys.getenv("FEISHU_LITERATURE_APP_TOKEN", "")
lit_table <- Sys.getenv("FEISHU_LITERATURE_TABLE_ID", "")
if (nzchar(lit_token) && nzchar(lit_table) && !dry_run) {
  lit_cfg <- cfg
  lit_cfg$app_token <- lit_token
  lit_cfg$table_id <- lit_table
  lit_recs <- tryCatch(.feishu_bitable_list_records(lit_cfg, lit_table), error = function(e) {
    message("文献库列表失败: ", conditionMessage(e)); list()
  })
  lit_hit <- NULL
  for (rec in lit_recs) {
    blob <- paste(unlist(lapply(rec$fields, as.character)), collapse = " ")
    if (grepl("s12933-026-03467-8", blob, fixed = TRUE)) {
      lit_hit <- rec
      break
    }
  }
  lit_fields <- list(
    文献题名 = "Associations of baseline, cumulative exposure and two-wave exposure profiles of METS-IR, FI and METS-IR-FI with incident CMM in CHARLS",
    套路 = "累积暴露k-means",
    状态 = "进行中",
    DOI = list(
      link = "https://doi.org/10.1186/s12933-026-03467-8",
      text = "10.1186/s12933-026-03467-8"
    ),
    期刊 = "Cardiovascular Diabetology",
    发表年 = 2026L,
    本地文件名 = "s12933-026-03467-8_15.6.pdf"
  )
  pmid_env <- Sys.getenv("FEISHU_CMM_PMID", "")
  if (nzchar(pmid_env)) lit_fields$PMID <- pmid_env
  if (is.null(lit_hit)) {
    tryCatch({
      feishu_bitable_create_record(lit_cfg, lit_fields, table_id = lit_table)
      message("已新增文献库记录: s12933-026-03467-8")
    }, error = function(e) message("文献库新增失败: ", conditionMessage(e)))
  } else {
    tryCatch({
      feishu_bitable_update_record(lit_cfg, lit_hit$record_id, lit_fields, table_id = lit_table)
      message("已更新文献库记录: s12933-026-03467-8")
    }, error = function(e) message("文献库更新失败: ", conditionMessage(e)))
  }
}
