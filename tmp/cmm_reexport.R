root <- "E:/01block/01Block-new-Final"
setwd(root)
source(file.path(root, "R/utils.R"))
source(file.path(root, "R/ckm_block_helpers.R"))
.ckm76_source_helpers(root)
source(file.path(root, "R/pub_figure_export.R"))
source(file.path(root, "R/pub_xlsx_surgical.R"))
source(file.path(root, "R/attrition_log.R"))
source(file.path(root, "Blocks/85_pub_export/04block_cmm_pub_finalize.R"))
cfg_path <- "G:/02block_result/71_CMM/cum_egdr_kmeans_v2/configs/config_cum_kmeans_cmm_metsir_fi_batch.R"
source(cfg_path)
ctx <- list(config = config, results = list())
ctx <- block_cmm_project_finalize(ctx)
cat("finalize done\n")
