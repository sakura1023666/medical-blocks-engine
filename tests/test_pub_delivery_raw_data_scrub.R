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

cat("PASS test_pub_delivery_raw_data_scrub\n")
