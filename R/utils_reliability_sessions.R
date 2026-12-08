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
# DEVELOPMENT RELIABILITY SESSIONS PERSISTENCE & EXPORT (utils_reliability_sessions.R)
# ==============================================================================

#' Count Candidate Texts Available for a New Reliability Session
#'
#' Counts texts in the `texts` table eligible for sampling in a new reliability
#' session (regardless of whether any ratings or gold standards exist).
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param source_id Optional integer source ID to restrict text sampling, or
#'   `NULL` for all permitted sources.
#' @param permitted_source_ids Optional integer vector of permitted source IDs
#'   for non-admin users, or `NULL` for unrestricted access (admins).
#'
#' @return Integer scalar count of available texts.
#' @keywords internal
#' @noRd
count_reliability_session_candidates_db <- function(con, source_id = NULL, permitted_source_ids = NULL) {
  if (is.null(con)) return(0L)
  if (!is.null(permitted_source_ids) && length(permitted_source_ids) == 0L) return(0L)

  sql <- "SELECT COUNT(*) AS n FROM texts"
  params <- list()

  if (!is.null(source_id) && !is.na(suppressWarnings(as.integer(source_id)))) {
    sid <- as.integer(source_id)
    if (!is.null(permitted_source_ids) && !(sid %in% as.integer(permitted_source_ids))) {
      return(0L)
    }
    sql <- paste0(sql, " WHERE source_id = ?")
    params <- list(sid)
  } else if (!is.null(permitted_source_ids)) {
    sids <- unique(as.integer(permitted_source_ids))
    placeholders <- paste(rep("?", length(sids)), collapse = ",")
    sql <- paste0(sql, sprintf(" WHERE source_id IN (%s)", placeholders))
    params <- as.list(sids)
  }

  res <- tryCatch({
    if (length(params) > 0L) dbGetQuery(con, sql, params = params) else dbGetQuery(con, sql)
  }, error = function(e) data.frame(n = 0L))

  if (nrow(res) == 0L || is.na(res$n[1])) 0L else as.integer(res$n[1])
}

#' Create a New Blind Reliability Session with a Fixed Random Text Sample
#'
#' Draws `n_texts` random texts once from the `texts` table (filtered by
#' `source_id` or `permitted_source_ids`) and freezes them in
#' `reliability_session_items` so every participating coder always evaluates the
#' exact same set of texts. Requires no prior ratings or gold standards.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param title Character scalar naming the session.
#' @param scale_id Character or integer scale ID from `scale_definitions`.
#' @param n_texts Positive integer specifying how many texts to include.
#' @param created_by Integer `user_id` of the session creator.
#' @param source_id Optional integer source ID (`NULL` for all permitted sources).
#' @param permitted_source_ids Optional integer vector of source IDs permitted
#'   for non-admin users (`NULL` for admins).
#'
#' @return Integer scalar `session_id` of the newly created session.
#' @keywords internal
#' @noRd
create_reliability_session_db <- function(con,
                                          title,
                                          scale_id,
                                          n_texts,
                                          created_by,
                                          source_id = NULL,
                                          permitted_source_ids = NULL) {
  if (is.null(con)) stop("Invalid database connection (NULL).")
  title_clean <- trimws(as.character(title)[1])
  if (!nzchar(title_clean)) stop("Session title must not be empty.")

  n_req <- suppressWarnings(as.integer(n_texts)[1])
  if (is.na(n_req) || n_req < 1L) stop("Number of texts must be a positive integer.")

  scale_str <- trimws(as.character(scale_id)[1])
  if (!nzchar(scale_str)) stop("A valid coding scale must be selected.")

  if (!is.null(permitted_source_ids) && length(permitted_source_ids) == 0L) {
    stop("No permitted text sources available.")
  }

  src_val <- if (!is.null(source_id) && !is.na(suppressWarnings(as.integer(source_id)))) {
    as.integer(source_id)[1]
  } else {
    NA_integer_
  }

  if (!is.na(src_val) && !is.null(permitted_source_ids) && !(src_val %in% as.integer(permitted_source_ids))) {
    stop("Selected text source is not permitted for this user.")
  }

  rand_fn <- get_db_random_function(con)
  sql_draw <- "SELECT text_id FROM texts"
  params_draw <- list()

  if (!is.na(src_val)) {
    sql_draw <- paste0(sql_draw, " WHERE source_id = ?")
    params_draw <- list(src_val)
  } else if (!is.null(permitted_source_ids)) {
    sids <- unique(as.integer(permitted_source_ids))
    placeholders <- paste(rep("?", length(sids)), collapse = ",")
    sql_draw <- paste0(sql_draw, sprintf(" WHERE source_id IN (%s)", placeholders))
    params_draw <- as.list(sids)
  }
  sql_draw <- paste0(sql_draw, sprintf(" ORDER BY %s LIMIT %d", rand_fn, n_req))

  sampled <- if (length(params_draw) > 0L) {
    dbGetQuery(con, sql_draw, params = params_draw)
  } else {
    dbGetQuery(con, sql_draw)
  }

  if (nrow(sampled) < n_req) {
    stop(sprintf(
      "Not enough texts available: requested %d, found %d.",
      n_req, nrow(sampled)
    ))
  }

  text_ids <- as.integer(sampled$text_id)
  now_str <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  mysql_mode <- is_mysql_connection(con)

  with_db_transaction(con, function(tx_con) {
    if (is.na(src_val)) {
      dbExecute(
        tx_con,
        "INSERT INTO reliability_sessions (title, kategorie, source_id, n_texts, created_by, status, created_at, updated_at)
         VALUES (?, ?, NULL, ?, ?, 'open', ?, ?)",
        params = list(title_clean, scale_str, as.integer(n_req), as.integer(created_by), now_str, now_str)
      )
    } else {
      dbExecute(
        tx_con,
        "INSERT INTO reliability_sessions (title, kategorie, source_id, n_texts, created_by, status, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, 'open', ?, ?)",
        params = list(title_clean, scale_str, src_val, as.integer(n_req), as.integer(created_by), now_str, now_str)
      )
    }

    id_query <- if (mysql_mode) "SELECT LAST_INSERT_ID() AS sid" else "SELECT last_insert_rowid() AS sid"
    sid <- as.integer(dbGetQuery(tx_con, id_query)$sid[1])

    for (idx in seq_along(text_ids)) {
      dbExecute(
        tx_con,
        "INSERT INTO reliability_session_items (session_id, text_id, item_order) VALUES (?, ?, ?)",
        params = list(sid, text_ids[idx], as.integer(idx))
      )
    }

    sid
  })
}

