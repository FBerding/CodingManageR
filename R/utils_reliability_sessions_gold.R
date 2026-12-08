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
# DEVELOPMENT GOLD-STANDARD PROMOTION ENGINE (utils_reliability_sessions_gold.R)
# ==============================================================================

# ==============================================================================
# 4. GOLD-STANDARD PROMOTION (ADMIN ONLY, UNANIMOUS >= 2 RATERS)
# ==============================================================================

#' Resolve or Create the Canonical \code{gold_standard} System User ID
#'
#' Ensures a system account named \code{"gold_standard"} exists in
#' \code{user_tokens} (also when the database was initialized with
#' \code{seed_initial_data(empty = TRUE)}).
#'
#' @param con Active \code{DBIConnection} (or transaction connection).
#' @return Integer \code{user_id} of the \code{gold_standard} system user.
#' @keywords internal
ensure_gold_standard_user_id_db <- function(con) {
  existing <- dbGetQuery(
    con,
    "SELECT user_id FROM user_tokens WHERE username = 'gold_standard' LIMIT 1"
  )
  if (nrow(existing) > 0L && !is.na(existing$user_id[1])) {
    return(as.integer(existing$user_id[1]))
  }

  tryCatch(
    dbExecute(
      con,
      "INSERT INTO user_tokens (username, token, permissions, is_active)
       VALUES (?, ?, 'system', 1)",
      params = list("gold_standard", hash_password("sys_gold_standard_internal"))
    ),
    error = function(e) NULL
  )

  created <- dbGetQuery(
    con,
    "SELECT user_id FROM user_tokens WHERE username = 'gold_standard' LIMIT 1"
  )
  if (nrow(created) == 0L || is.na(created$user_id[1])) {
    stop("Failed to resolve or create the 'gold_standard' system account.")
  }
  as.integer(created$user_id[1])
}

