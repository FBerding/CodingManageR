# This file is part of the R package "CodingManageR".
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License version 3 as published by
# the Free Software Foundation.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>

# Note: This file was generated with the assistance of AI.

# ==============================================================================
# DEVELOPMENT RELIABILITY METRICS ENGINE (utils_reliability_sessions_metrics.R)
# ==============================================================================

# Note: This file was generated with the assistance of AI.

# ==============================================================================
# MULTI-RATER RELIABILITY SESSIONS: PSYCHOMETRIC ENGINE & DATABASE OPERATIONS
# ==============================================================================
# Supports gold-standard-free category quality assessment across identical
# randomly sampled text sets rated sequentially (SQLite) or concurrently
# (MySQL/MariaDB) by two or more independent coders.
# ==============================================================================

#' Safely Coerce a Scalar to Rounded Numeric or `NA_real_`
#'
#' @param x Value to coerce.
#' @param digits Integer decimal places.
#' @return Numeric scalar or `NA_real_`.
#' @keywords internal
#' @noRd
safe_round_num <- function(x, digits = 3L) {
  val <- suppressWarnings(as.numeric(x)[1])
  if (length(val) == 0L || is.na(val) || !is.finite(val)) {
    return(NA_real_)
  }
  round(val, digits)
}

#' Extract `avg_iota2` and `iota_index` from an `iotarelr::compute_iota2()` Object
#'
#' Defensively handles list slot naming variations across `iotarelr` releases.
#'
#' @param res Return object from `iotarelr::compute_iota2()`.
#' @return Named list with `avg_iota2` and `iota_index` (numeric or `NA_real_`).
#' @keywords internal
#' @noRd
extract_iota2_summary <- function(res) {
  out <- list(avg_iota2 = NA_real_, iota_index = NA_real_)
  if (!is.list(res)) return(out)

  cat_lvl <- res$categorical_level
  if (is.null(cat_lvl)) cat_lvl <- res$estimates_categorical_level

  if (is.list(cat_lvl)) {
    if (!is.null(cat_lvl$average_iota)) {
      out$avg_iota2 <- safe_round_num(cat_lvl$average_iota, 3L)
    } else if (is.list(cat_lvl$raw_estimates) && !is.null(cat_lvl$raw_estimates$iota)) {
      iota_vec <- suppressWarnings(as.numeric(cat_lvl$raw_estimates$iota))
      iota_vec <- iota_vec[is.finite(iota_vec)]
      if (length(iota_vec) > 0L) {
        out$avg_iota2 <- safe_round_num(mean(iota_vec), 3L)
      }
    } else if (!is.null(cat_lvl$iota)) {
      iota_vec <- suppressWarnings(as.numeric(cat_lvl$iota))
      iota_vec <- iota_vec[is.finite(iota_vec)]
      if (length(iota_vec) > 0L) {
        out$avg_iota2 <- safe_round_num(mean(iota_vec), 3L)
      }
    }
  }

  scale_lvl <- res$scale_level
  if (is.null(scale_lvl)) scale_lvl <- res$estimates_scale_level

  if (is.list(scale_lvl)) {
    if (!is.null(scale_lvl$iota_index)) {
      out$iota_index <- safe_round_num(scale_lvl$iota_index, 3L)
    } else if (!is.null(scale_lvl$iota_index_dyn2)) {
      out$iota_index <- safe_round_num(scale_lvl$iota_index_dyn2, 3L)
    }
  }

  out
}

