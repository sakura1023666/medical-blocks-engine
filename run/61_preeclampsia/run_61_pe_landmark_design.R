#!/usr/bin/env Rscript
# Landmark 设计：风险集 + 统一暴露 + 可用 n + 分析框
#
#   Rscript run/61_preeclampsia/run_61_pe_landmark_design.R
#
# 输出目录：
#   .../supplement_plan/temporal_exposure/landmark/

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) return(normalizePath(dirname(sub("^--file=", "", f[1L])), winslash = "/"))
  normalizePath(getwd(), winslash = "/")
}

script_path <- .init_script_dir()
root <- if (basename(script_path) == "61_preeclampsia" && basename(dirname(script_path)) == "run") {
  normalizePath(file.path(script_path, "..", ".."), winslash = "/")
} else {
  normalizePath(Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = getwd()), winslash = "/")
}
setwd(root)

source(file.path(script_path, "pe_temporal_exposure_clean.R"))
source(file.path(script_path, "pe_landmark.R"))

.aftermi <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/step03_imputation/D01_AfterMI_Data.RData"
.crude  <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/step00_qc_baseline/D01_Analysis_Baseline.RData"
.out_dir <- "/mnt/g/02block_result/61_Preeclampsia/Output/Full_pipeline_new/_shared/supplement_plan/landmark"
dir.create(.out_dir, recursive = TRUE, showWarnings = FALSE)

cli::cli_h1("Landmark 设计（t=14 / t=28）")

.load_df <- function(path, prefer = c("object", "baseline")) {
  e <- new.env(parent = emptyenv())
  load(path, envir = e)
  for (nm in prefer) if (exists(nm, envir = e) && is.data.frame(e[[nm]])) return(e[[nm]])
  objs <- ls(envir = e)
  for (nm in objs) if (is.data.frame(e[[nm]])) return(e[[nm]])
  stop("未找到 data.frame: ", path, call. = FALSE)
}

run_one_source <- function(data, source_label, agg = "last") {
  defs <- .pe_landmark_defs(delta = 0)
  sum_rows <- list()
  attr_rows <- list()
  expo_n_rows <- list()

  for (lm in defs) {
    cli::cli_h2("{source_label} | {lm$id} t={lm$t} | agg={agg}")
    built <- .pe_build_landmark_frame(data, landmark = lm, agg = agg)
    sum_rows[[length(sum_rows) + 1L]] <- cbind(
      source = source_label,
      .pe_landmark_summary_row(built)
    )
    att <- built$attrition
    att$source <- source_label
    att$landmark_id <- lm$id
    att$t <- lm$t
    attr_rows[[length(attr_rows) + 1L]] <- att

    # 暴露非缺失 n（风险集内）
    rs <- built$frame_risk_set
    expo_cols <- grep("^LM_", names(rs), value = TRUE)
    expo_cols <- expo_cols[!grepl("_source_wave$", expo_cols)]
    if (!length(expo_cols) && identical(agg, "separate")) {
      expo_cols <- grep("^(Pre|Early)_(Weight|BMI|Total_|Triglycerides|HDL_|LDL_|FFA_|Uric_|Creatinine|Urea|Urine_)", names(rs), value = TRUE)
    }
    for (cn in expo_cols) {
      x <- suppressWarnings(as.numeric(rs[[cn]]))
      expo_n_rows[[length(expo_n_rows) + 1L]] <- data.frame(
        source = source_label,
        landmark_id = lm$id,
        t = lm$t,
        marker = cn,
        n_risk_set = nrow(rs),
        n_nonmiss = sum(is.finite(x)),
        n_nonmiss_event = sum(is.finite(x) & rs$y_new_pe_after_t == 1L),
        n_nonmiss_nonevent = sum(is.finite(x) & rs$y_new_pe_after_t == 0L),
        stringsAsFactors = FALSE
      )
    }

    # 落盘分析框
    saveRDS(
      built$frame_risk_set,
      file.path(.out_dir, sprintf("%s_%s_riskset_%s.rds", source_label, lm$id, agg))
    )
    write.csv(
      built$frame_risk_set,
      file.path(.out_dir, sprintf("%s_%s_riskset_%s.csv", source_label, lm$id, agg)),
      row.names = FALSE
    )
    cli::cli_alert_info(
      "风险集 n={built$n_risk_set} | 事件={built$n_event} | 非事件={built$n_nonevent}"
    )
  }

  list(
    summary = do.call(rbind, sum_rows),
    attrition = do.call(rbind, attr_rows),
    exposure_n = if (length(expo_n_rows)) do.call(rbind, expo_n_rows) else NULL
  )
}

