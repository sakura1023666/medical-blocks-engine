###############################################################################
# cmm_profile.R — CMM 套路的课题剖面（默认 Liu 2026 CMM；高血压课题覆盖）
# 由 R/ckm_block_helpers.R 在 cmm_metsir_fi_cum.R 之前加载。
###############################################################################

.cmm_profile_env <- new.env(parent = emptyenv())

cmm_default_profile <- function() {
  list(
    active = FALSE,
    outcome = "cmm",
    outcome_short = "CMM",
    outcome_event = "Incident CMM",
    outcome_none = "No incident CMM",
    outcome_plain = "incident cardiometabolic multimorbidity",
    index_id = "METS_IR",
    index_lab = "METS-IR",
    joint_lab = "METS-IR-FI",
    drop_htn_covars = FALSE,
    fi_n_score = 28L,
    fi_miss_max = 5L,
    fi_source_n = 32L,
    multi_index = FALSE,
    per_index_full = FALSE
  )
}

cmm_profile <- function() {
  p <- .cmm_profile_env$profile
  if (is.null(p)) cmm_default_profile() else p
}

cmm_profile_active <- function() isTRUE(cmm_profile()$active)

cmm_index_display_lab <- function(idx) {
  idx <- as.character(idx)[1L]
  map <- c(
    METS_IR = "METS-IR", FI = "FI", METS_IR_FI = "METS-IR-FI",
    TG_HDL_C = "TG/HDL-C", TC_HDL = "TC/HDL-C", HbA1c_HDL_C = "HbA1c/HDL-C",
    hs_CRP_HDL_C = "hs-CRP/HDL-C", UA_CR = "UA/Cr", BUN_Cr = "BUN/Cr",
    NHDL = "non-HDL-C", CRI_II = "CRI-II", AIP_BMI = "AIP-BMI",
    TyG_BMI = "TyG-BMI", AIP_WC = "AIP-WC", AIP_WHtR = "AIP-WHtR",
    TyG_WHtR = "TyG-WHtR", TyG_WC = "TyG-WC", TyG_WWI = "TyG-WWI",
    TyG_ABSI = "TyG-ABSI", METS_VF = "METS-VF", lnRCII = "lnRCII"
  )
  if (idx %in% names(map)) unname(map[[idx]]) else gsub("_", "-", idx, fixed = TRUE)
}

cmm_set_profile <- function(cfg = list(), idx = NULL) {
  cfg <- cfg %||% list()
  if (is.list(cfg$cmm_metsir_fi)) {
    nested <- cfg$cmm_metsir_fi
    if (is.null(idx)) idx <- cfg$incidence$index_var %||% nested$primary_index
    cfg <- nested
  }
  p <- cmm_default_profile()
  if (identical(as.character(cfg$outcome %||% "")[1L], "hypertension") ||
      isTRUE(cfg$htn_profile)) {
    p$active <- TRUE
    p$outcome <- "hypertension"
    p$outcome_short <- "hypertension"
    p$outcome_event <- "Incident hypertension"
    p$outcome_none <- "No incident hypertension"
    p$outcome_plain <- "incident hypertension"
    p$drop_htn_covars <- TRUE
    p$fi_n_score <- 31L
    p$fi_miss_max <- 6L
    p$fi_source_n <- 32L
    p$multi_index <- isTRUE(cfg$multi_index %||% TRUE)
    p$per_index_full <- isTRUE(cfg$per_index_full %||% TRUE)
  }
  idx <- as.character(idx %||% cfg$primary_index %||% p$index_id)[1L]
  if (nzchar(idx) && !idx %in% c("FI", "METS_IR_FI")) {
    p$index_id <- idx
    p$index_lab <- cmm_index_display_lab(idx)
    p$joint_lab <- paste0(p$index_lab, "-FI")
  }
  .cmm_profile_env$profile <- p
  invisible(p)
}

cmm_triple_ids <- function() c("METS_IR", "FI", "METS_IR_FI")

cmm_triple_labs <- function() {
  p <- cmm_profile()
  c(p$index_lab, "FI", p$joint_lab)
}