#' Compute Multi-Rater Inter-Coder Reliability Metrics (No Gold Standard)
#'
#' Computes established multi-rater inter-coder reliability coefficients across
#' two or more independent coders who rated the same set of coding units
#' (rows = texts, columns = coders). Missing values (`NA`) are handled
#' natively by Krippendorff's alpha, Gwet's AC1/AC2, and generalized Fleiss'
#' kappa; Kendall's W and Iota2 (`iotarelr::compute_iota2()`) are computed on
#' complete rows rated by all coders.
#'
#' Returns `NULL` whenever fewer than 2 coders have submitted ratings or fewer
#' than 2 texts have overlapping ratings from at least 2 coders.
#'
#' @param rating_matrix Numeric or integer matrix (or `data.frame`) with coding
#'   units in rows and coders in columns.
#' @param max_val Integer scalar giving the maximum ordinal scale value (scale
#'   categories `0:max_val`).
#'
#' @return `NULL` if fewer than 2 active raters or fewer than 2 overlapping
#'   items exist; otherwise a named list containing `n_raters`,
#'   `n_complete_raters`, `n_common_items`, `agreement_pct`, `fleiss_kappa`,
#'   `alpha_nominal`, `alpha_ordinal`, `gwet_ac1`, `gwet_ac2_quadratic`,
#'   `kendall_w`, `avg_iota2`, and `iota_index`.
#'
#' @examples
#' mat <- matrix(c(0, 1, 2, 2, 0, 1, 2, 1, 0, 1, 2, 2), nrow = 4, ncol = 3)
#' compute_multirater_reliability(mat, max_val = 2)
#' @keywords internal
#' @noRd
compute_multirater_reliability <- function(rating_matrix, max_val = 2L) {
  if (is.null(rating_matrix)) return(NULL)
  mat <- as.matrix(rating_matrix)
  if (!is.matrix(mat) || nrow(mat) < 2L || ncol(mat) < 2L) return(NULL)

  storage.mode(mat) <- "numeric"
  # Retain only columns (raters) with at least 1 non-NA rating
  active_cols <- colSums(!is.na(mat)) > 0L
  mat <- mat[, active_cols, drop = FALSE]
  n_raters <- ncol(mat)
  if (n_raters < 2L) return(NULL)

  n_total_items <- nrow(mat)
  n_complete_raters <- sum(colSums(!is.na(mat)) == n_total_items)

  # Keep rows with at least 2 non-NA ratings for pairable calculations
  row_counts <- rowSums(!is.na(mat))
  valid_rows <- row_counts >= 2L
  n_common_items <- sum(valid_rows)
  if (n_common_items < 2L) return(NULL)

  sub_mat <- mat[valid_rows, , drop = FALSE]
  m_u <- rowSums(!is.na(sub_mat))

  max_v <- max(1L, as.integer(max_val))
  cats <- 0:max_v
  Q <- length(cats)

  # Build item x category count matrix N_uc
  n_mat <- matrix(0, nrow = nrow(sub_mat), ncol = Q)
  for (q_idx in seq_len(Q)) {
    n_mat[, q_idx] <- rowSums(sub_mat == cats[q_idx], na.rm = TRUE)
  }

  # 1. Exact pairwise percentage agreement (mean across items with >=2 ratings)
  item_agree_nom <- rowSums(n_mat * (n_mat - 1)) / (m_u * (m_u - 1))
  pa_nom <- mean(item_agree_nom)
  agreement_pct <- safe_round_num(pa_nom * 100, 1L)

  # 2. Fleiss' Kappa (exact Fleiss 1971 on complete items; generalized unequal-m fallback)
  total_ratings <- sum(m_u)
  p_cat_fleiss <- colSums(n_mat) / total_ratings
  pe_fleiss <- sum(p_cat_fleiss^2)
  fleiss_kappa <- if (is.finite(pe_fleiss) && abs(1 - pe_fleiss) > 1e-12) {
    safe_round_num((pa_nom - pe_fleiss) / (1 - pe_fleiss), 3L)
  } else {
    NA_real_
  }

  # 3. Krippendorff's Alpha (Nominal & Ordinal) via coincidence matrix (Krippendorff 2004, 2011)
  O_mat <- matrix(0, nrow = Q, ncol = Q)
  for (u in seq_len(nrow(n_mat))) {
    nu <- n_mat[u, ]
    mu <- m_u[u]
    if (mu >= 2) {
      # O_ck += n_uc * (n_uk - delta_ck) / (mu - 1)
      outer_u <- tcrossprod(nu)
      diag(outer_u) <- nu * (nu - 1)
      O_mat <- O_mat + outer_u / (mu - 1)
    }
  }

  n_c <- rowSums(O_mat)
  n_pairable <- sum(n_c)

  alpha_nominal <- NA_real_
  alpha_ordinal <- NA_real_

  if (n_pairable > 1) {
    E_mat <- tcrossprod(n_c)
    diag(E_mat) <- n_c * (n_c - 1)
    E_mat <- E_mat / (n_pairable - 1)

    # Nominal distance matrix (0 on diagonal, 1 off-diagonal)
    d_nom <- matrix(1, nrow = Q, ncol = Q)
    diag(d_nom) <- 0
    Do_nom <- sum(O_mat * d_nom)
    De_nom <- sum(E_mat * d_nom)
    if (is.finite(De_nom) && De_nom > 1e-12) {
      alpha_nominal <- safe_round_num(1 - Do_nom / De_nom, 3L)
    }

    # Ordinal distance matrix (Krippendorff 2011 exact rank-sum distance)
    d_ord <- matrix(0, nrow = Q, ncol = Q)
    for (c_idx in seq_len(Q)) {
      for (k_idx in seq_len(Q)) {
        if (c_idx != k_idx) {
          lo <- min(c_idx, k_idx)
          hi <- max(c_idx, k_idx)
          sum_between <- sum(n_c[lo:hi]) - (n_c[c_idx] + n_c[k_idx]) / 2
          d_ord[c_idx, k_idx] <- sum_between^2
        }
      }
    }
    Do_ord <- sum(O_mat * d_ord)
    De_ord <- sum(E_mat * d_ord)
    if (is.finite(De_ord) && De_ord > 1e-12) {
      alpha_ordinal <- safe_round_num(1 - Do_ord / De_ord, 3L)
    }
  }

  # 4. Gwet's AC1 (Nominal) & AC2 (Quadratic-weighted Ordinal) (Gwet 2008, 2014)
  pi_c <- colMeans(n_mat / m_u)
  gwet_var_term <- sum(pi_c * (1 - pi_c))

  # AC1 (Nominal weights = identity)
  pe_ac1 <- if (Q > 1L) gwet_var_term / (Q - 1) else 0
  gwet_ac1 <- if (is.finite(pe_ac1) && abs(1 - pe_ac1) > 1e-12) {
    safe_round_num((pa_nom - pe_ac1) / (1 - pe_ac1), 3L)
  } else {
    NA_real_
  }

  # AC2 (Quadratic ordinal weights: w_ck = 1 - ((c - k) / max_v)^2)
  idx_grid <- outer(cats, cats, "-")
  w_quad <- 1 - (idx_grid / max_v)^2
  T_w <- sum(w_quad)

  # Weighted observed agreement across items with >=2 ratings
  weighted_sums <- n_mat %*% w_quad
  item_agree_quad <- rowSums(n_mat * (weighted_sums - 1)) / (m_u * (m_u - 1))
  pa_quad <- mean(item_agree_quad)

  pe_ac2 <- if (Q > 1L) (T_w / (Q * (Q - 1))) * gwet_var_term else 0
  gwet_ac2_quadratic <- if (is.finite(pe_ac2) && abs(1 - pe_ac2) > 1e-12) {
    safe_round_num((pa_quad - pe_ac2) / (1 - pe_ac2), 3L)
  } else {
    NA_real_
  }

  # 5. Kendall's W (Coefficient of Concordance with tie correction) on complete rows
  complete_rows <- rowSums(is.na(mat)) == 0L
  kendall_w <- NA_real_
  avg_iota2 <- NA_real_
  iota_index <- NA_real_

  if (sum(complete_rows) >= 2L) {
    comp_mat <- mat[complete_rows, , drop = FALSE]
    n_comp <- nrow(comp_mat)
    k_comp <- ncol(comp_mat)

    rank_mat <- apply(comp_mat, 2L, rank, ties.method = "average")
    if (!is.matrix(rank_mat)) {
      rank_mat <- matrix(rank_mat, nrow = n_comp, ncol = k_comp)
    }
    R_i <- rowSums(rank_mat)
    R_bar <- mean(R_i)
    S_stat <- sum((R_i - R_bar)^2)

    tie_sum <- sum(vapply(seq_len(k_comp), function(j) {
      tab <- table(comp_mat[, j])
      sum(tab^3 - tab)
    }, numeric(1)))

    denom_w <- (k_comp^2) * (n_comp^3 - n_comp) - k_comp * tie_sum
    if (is.finite(denom_w) && denom_w > 1e-12) {
      w_val <- (12 * S_stat) / denom_w
      kendall_w <- safe_round_num(max(0, min(1, w_val)), 3L)
    }

    # 6. Multi-rater Iota2 & Iota Index via iotarelr::compute_iota2()
    distinct_vals <- unique(as.character(comp_mat[!is.na(comp_mat)]))
    if (length(distinct_vals) >= 2L && requireNamespace("iotarelr", quietly = TRUE)) {
      iota_res <- tryCatch({
        df_iota <- as.data.frame(
          lapply(seq_len(k_comp), function(j) factor(as.character(comp_mat[, j]), levels = distinct_vals)),
          stringsAsFactors = FALSE
        )
        colnames(df_iota) <- paste0("R", seq_len(k_comp))
        raw_iota <- iotarelr::compute_iota2(
          data = df_iota,
          random_starts = 5L,
          trace = FALSE
        )
        extract_iota2_summary(raw_iota)
      }, error = function(e) list(avg_iota2 = NA_real_, iota_index = NA_real_))

      avg_iota2 <- iota_res$avg_iota2
      iota_index <- iota_res$iota_index
    }
  }

  list(
    n_raters           = as.integer(n_raters),
    n_complete_raters  = as.integer(n_complete_raters),
    n_common_items     = as.integer(n_common_items),
    agreement_pct      = agreement_pct,
    fleiss_kappa       = fleiss_kappa,
    alpha_nominal      = alpha_nominal,
    alpha_ordinal      = alpha_ordinal,
    gwet_ac1           = gwet_ac1,
    gwet_ac2_quadratic = gwet_ac2_quadratic,
    kendall_w          = kendall_w,
    avg_iota2          = avg_iota2,
    iota_index         = iota_index
  )
}

