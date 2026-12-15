#!/usr/bin/env Rscript
# UV (P<0.05) → VIF → 按决策树分层写入 M3/M4
#   Rscript run/trajectory_incidence/resolve_pe_aspirin_covariates.R
# 产出: <project>/Data/model_sets_uv_vif.rds（供 config 启动时加载）

`%||%` <- function(a, b) if (is.null(a)) b else a

.root <- {
  ca <- commandArgs(trailingOnly = FALSE)
  f <- grep("^--file=", ca, value = TRUE)
  if (length(f)) normalizePath(file.path(dirname(sub("^--file=", "", f[1])), "..", ".."))
  else getwd()
}
setwd(.root)
source(file.path(.root, "R/utils.R"))

.proj <- NULL
for (p in c(
  "G:/02block_result/27_eclampsia/Trajectory_incidence_42402573",
  "\\\\192.168.68.133\\02block_result\\27_eclampsia\\Trajectory_incidence_42402573",
  "/mnt/g/02block_result/27_eclampsia/Trajectory_incidence_42402573"
)) {
  if (dir.exists(p)) { .proj <- normalizePath(p, winslash = "/", mustWork = FALSE); break }
}
if (is.null(.proj)) stop("缺课题目录")
.rds <- file.path(.proj, "data", "master_wide.rds")
if (!file.exists(.rds)) {
  message("master 不存在，先跑 prepare…")
  source(file.path(.root, "run/trajectory_incidence/prepare_pe_aspirin_master.R"), local = TRUE)
}
e <- new.env(parent = emptyenv()); load(.rds, envir = e)
df <- as.data.frame(e$master)

y <- as.integer(df$pe_event)
pool <- c("Aspirin", "Aspirin_adherence", "BMI", "Obesity",
          "Chronic_HTN", "Pregestational_DM", "CKD_history",
          "Autoimmune", "Multiple_gestation", "IVF", "MAP")
pool <- pool[pool %in% names(df)]
tier_m3 <- c("Chronic_HTN", "Pregestational_DM", "CKD_history",
             "Autoimmune", "Multiple_gestation", "IVF")
tier_m4 <- c("Aspirin", "Aspirin_adherence", "Obesity", "BMI", "MAP")

uv_pass <- character(0)
uv_tab <- list()
for (v in pool) {
  x <- df[[v]]
  ok <- !is.na(y) & !is.na(x)
  if (sum(ok) < 30L) next
  fit <- tryCatch(
    stats::glm(y[ok] ~ x[ok], family = stats::binomial()),
    error = function(e) NULL
  )
  if (is.null(fit)) next
  sm <- summary(fit)$coefficients
  if (nrow(sm) < 2) next
  p <- sm[2, 4]
  uv_tab[[v]] <- data.frame(var = v, p = p, pass = is.finite(p) && p < 0.05)
  if (is.finite(p) && p < 0.05) uv_pass <- c(uv_pass, v)
}
uv_df <- if (length(uv_tab)) do.call(rbind, uv_tab) else data.frame()

vif_pass <- uv_pass
if (length(uv_pass) >= 2L && requireNamespace("car", quietly = TRUE)) {
  fml <- stats::as.formula(paste("pe_event ~", paste(uv_pass, collapse = " + ")))
  d2 <- df[, c("pe_event", uv_pass), drop = FALSE]
  d2 <- d2[stats::complete.cases(d2), , drop = FALSE]
  if (nrow(d2) >= 40L) {
    fit2 <- tryCatch(stats::glm(fml, data = d2, family = stats::binomial()), error = function(e) NULL)
    if (!is.null(fit2)) {
      vv <- tryCatch(car::vif(fit2), error = function(e) NULL)
      if (!is.null(vv)) {
        # 迭代剔 VIF>5
        cur <- uv_pass
        repeat {
          if (length(cur) < 2L) break
          f2 <- stats::as.formula(paste("pe_event ~", paste(cur, collapse = " + ")))
          g2 <- tryCatch(stats::glm(f2, data = d2, family = stats::binomial()), error = function(e) NULL)
          if (is.null(g2)) break
          vf <- tryCatch(car::vif(g2), error = function(e) NULL)
          if (is.null(vf)) break
          if (is.matrix(vf)) vf <- vf[, 1]
          vf <- as.numeric(vf); names(vf) <- cur
          if (all(vf <= 5, na.rm = TRUE)) break
          drop <- names(which.max(vf))
          cur <- setdiff(cur, drop)
          message("VIF drop: ", drop)
        }
        vif_pass <- cur
      }
    }
  }
} else if (length(uv_pass) >= 2L) {
  message("未安装 car::vif，UV 通过集直接进模（建议 install.packages('car')）")
}

m1 <- character(0)
m2 <- c("Age", "Primiparity")
m2 <- m2[m2 %in% names(df)]
m3_extra <- intersect(vif_pass, tier_m3)
m4_extra <- intersect(vif_pass, tier_m4)
# 通过但不在 tier 的尾巴并进 M4
orphan <- setdiff(vif_pass, c(tier_m3, tier_m4))
m4_extra <- unique(c(m4_extra, orphan))
m3 <- unique(c(m2, m3_extra))
m4 <- unique(c(m3, m4_extra))

ms <- list(model1 = m1, model2 = m2, model3 = m3, model4 = m4)
dir.create(file.path(.proj, "Data"), showWarnings = FALSE, recursive = TRUE)
saveRDS(ms, file.path(.proj, "Data", "model_sets_uv_vif.rds"))
if (nrow(uv_df)) utils::write.csv(uv_df, file.path(.proj, "Data", "uv_covariate_screen.csv"), row.names = FALSE)

message("UV pass: ", paste(uv_pass, collapse = ", "))
message("VIF pass: ", paste(vif_pass, collapse = ", "))
message("model3: ", paste(m3, collapse = " + "))
message("model4: ", paste(m4, collapse = " + "))
message("Wrote ", file.path(.proj, "Data", "model_sets_uv_vif.rds"))