#' Identify Unanimously Coded Gold-Standard Candidates in a Reliability Session
#'
#' Finds every frozen text item in a reliability session that has been rated by
#' at least 2 distinct coders with 100% agreement
#' (\code{MIN(bewertung) == MAX(bewertung)}), and compares each candidate
#' against existing \code{gold_standard} entries in \code{user_ratings} for the
#' session's scale.
#'
#' @param con Active \code{DBIConnection} or \code{pool::dbPool}.
#' @param session_id Integer session identifier.
#'
#' @return A \code{data.frame} ordered by \code{item_order} with columns
#'   \code{item_order}, \code{text_id}, \code{source_id}, \code{source_ref},
#'   \code{source_license}, \code{text}, \code{n_raters},
#'   \code{consensus_value}, \code{has_existing_gold},
#'   \code{existing_gold_value}, and \code{gold_matches_existing}.
#' @keywords internal
#' @noRd
get_reliability_session_gold_candidates_db <- function(con, session_id) {
  empty_df <- data.frame(
    item_order            = integer(0),
    text_id               = integer(0),
    source_id             = integer(0),
    source_ref            = character(0),
    source_license        = character(0),
    text                  = character(0),
    n_raters              = integer(0),
    consensus_value       = integer(0),
    has_existing_gold     = logical(0),
    existing_gold_value   = integer(0),
    gold_matches_existing = logical(0),
    stringsAsFactors      = FALSE
  )

  if (is.null(con)) return(empty_df)
  sid <- suppressWarnings(as.integer(session_id)[1])
  if (is.na(sid)) return(empty_df)

  sess <- dbGetQuery(
    con,
    "SELECT session_id, kategorie FROM reliability_sessions WHERE session_id = ? LIMIT 1",
    params = list(sid)
  )
  if (nrow(sess) == 0L) return(empty_df)
  kat_str <- as.character(sess$kategorie[1])

  cand <- dbGetQuery(
    con,
    "SELECT
       rsi.item_order,
       rsi.text_id,
       t.source_id,
       s.Kurzreferenz AS source_ref,
       s.Lizenz AS source_license,
       t.text,
       COUNT(DISTINCT rsr.user_id) AS n_raters,
       MIN(rsr.bewertung) AS consensus_value
     FROM reliability_session_items rsi
     INNER JOIN reliability_session_ratings rsr
       ON rsr.session_id = rsi.session_id AND rsr.text_id = rsi.text_id
     INNER JOIN texts t ON t.text_id = rsi.text_id
     LEFT JOIN sources s ON s.source_id = t.source_id
     WHERE rsi.session_id = ?
     GROUP BY rsi.item_order, rsi.text_id, t.source_id, s.Kurzreferenz, s.Lizenz, t.text
     HAVING COUNT(DISTINCT rsr.user_id) >= 2
        AND MIN(rsr.bewertung) = MAX(rsr.bewertung)
     ORDER BY rsi.item_order ASC",
    params = list(sid)
  )
  if (nrow(cand) == 0L) return(empty_df)

  tids <- as.integer(cand$text_id)
  ph <- paste(rep("?", length(tids)), collapse = ",")
  existing_gold <- dbGetQuery(
    con,
    sprintf(
      "SELECT text_id, bewertung, rating_id
       FROM user_ratings
       WHERE kategorie = ? AND typ = 'gold_standard' AND text_id IN (%s)
       ORDER BY rating_id DESC",
      ph
    ),
    params = c(list(kat_str), as.list(tids))
  )

  # Keep latest gold_standard per text_id
  if (nrow(existing_gold) > 0L) {
    existing_gold <- existing_gold[!duplicated(as.integer(existing_gold$text_id)), , drop = FALSE]
  }

  idx_g <- match(tids, as.integer(existing_gold$text_id))
  has_gold <- !is.na(idx_g)
  gold_val <- ifelse(has_gold, as.integer(existing_gold$bewertung[idx_g]), NA_integer_)
  cons_val <- as.integer(cand$consensus_value)

  data.frame(
    item_order            = as.integer(cand$item_order),
    text_id               = tids,
    source_id             = as.integer(cand$source_id),
    source_ref            = ifelse(is.na(cand$source_ref), "", as.character(cand$source_ref)),
    source_license        = ifelse(is.na(cand$source_license), "", as.character(cand$source_license)),
    text                  = as.character(cand$text),
    n_raters              = as.integer(cand$n_raters),
    consensus_value       = cons_val,
    has_existing_gold     = has_gold,
    existing_gold_value   = gold_val,
    gold_matches_existing = has_gold & !is.na(gold_val) & (gold_val == cons_val),
    stringsAsFactors      = FALSE
  )
}

