###############################################################################
# kmeans_elbow_bivar — 二维 k-means + elbow；Class 语义锚定
###############################################################################

block_kmeans_elbow_bivar <- function(ctx, ...) {
  root <- ctx$config$project$root %||% getwd()
  source(file.path(root, "Blocks/76_cum_egdr_kmeans_ckm_full/00common_ckm_helpers.R"), local = FALSE)
  .ckm76_source_helpers(root)
  bl <- ctx$config$cum_egdr_kmeans %||% list()
  idx <- ctx$config$incidence$index_var %||% "eGDR"
  data <- ctx$data$imputed %||% ctx$data$cleaned %||% ctx$data$raw
  if (is.null(data)) stop("kmeans_elbow_bivar: 无数据", call. = FALSE)

  out_dir <- file.path(ctx$config$project$output_dir %||% "Output", "by_index", idx, "Figures")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  tab_dir <- file.path(ctx$config$project$output_dir %||% "Output", "by_index", idx, "Tables")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

  if (!ckm_stroke_is_full_depth(idx, bl)) {
    cli::cli_alert_info("kmeans_elbow_bivar: {idx} 跳过")
    ctx$results$kmeans_elbow_bivar <- list(skipped = TRUE)
    return(ctx)
  }
  n_waves <- as.integer(bl$n_exposure_waves %||% ctx$results$cum_exposure_n_waves %||% 2L)[1L]
  if (!is.finite(n_waves) || n_waves < 2L) n_waves <- 2L
  t_names <- paste0("eGDR_t", seq_len(n_waves))
  # 若配置了 4 波但列不全，回退到有的 eGDR_t*
  have <- t_names[t_names %in% names(data)]
  if (length(have) < 2L) {
    stop("缺少 eGDR_t1/eGDR_t2（或多波 eGDR_t*）", call. = FALSE)
  }
  if (length(have) < n_waves) {
    cli::cli_alert_warning(
      "kmeans: 配置 n_exposure_waves={n_waves} 但仅有 {length(have)} 列，按现有列拟合"
    )
  }
  mat <- do.call(cbind, lapply(have, function(cn) as.numeric(data[[cn]])))
  colnames(mat) <- paste0("t", seq_len(ncol(mat)))
  n_waves <- ncol(mat)

  # 外验模式：固定发现队列中心，跳过本库重拟合
  fc_path <- bl$fixed_centers_csv %||% ""
  if (nzchar(as.character(fc_path)[1L])) {
    centers <- ckm_stroke_read_fixed_centers_csv(fc_path)
    cls <- ckm_stroke_kmeans_assign_centers(mat, centers)
    data$eGDR_Class <- cls
    data$Subphenotype <- cls
    k_use <- nrow(centers)
    utils::write.csv(
      data.frame(class = rownames(centers), t1 = centers[, 1], t2 = centers[, 2],
                 stringsAsFactors = FALSE),
      file.path(tab_dir, "Kmeans_fixed_centers_used.csv"), row.names = FALSE
    )
    # 外验仍写占位 elbow 表，标明 fixed_assign
    utils::write.csv(
      data.frame(
        k = k_use, WCSS = NA_real_, chosen_k = k_use,
        auto_elbow = NA_integer_, visual_cap = NA_integer_,
        mode = "fixed_centers_assign",
        centers_csv = as.character(fc_path)[1L]
      ),
      file.path(tab_dir, "Kmeans_elbow_WCSS.csv"), row.names = FALSE
    )
    ctx$data$cleaned <- data
    if (!is.null(ctx$data$imputed)) ctx$data$imputed <- data
    ctx$results$kmeans_elbow_bivar <- list(
      k = k_use, elbow = NA_integer_, mode = "fixed_centers_assign",
      centers_csv = as.character(fc_path)[1L],
      nclass = table(cls, useNA = "ifany")
    )
    cli::cli_alert_success(
      "k-means 外验固定中心分配: k={k_use}; nclass={paste(names(table(cls)), as.integer(table(cls)), collapse=', ')}"
    )
    return(ctx)
  }

  el <- ckm_stroke_kmeans_elbow(
    mat, k_max = as.integer(bl$k_max %||% 10L),
    seed = as.integer(bl$seed %||% 2026L),
    nstart = as.integer(bl$nstart %||% 25L)
  )
  # 选 k：force_k_by_index[[index]] > force_k > 肘部自动；肘点 > elbow_visual_cap 则目视取 cap
  k_auto <- as.integer(el$elbow_k %||% 4L)
  k_by <- bl$force_k_by_index
  k_ix <- if (is.list(k_by) && length(k_by)) k_by[[idx]] else NULL
  if (!is.null(k_ix) && is.finite(as.numeric(k_ix)[1L])) {
    k_use <- as.integer(k_ix)[1L]
    cli::cli_alert_info("kmeans: force_k_by_index[{idx}] = {k_use}")
  } else if (!is.null(bl$force_k) && is.finite(as.numeric(bl$force_k)[1L])) {
    k_use <- as.integer(bl$force_k)[1L]
  } else {
    k_use <- k_auto
    cap <- bl$elbow_visual_cap
    if (!is.null(cap) && is.finite(as.numeric(cap)[1L]) && k_use > as.integer(cap)[1L]) {
      cli::cli_alert_info(
        "肘点自动 k={k_auto} > visual_cap={as.integer(cap)[1L]} → 目视取 k={as.integer(cap)[1L]}（对齐原文）"
      )
      k_use <- as.integer(cap)[1L]
    }
  }

  fit <- ckm_stroke_kmeans_fit(mat, k = k_use, seed = bl$seed %||% 2026L, nstart = bl$nstart %||% 25L)
  # 语义锚定仍用首波 vs 末波均值/变化；丢掉未出现的水平（k=3 时无 Rapid_decrease）
  t_first <- mat[, 1L]
  t_last <- mat[, ncol(mat)]
  cls <- ckm_stroke_anchor_classes(fit$cluster, t_first, t_last)
  cls <- factor(as.character(cls), levels = intersect(
    c("Persistent_low", "Moderate_high_stable", "Stable_high", "Rapid_decrease"),
    unique(as.character(stats::na.omit(cls)))
  ))
  data$eGDR_Class <- cls
  data$Subphenotype <- cls

  # 发现队列：落盘语义类中心，供外验固定分配
  if (!is.null(fit$centers)) {
    cen_sem <- ckm_stroke_centers_by_semantic(fit$centers, fit$cluster, cls)
    cen_df <- data.frame(class = rownames(cen_sem), stringsAsFactors = FALSE)
    for (j in seq_len(ncol(cen_sem))) {
      cen_df[[paste0("t", j)]] <- cen_sem[, j]
    }
    utils::write.csv(cen_df, file.path(tab_dir, "Kmeans_semantic_centers.csv"), row.names = FALSE)
  }
  # 多波时草稿 Fig2 仍读 t1/t2：把 t2 指到末波，便于画首→末轨迹
  if (n_waves > 2L) {
    data$eGDR_t2_mid <- as.numeric(data$eGDR_t2)
    data$eGDR_t2 <- as.numeric(t_last)
  }

  # Elbow 图
  pdf(file.path(out_dir, "Figure 2A. Elbow method WCSS.pdf"), width = 5, height = 4)
  plot(seq_along(el$wcss), el$wcss, type = "b", xlab = "k", ylab = "WCSS",
       main = sprintf("Elbow (chosen=%s, auto=%s)", k_use, el$elbow_k))
  abline(v = k_use, lty = 2, col = "red")
  dev.off()

  utils::write.csv(
    data.frame(
      k = seq_along(el$wcss), WCSS = el$wcss,
      chosen_k = k_use, auto_elbow = el$elbow_k,
      visual_cap = as.integer(bl$elbow_visual_cap %||% NA_integer_)[1L]
    ),
    file.path(tab_dir, "Kmeans_elbow_WCSS.csv"), row.names = FALSE
  )

  ctx$data$cleaned <- data
  if (!is.null(ctx$data$imputed)) ctx$data$imputed <- data
  ctx$results$kmeans_elbow_bivar <- list(
    k = k_use, elbow = el$elbow_k,
    visual_cap = bl$elbow_visual_cap %||% NULL,
    nclass = table(cls, useNA = "ifany")
  )
  cli::cli_alert_success("k-means 完成: k={k_use} (auto_elbow={el$elbow_k})")
  ctx
}

register_block("kmeans_elbow_bivar", block_kmeans_elbow_bivar, "二维kmeans+elbow+Class锚定")
