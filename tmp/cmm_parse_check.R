files <- c(
  "E:/01block/01Block-new-Final/R/cmm_metsir_fi_cum.R",
  "E:/01block/01Block-new-Final/Blocks/02_data_clean/10block_cmm_charls_ingest.R",
  "E:/01block/01Block-new-Final/Blocks/85_pub_export/04block_cmm_pub_finalize.R"
)
for (f in files) {
  parse(f)
  cat("PARSE_OK", f, "\n")
}
source("E:/01block/01Block-new-Final/R/cmm_metsir_fi_cum.R")
stopifnot(exists("cmm_scale_pdf_max_edge"))
stopifnot(exists("cmm_fig2_bar_md_lines"))
cat("SOURCE_OK\n")