#' Promote Unanimously Coded Reliability Session Cases to Gold Standards (Admin Only)
#'
#' Atomically copies all texts in a reliability session that achieved 100%
#' agreement across at least 2 distinct coders into \code{user_ratings} with
#' \code{typ = "gold_standard"} under the canonical \code{gold_standard} system
#' account. Session ratings and reliability metrics remain unchanged as an
#' immutable audit trail.
#'
#' @param con Active \code{DBIConnection} or \code{pool::dbPool}.
#' @param session_id Integer session identifier.
#' @param actor_user_id Integer \code{user_id} of the requesting user.
#' @param is_admin Logical; must be \code{TRUE} (server-side RBAC enforcement).
#' @param conflict_mode Character scalar: \code{"skip"} (default) leaves
#'   existing \code{gold_standard} entries for \code{(text_id, kategorie)}
#'   untouched; \code{"overwrite"} updates existing \code{gold_standard} rows
#'   to the new unanimous session score.
#'
#' @return A named list summarizing the operation: \code{session_id},
#'   \code{kategorie}, \code{conflict_mode}, \code{n_candidates},
#'   \code{n_inserted}, \code{n_updated}, \code{n_skipped}, and
#'   \code{promoted_text_ids}.
#' @keywords internal
#' @noRd
promote_reliability_session_gold_standards_db <- function(con,
                                                          session_id,
                                                          actor_user_id,
                                                          is_admin = FALSE,
                                                          conflict_mode = c("skip", "overwrite")) {
  if (is.null(con)) stop("Invalid database connection (NULL).")
  if (!isTRUE(is_admin)) {
    stop("Permission denied: only administrators may promote session cases to gold standards.")
  }

  sid <- suppressWarnings(as.integer(session_id)[1])
  if (is.na(sid)) stop("Invalid session_id.")
  conflict_mode <- match.arg(conflict_mode)

  sess <- dbGetQuery(
    con,
    "SELECT session_id, kategorie FROM reliability_sessions WHERE session_id = ? LIMIT 1",
    params = list(sid)
  )
  if (nrow(sess) == 0L) stop("Reliability session not found.")
  kat_str <- as.character(sess$kategorie[1])

  cand <- get_reliability_session_gold_candidates_db(con, sid)
  if (nrow(cand) == 0L) {
    return(list(
      session_id        = sid,
      kategorie         = kat_str,
      conflict_mode     = conflict_mode,
      n_candidates      = 0L,
      n_inserted        = 0L,
      n_updated         = 0L,
      n_skipped         = 0L,
      promoted_text_ids = integer(0)
    ))
  }

  now_str <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  n_inserted <- 0L
  n_updated <- 0L
  n_skipped <- 0L
  promoted_ids <- integer(0)

  with_db_transaction(con, function(tx_con) {
    gold_uid <- ensure_gold_standard_user_id_db(tx_con)

    for (i in seq_len(nrow(cand))) {
      tid <- as.integer(cand$text_id[i])
      val <- as.integer(cand$consensus_value[i])
      src_id <- if (is.na(cand$source_id[i])) NA_integer_ else as.integer(cand$source_id[i])

      existing <- dbGetQuery(
        tx_con,
        "SELECT rating_id FROM user_ratings
         WHERE text_id = ? AND kategorie = ? AND typ = 'gold_standard'
         ORDER BY rating_id DESC",
        params = list(tid, kat_str)
      )

      if (nrow(existing) > 0L) {
        if (identical(conflict_mode, "skip")) {
          n_skipped <<- n_skipped + 1L
        } else {
          keep_rid <- as.integer(existing$rating_id[1])
          if (is.na(src_id)) {
            dbExecute(
              tx_con,
              "UPDATE user_ratings
               SET user_id = ?, bewertung = ?, source_id = NULL, zeitstempel = ?
               WHERE rating_id = ?",
              params = list(gold_uid, val, now_str, keep_rid)
            )
          } else {
            dbExecute(
              tx_con,
              "UPDATE user_ratings
               SET user_id = ?, bewertung = ?, source_id = ?, zeitstempel = ?
               WHERE rating_id = ?",
              params = list(gold_uid, val, src_id, now_str, keep_rid)
            )
          }
          if (nrow(existing) > 1L) {
            dbExecute(
              tx_con,
              "DELETE FROM user_ratings
               WHERE text_id = ? AND kategorie = ? AND typ = 'gold_standard' AND rating_id <> ?",
              params = list(tid, kat_str, keep_rid)
            )
          }
          n_updated <<- n_updated + 1L
          promoted_ids <<- c(promoted_ids, tid)
        }
      } else {
        if (is.na(src_id)) {
          dbExecute(
            tx_con,
            "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id, zeitstempel)
             VALUES (?, ?, ?, ?, 'gold_standard', NULL, ?)",
            params = list(gold_uid, tid, kat_str, val, now_str)
          )
        } else {
          dbExecute(
            tx_con,
            "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id, zeitstempel)
             VALUES (?, ?, ?, ?, 'gold_standard', ?, ?)",
            params = list(gold_uid, tid, kat_str, val, src_id, now_str)
          )
        }
        n_inserted <<- n_inserted + 1L
        promoted_ids <<- c(promoted_ids, tid)
      }
    }
  })

  list(
    session_id        = sid,
    kategorie         = kat_str,
    conflict_mode     = conflict_mode,
    n_candidates      = as.integer(nrow(cand)),
    n_inserted        = as.integer(n_inserted),
    n_updated         = as.integer(n_updated),
    n_skipped         = as.integer(n_skipped),
    promoted_text_ids = as.integer(promoted_ids)
  )
}
