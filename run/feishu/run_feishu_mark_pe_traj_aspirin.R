#!/usr/bin/env Rscript
# 飞书工作计划：登记子痫前期联合轨迹发病（PE aspirin 304）
# base: https://lcn1in9jd6ie.feishu.cn/base/RBjfb2iwmamW14s4WhKcS7kwnie
#
#   Rscript run/feishu/run_feishu_mark_pe_traj_aspirin.R --dry-run
#   Rscript run/feishu/run_feishu_mark_pe_traj_aspirin.R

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

payload <- list(
  状态 = "进行中",
  当前阶段 = "阶段一工程落地（决策树确认；config/batch/prepare/resolve已写；待试跑）",
  是否已做Block = "否",
  研究场景 = "子痫前期联合轨迹发病（PE aspirin 304）",
  验收标准 = paste0(
    "config=configs/config_trajectory_incidence_pe_aspirin_batch.R；",
    "三对 SII_NLR/SII_PLR/NLR_PLR；workers=2；",
    "M1不调整/M2人口学/M3-4 UV→VIF；年龄亚组35；Fine-Gray(分娩未PE)；",
    "Decisiontree/decision_tree_trajectory_incidence_pe_aspirin.md"
  ),
  `风险/卡点` = "小样本N=304事件53；Exploratory指标对；飞书表无配置文件列故写在验收标准"
)

module_kw <- c("子痫", "PE", "轨迹发病", "42402573", "阿司匹林", "joint")
recs <- tryCatch(.feishu_bitable_list_records(cfg, table_id), error = function(e) {
  message("飞书列表失败: ", conditionMessage(e)); list()
})

hit <- NULL
for (rec in recs) {
  mod <- as.character(rec$fields$`工作模块` %||% "")
  scene <- as.character(rec$fields$`研究场景` %||% "")
  accept <- as.character(rec$fields$`验收标准` %||% "")
  blob <- paste(mod, scene, accept)
  if (grepl("pe_aspirin|Trajectory_incidence_42402573|子痫.*轨迹|联合轨迹发病 PE", blob, ignore.case = TRUE)) {
    hit <- rec; break
  }
}

if (is.null(hit)) {
  message("飞书未找到既有 PE/轨迹 行。将尝试新增（若表允许）…")
  fields <- modifyList(list(
    工作模块 = "发病",
    研究场景 = payload$研究场景
  ), payload)
  if (dry_run) {
    message("[dry-run] 将新增记录")
    str(fields)
  } else {
    ok <- tryCatch({
      if (exists("feishu_bitable_create_record", mode = "function")) {
        feishu_bitable_create_record(cfg, fields, table_id = table_id)
        TRUE
      } else FALSE
    }, error = function(e) { message(conditionMessage(e)); FALSE })
    if (!ok) {
      message("无法自动建行：请在工作计划表手动新增一行后重跑，或设 FEISHU_PE_TRAJ_ROW_CODE。")
      quit(status = 0)
    }
    message("已新增飞书记录")
  }
} else {
  code <- as.character(hit$fields$编号 %||% "")
  fields <- c(list(编号 = code), payload)
  if (dry_run) {
    message("[dry-run] 将更新记录 ", code, " / ", hit$record_id)
  } else {
    feishu_bitable_update_record(cfg, hit$record_id, fields, table_id = table_id)
    message("已更新飞书: ", code)
  }
}
