#!/usr/bin/env Rscript
# 子痫前期联合轨迹：xlsx → master_wide.rds（标准列名 + 结局/竞争事件）
#   Rscript run/trajectory_incidence/prepare_pe_aspirin_master.R
#
# 输入: G:/02block_result/27_eclampsia/Trajectory_incidence_42402573/data/*.xlsx
# 输出: 同目录 master_wide.rds（对象 master）

`%||%` <- function(a, b) if (is.null(a)) b else a

.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) normalizePath(file.path(dirname(sub("^--file=", "", f[1])), "..", ".."))
  else getwd()
}
.proj <- NULL
for (p in c(
  "G:/02block_result/27_eclampsia/Trajectory_incidence_42402573",
  "\\\\192.168.68.133\\02block_result\\27_eclampsia\\Trajectory_incidence_42402573",
  "/mnt/g/02block_result/27_eclampsia/Trajectory_incidence_42402573"
)) {
  if (dir.exists(p)) { .proj <- normalizePath(p, winslash = "/", mustWork = FALSE); break }
}
if (is.null(.proj)) stop("找不到课题目录 27_eclampsia/Trajectory_incidence_42402573")
.data_dir <- file.path(.proj, "data")
.xlsx <- list.files(.data_dir, pattern = "\\.xlsx$", full.names = TRUE)
.xlsx <- .xlsx[!grepl("^~\\$", basename(.xlsx))]
if (!length(.xlsx)) stop("data/ 下无 xlsx: ", .data_dir)
xlsx_path <- .xlsx[[1]]

if (!requireNamespace("readxl", quietly = TRUE))
  stop("需要 readxl：在约定 R 下 install.packages('readxl')")

raw <- as.data.frame(readxl::read_excel(xlsx_path), stringsAsFactors = FALSE)
names(raw) <- trimws(names(raw))

.pick <- function(df, cands) {
  hit <- cands[cands %in% names(df)]
  if (!length(hit)) return(NULL)
  df[[hit[1]]]
}
.num <- function(x) {
  if (is.null(x)) return(rep(NA_real_, 0))
  suppressWarnings(as.numeric(gsub(",", "", as.character(x))))
}
.bin01 <- function(x) {
  v <- .num(x)
  v[is.na(v)] <- 0
  as.integer(v %in% c(1L))
}

n <- nrow(raw)
id <- as.character(.pick(raw, c("编号", "id", "ID")) %||% seq_len(n))
pe_event <- .bin01(.pick(raw, c("诊断", "pe_event", "PE")))
diag_gw <- .num(.pick(raw, c("诊断孕周")))
deliv_gw <- .num(.pick(raw, c("分娩孕周")))
# 时间：事件用诊断孕周；删失用分娩孕周；缺失则用 40
pe_time_gw <- ifelse(pe_event == 1L, diag_gw, deliv_gw)
pe_time_gw[is.na(pe_time_gw) | pe_time_gw <= 0] <- 40
# 竞争：未发生 PE 者在分娩记竞争事件（妊娠可操作近似；非原文 non-CVD 死亡）
delivery_no_pe <- as.integer(pe_event == 0L)
delivery_no_pe_time <- ifelse(delivery_no_pe == 1L, deliv_gw, NA_real_)
delivery_no_pe_time[delivery_no_pe == 1L & (is.na(delivery_no_pe_time) | delivery_no_pe_time <= 0)] <-
  pe_time_gw[delivery_no_pe == 1L & (is.na(delivery_no_pe_time) | delivery_no_pe_time <= 0)]

wave_map <- list(
  SII = c("SII-1", "SII-2", "SII-3"),
  NLR = c("NLR-1", "NLR-2", "NLR-3"),
  PLR = c("PLR-1", "PLR-2", "PLR-3"),
  LY  = c("LY-1", "LY-2", "LY-3"),
  NE  = c("NE-1", "NE-2", "NE-3"),
  PLT = c("PLT-1", "PLT_2", "PLT-3"),
  HCT = c("HCT", "HCT-2", "HCT_3"),
  MPV = c("MPV-1", "MPV-2", "MPV_3")
)

master <- data.frame(
  id = id,
  Age = .num(.pick(raw, c("年龄", "Age"))),
  Primiparity = .bin01(.pick(raw, c("初产"))),
  Parity = .num(.pick(raw, c("产次"))),
  Gravidity = .num(.pick(raw, c("孕次"))),
  Aspirin = .bin01(.pick(raw, c("口服阿司匹林"))),
  Aspirin_adherence = .bin01(.pick(raw, c("规律口服"))),
  BMI = .num(.pick(raw, c("BMI"))),
  Obesity = .bin01(.pick(raw, c("肥胖"))),
  Advanced_age = .bin01(.pick(raw, c("高龄"))),
  Chronic_HTN = .bin01(.pick(raw, c("慢性高血压"))),
  Pregestational_DM = .bin01(.pick(raw, c("孕前糖尿病"))),
  CKD_history = .bin01(.pick(raw, c("慢性肾脏病史"))),
  Autoimmune = .bin01(.pick(raw, c("自身免疫疾病"))),
  Multiple_gestation = .bin01(.pick(raw, c("多胎妊娠"))),
  IVF = .bin01(.pick(raw, c("IVF"))),
  SBP = .num(.pick(raw, c("收缩压"))),
  DBP = .num(.pick(raw, c("舒张压"))),
  MAP = .num(.pick(raw, c("MAP"))),
  Group_ABC = as.character(.pick(raw, c("分组"))),
  History_PE = .bin01(.pick(raw, c("既往PE史"))),
  Family_PE = .bin01(.pick(raw, c("PE家族史"))),
  pe_event = pe_event,
  pe_time_gw = as.numeric(pe_time_gw),
  death_event = delivery_no_pe,           # FG 竞争事件列名（语义=分娩未PE）
  death_time_m = as.numeric(ifelse(delivery_no_pe == 1L, delivery_no_pe_time, pe_time_gw)),
  tvisit_w1 = 12, tvisit_w2 = 26, tvisit_w3 = 33,  # 采血窗中点孕周（S8 近似）
  stringsAsFactors = FALSE
)

for (ix in names(wave_map)) {
  cols <- wave_map[[ix]]
  for (w in seq_along(cols)) {
    cn <- cols[[w]]
    master[[paste0(ix, "_w", w)]] <- if (cn %in% names(raw)) .num(raw[[cn]]) else NA_real_
  }
}

stopifnot(nrow(master) == n, sum(master$pe_event) == sum(pe_event))
out_rds <- file.path(.data_dir, "master_wide.rds")
# config$data$rawdata_obj = "master"
save(master, file = out_rds)

dir.create(file.path(.proj, "Data"), showWarnings = FALSE, recursive = TRUE)
utils::write.csv(master, file.path(.proj, "Data", "master_wide_preview.csv"), row.names = FALSE)

message("Wrote ", out_rds, " n=", nrow(master),
        " PE=", sum(master$pe_event), " (", round(100 * mean(master$pe_event), 1), "%)")
message("SII_w1 miss=", sum(is.na(master$SII_w1)),
        " NLR_w1 miss=", sum(is.na(master$NLR_w1)),
        " PLR_w1 miss=", sum(is.na(master$PLR_w1)))
