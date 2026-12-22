# Flowchart_attrition 不得进入交付 Data/ 原始数据
root <- Sys.getenv("MEDICAL_BLOCKS_ROOT", unset = "")
if (!nzchar(root) || !dir.exists(file.path(root, "R"))) {
  root <- normalizePath("..", winslash = "/", mustWork = FALSE)
}
if (!dir.exists(file.path(root, "R"))) {
  root <- "/mnt/e/01block/01Block-new-Final"
}
source(file.path(root, "R/utils.R"), local = FALSE)
source(file.path(root, "R/pub_delivery_prune.R"), local = FALSE)

stopifnot(isTRUE(pub_delivery_is_forbidden_raw_data_file("Flowchart_attrition_WWI_dual.csv")))
stopifnot(isTRUE(pub_delivery_is_forbidden_raw_data_file("Flowchart_attrition.csv")))
stopifnot(!isTRUE(pub_delivery_is_forbidden_raw_data_file("NHANES_cataract_DN_all.csv")))

td <- tempfile("rawscrub_")
dir.create(td)
on.exit(unlink(td, recursive = TRUE), add = TRUE)
data_dir <- file.path(td, "Data")
dir.create(data_dir)
writeLines("keep", file.path(data_dir, "baseline.csv"))
writeLines("ledger", file.path(data_dir, "Flowchart_attrition_WWI_dual.csv"))
nested <- file.path(data_dir, "nested")
dir.create(nested)
writeLines("ledger2", file.path(nested, "Flowchart_attrition.csv"))

removed <- pub_delivery_scrub_delivery_raw_data(td)
stopifnot(file.exists(file.path(data_dir, "baseline.csv")))
stopifnot(!file.exists(file.path(data_dir, "Flowchart_attrition_WWI_dual.csv")))
stopifnot(!file.exists(file.path(nested, "Flowchart_attrition.csv")))
stopifnot(length(removed) == 2L)

# ensure：课题 Data 若误含纳排表，同步后仍不得出现在交付 Data
proj <- tempfile("rawscrub_proj_")
dir.create(file.path(proj, "Data"), recursive = TRUE)
writeLines("keep", file.path(proj, "Data", "baseline.csv"))
writeLines("ledger", file.path(proj, "Data", "Flowchart_attrition_prepare.csv"))
deliv <- tempfile("rawscrub_deliv_")
dir.create(deliv)
on.exit(unlink(c(proj, deliv), recursive = TRUE), add = TRUE)
pub_delivery_ensure_project_assets(deliv, project_root = proj)
stopifnot(file.exists(file.path(deliv, "Data", "baseline.csv")))
stopifnot(!file.exists(file.path(deliv, "Data", "Flowchart_attrition_prepare.csv")))

# 单指标交付不得留下整批 index_28d
batch <- tempfile("idxscrub_")
deliv2 <- file.path(batch, "【success】GAR")
dir.create(file.path(deliv2, "Data", "mimic", "index_28d"), recursive = TRUE)
writeLines("gar", file.path(deliv2, "Data", "mimic", "index_28d", "12_GAR.RData"))
writeLines("tyg", file.path(deliv2, "Data", "mimic", "index_28d", "12_TyG.RData"))
writeLines("ac", file.path(deliv2, "Data", "mimic", "index_28d", "12_AC.RData"))
on.exit(unlink(batch, recursive = TRUE), add = TRUE)
moved_idx <- pub_delivery_scrub_foreign_batch_indices(deliv2, archive = TRUE)
stopifnot(file.exists(file.path(deliv2, "Data", "mimic", "index_28d", "12_GAR.RData")))
stopifnot(!file.exists(file.path(deliv2, "Data", "mimic", "index_28d", "12_TyG.RData")))
stopifnot(!file.exists(file.path(deliv2, "Data", "mimic", "index_28d", "12_AC.RData")))
stopifnot(length(moved_idx) == 2L)

# 交付 Data 子目录若链回课题源目录，同步不得把源文件截成 0 字节
proj2 <- tempfile("symlink_proj_")
src_m <- file.path(proj2, "data", "mimic")
dir.create(src_m, recursive = TRUE)
src_file <- file.path(src_m, "MIMIC_ICU_survival.csv")
writeLines(c("stay_id,x", "1,keep-source"), src_file)
src_sz <- file.info(src_file)$size
deliv3 <- tempfile("symlink_deliv_")
dir.create(file.path(deliv3, "Data"), recursive = TRUE)
# 模拟旧交付：Data/MIMIC -> 课题 data/mimic
file.symlink(normalizePath(src_m, winslash = "/", mustWork = TRUE), file.path(deliv3, "Data", "MIMIC"))
on.exit(unlink(c(proj2, deliv3), recursive = TRUE), add = TRUE)
pub_delivery_ensure_project_assets(deliv3, project_root = proj2)
stopifnot(file.info(src_file)$size == src_sz)
stopifnot(identical(readLines(src_file), c("stay_id,x", "1,keep-source")))
stopifnot(!nzchar(Sys.readlink(file.path(deliv3, "Data", "mimic"))))
stopifnot(file.exists(file.path(deliv3, "Data", "mimic", "MIMIC_ICU_survival.csv")))
stopifnot(file.info(file.path(deliv3, "Data", "mimic", "MIMIC_ICU_survival.csv"))$size == src_sz)

# 即使仍残留指向源目录的链接，外源指标清理也不得删除课题源文件
deliv4 <- tempfile("symlink_scrub_")
dir.create(file.path(deliv4, "【success】eGFR", "Data"), recursive = TRUE)
writeLines("egfr", file.path(src_m, "12_eGFR.RData"))
writeLines("sodium", file.path(src_m, "12_Sodium.RData"))
file.symlink(normalizePath(src_m, winslash = "/", mustWork = TRUE),
             file.path(deliv4, "【success】eGFR", "Data", "mimic"))
moved_link <- pub_delivery_scrub_foreign_batch_indices(
  file.path(deliv4, "【success】eGFR"), archive = TRUE
)
stopifnot(file.exists(file.path(src_m, "12_Sodium.RData")))
stopifnot(file.exists(file.path(src_m, "12_eGFR.RData")))
stopifnot(length(moved_link) == 0L)
unlink(deliv4, recursive = TRUE)

cat("PASS test_pub_delivery_raw_data_scrub\n")