#' Recalculate and Persist Multi-Rater and Pairwise Reliability for a Session
#'
#' Reads all ratings stored in `reliability_session_ratings` for `session_id`,
#' updates `reliability_session_metrics` and `reliability_session_pairwise`
#' atomically, and ensures that sessions with fewer than 2 distinct raters have
#' **no** stored reliability values.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param session_id Integer session identifier.
#'
#' @return The computed multi-rater metrics list, or `NULL` when fewer than 2
#'   raters have rated overlapping texts.
#' @keywords internal
#' @noRd
recalculate_reliability_session_metrics_db <- function(con, session_id) {
  if (is.null(con)) return(NULL)
  sid <- suppressWarnings(as.integer(session_id)[1])
  if (is.na(sid)) return(NULL)

  cast_type <- if (is_mysql_connection(con)) "CHAR" else "TEXT"

  sess <- dbGetQuery(
    con,
    paste0("
      SELECT rs.session_id, rs.kategorie, COALESCE(sd.max_value, 2) AS max_value
      FROM reliability_sessions rs
      LEFT JOIN scale_definitions sd ON CAST(sd.scale_id AS ", cast_type, ") = rs.kategorie OR sd.name = rs.kategorie
      WHERE rs.session_id = ? LIMIT 1
    "),
    params = list(sid)
  )
  # Fallback SQLite-safe cast if needed
  if (nrow(sess) == 0L) {
    sess <- dbGetQuery(
      con,
      "SELECT session_id, kategorie FROM reliability_sessions WHERE session_id = ? LIMIT 1",
      params = list(sid)
    )
    if (nrow(sess) == 0L) return(NULL)
    sc_val <- tryCatch({
      dbGetQuery(
        con,
        "SELECT max_value FROM scale_definitions WHERE scale_id = ? LIMIT 1",
        params = list(suppressWarnings(as.integer(sess$kategorie[1])))
      )$max_value[1]
    }, error = function(e) 2L)
    sess$max_value <- if (is.null(sc_val) || is.na(sc_val)) 2L else as.integer(sc_val)
  }

  max_val <- as.integer(sess$max_value[1])
  if (is.na(max_val) || max_val < 1L) max_val <- 2L

  items <- dbGetQuery(
    con,
    "SELECT text_id FROM reliability_session_items WHERE session_id = ? ORDER BY item_order ASC",
    params = list(sid)
  )
  ratings <- dbGetQuery(
    con,
    "SELECT text_id, user_id, bewertung FROM reliability_session_ratings WHERE session_id = ? ORDER BY user_id ASC, text_id ASC",
    params = list(sid)
  )

  distinct_users <- sort(unique(as.integer(ratings$user_id)))
  if (nrow(items) < 2L || length(distinct_users) < 2L) {
    with_db_transaction(con, function(tx_con) {
      dbExecute(tx_con, "DELETE FROM reliability_session_metrics WHERE session_id = ?", params = list(sid))
      dbExecute(tx_con, "DELETE FROM reliability_session_pairwise WHERE session_id = ?", params = list(sid))
    })
    return(NULL)
  }

  item_ids <- as.integer(items$text_id)
  mat <- matrix(NA_real_, nrow = length(item_ids), ncol = length(distinct_users))
  rownames(mat) <- as.character(item_ids)
  colnames(mat) <- as.character(distinct_users)

  for (r_idx in seq_len(nrow(ratings))) {
    r_pos <- match(as.integer(ratings$text_id[r_idx]), item_ids)
    c_pos <- match(as.integer(ratings$user_id[r_idx]), distinct_users)
    if (!is.na(r_pos) && !is.na(c_pos)) {
      mat[r_pos, c_pos] <- as.numeric(ratings$bewertung[r_idx])
    }
  }

  mr <- compute_multirater_reliability(mat, max_val = max_val)
  pw <- compute_pairwise_reliability(mat, max_val = max_val, user_ids = distinct_users)
  now_str <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")

  sql_num <- function(x) {
    if (is.null(x) || length(x) == 0L || is.na(x) || !is.finite(x)) NA_real_ else as.numeric(x)[1]
  }

  with_db_transaction(con, function(tx_con) {
    dbExecute(tx_con, "DELETE FROM reliability_session_metrics WHERE session_id = ?", params = list(sid))
    dbExecute(tx_con, "DELETE FROM reliability_session_pairwise WHERE session_id = ?", params = list(sid))

    if (!is.null(mr)) {
      dbExecute(
        tx_con,
        "INSERT INTO reliability_session_metrics (
           session_id, n_raters, n_complete_raters, n_common_items,
           agreement_pct, fleiss_kappa, alpha_nominal, alpha_ordinal,
           gwet_ac1, gwet_ac2_quadratic, kendall_w, avg_iota2, iota_index, calculated_at
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        params = list(
          sid,
          as.integer(mr$n_raters),
          as.integer(mr$n_complete_raters),
          as.integer(mr$n_common_items),
          sql_num(mr$agreement_pct),
          sql_num(mr$fleiss_kappa),
          sql_num(mr$alpha_nominal),
          sql_num(mr$alpha_ordinal),
          sql_num(mr$gwet_ac1),
          sql_num(mr$gwet_ac2_quadratic),
          sql_num(mr$kendall_w),
          sql_num(mr$avg_iota2),
          sql_num(mr$iota_index),
          now_str
        )
      )
    }

    if (!is.null(pw) && nrow(pw) > 0L) {
      for (k in seq_len(nrow(pw))) {
        dbExecute(
          tx_con,
          "INSERT INTO reliability_session_pairwise (
             session_id, user_id_1, user_id_2, n_common_items,
             agreement_pct, cohens_kappa, kappa_linear, kappa_squared,
             alpha_nominal, alpha_ordinal, gwet_ac1, gwet_ac2_quadratic,
             kendall_w, avg_iota2, iota_index, calculated_at
           ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
          params = list(
            sid,
            as.integer(pw$user_id_1[k]),
            as.integer(pw$user_id_2[k]),
            as.integer(pw$n_common_items[k]),
            sql_num(pw$agreement_pct[k]),
            sql_num(pw$cohens_kappa[k]),
            sql_num(pw$kappa_linear[k]),
            sql_num(pw$kappa_squared[k]),
            sql_num(pw$alpha_nominal[k]),
            sql_num(pw$alpha_ordinal[k]),
            sql_num(pw$gwet_ac1[k]),
            sql_num(pw$gwet_ac2_quadratic[k]),
            sql_num(pw$kendall_w[k]),
            sql_num(pw$avg_iota2[k]),
            sql_num(pw$iota_index[k]),
            now_str
          )
        )
      }
    }
  })

  mr
}

# Internal helper checking whether a user may access a reliability session
user_can_access_reliability_session_db <- function(con, session_id, user_id, kategorie, created_by, is_admin = FALSE) {
  if (isTRUE(is_admin)) return(TRUE)
  uid <- suppressWarnings(as.integer(user_id)[1])
  if (is.na(uid)) return(FALSE)
  if (!is.na(created_by) && identical(as.integer(created_by), uid)) return(TRUE)

  perm_scales <- tryCatch(
    as.character(dbGetQuery(con, "SELECT scale_id FROM user_scale_permissions WHERE user_id = ?", params = list(uid))$scale_id),
    error = function(e) character(0)
  )
  if (as.character(kategorie) %in% perm_scales) return(TRUE)

  n_my <- tryCatch(
    as.integer(dbGetQuery(
      con,
      "SELECT COUNT(*) AS n FROM reliability_session_ratings WHERE session_id = ? AND user_id = ?",
      params = list(as.integer(session_id), uid)
    )$n[1]),
    error = function(e) 0L
  )
  !is.na(n_my) && n_my > 0L
}

#' Save or Update a Blind Coder Rating Inside a Reliability Session
#'
#' Atomically upserts a user's score for one item in an open reliability session
#' (safe for both sequential SQLite and concurrent MySQL/MariaDB sessions) and
#' automatically updates persisted reliability metrics when at least 2 coders
#' have participated.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param session_id Integer session identifier.
#' @param text_id Integer text identifier (must belong to `session_id`).
#' @param user_id Integer user identifier.
#' @param bewertung Integer rating value (`0..max_value`).
#' @param is_admin Optional logical enforcing session access checks when non-NULL.
#'
#' @return Invisibly returns `TRUE`.
#' @keywords internal
#' @noRd
save_reliability_session_rating_db <- function(con, session_id, text_id, user_id, bewertung, is_admin = NULL) {
  if (is.null(con)) stop("Invalid database connection (NULL).")
  sid <- as.integer(session_id)[1]
  tid <- as.integer(text_id)[1]
  uid <- as.integer(user_id)[1]
  val <- as.integer(bewertung)[1]

  if (any(is.na(c(sid, tid, uid, val)))) {
    stop("Invalid rating arguments supplied.")
  }

  cast_type <- if (is_mysql_connection(con)) "CHAR" else "TEXT"
  sess <- dbGetQuery(
    con,
    paste0(
      "SELECT rs.status, rs.kategorie, rs.created_by, COALESCE(sd.max_value, 5) AS scale_max_value ",
      "FROM reliability_sessions rs ",
      "LEFT JOIN scale_definitions sd ON CAST(sd.scale_id AS ", cast_type, ") = rs.kategorie OR sd.name = rs.kategorie ",
      "WHERE rs.session_id = ? LIMIT 1"
    ),
    params = list(sid)
  )
  if (nrow(sess) == 0L) stop("Reliability session not found.")
  if (!identical(as.character(sess$status[1]), "open")) {
    stop("Cannot save rating: reliability session is closed.")
  }
  if (!is.null(is_admin) && !user_can_access_reliability_session_db(
    con, sid, uid, sess$kategorie[1], sess$created_by[1], is_admin = isTRUE(is_admin)
  )) {
    stop("Access denied for this reliability session.")
  }

  max_allowed <- suppressWarnings(as.integer(sess$scale_max_value[1]))
  if (is.na(max_allowed) || max_allowed < 1L) max_allowed <- 5L
  if (val < 0L || val > max_allowed) {
    stop("Rating value out of allowed scale bounds.")
  }

  item_check <- dbGetQuery(
    con,
    "SELECT COUNT(*) AS n FROM reliability_session_items WHERE session_id = ? AND text_id = ?",
    params = list(sid, tid)
  )$n[1]
  if (is.na(item_check) || as.integer(item_check) == 0L) {
    stop("Text does not belong to this reliability session.")
  }

  now_str <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")

  with_db_transaction(con, function(tx_con) {
    existing <- dbGetQuery(
      tx_con,
      "SELECT session_rating_id FROM reliability_session_ratings
       WHERE session_id = ? AND text_id = ? AND user_id = ? LIMIT 1",
      params = list(sid, tid, uid)
    )
    if (nrow(existing) > 0L) {
      dbExecute(
        tx_con,
        "UPDATE reliability_session_ratings
         SET bewertung = ?, zeitstempel = ?
         WHERE session_rating_id = ?",
        params = list(val, now_str, as.integer(existing$session_rating_id[1]))
      )
    } else {
      dbExecute(
        tx_con,
        "INSERT INTO reliability_session_ratings (session_id, text_id, user_id, bewertung, zeitstempel)
         VALUES (?, ?, ?, ?, ?)",
        params = list(sid, tid, uid, val, now_str)
      )
    }

    dbExecute(
      tx_con,
      "UPDATE reliability_sessions SET updated_at = ? WHERE session_id = ?",
      params = list(now_str, sid)
    )
  })

  recalculate_reliability_session_metrics_db(con, sid)
  invisible(TRUE)
}

#' List Accessible Reliability Sessions with Live Progress and Stored Metrics
#'
#' Retrieves all reliability sessions accessible to the active user along with
#' scale metadata, creator details, per-user completion count, active rater
#' count, and persisted reliability metrics. Strictly blanks all reliability
#' metric columns whenever fewer than 2 distinct coders have rated a session.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param user_id Integer user ID of the active user.
#' @param is_admin Logical; if `TRUE`, lists all sessions unconditionally.
#' @param scale_filter Optional character scalar scale ID filter (or `"all"`).
#' @param status_filter Optional character scalar status filter (`"all"`,
#'   `"open"`, `"closed"`, `"evaluable"`, `"waiting"`).
#'
#' @return A `data.frame` of accessible reliability sessions ordered newest
#'   first.
#' @keywords internal
#' @noRd
list_reliability_sessions_db <- function(con,
                                         user_id,
                                         is_admin = FALSE,
                                         scale_filter = NULL,
                                         status_filter = NULL) {
  if (is.null(con)) return(data.frame())
  uid <- as.integer(user_id)[1]
  cast_type <- if (is_mysql_connection(con)) "CHAR" else "TEXT"

  sql <- paste0("
    SELECT
      rs.session_id,
      rs.title,
      rs.kategorie,
      rs.source_id,
      rs.n_texts,
      rs.created_by,
      rs.status,
      rs.created_at,
      rs.updated_at,
      COALESCE(sd.short_label, rs.kategorie) AS scale_short_label,
      COALESCE(sd.name, rs.kategorie) AS scale_name,
      COALESCE(sd.max_value, 2) AS scale_max_value,
      s.Kurzreferenz AS source_short_ref,
      ut.username AS creator_name,
      COALESCE(mr.n_raters, 0) AS stored_n_raters,
      COALESCE(mr.n_complete_raters, 0) AS n_complete_raters,
      COALESCE(mr.n_common_items, 0) AS n_common_items,
      mr.agreement_pct,
      mr.fleiss_kappa,
      mr.alpha_nominal,
      mr.alpha_ordinal,
      mr.gwet_ac1,
      mr.gwet_ac2_quadratic,
      mr.kendall_w,
      mr.avg_iota2,
      mr.iota_index,
      mr.calculated_at,
      (SELECT COUNT(DISTINCT rsr.user_id)
       FROM reliability_session_ratings rsr
       WHERE rsr.session_id = rs.session_id) AS n_raters,
      (SELECT COUNT(*)
       FROM reliability_session_ratings rsr2
       WHERE rsr2.session_id = rs.session_id AND rsr2.user_id = ?) AS my_rated_count
    FROM reliability_sessions rs
    LEFT JOIN scale_definitions sd ON CAST(sd.scale_id AS ", cast_type, ") = rs.kategorie OR sd.name = rs.kategorie
    LEFT JOIN sources s ON rs.source_id = s.source_id
    LEFT JOIN user_tokens ut ON rs.created_by = ut.user_id
    LEFT JOIN reliability_session_metrics mr ON rs.session_id = mr.session_id
    ORDER BY rs.session_id DESC
  ")

  df <- tryCatch(
    dbGetQuery(con, sql, params = list(uid)),
    error = function(e) data.frame()
  )
  if (nrow(df) == 0L) return(df)

  # Access filtering for non-admin coders: permitted scales OR created/participated sessions
  if (!isTRUE(is_admin)) {
    perm_scales <- tryCatch({
      as.character(dbGetQuery(
        con,
        "SELECT scale_id FROM user_scale_permissions WHERE user_id = ?",
        params = list(uid)
      )$scale_id)
    }, error = function(e) character(0))

    keep <- (as.character(df$kategorie) %in% perm_scales) |
      (as.integer(df$created_by) == uid) |
      (as.integer(df$my_rated_count) > 0L)
    df <- df[keep, , drop = FALSE]
  }

  if (nrow(df) == 0L) return(df)

  # Enforce strict >= 2 raters visibility rule: hide all reliability metrics if n_raters < 2
  metric_cols <- c(
    "agreement_pct", "fleiss_kappa", "alpha_nominal", "alpha_ordinal",
    "gwet_ac1", "gwet_ac2_quadratic", "kendall_w", "avg_iota2", "iota_index"
  )
  under_two <- is.na(df$n_raters) | as.integer(df$n_raters) < 2L
  if (any(under_two)) {
    for (mc in metric_cols) {
      if (mc %in% colnames(df)) df[[mc]][under_two] <- NA_real_
    }
    df$calculated_at[under_two] <- NA_character_
    df$n_common_items[under_two] <- 0L
  }

  # Apply optional scale filter
  if (!is.null(scale_filter) && nzchar(as.character(scale_filter)) && !identical(as.character(scale_filter), "all")) {
    df <- df[as.character(df$kategorie) == as.character(scale_filter), , drop = FALSE]
  }

  # Apply optional status filter
  if (!is.null(status_filter) && nzchar(as.character(status_filter)) && !identical(as.character(status_filter), "all")) {
    sf <- as.character(status_filter)
    if (identical(sf, "open")) {
      df <- df[as.character(df$status) == "open", , drop = FALSE]
    } else if (identical(sf, "closed")) {
      df <- df[as.character(df$status) == "closed", , drop = FALSE]
    } else if (identical(sf, "evaluable")) {
      df <- df[as.integer(df$n_raters) >= 2L, , drop = FALSE]
    } else if (identical(sf, "waiting")) {
      df <- df[as.integer(df$n_raters) < 2L, , drop = FALSE]
    }
  }

  rownames(df) <- NULL
  df
}

#' Retrieve Complete Detail Payload for a Single Reliability Session
#'
#' Loads session metadata, the frozen ordered text items, the active user's own
#' ratings, per-coder progress, persisted multi-rater and pairwise reliability
#' metrics (strictly `NULL` / empty when fewer than 2 raters have rated), and
#' the blind-coding-guarded item-level wide rating matrix.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param session_id Integer session identifier.
#' @param user_id Integer user identifier of the active user.
#' @param is_admin Logical; `TRUE` if the active user is an administrator.
#'
#' @return A named list, or `NULL` if the session does not exist.
#' @keywords internal
#' @noRd
get_reliability_session_detail_db <- function(con, session_id, user_id, is_admin = FALSE) {
  if (is.null(con)) return(NULL)
  sid <- suppressWarnings(as.integer(session_id)[1])
  uid <- suppressWarnings(as.integer(user_id)[1])
  if (is.na(sid) || is.na(uid)) return(NULL)

  cast_type <- if (is_mysql_connection(con)) "CHAR" else "TEXT"

  sess <- dbGetQuery(
    con,
    paste0("
      SELECT
        rs.session_id, rs.title, rs.kategorie, rs.source_id, rs.n_texts,
        rs.created_by, rs.status, rs.created_at, rs.updated_at,
        COALESCE(sd.short_label, rs.kategorie) AS scale_short_label,
        COALESCE(sd.name, rs.kategorie) AS scale_name,
        COALESCE(sd.max_value, 2) AS scale_max_value,
        sd.def_desc, sd.def_n_0, sd.def_n_1, sd.def_n_2, sd.def_n_3, sd.def_n_4, sd.def_n_5,
        s.Kurzreferenz AS source_short_ref,
        ut.username AS creator_name
      FROM reliability_sessions rs
      LEFT JOIN scale_definitions sd ON CAST(sd.scale_id AS ", cast_type, ") = rs.kategorie OR sd.name = rs.kategorie
      LEFT JOIN sources s ON rs.source_id = s.source_id
      LEFT JOIN user_tokens ut ON rs.created_by = ut.user_id
      WHERE rs.session_id = ? LIMIT 1
    "),
    params = list(sid)
  )
  if (nrow(sess) == 0L) return(NULL)
  # Enforce server-side object-level authorization consistent with list_reliability_sessions_db()
  if (!user_can_access_reliability_session_db(
    con, sid, uid, sess$kategorie[1], sess$created_by[1], is_admin = isTRUE(is_admin)
  )) {
    return(NULL)
  }

  items <- dbGetQuery(
    con,
    "SELECT
       rsi.item_order,
       rsi.text_id,
       t.text,
       t.source_id,
       s.Kurzreferenz AS source_short_ref,
       s.Lizenz AS source_license
     FROM reliability_session_items rsi
     INNER JOIN texts t ON rsi.text_id = t.text_id
     LEFT JOIN sources s ON t.source_id = s.source_id
     WHERE rsi.session_id = ?
     ORDER BY rsi.item_order ASC",
    params = list(sid)
  )

  my_ratings <- dbGetQuery(
    con,
    "SELECT text_id, bewertung, zeitstempel
     FROM reliability_session_ratings
     WHERE session_id = ? AND user_id = ?",
    params = list(sid, uid)
  )

  raters_progress <- dbGetQuery(
    con,
    paste0("SELECT
       rsr.user_id,
       COALESCE(ut.username, CAST(rsr.user_id AS ", cast_type, ")) AS username,
       COUNT(*) AS n_rated,
       MAX(rsr.zeitstempel) AS last_rated_at
     FROM reliability_session_ratings rsr
     LEFT JOIN user_tokens ut ON rsr.user_id = ut.user_id
     WHERE rsr.session_id = ?
     GROUP BY rsr.user_id, ut.username
     ORDER BY n_rated DESC, username ASC"),
    params = list(sid)
  )

  n_raters <- nrow(raters_progress)
  n_items <- nrow(items)
  my_complete <- (n_items > 0L) && (nrow(my_ratings) >= n_items)
  can_view_individual <- isTRUE(is_admin) || isTRUE(my_complete)
  can_manage <- isTRUE(is_admin) || identical(as.integer(sess$created_by[1]), uid)

  # Strict >= 2 raters rule for reliability metrics & pairwise comparison
  metrics <- NULL
  pairwise <- data.frame()
  if (n_raters >= 2L) {
    m_df <- dbGetQuery(
      con,
      "SELECT * FROM reliability_session_metrics WHERE session_id = ? LIMIT 1",
      params = list(sid)
    )
    if (nrow(m_df) > 0L) {
      metrics <- as.list(m_df[1, , drop = FALSE])
    }

    pairwise <- dbGetQuery(
      con,
      paste0("SELECT
         p.*,
         COALESCE(u1.username, CAST(p.user_id_1 AS ", cast_type, ")) AS rater_1,
         COALESCE(u2.username, CAST(p.user_id_2 AS ", cast_type, ")) AS rater_2
       FROM reliability_session_pairwise p
       LEFT JOIN user_tokens u1 ON p.user_id_1 = u1.user_id
       LEFT JOIN user_tokens u2 ON p.user_id_2 = u2.user_id
       WHERE p.session_id = ?
       ORDER BY rater_1 ASC, rater_2 ASC"),
      params = list(sid)
    )
  }

  # Wide item-by-rater matrix (strictly guarded by blind-coding rule)
  rating_matrix_wide <- NULL
  if (isTRUE(can_view_individual) && n_items > 0L) {
    all_r <- dbGetQuery(
      con,
      paste0("SELECT
         rsr.text_id,
         rsr.user_id,
         COALESCE(ut.username, CAST(rsr.user_id AS ", cast_type, ")) AS username,
         rsr.bewertung
       FROM reliability_session_ratings rsr
       LEFT JOIN user_tokens ut ON rsr.user_id = ut.user_id
       WHERE rsr.session_id = ?
       ORDER BY username ASC, rsr.text_id ASC"),
      params = list(sid)
    )

    wide_df <- data.frame(
      item_order     = as.integer(items$item_order),
      text_id        = as.integer(items$text_id),
      source_id      = as.integer(items$source_id),
      source_ref     = ifelse(is.na(items$source_short_ref), "", as.character(items$source_short_ref)),
      source_license = ifelse(is.na(items$source_license), "", as.character(items$source_license)),
      text           = as.character(items$text),
      stringsAsFactors = FALSE
    )

    if (nrow(all_r) > 0L) {
      u_names <- unique(as.character(all_r$username))
      for (unm in u_names) {
        sub_u <- all_r[all_r$username == unm, , drop = FALSE]
        idx_m <- match(wide_df$text_id, as.integer(sub_u$text_id))
        wide_df[[unm]] <- ifelse(is.na(idx_m), NA_integer_, as.integer(sub_u$bewertung[idx_m]))
      }
    }
    rating_matrix_wide <- wide_df
  }

  # Existing gold-standard text IDs on this scale + count of 100%-unanimous items (>= 2 raters)
  existing_gold_text_ids <- integer(0)
  n_unanimous_candidates <- 0L
  if (n_items > 0L) {
    kat_str <- as.character(sess$kategorie[1])
    tids <- as.integer(items$text_id)
    ph <- paste(rep("?", length(tids)), collapse = ",")
    gold_df <- tryCatch(
      dbGetQuery(
        con,
        sprintf(
          "SELECT DISTINCT text_id FROM user_ratings WHERE kategorie = ? AND typ = 'gold_standard' AND text_id IN (%s)",
          ph
        ),
        params = c(list(kat_str), as.list(tids))
      ),
      error = function(e) data.frame(text_id = integer(0))
    )
    if (nrow(gold_df) > 0L) {
      existing_gold_text_ids <- as.integer(gold_df$text_id)
    }

    if (n_raters >= 2L) {
      unam_df <- tryCatch(
        dbGetQuery(
          con,
          "SELECT COUNT(*) AS n
           FROM (
             SELECT rsr.text_id
             FROM reliability_session_ratings rsr
             INNER JOIN reliability_session_items rsi
               ON rsi.session_id = rsr.session_id AND rsi.text_id = rsr.text_id
             WHERE rsr.session_id = ?
             GROUP BY rsr.text_id
             HAVING COUNT(DISTINCT rsr.user_id) >= 2
                AND MIN(rsr.bewertung) = MAX(rsr.bewertung)
           ) sub",
          params = list(sid)
        ),
        error = function(e) data.frame(n = 0L)
      )
      if (nrow(unam_df) > 0L && !is.na(unam_df$n[1])) {
        n_unanimous_candidates <- as.integer(unam_df$n[1])
      }
    }
  }

  list(
    session                     = sess[1, , drop = FALSE],
    items                       = items,
    my_ratings                  = my_ratings,
    raters_progress             = raters_progress,
    n_raters                    = as.integer(n_raters),
    my_complete                 = isTRUE(my_complete),
    can_view_individual_ratings = isTRUE(can_view_individual),
    can_manage                  = isTRUE(can_manage),
    metrics                     = metrics,
    pairwise                    = pairwise,
    rating_matrix_wide          = rating_matrix_wide,
    existing_gold_text_ids      = existing_gold_text_ids,
    n_unanimous_candidates      = as.integer(n_unanimous_candidates)
  )
}

#' Open or Close a Reliability Session (Creator or Admin Only)
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param session_id Integer session identifier.
#' @param new_status Character scalar: `"open"` or `"closed"`.
#' @param actor_user_id Integer user ID requesting the change.
#' @param is_admin Logical; `TRUE` if the actor is an administrator.
#'
#' @return Invisibly returns `TRUE`.
#' @keywords internal
#' @noRd
update_reliability_session_status_db <- function(con, session_id, new_status, actor_user_id, is_admin = FALSE) {
  if (is.null(con)) stop("Invalid database connection (NULL).")
  sid <- as.integer(session_id)[1]
  uid <- as.integer(actor_user_id)[1]
  st <- as.character(new_status)[1]
  if (!(st %in% c("open", "closed"))) stop("Invalid session status. Must be 'open' or 'closed'.")

  sess <- dbGetQuery(con, "SELECT created_by FROM reliability_sessions WHERE session_id = ? LIMIT 1", params = list(sid))
  if (nrow(sess) == 0L) stop("Reliability session not found.")
  if (!isTRUE(is_admin) && !identical(as.integer(sess$created_by[1]), uid)) {
    stop("Permission denied: only the session creator or an administrator may change session status.")
  }

  now_str <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  dbExecute(
    con,
    "UPDATE reliability_sessions SET status = ?, updated_at = ? WHERE session_id = ?",
    params = list(st, now_str, sid)
  )
  invisible(TRUE)
}

#' Delete a Reliability Session and All Dependent Records (Creator or Admin Only)
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param session_id Integer session identifier.
#' @param actor_user_id Integer user ID requesting deletion.
#' @param is_admin Logical; `TRUE` if the actor is an administrator.
#'
#' @return Invisibly returns `TRUE`.
#' @keywords internal
#' @noRd
delete_reliability_session_db <- function(con, session_id, actor_user_id, is_admin = FALSE) {
  if (is.null(con)) stop("Invalid database connection (NULL).")
  sid <- as.integer(session_id)[1]
  uid <- as.integer(actor_user_id)[1]

  sess <- dbGetQuery(con, "SELECT created_by FROM reliability_sessions WHERE session_id = ? LIMIT 1", params = list(sid))
  if (nrow(sess) == 0L) stop("Reliability session not found.")
  if (!isTRUE(is_admin) && !identical(as.integer(sess$created_by[1]), uid)) {
    stop("Permission denied: only the session creator or an administrator may delete this session.")
  }

  with_db_transaction(con, function(tx_con) {
    dbExecute(tx_con, "DELETE FROM reliability_session_pairwise WHERE session_id = ?", params = list(sid))
    dbExecute(tx_con, "DELETE FROM reliability_session_metrics WHERE session_id = ?", params = list(sid))
    dbExecute(tx_con, "DELETE FROM reliability_session_ratings WHERE session_id = ?", params = list(sid))
    dbExecute(tx_con, "DELETE FROM reliability_session_items WHERE session_id = ?", params = list(sid))
    dbExecute(tx_con, "DELETE FROM reliability_sessions WHERE session_id = ?", params = list(sid))
  })
  invisible(TRUE)
}

#' Build Export Data Frame for a Reliability Session
#'
#' Returns the wide item-by-coder rating matrix for CSV export with full case
#' texts, enforcing blind-coding protection (available to non-administrators
#' only after rating all session items, and at any time for administrators).
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param session_id Integer session identifier.
#' @param user_id Integer user identifier of the requesting user.
#' @param is_admin Logical; `TRUE` if the user is an administrator.
#' @param lang Character language code (`"de"` or `"en"`). Defaults to `"de"`.
#'   Kept for backward-compatible signature stability.
#'
#' @return A `data.frame` ready for semicolon-delimited CSV export, or `NULL`
#'   if the user is not yet permitted to view individual ratings.
#' @keywords internal
#' @noRd
export_reliability_session_csv_data <- function(con, session_id, user_id, is_admin = FALSE, lang = "de") {
  detail <- get_reliability_session_detail_db(con, session_id = session_id, user_id = user_id, is_admin = is_admin)
  if (is.null(detail) || !isTRUE(detail$can_view_individual_ratings) || is.null(detail$rating_matrix_wide)) {
    return(NULL)
  }

  df <- detail$rating_matrix_wide
  df$source_id <- NULL
  df
}
