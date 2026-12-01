# 薄封装：CHARLS 随访算法已迁入引擎 R/charls_followup.R
.engine <- if (dir.exists("E:/01block/01Block-new-Final")) {
  "E:/01block/01Block-new-Final"
} else {
  "/mnt/e/01block/01Block-new-Final"
}
source(file.path(.engine, "R/charls_followup.R"), local = FALSE)
