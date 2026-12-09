#!/usr/bin/env Rscript
# =============================================================================
#  COPD 轨迹预后 JLCM/PAMM — 单指标 Worker
#  MIMIC 发现（拟合 JLCM）→ eICU 外验（predictClass 固定参数）+ PAMM
#
#    Rscript run/trajectory_prognosis/run_trajectory_prognosis_copd_jlcm_batch_worker.R --unit NLR
# =============================================================================

.init_script_dir <- function() {
  ca <- commandArgs(trailingOnly = FALSE)
  f  <- grep("^--file=", ca, value = TRUE)
  if (length(f)) dirname(normalizePath(sub("^--file=", "", f[1L]), winslash = "/"))
  else normalizePath(getwd(), winslash = "/")
}

.parse_worker_args <- function(args) {
  opts <- list(unit = NULL, root = NULL, config = NULL, db = NULL)
  i <- 1L
  while (i <= length(args)) {
    a <- args[[i]]
    if (a == "--unit" && i < length(args)) {
      opts$unit <- trimws(args[[i + 1L]]); i <- i + 2L
    } else if (a == "--config" && i < length(args)) {
      opts$config <- trimws(args[[i + 1L]]); i <- i + 2L
    } else if (a == "--db" && i < length(args)) {
      # 仅跑指定库，如 --db eicu（外验补跑；须已有发现集模型）
      opts$db <- tolower(trimws(args[[i + 1L]])); i <- i + 2L
    } else if (!startsWith(a, "--") && is.null(opts$root)) {
      opts$root <- a; i <- i + 1L
    } else {
      i <- i + 1L
    }
  }
  if (is.null(opts$unit) || !nzchar(opts$unit)) stop("--unit（Index 名称）参数必填", call. = FALSE)
  opts
}

script_path <- .init_script_dir()
if (basename(script_path) == "trajectory_prognosis" && basename(dirname(script_path)) == "run") {
  script_path <- normalizePath(file.path(script_path, "..", ".."), winslash = "/")
}
setwd(script_path)

args    <- commandArgs(trailingOnly = TRUE)
wk_opts <- .parse_worker_args(args)

root_guess <- normalizePath(getwd(), winslash = "/")
if (!is.null(wk_opts$root) && nzchar(wk_opts$root))
  root_guess <- normalizePath(wk_opts$root, winslash = "/", mustWork = TRUE)

owd <- getwd()
setwd(root_guess)
on.exit(setwd(owd), add = TRUE)
root <- root_guess

ix <- wk_opts$unit
t_start <- proc.time()

