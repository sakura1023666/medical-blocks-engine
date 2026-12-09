`%||%` <- function(a,b) if (is.null(a)) b else a
ck <- "G:/02block_result/68_Hashimoto's Thyroiditis/environment_v2_42248383/checkpoints/_side_n696/main"
# assemble attrition
obj <- readRDS(file.path(ck, "hashimoto_env_assemble.rds"))
ctx <- obj$ctx
ar <- ctx$results$attrition
if (is.data.frame(ar)) {
  print(ar[, intersect(names(ar), c("label","n","n_start","n_excluded","exclude_label","step")), drop=FALSE])
} else if (!is.null(ar$log)) {
  lg <- ar$log
  print(data.frame(label=lg$label, n=lg$n, excluded=lg$meta$n_excluded, excl=lg$meta$exclude_label))
} else {
  str(ar, max.level=2)
}
ro <- readRDS(file.path(ck,"remove_outliers.rds"))$ctx
d <- ro$data$imputed %||% ro$data$cleaned
cat("analytic n=", nrow(d), " events=", sum(trimws(as.character(d$DN)) %in% c("Hashimoto","1")), "\n")
# attrition from remove_outliers?
ar2 <- ro$results$attrition_flowchart_rows %||% ro$results$attrition
if (!is.null(ar2)) {
  cat("--- remove_outliers attrition ---\n")
  print(utils::head(as.data.frame(ar2), 30))
}