#' Compute Pairwise Inter-Rater Reliability Metrics Across All Coder Pairs
#'
#' Computes pairwise reliability statistics for every unique pair of coders
#' `(i, j)` with at least 2 overlapping rated texts. Uses
#' [berechne_aifeducation_metriken()] when available and falls back safely to
#' exact 2-rater calculations on degenerate inputs (e.g., constant ratings).
#'
#' @param rating_matrix Numeric or integer matrix (rows = texts, cols = coders).
#' @param max_val Integer scalar specifying the maximum ordinal scale value.
#' @param user_ids Optional integer vector of user IDs corresponding to the
#'   columns of `rating_matrix`. Defaults to `seq_len(ncol(rating_matrix))`.
#'
#' @return A `data.frame` with one row per coder pair containing `user_id_1`,
#'   `user_id_2`, `n_common_items`, `agreement_pct`, `cohens_kappa`,
#'   `kappa_linear`, `kappa_squared`, `alpha_nominal`, `alpha_ordinal`,
#'   `gwet_ac1`, `gwet_ac2_quadratic`, `kendall_w`, `avg_iota2`, and
#'   `iota_index`. Returns a 0-row `data.frame` if fewer than 2 coders exist.
#'
#' @examples
#' mat <- matrix(c(0, 1, 2, 2, 0, 1, 2, 1, 0, 1, 2, 2), nrow = 4, ncol = 3)
#' compute_pairwise_reliability(mat, max_val = 2, user_ids = c(1L, 2L, 3L))
#' @keywords internal
#' @noRd
compute_pairwise_reliability <- function(rating_matrix, max_val = 2L, user_ids = NULL) {
  empty_df <- data.frame(
    user_id_1          = integer(0),
    user_id_2          = integer(0),
    n_common_items     = integer(0),
    agreement_pct      = numeric(0),
    cohens_kappa       = numeric(0),
    kappa_linear       = numeric(0),
    kappa_squared      = numeric(0),
    alpha_nominal      = numeric(0),
    alpha_ordinal      = numeric(0),
    gwet_ac1           = numeric(0),
    gwet_ac2_quadratic = numeric(0),
    kendall_w          = numeric(0),
    avg_iota2          = numeric(0),
    iota_index         = numeric(0),
    stringsAsFactors   = FALSE
  )

  if (is.null(rating_matrix)) return(empty_df)
  mat <- as.matrix(rating_matrix)
  if (!is.matrix(mat) || nrow(mat) < 2L || ncol(mat) < 2L) return(empty_df)

  storage.mode(mat) <- "numeric"
  n_cols <- ncol(mat)
  uids <- if (is.null(user_ids) || length(user_ids) != n_cols) {
    seq_len(n_cols)
  } else {
    as.integer(user_ids)
  }

  max_v <- max(1L, as.integer(max_val))
  cats <- 0:max_v
  Q <- length(cats)

  # Weighted Cohen's Kappa helper (exact fallback when aifeducation errors or returns NA)
  calc_cohen_weighted <- function(v1, v2, power = 0) {
    cm <- matrix(0, nrow = Q, ncol = Q)
    for (idx in seq_along(v1)) {
      i1 <- match(v1[idx], cats)
      i2 <- match(v2[idx], cats)
      if (!is.na(i1) && !is.na(i2)) cm[i1, i2] <- cm[i1, i2] + 1
    }
    n_tot <- sum(cm)
    if (n_tot < 2) return(NA_real_)
    P_obs <- cm / n_tot
    P_exp <- outer(rowSums(P_obs), colSums(P_obs))
    if (power == 0) {
      w <- diag(1, Q)
    } else {
      w <- 1 - (abs(outer(cats, cats, "-")) / max_v)^power
    }
    po <- sum(w * P_obs)
    pe <- sum(w * P_exp)
    if (is.finite(pe) && abs(1 - pe) > 1e-12) {
      safe_round_num((po - pe) / (1 - pe), 3L)
    } else {
      NA_real_
    }
  }

  rows_out <- list()
  for (i in seq_len(n_cols - 1L)) {
    for (j in (i + 1L):n_cols) {
      both <- !is.na(mat[, i]) & !is.na(mat[, j])
      n_ov <- sum(both)
      if (n_ov < 2L) next

      v1 <- mat[both, i]
      v2 <- mat[both, j]

      # Base 2-rater exact multi-rater metrics
      mr2 <- compute_multirater_reliability(cbind(v1, v2), max_val = max_v)

      # Pairwise metrics via aifeducation::get_coder_metrics()
      aif_m <- tryCatch(
        berechne_aifeducation_metriken(user_vals = v1, true_vals = v2, max_val = max_v),
        error = function(e) NULL
      )

      pick_num <- function(aif_val, fallback_val, digits = 3L) {
        v <- safe_round_num(aif_val, digits)
        if (!is.na(v)) v else safe_round_num(fallback_val, digits)
      }

      row_entry <- data.frame(
        user_id_1          = as.integer(uids[i]),
        user_id_2          = as.integer(uids[j]),
        n_common_items     = as.integer(n_ov),
        agreement_pct      = pick_num(if (!is.null(aif_m)) aif_m$accuracy else NA_real_, if (!is.null(mr2)) mr2$agreement_pct else NA_real_, 1L),
        cohens_kappa       = pick_num(if (!is.null(aif_m)) aif_m$cohens_kappa else NA_real_, calc_cohen_weighted(v1, v2, 0), 3L),
        kappa_linear       = pick_num(if (!is.null(aif_m)) aif_m$kappa_linear else NA_real_, calc_cohen_weighted(v1, v2, 1), 3L),
        kappa_squared      = pick_num(if (!is.null(aif_m)) aif_m$kappa_squared else NA_real_, calc_cohen_weighted(v1, v2, 2), 3L),
        alpha_nominal      = pick_num(if (!is.null(aif_m)) aif_m$alpha_nominal else NA_real_, if (!is.null(mr2)) mr2$alpha_nominal else NA_real_, 3L),
        alpha_ordinal      = pick_num(if (!is.null(aif_m)) aif_m$alpha_ordinal else NA_real_, if (!is.null(mr2)) mr2$alpha_ordinal else NA_real_, 3L),
        gwet_ac1           = pick_num(if (!is.null(aif_m)) aif_m$gwet_ac1 else NA_real_, if (!is.null(mr2)) mr2$gwet_ac1 else NA_real_, 3L),
        gwet_ac2_quadratic = pick_num(if (!is.null(aif_m)) aif_m$gwet_ac2_quadratic else NA_real_, if (!is.null(mr2)) mr2$gwet_ac2_quadratic else NA_real_, 3L),
        kendall_w          = pick_num(if (!is.null(aif_m)) aif_m$kendall_w else NA_real_, if (!is.null(mr2)) mr2$kendall_w else NA_real_, 3L),
        avg_iota2          = pick_num(if (!is.null(aif_m)) aif_m$avg_iota2 else NA_real_, if (!is.null(mr2)) mr2$avg_iota2 else NA_real_, 3L),
        iota_index         = pick_num(if (!is.null(aif_m)) aif_m$iota_index else NA_real_, if (!is.null(mr2)) mr2$iota_index else NA_real_, 3L),
        stringsAsFactors   = FALSE
      )
      rows_out[[length(rows_out) + 1L]] <- row_entry
    }
  }

  if (length(rows_out) == 0L) return(empty_df)
  do.call(rbind, rows_out)
}