source(file.path(root, "R/feishu_env.R")); feishu_load_dotenv(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/pipeline_runner.R"))
source(file.path(root, "R/study_batch_runner.R"))
source(file.path(root, "R/trajectory_prognosis_batch_runner.R"))
source(file.path(root, "configs/indices/composite_index_vars.R"))

config_path <- if (!is.null(wk_opts$config) && nzchar(wk_opts$config)) {
  normalizePath(wk_opts$config, winslash = "/", mustWork = TRUE)
} else {
  # 本 worker 默认 COPD 课题；勿回落到通用 APRI/HF 模板
  file.path(root, "configs/templates/config_trajectory_prognosis_copd_jlcm_batch.template.R")
}
if (!file.exists(config_path))
  stop("config 不存在: ", config_path, call. = FALSE)
cli::cli_alert_info("Worker config: {.file {config_path}}")
source(config_path)

if (identical(Sys.getenv("SMOKE_NO_FEISHU", ""), "1")) config$feishu$enable <- FALSE
options(cli.hyperlink = FALSE, warn = 1)

status_dir <- trajectory_batch_status_output_dir(config, ix)

.write_status <- function(status, db_results = list(), db_errors = list(), error_message = NULL) {
  elapsed <- round(as.numeric((proc.time() - t_start)["elapsed"]), 1)
  done_dbs <- names(db_results)[vapply(db_results, Negate(is.null), logical(1L))]
  fail_dbs <- names(db_errors)[nzchar(as.character(db_errors))]
  fields <- list(
    index         = ix,
    unit          = ix,
    status        = status,
    db_done       = paste(done_dbs, collapse = ","),
    db_failed     = paste(fail_dbs, collapse = ","),
    error_message = error_message,
    elapsed_sec   = elapsed,
    disease       = (config$feishu %||% list())$disease_label %||% config$project$disease %||% "",
    protocol      = (config$feishu %||% list())$protocol_label %||% ""
  )
  study_batch_write_status(status_dir, fields)
}

cli::cli_h1("COPD Trajectory JLCM/PAMM Worker: index={ix}")

config_ix <- tryCatch(
  trajectory_batch_patch_config_for_index(config, ix),
  error = function(e) { .write_status("error", error_message = conditionMessage(e)); quit(save = "no", status = 1) }
)

tryCatch(
  trajectory_batch_enforce_index_min_n(config_ix, ix),
  error = function(e) {
    .write_status("failed", error_message = conditionMessage(e))
    quit(save = "no", status = 1)
  }
)

tb <- config$trajectory_batch %||% list()
db_seq <- as.character(tb$db_seq %||% c("mimic", "eicu"))
if (!is.null(wk_opts$db) && nzchar(wk_opts$db)) {
  db_seq <- wk_opts$db
  cli::cli_alert_info("仅跑指定库: {paste(toupper(db_seq), collapse=', ')}")
}
pipeline_prefix <- tb$pipeline_unit_prefix %||% pipeline_unit_prefix
suffix_disc <- tb$pipeline_unit_suffix_discovery %||% pipeline_unit_suffix
suffix_val  <- tb$pipeline_unit_suffix_validation %||% pipeline_unit_suffix
dv <- config$discovery_validate %||% list()
disc_db <- tolower(as.character(dv$discovery_db %||% "mimic"))

result_ctx <- list()
db_errors <- list()
tryCatch({
  # 必须按 db_seq 顺序：先发现集拟合，再外验套参
  for (db in db_seq) {
    is_disc <- identical(tolower(db), disc_db)
    suffix <- if (is_disc) suffix_disc else suffix_val
    pl_unit <- list(
      name = paste0("trajectory_copd_unit_", db),
      blocks = c(pipeline_prefix$blocks, suffix$blocks),
      render_tables_after = pipeline_prefix$render_tables_after,
      checkpoint = list(enable = TRUE)
    )
    cli::cli_h2("[{ix}] {toupper(db)} — {if (is_disc) '发现集 JLCM+PAMM' else '外验 predictClass+PAMM'}")
    shared_ck <- trajectory_batch_shared_ck_dir(config_ix, db)
    shared_ck_file <- file.path(shared_ck, "trajectory_calc_28d_index.rds")
    if (!file.exists(shared_ck_file)) {
      msg <- sprintf("%s 共享 checkpoint 不存在", toupper(db))
      cli::cli_alert_warning("[{ix}] {msg}（{shared_ck_file}）")
      db_errors[[db]] <- msg
      next
    }
    # 外验：指向发现集产出根，便于找 D01_jlcm_*_models.RData
    if (!is_disc) {
      out_base <- trajectory_batch_index_output_dir(config_ix, ix)
      # 裸名可能已被标成【success】/【failed】；外验查找需覆盖别名
      ix_dirs <- unique(c(
        out_base,
        file.path(dirname(out_base), paste0("\u3010success\u3011", ix)),
        file.path(dirname(out_base), paste0("\u3010failed\u3011", ix))
      ))
      disc_out <- NULL
      for (d in ix_dirs) {
        cand <- file.path(d, disc_db)
        if (dir.exists(cand)) { disc_out <- cand; break }
      }
      if (is.null(disc_out)) disc_out <- file.path(out_base, disc_db)
      if (is.null(config_ix$trajectory_lcmm_external_validate))
        config_ix$trajectory_lcmm_external_validate <- list()
      config_ix$trajectory_lcmm_external_validate$discovery_output_root <- disc_out
      config_ix$trajectory_lcmm_external_validate$discovery_db <- disc_db
      if (is.null(config_ix$trajectory_pamm)) config_ix$trajectory_pamm <- list()
      # PAMM 阈值：裸名/【success】/【failed】 × *_locked.rds / *.rds × Tables|step25
      thr_names <- c(
        paste0("PAMM_thresholds_", ix, "_locked.rds"),
        paste0("PAMM_thresholds_", ix, ".rds")
      )
      thr_hit <- NULL
      for (d in ix_dirs) {
        for (fn in thr_names) {
          for (sub in c(
            file.path(disc_db, "Tables", "PAMM", fn),
            file.path(disc_db, "step25_trajectory_pamm", "Tables", "PAMM", fn)
          )) {
            tp <- file.path(d, sub)
            if (file.exists(tp)) { thr_hit <- tp; break }
          }
          if (!is.null(thr_hit)) break
        }
        if (!is.null(thr_hit)) break
      }
      config_ix$trajectory_pamm$locked_threshold_path <- thr_hit %||%
        file.path(disc_out, "Tables", "PAMM", paste0("PAMM_thresholds_", ix, "_locked.rds"))
      if (!is.null(thr_hit))
        cli::cli_alert_info("外验 PAMM 锁定阈值: {.file {thr_hit}}")
    }
    ctx_db <- tryCatch(
      trajectory_batch_run_index_db(root, config_ix, ix, db, pl_unit),
      error = function(e) {
        msg <- conditionMessage(e)
        cli::cli_alert_danger("[{ix}/{toupper(db)}] {msg}")
        db_errors[[db]] <<- msg
        NULL
      }
    )
    result_ctx[[db]] <- ctx_db
    if (is.null(ctx_db) && is_disc) {
      .write_status("failed", db_results = result_ctx, db_errors = db_errors,
                    error_message = paste("发现集失败:", paste(unlist(db_errors), collapse = "; ")))
      quit(save = "no", status = 1)
    }
  }

  done_dbs <- names(result_ctx)[vapply(result_ctx, Negate(is.null), logical(1L))]
  if (!length(done_dbs)) {
    .write_status("failed", db_results = result_ctx, db_errors = db_errors,
                  error_message = paste(unlist(db_errors), collapse = "; "))
    quit(save = "no", status = 1)
  }

  if (length(done_dbs) < length(db_seq)) {
    .write_status("partial", db_results = result_ctx, db_errors = db_errors,
                  error_message = paste(unlist(db_errors), collapse = "; "))
    cli::cli_alert_warning("[{ix}] 部分完成: {paste(toupper(done_dbs), collapse=', ')}（失败: {paste(toupper(setdiff(db_seq, done_dbs)), collapse=', ')}）")
    quit(save = "no", status = 1)
  }

  # 发表成功门控（AP 等课题默认开）：Fig2 两段均显著 + Fig5 s(expo) 显著
  gate_cfg <- (config_ix$trajectory_pub %||% list())$success_gate %||% list()
  if (isTRUE(gate_cfg$enable %||% FALSE)) {
    gate_util <- file.path(root, "R/trajectory_success_gate.R")
    if (file.exists(gate_util)) source(gate_util, local = FALSE)
    if (exists("trajectory_success_gate_check", mode = "function")) {
      g <- tryCatch(
        trajectory_success_gate_check(result_ctx, ix, config_ix),
        error = function(e) list(pass = FALSE, reason = paste("门控异常:", conditionMessage(e)))
      )
      if (!isTRUE(g$pass)) {
        msg <- as.character(g$reason %||% "success_gate 未通过")
        cli::cli_alert_danger("[{ix}] 成功门控未过: {msg}")
        .write_status("failed", db_results = result_ctx, db_errors = db_errors,
                      error_message = paste0("SUCCESS_GATE: ", msg))
        quit(save = "no", status = 1)
      }
      cli::cli_alert_success("[{ix}] 成功门控通过: {g$reason %||% 'OK'}")
    } else {
      cli::cli_alert_warning("[{ix}] success_gate 已启用但未找到 trajectory_success_gate_check()")
    }
  }

  .write_status("success", db_results = result_ctx, db_errors = db_errors)
  # 发表图表整理：分库 curate → 双库 finalize（CONSORT / 竖拼 / 共享 cut / 13 图）
  tryCatch({
    curate_util <- file.path(root, "R/trajectory_pub_curate.R")
    if (file.exists(curate_util)) source(curate_util, local = FALSE)
    fin_util <- file.path(root, "R/trajectory_pub_finalize.R")
    if (file.exists(fin_util)) source(fin_util, local = FALSE)
    out_base <- trajectory_batch_index_output_dir(config_ix, ix)
    disease <- config_ix$project$disease %||%
      (config_ix$feishu %||% list())$disease_label %||% "ischemic stroke"
    disease <- gsub("^\\d+_", "", as.character(disease)[1L])
    disease <- gsub("(?i)[_ ]Trajectory$", "", disease, perl = TRUE)
    disease <- gsub("_", " ", disease)
    disease <- trimws(disease)
    trajectory_curate_pub_outputs(
      base_dir = out_base,
      index_name = ix,
      dbs = done_dbs,
      disease = disease
    )
    if (exists("trajectory_batch_finalize_index_outputs", mode = "function")) {
      trajectory_batch_finalize_index_outputs(
        index_root = out_base,
        config = config_ix,
        index_name = ix,
        dbs = done_dbs
      )
    }
  }, error = function(e) {
    cli::cli_alert_warning("[{ix}] 发表图表整理失败（不影响成功状态）: {conditionMessage(e)}")
  })
  cli::cli_alert_success("[{ix}] 完成！已跑库: {paste(toupper(done_dbs), collapse=', ')}")
  quit(save = "no", status = 0)

}, error = function(e) {
  msg <- conditionMessage(e)
  cli::cli_alert_danger("[{ix}] 错误: {msg}")
  .write_status("error", db_results = result_ctx, db_errors = db_errors, error_message = msg)
  quit(save = "no", status = 1)
})