# --- Crude：观测可用 n（主推荐看这张，因 AfterMI 已全局插补）---
if (file.exists(.crude)) {
  crude <- .load_df(.crude, prefer = "baseline")
  res_c <- run_one_source(crude, "Crude", agg = "last")
  # 敏感性：separate 特征
  res_c_sep <- run_one_source(crude, "Crude", agg = "separate")
} else {
  res_c <- res_c_sep <- NULL
}

# --- AfterMI：仅作“规则套用后分析框”临时用；正式分析应在风险集内重做 MI ---
mi <- .load_df(.aftermi, prefer = "object")
res_mi <- run_one_source(mi, "AfterMI", agg = "last")

# --- 合并表 ---
sum_all <- do.call(rbind, Filter(Negate(is.null), list(res_c$summary, res_c_sep$summary, res_mi$summary)))
# separate 的 summary 与 last 人数相同，只保留 last 作主摘要 + separate 标注
write.csv(sum_all, file.path(.out_dir, "landmark_riskset_summary.csv"), row.names = FALSE)

attr_all <- do.call(rbind, Filter(Negate(is.null), list(res_c$attrition, res_mi$attrition)))
write.csv(attr_all, file.path(.out_dir, "landmark_attrition.csv"), row.names = FALSE)

expo_all <- do.call(rbind, Filter(Negate(is.null), list(res_c$exposure_n, res_c_sep$exposure_n, res_mi$exposure_n)))
write.csv(expo_all, file.path(.out_dir, "landmark_exposure_n.csv"), row.names = FALSE)

# --- 方法说明 ---
methods <- paste(c(
  "# Landmarking 分析设计（marker → 新发 PE）",
  "",
  "## Disease 定义",
  "HDP/PE 谱：AfterMI 三分类中 `Preeclampsia` 与 `Chronic hypertension with preeclampsia` 计为 PE 事件；",
  "`Non-preeclampsia` 为非事件。**不是 GDM。**",
  "",
  "## 地标时点",
  "| Landmark | t（孕周） | 暴露窗口 | 临床含义 |",
  "|----------|-----------|----------|----------|",
  "| LM14 | 14 | Pre | 早孕期评估 |",
  "| LM28 | 28 | Pre + Early | 中孕期评估 |",
  "",
  "## 风险集（每个 t 独立）",
  "纳入：随访时间（`Gestational_Week_Delivery`）> t，**且**到 t 尚未发生 PE。",
  "",
  "- Non-PE：delivery > t → 进入；结局 y=0",
  "- PE/CH+PE 且 onset > t → 进入；结局 y=1（t 之后新发）",
  "- **PE/CH+PE 且 onset ≤ t → 剔除**（已不在“无病面临后续新发风险”的队列）",
  "- PE 发病周未知（0/99/>45）→ 剔除",
  "- delivery ≤ t → 剔除（未撑到地标时点）",
  "",
  "本队列 delivery 最小值约 27 周，故 t=14/28 时因 delivery≤t 剔除者极少/为 0，规则仍写入代码。",
  "",
  "## 暴露汇总（风险集内统一）",
  "- 主分析 `agg=last`：窗口内取**靠近 t 的最近一波有效值**（LM28：优先 Early，否则 Pre）。",
  "- 敏感性 `agg=separate`：Pre/Early 分列进入模型（同一风险集）。",
  "- 无精确采血孕周；波次上界代理：Pre=0, Early≈13.86。",
  "",
  "## 缺失与插补（重要）",
  "当前 `AfterMI_*_riskset_*.rds` 是把**全队列 MI 后再套 landmark 规则**，仅作流程衔接。",
  "**正式统计应在各自 landmark 风险集内重新多重插补**（或仅用完整病例），",
  "避免 onset≤t 已剔除者的信息泄漏进插补模型。优先参考 `Crude_*` 的观测可用 n。",
  "",
  "## 输出",
  "- `landmark_riskset_summary.csv` — 各 t 风险集/事件 n",
  "- `landmark_attrition.csv` — 剔除原因",
  "- `landmark_exposure_n.csv` — 风险集内各暴露非缺失 n",
  "- `Crude_LM14/28_riskset_last.rds` — 主分析框（观测）",
  "- `AfterMI_LM14/28_riskset_last.rds` — 临时框（全局 MI，有泄漏风险）",
  "",
  paste0("生成时间: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
), collapse = "\n")
writeLines(methods, file.path(.out_dir, "METHODS_landmark.md"))

cli::cli_alert_success("已写入 {(.out_dir)}")
print(sum_all)
