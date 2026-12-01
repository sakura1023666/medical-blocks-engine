# 薄封装：Rubin Cox 已迁入引擎 R/pv2_mi_cox.R
.engine <- if (dir.exists("E:/01block/01Block-new-Final")) {
  "E:/01block/01Block-new-Final"
} else {
  "/mnt/e/01block/01Block-new-Final"
}
source(file.path(.engine, "R/pv2_mi_cox.R"), local = FALSE)