cmm_relabel <- function(x) {
  if (is.null(x)) return(x)
  if (!cmm_profile_active()) return(x)
  p <- cmm_profile()
  y <- as.character(x)
  y <- gsub("METS-IR-FI", p$joint_lab, y, fixed = TRUE)
  y <- gsub("METS-IR", p$index_lab, y, fixed = TRUE)
  y <- gsub("cumMETS-IR-FI", paste0("cum", p$joint_lab), y, fixed = TRUE)
  y <- gsub("cumMETS-IR", paste0("cum", p$index_lab), y, fixed = TRUE)
  y <- gsub("CumMETS-IR-FI", paste0("Cum", p$joint_lab), y, fixed = TRUE)
  y <- gsub("cardiometabolic multimorbidity", "hypertension", y, fixed = TRUE)
  y <- gsub("Incident CMM", p$outcome_event, y, fixed = TRUE)
  y <- gsub("No incident CMM", p$outcome_none, y, fixed = TRUE)
  y <- gsub("incident CMM", "incident hypertension", y, fixed = TRUE)
  y <- gsub("No CMM", "No hypertension", y, fixed = TRUE)
  y <- gsub("CMM Outcomes", "hypertension outcomes", y, fixed = TRUE)
  y <- gsub("CMM by Wave 3", "hypertension by Wave 3", y, fixed = TRUE)
  y <- gsub("CMM status", "hypertension status", y, fixed = TRUE)
  y <- gsub("binary CMM", "binary hypertension", y, fixed = TRUE)
  y <- gsub("recorded CMM", "recorded hypertension", y, fixed = TRUE)
  y <- gsub("\\bCMM\\b", "hypertension", y)
  if (!is.null(dim(x))) {
    dim(y) <- dim(x)
    dimnames(y) <- dimnames(x)
  } else if (!is.null(names(x))) {
    names(y) <- names(x)
  }
  y
}

cmm_bind_primary_index <- function(d, idx) {
  idx <- as.character(idx)[1L]
  if (!nzchar(idx) || idx %in% c("FI")) return(d)
  w1 <- paste0(idx, "_w1")
  w3 <- paste0(idx, "_w3")
  if (!w1 %in% names(d)) {
    if (identical(idx, "METS_IR") && "metsir_w1" %in% names(d)) {
      d$METS_IR_w1 <- cmm_pick_qc(d, "metsir_w1_qc", "metsir_w1")
      d$METS_IR_w3 <- cmm_pick_qc(d, "metsir_w3_qc", "metsir_w3")
    } else {
      return(d)
    }
  } else {
    d$METS_IR_w1 <- cmm_num(d[[w1]])
    if (w3 %in% names(d)) d$METS_IR_w3 <- cmm_num(d[[w3]])
  }
  d$FI_w1 <- cmm_num(d$FI_w1 %||% d$fi_main_w1)
  d$FI_w3 <- cmm_num(d$FI_w3 %||% d$fi_main_w3)
  d$METS_IR_FI_w1 <- d$METS_IR_w1 * d$FI_w1
  d$METS_IR_FI_w3 <- d$METS_IR_w3 * d$FI_w3
  dt <- cmm_num(d$t_w3) - cmm_num(d$t_w1)
  ok_dt <- is.finite(dt) & dt > 0
  d$cum_METS_IR <- ifelse(ok_dt & is.finite(d$METS_IR_w1) & is.finite(d$METS_IR_w3),
                          ((d$METS_IR_w1 + d$METS_IR_w3) / 2) * dt, NA_real_)
  d$cum_FI <- ifelse(ok_dt & is.finite(d$FI_w1) & is.finite(d$FI_w3),
                     ((d$FI_w1 + d$FI_w3) / 2) * dt, d$cum_FI)
  d$cum_METS_IR_FI <- ifelse(ok_dt & is.finite(d$METS_IR_FI_w1) & is.finite(d$METS_IR_FI_w3),
                             ((d$METS_IR_FI_w1 + d$METS_IR_FI_w3) / 2) * dt, NA_real_)
  d
}

cmm_filter_primary_complete <- function(base, land) {
  base <- base[is.finite(base$METS_IR_w1) & is.finite(base$FI_w1), , drop = FALSE]
  land <- land[is.finite(land$METS_IR_w1) & is.finite(land$METS_IR_w3) &
                 is.finite(land$FI_w1) & is.finite(land$FI_w3) &
                 is.finite(land$cum_METS_IR_FI), , drop = FALSE]
  list(base = base, land = land)
}

cmm_htn_flag_overlay <- function(d) {
  if (!cmm_profile_active() || !identical(cmm_profile()$outcome, "hypertension")) return(d)
  if ("flag_htn_w1" %in% names(d)) {
    d$flag_cmm_w1 <- as.integer(cmm_num(d$flag_htn_w1) == 1)
  } else if ("htn_w1" %in% names(d)) {
    d$flag_cmm_w1 <- as.integer(cmm_num(d$htn_w1) == 1)
  }
  if ("htn_w1" %in% names(d)) {
    d$flag_insuff_literal <- as.integer(is.na(cmm_num(d$htn_w1)))
  }
  if ("htn_first_wave" %in% names(d)) d$cmm_first_wave <- cmm_num(d$htn_first_wave)
  d
}
