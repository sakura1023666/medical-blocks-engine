# NHANES environmental lab → subsample weight (by cycle + chemical family)
# CDC codebooks (2011–2012 / G):
#   UVOC_G (urine VOC metabolites), PAH_G, UAS_G, UHM_G → WTSA2YR
#   VOCMWB_G (blood VOC) → WTSVOC2Y  （勿用于尿 VOC 代谢物）

nhanes_env_family_weight_map <- function(cycle = "2011-2012") {
  cy <- as.character(cycle)[1L]
  if (cy %in% c("2011-2012", "G", "2011_2012")) {
    return(list(
      "Volatile organic compound Metabolites" = "WTSA2YR",
      "Polycyclic Aromatic Hydrocarbons" = "WTSA2YR",
      "Arsenics - Speciated" = "WTSA2YR",
      "Metals" = "WTSA2YR",
      "Acrylamide & Glycidamide" = "WTSA2YR",
      "Aromatic Amines" = "WTSA2YR"
    ))
  }
  # 其它周期：尿 VOC 常有专用 WTSVOC2Y；金属/砷/PAH 仍多走 subsample A/C
  list(
    "Volatile organic compound Metabolites" = "WTSVOC2Y",
    "Polycyclic Aromatic Hydrocarbons" = "WTSA2YR",
    "Arsenics - Speciated" = "WTSA2YR",
    "Metals" = "WTSC2YR",
    "Acrylamide & Glycidamide" = "WTSA2YR",
    "Aromatic Amines" = "WTSA2YR"
  )
}

nhanes_env_label_family_table <- function(code_path = NULL, code_df = NULL) {
  if (is.null(code_df)) {
    if (is.null(code_path) || !file.exists(code_path)) {
      stop("nhanes_env_label_family_table: need code_df or code_path", call. = FALSE)
    }
    e <- new.env(parent = emptyenv())
    load(code_path, envir = e)
    code_df <- NULL
    for (nm in ls(e, all.names = TRUE)) {
      x <- e[[nm]]
      if (is.data.frame(x) && all(c("Family", "Labels") %in% names(x))) {
        code_df <- x
        break
      }
    }
    if (is.null(code_df)) stop("Envrioment_code 缺少 Family/Labels", call. = FALSE)
  }
  out <- unique(code_df[, c("Labels", "Family", "Exposure"), drop = FALSE])
  names(out)[names(out) == "Labels"] <- "Exposure_code"
  out
}

nhanes_env_weight_for_exposure <- function(exposure_codes,
                                           family_table,
                                           cycle = "2011-2012",
                                           fallback = "WTSA2YR") {
  map <- nhanes_env_family_weight_map(cycle)
  fam <- setNames(as.character(family_table$Family), as.character(family_table$Exposure_code))
  vapply(as.character(exposure_codes), function(v) {
    f <- unname(fam[[v]])
    if (is.null(f) || !nzchar(f) || is.na(f)) return(as.character(fallback)[1L])
    w <- map[[f]]
    if (is.null(w) || !nzchar(w)) as.character(fallback)[1L] else as.character(w)[1L]
  }, character(1))
}

#' Ensure analysis frame has baseline subsample weights (SEQN/ID merge).
nhanes_env_attach_subsample_weights <- function(dat,
                                                baseline_path,
                                                weight_cols = c("WTSA2YR", "WTSVOC2Y", "WTSC2YR", "WTSB2YR", "WTMEC2YR")) {
  if (is.null(baseline_path) || !file.exists(baseline_path)) {
    return(dat)
  }
  e <- new.env(parent = emptyenv())
  load(baseline_path, envir = e)
  b <- NULL
  for (nm in ls(e, all.names = TRUE)) {
    x <- e[[nm]]
    if (is.data.frame(x) && nrow(x) > 100L) {
      b <- x
      break
    }
  }
  if (is.null(b)) return(dat)
  if (!"SEQN" %in% names(b) && "ID" %in% names(b)) {
    b$SEQN <- suppressWarnings(as.numeric(as.character(b$ID)))
  }
  if (!"SEQN" %in% names(dat) && "ID" %in% names(dat)) {
    dat$SEQN <- suppressWarnings(as.numeric(as.character(dat$ID)))
  }
  if (!"SEQN" %in% names(dat) || !"SEQN" %in% names(b)) return(dat)
  keep <- unique(c("SEQN", intersect(weight_cols, names(b))))
  b2 <- b[, keep, drop = FALSE]
  b2 <- b2[is.finite(b2$SEQN) & !duplicated(b2$SEQN), , drop = FALSE]
  for (w in setdiff(keep, "SEQN")) {
    # prefer non-missing baseline value when analysis frame is NA/0
    if (!w %in% names(dat)) {
      dat[[w]] <- NA_real_
    }
  }
  m <- merge(dat, b2, by = "SEQN", all.x = TRUE, suffixes = c("", "_base"))
  for (w in setdiff(keep, "SEQN")) {
    wb <- paste0(w, "_base")
    if (wb %in% names(m)) {
      cur <- suppressWarnings(as.numeric(m[[w]]))
      alt <- suppressWarnings(as.numeric(m[[wb]]))
      use_alt <- (!is.finite(cur) | cur <= 0) & is.finite(alt) & alt > 0
      cur[use_alt] <- alt[use_alt]
      m[[w]] <- cur
      m[[wb]] <- NULL
    }
  }
  m
}
