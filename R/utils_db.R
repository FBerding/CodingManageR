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

# Database operations and permission utilities for CodingManageR
# DBI is imported via NAMESPACE

#' Generate a Secure Random Alphanumeric Token
#'
#' Generates a random alphanumeric string suitable for user login tokens or
#' temporary access keys.
#'
#' @param length Integer specifying the number of characters in the generated
#'   token. Defaults to `12`. Must be a positive integer.
#'
#' @return A character scalar of length `length` containing random ASCII letters
#'   and digits.
#'
#' @examples
#' generate_security_token(16)
#' @keywords internal
#' @noRd
generate_security_token <- function(length = 12) {
  if (!is.numeric(length) || length <= 0) {
    stop("Parameter 'length' must be a positive integer.")
  }
  n <- as.integer(length)
  chars <- c(letters, LETTERS, as.character(0:9))
  # Rejection sampling on sodium::random() avoids modulo bias (248 = 62 * 4)
  out <- character(0)
  while (length(out) < n) {
    bytes <- as.integer(sodium::random(max(n * 2L, 16L)))
    valid <- bytes[bytes < 248L]
    if (length(valid) > 0L) {
      out <- c(out, chars[(valid %% 62L) + 1L])
    }
  }
  paste0(out[seq_len(n)], collapse = "")
}

#' Check Whether a Stored Credential Uses a libsodium Password Hash
#'
#' @param stored Character scalar read from `user_tokens.token`.
#' @return Logical scalar (`TRUE` for Argon2id/Argon2i/scrypt libsodium hashes).
#' @keywords internal
#' @noRd
is_password_hashed <- function(stored) {
  is.character(stored) && length(stored) == 1L && !is.na(stored) &&
    grepl("^\\$(argon2id|argon2i|7)\\$", stored)
}

#' Hash a Plaintext Password with libsodium (Argon2id + Random Salt)
#'
#' @param password Non-empty character scalar plaintext password.
#' @return Character scalar containing the self-contained libsodium password hash.
#' @keywords internal
#' @noRd
hash_password <- function(password) {
  if (is.null(password) || length(password) != 1L || is.na(password) || !nzchar(as.character(password))) {
    stop("Password must be a non-empty character scalar.")
  }
  sodium::password_store(as.character(password))
}

#' Validate a Newly Set or Updated Password and Confirmation
#'
#' Strictly checks raw password inputs without silent trimming: rejects empty or
#' short values (< 4 characters), leading/trailing whitespace, control or
#' invisible/problematic Unicode characters, and confirmation mismatches.
#'
#' @param password Character scalar primary password input.
#' @param password_confirm Character scalar repeated confirmation input.
#' @return Named list with logical scalar `valid` and character `error_key`
#'   (`NULL` when valid, or an `admin.users.*` translation key when invalid).
#' @keywords internal
#' @noRd
validate_new_password <- function(password, password_confirm) {
  pw <- if (is.null(password) || length(password) == 0L || is.na(password[1])) "" else as.character(password[1])
  pw_confirm <- if (is.null(password_confirm) || length(password_confirm) == 0L || is.na(password_confirm[1])) {
    ""
  } else {
    as.character(password_confirm[1])
  }

  if (!nzchar(pw)) {
    return(list(valid = FALSE, error_key = "admin.users.err_token_short"))
  }
  pw_utf8 <- enc2utf8(pw)
  # Reject leading or trailing whitespace explicitly (never silently trim)
  if (grepl("^[\\s\\p{Z}\u00A0]|[\\s\\p{Z}\u00A0]$", pw_utf8, perl = TRUE)) {
    return(list(valid = FALSE, error_key = "admin.users.err_token_edge_whitespace"))
  }
  # Reject control, invisible/format, line-separator, and non-breaking space characters
  if (grepl("[\\x00-\\x1F\\x7F\\p{C}\\p{Zl}\\p{Zp}\u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]", pw_utf8, perl = TRUE)) {
    return(list(valid = FALSE, error_key = "admin.users.err_token_invalid_chars"))
  }
  if (nchar(pw) < 4L) {
    return(list(valid = FALSE, error_key = "admin.users.err_token_short"))
  }
  if (!identical(pw, pw_confirm)) {
    return(list(valid = FALSE, error_key = "admin.users.err_token_mismatch"))
  }
  list(valid = TRUE, error_key = NULL)
}

#' Ensure a Credential Value Is Hashed (Idempotent Helper for Seeding/Imports)
#'
#' @param val Character scalar password or existing libsodium hash.
#' @return Character scalar libsodium hash (existing hash preserved as-is).
#' @keywords internal
#' @noRd
ensure_password_hashed <- function(val) {
  s <- if (is.null(val) || length(val) == 0L || is.na(val[1])) "" else as.character(val[1])
  if (!nzchar(s) || is_password_hashed(s)) return(s)
  hash_password(s)
}

#' Verify a Password Against a Stored Hash or Legacy Plaintext Credential
#'
#' Verifies libsodium hashes via `sodium::password_verify()` and legacy
#' plaintext passwords via constant-time digest equality, signaling whether an
#' automatic upgrade to Argon2id is required.
#'
#' @param stored Character scalar from `user_tokens.token`.
#' @param password Character scalar entered by the user.
#' @return Named list with logical scalars `valid` and `needs_upgrade`.
#' @keywords internal
#' @noRd
verify_password <- function(stored, password) {
  if (is.null(stored) || length(stored) != 1L || is.na(stored) || !nzchar(as.character(stored)) ||
      is.null(password) || length(password) != 1L || is.na(password) || !nzchar(as.character(password))) {
    return(list(valid = FALSE, needs_upgrade = FALSE))
  }
  s_val <- as.character(stored)
  p_val <- as.character(password)

  if (is_password_hashed(s_val)) {
    ok <- tryCatch(isTRUE(sodium::password_verify(s_val, p_val)), error = function(e) FALSE)
    return(list(valid = ok, needs_upgrade = FALSE))
  }

  # Legacy plaintext fallback: compare fixed-length BLAKE2b digests to avoid timing leaks
  ok <- identical(
    sodium::hash(charToRaw(s_val)),
    sodium::hash(charToRaw(p_val))
  )
  list(valid = ok, needs_upgrade = ok)
}

#' Verify Login Credentials and Automatically Upgrade Legacy Plaintext Passwords
#'
#' Checks `password` against `user_row$token[1]` and, when a legacy plaintext
#' password matches, immediately replaces it with a `sodium::password_store()`
#' Argon2id hash in `user_tokens`.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param user_row 1-row `data.frame` containing `user_id` and `token`.
#' @param password Character scalar password submitted at sign-in.
#' @return Named list with logical scalars `valid` and `upgraded`.
#' @keywords internal
#' @noRd
verify_and_upgrade_user_password <- function(con, user_row, password) {
  if (is.null(user_row) || !is.data.frame(user_row) || nrow(user_row) == 0L) {
    return(list(valid = FALSE, upgraded = FALSE))
  }
  res <- verify_password(user_row$token[1], password)
  if (!isTRUE(res$valid)) {
    return(list(valid = FALSE, upgraded = FALSE))
  }

  upgraded <- FALSE
  if (isTRUE(res$needs_upgrade) && !is.null(con) && "user_id" %in% colnames(user_row)) {
    upgraded <- tryCatch({
      new_hash <- hash_password(password)
      dbExecute(
        con,
        "UPDATE user_tokens SET token = ? WHERE user_id = ?",
        params = list(new_hash, as.integer(user_row$user_id[1]))
      )
      TRUE
    }, error = function(e) FALSE)
  }

  list(valid = TRUE, upgraded = upgraded)
}

# Lazily cached dummy Argon2id hash to equalize login timing for unknown usernames
.cm_security_state <- new.env(parent = emptyenv())

#' Run Dummy Argon2id Verification to Mitigate Username Timing Enumeration
#' @keywords internal
#' @noRd
run_dummy_password_verify <- function(password) {
  if (!exists("dummy_hash", envir = .cm_security_state, inherits = FALSE)) {
    assign("dummy_hash", hash_password("cm_dummy_timing_guard_value"), envir = .cm_security_state)
  }
  dummy_h <- get("dummy_hash", envir = .cm_security_state, inherits = FALSE)
  tryCatch(invisible(sodium::password_verify(dummy_h, as.character(password))), error = function(e) invisible(FALSE))
}

#' Evaluate Password Strength for Live UI Feedback
#'
#' @param password Character scalar password input.
#' @return Named list with `score` (integer 0..4) and `level` (`"weak"`, `"medium"`, `"strong"`).
#' @keywords internal
#' @noRd
evaluate_password_strength <- function(password) {
  pw <- if (is.null(password) || length(password) == 0L || is.na(password[1])) "" else as.character(password[1])
  if (!nzchar(pw)) return(list(score = 0L, level = "weak"))
  score <- 0L
  if (nchar(pw) >= 8L)  score <- score + 1L
  if (nchar(pw) >= 12L) score <- score + 1L
  if (grepl("[a-z]", pw) && grepl("[A-Z]", pw)) score <- score + 1L
  if (grepl("[0-9]", pw) && grepl("[^A-Za-z0-9]", pw)) score <- score + 1L
  lvl <- if (score >= 3L) "strong" else if (score >= 2L) "medium" else "weak"
  list(score = score, level = lvl)
}

#' Check Whether an Admin Account Still Uses the Built-In Demo Password
#'
#' @param user_row 1-row `data.frame` containing `token` and `permissions`.
#' @return Logical scalar (`TRUE` only if admin role and password verifies as `"geheim123"`).
#' @keywords internal
#' @noRd
is_default_demo_admin_password <- function(user_row) {
  if (is.null(user_row) || !is.data.frame(user_row) || nrow(user_row) == 0L) return(FALSE)
  if (!identical(as.character(user_row$permissions[1]), "admin")) return(FALSE)
  isTRUE(verify_password(user_row$token[1], "geheim123")$valid)
}

#' Check and Update Progressive Login Rate Limiting
#'
#' Tracks failed sign-in attempts per normalized username in memory with
#' progressive cooldown windows (5+ failures -> 15s, 30s, 60s, max 300s).
#'
#' @param username Character scalar username.
#' @param action One of `"check"`, `"fail"`, `"reset"`.
#' @param state_env Optional environment for isolated state (defaults to package state).
#' @param now Numeric timestamp in seconds (default `as.numeric(Sys.time())`).
#' @return Named list with `blocked` (logical), `wait_seconds` (integer), and `failures` (integer).
#' @keywords internal
#' @noRd
login_rate_limit <- function(username,
                             action = c("check", "fail", "reset"),
                             state_env = .cm_security_state,
                             now = as.numeric(Sys.time())) {
  action <- match.arg(action)
  u_raw <- if (is.null(username) || length(username) == 0L || is.na(username[1])) "" else as.character(username[1])
  key <- paste0("rl_", tolower(trimws(u_raw)))
  if (!nzchar(sub("^rl_", "", key))) {
    return(list(blocked = FALSE, wait_seconds = 0L, failures = 0L))
  }

  rec <- if (exists(key, envir = state_env, inherits = FALSE)) {
    get(key, envir = state_env, inherits = FALSE)
  } else {
    list(failures = 0L, blocked_until = 0, last_attempt = now)
  }

  # Expire stale failure counters after 15 minutes of inactivity
  if ((now - rec$last_attempt) > 900) {
    rec <- list(failures = 0L, blocked_until = 0, last_attempt = now)
  }

  if (action == "reset") {
    if (exists(key, envir = state_env, inherits = FALSE)) rm(list = key, envir = state_env)
    return(list(blocked = FALSE, wait_seconds = 0L, failures = 0L))
  }

  if (action == "fail") {
    rec$failures <- as.integer(rec$failures) + 1L
    rec$last_attempt <- now
    if (rec$failures >= 5L) {
      # Progressive backoff: 15s, 30s, 60s, 120s, capped at 300s
      cooldown <- min(300, 15 * (2 ^ (rec$failures - 5L)))
      rec$blocked_until <- now + cooldown
    }
    assign(key, rec, envir = state_env)
  }

  remaining <- max(0L, as.integer(ceiling(rec$blocked_until - now)))
  list(blocked = remaining > 0L, wait_seconds = remaining, failures = as.integer(rec$failures))
}

#' Format a Safe User-Facing Error Message While Logging Technical Details Server-Side
#'
#' @param e Condition or character error object.
#' @param lang Language code (`"de"` or `"en"`).
#' @param context Short server log context tag.
#' @return Character scalar safe for display in browser notifications/modals.
#' @keywords internal
#' @noRd
format_safe_ui_error <- function(e, lang = "en", context = "app") {
  raw_msg <- if (inherits(e, "condition")) conditionMessage(e) else as.character(e)[1]
  warning(sprintf("[CodingManageR:%s] %s", context, raw_msg), call. = FALSE)
  tr("common.safe_operation_error", lang)
}

#' Ensure Optional Security Audit Log Table Exists
#'
#' Created lazily on first audit write so the core 14-table schema stays unchanged.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @return Logical scalar (`TRUE` on success).
#' @keywords internal
#' @noRd
ensure_security_audit_log_table <- function(con) {
  if (is.null(con)) return(FALSE)
  is_mysql <- is_mysql_connection(con)
  pk_auto <- if (is_mysql) "INT AUTO_INCREMENT PRIMARY KEY" else "INTEGER PRIMARY KEY AUTOINCREMENT"
  t_stamp <- if (is_mysql) "TIMESTAMP DEFAULT CURRENT_TIMESTAMP" else "DATETIME DEFAULT CURRENT_TIMESTAMP"
  tbl_opts <- if (is_mysql) " ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci" else ""
  sql <- paste0(
    "CREATE TABLE IF NOT EXISTS security_audit_log (",
    "audit_id ", pk_auto, ", ",
    "event_time ", t_stamp, ", ",
    "event_type VARCHAR(64) NOT NULL, ",
    "actor_user VARCHAR(100), ",
    "target_user VARCHAR(100), ",
    "details VARCHAR(255)",
    ")", tbl_opts, ";"
  )
  tryCatch({
    dbExecute(con, sql)
    TRUE
  }, error = function(e) FALSE)
}

#' Record a Non-Sensitive Security Audit Event
#'
#' Stores administrative and credential lifecycle metadata (never passwords or tokens).
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param event_type Short event code (e.g., `"user_created"`, `"password_changed"`).
#' @param actor_user Username performing the action.
#' @param target_user Optional affected username or entity label.
#' @param details Optional short non-sensitive summary (truncated to 250 chars).
#' @return Invisibly returns logical scalar indicating write success.
#' @keywords internal
#' @noRd
log_security_event <- function(con, event_type, actor_user = NULL, target_user = NULL, details = NULL) {
  if (is.null(con) || !ensure_security_audit_log_table(con)) return(invisible(FALSE))
  clean_chr <- function(x, max_len = 100L) {
    if (is.null(x) || length(x) == 0L || is.na(x[1])) return(NA_character_)
    s <- gsub("[\r\n\t]+", " ", as.character(x[1]))
    substr(trimws(s), 1L, max_len)
  }
  ok <- tryCatch({
    dbExecute(
      con,
      "INSERT INTO security_audit_log (event_type, actor_user, target_user, details) VALUES (?, ?, ?, ?)",
      params = list(
        clean_chr(event_type, 64L),
        clean_chr(actor_user, 100L),
        clean_chr(target_user, 100L),
        clean_chr(details, 250L)
      )
    )
    TRUE
  }, error = function(e) FALSE)
  invisible(ok)
}

#' Fetch Recent Security Audit Events
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param limit Maximum number of newest entries to return (default 50).
#' @return `data.frame` of recent security events (empty if table does not exist yet).
#' @keywords internal
#' @noRd
get_recent_security_events_db <- function(con, limit = 50L) {
  if (is.null(con)) return(data.frame())
  lim <- max(1L, min(200L, as.integer(limit)))
  tryCatch({
    if (!dbExistsTable(con, "security_audit_log")) return(data.frame())
    dbGetQuery(
      con,
      sprintf("SELECT audit_id, event_time, event_type, actor_user, target_user, details FROM security_audit_log ORDER BY audit_id DESC LIMIT %d", lim)
    )
  }, error = function(e) data.frame())
}

#' Create a Rotated Local SQLite Safety Backup Before Destructive Operations
#'
#' Copies a file-backed SQLite database into a sibling `backups/` folder (owner-only
#' permissions on Unix) and retains only the newest `max_backups` files.
#'
#' @param con Active `DBIConnection` or `pool::dbPool`.
#' @param max_backups Maximum retained backups (default 5).
#' @return Backup file path (character scalar) or `NULL` for MySQL/`:memory:`.
#' @keywords internal
#' @noRd
create_sqlite_backup_if_applicable <- function(con, max_backups = 5L) {
  if (is.null(con) || is_mysql_connection(con)) return(NULL)
  db_path <- tryCatch({
    if (is_pool_connection(con) && requireNamespace("pool", quietly = TRUE)) {
      raw_con <- pool::poolCheckout(con)
      on.exit(try(pool::poolReturn(raw_con), silent = TRUE), add = TRUE)
      raw_con@dbname
    } else {
      con@dbname
    }
  }, error = function(e) "")

  if (!is.character(db_path) || length(db_path) != 1L || !nzchar(db_path) ||
      identical(db_path, ":memory:") || !file.exists(db_path)) {
    return(NULL)
  }

  backup_dir <- file.path(dirname(db_path), "backups")
  if (!dir.exists(backup_dir)) {
    dir.create(backup_dir, recursive = TRUE, showWarnings = FALSE)
    try(Sys.chmod(backup_dir, mode = "0700", use_umask = FALSE), silent = TRUE)
  }

  stem <- tools::file_path_sans_ext(basename(db_path))
  stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
  dest <- file.path(backup_dir, paste0(stem, "_backup_", stamp, ".sqlite"))

  # Ensure WAL contents are flushed before copying
  try(dbExecute(con, "PRAGMA wal_checkpoint(PASSIVE);"), silent = TRUE)
  copied <- tryCatch(isTRUE(file.copy(db_path, dest, overwrite = TRUE)), error = function(e) FALSE)
  if (!copied) return(NULL)
  try(Sys.chmod(dest, mode = "0600", use_umask = FALSE), silent = TRUE)

  # Rotate older backups beyond max_backups
  pat <- paste0("^", gsub("([.|()\\^{}+$*?\\[\\]])", "\\\\\\1", stem), "_backup_.*\\.sqlite$")
  existing <- sort(list.files(backup_dir, pattern = pat, full.names = TRUE), decreasing = TRUE)
  if (length(existing) > as.integer(max_backups)) {
    try(unlink(existing[seq.int(as.integer(max_backups) + 1L, length(existing))]), silent = TRUE)
  }
  dest
}

#' Determine SQL Random Order Expression
#'
#' Returns the SQL function for random row ordering depending on whether the
#' connection uses MySQL/MariaDB (`RAND()`) or SQLite (`RANDOM()`).
#'
#' @param con A `DBIConnection` or `pool::dbPool` object representing the active
#'   database connection.
#'
#' @return A character scalar: `"RAND()"` for MySQL/MariaDB or `"RANDOM()"` for
#'   SQLite.
#'
#' @examples
#' \dontrun{
#' rand_expr <- get_db_random_function(con)
#' query <- paste0("SELECT * FROM texts ORDER BY ", rand_expr, " LIMIT 1")
#' }
#' @keywords internal
#' @noRd
get_db_random_function <- function(con) {
  if (is.null(con)) return("RANDOM()")
  if (is_mysql_connection(con)) "RAND()" else "RANDOM()"
}

#' Retrieve User Metadata and Identifier
#'
#' Resolves user identification and role permissions given either a username or
#' an existing `user_id`. Handles Shiny reactive expressions and falls back to
#' database lookup.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param username Character scalar or reactive expression containing the
#'   username.
#' @param user_id Optional integer scalar or reactive expression containing the
#'   user identifier.
#'
#' @return A named list containing `id` (integer `user_id`), `name` (character
#'   username), and `permissions` (character role: `"admin"` or `"user"`).
#'
#' @examples
#' \dontrun{
#' get_user_info_db(con, username = "admin")
#' }
#' @keywords internal
#' @noRd
get_user_info_db <- function(con, username, user_id = NULL) {
  u_name <- if (is.reactive(username)) username() else as.character(username)
  u_id <- if (!is.null(user_id)) {
    val <- if (is.reactive(user_id)) user_id() else user_id
    if (!is.null(val) && !is.na(val) && val != "") as.integer(val) else NULL
  } else {
    NULL
  }

  u_perm <- "user"

  if (is.null(u_id) || is.na(u_id)) {
    res <- tryCatch({
      dbGetQuery(con, "SELECT user_id, permissions FROM user_tokens WHERE username = ?", params = list(u_name))
    }, error = function(e) data.frame(user_id = integer(0), permissions = character(0)))

    if (nrow(res) > 0) {
      u_id <- as.integer(res$user_id[1])
      u_perm <- as.character(res$permissions[1])
    } else {
      u_id <- 1L
      u_perm <- if (identical(u_name, "admin")) "admin" else "user"
    }
  } else {
    res <- tryCatch({
      dbGetQuery(con, "SELECT username, permissions FROM user_tokens WHERE user_id = ?", params = list(u_id))
    }, error = function(e) data.frame(username = character(0), permissions = character(0)))

    if (nrow(res) > 0) {
      if (is.null(u_name) || is.na(u_name) || u_name == "") {
        u_name <- as.character(res$username[1])
      }
      u_perm <- as.character(res$permissions[1])
    }
  }

  list(id = as.integer(u_id), name = as.character(u_name), permissions = as.character(u_perm))
}

#' Retrieve Authorized Text Sources for a User
#'
#' Fetches all source IDs that the specified user is authorized to read for case
#' texts. Administrators receive all available sources unconditionally.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param user_id Integer representing the user's primary key in `user_tokens`.
#' @param is_admin Logical; if `TRUE`, returns all source IDs unconditionally.
#'   Defaults to `FALSE`.
#'
#' @return An integer vector of permitted source IDs.
#'
#' @examples
#' \dontrun{
#' get_user_permitted_sources_db(con, user_id = 1L, is_admin = TRUE)
#' }
#' @keywords internal
#' @noRd
get_user_permitted_sources_db <- function(con, user_id, is_admin = FALSE) {
  if (isTRUE(is_admin)) {
    all_res <- tryCatch({
      dbGetQuery(con, "SELECT source_id FROM sources ORDER BY source_id ASC")$source_id
    }, error = function(e) integer(0))
    return(as.integer(all_res))
  }

  if (is.null(user_id) || is.na(user_id)) return(integer(0))

  perm_res <- tryCatch({
    dbGetQuery(con, "SELECT source_id FROM user_source_permissions WHERE user_id = ?", params = list(as.integer(user_id)))$source_id
  }, error = function(e) integer(0))

  as.integer(perm_res)
}

#' Retrieve Authorized Scientific Coding Sources for a User
#'
#' Fetches all source IDs that the specified user is authorized to assign as
#' scientific coding references. Administrators receive all sources
#' unconditionally.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param user_id Integer representing the user's primary key in `user_tokens`.
#' @param is_admin Logical; if `TRUE`, returns all source IDs unconditionally.
#'   Defaults to `FALSE`.
#'
#' @return An integer vector of permitted scientific coding source IDs.
#'
#' @examples
#' \dontrun{
#' get_user_permitted_coding_sources_db(con, user_id = 1L, is_admin = TRUE)
#' }
#' @keywords internal
#' @noRd
get_user_permitted_coding_sources_db <- function(con, user_id, is_admin = FALSE) {
  if (isTRUE(is_admin)) {
    all_res <- tryCatch({
      dbGetQuery(con, "SELECT source_id FROM sources ORDER BY source_id ASC")$source_id
    }, error = function(e) integer(0))
    return(as.integer(all_res))
  }

  if (is.null(user_id) || is.na(user_id)) return(integer(0))

  perm_res <- tryCatch({
    dbGetQuery(con, "SELECT source_id FROM user_coding_source_permissions WHERE user_id = ?", params = list(as.integer(user_id)))$source_id
  }, error = function(e) integer(0))

  as.integer(perm_res)
}

#' Count Unrated Cases for a Specific Scale and User
#'
#' Counts how many cases in the database have not yet been evaluated by the
#' current user or marked as gold standard for the given scale/category.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param scale_identifier Character or integer specifying the `scale_id` or
#'   scale name.
#' @param user_id Integer representing the active user.
#' @param mode Character scalar: either `"alle"` (all permitted sources) or
#'   `"quelle"` (filtered by `source_id`). Defaults to `"alle"`.
#' @param source_id Optional integer filter used when `mode = "quelle"`.
#' @param permitted_source_ids Optional integer vector of sources the user is
#'   allowed to access.
#'
#' @return An integer scalar representing the count of remaining unrated cases.
#'
#' @examples
#' \dontrun{
#' count_unrated_cases_db(con, scale_identifier = 1L, user_id = 1L)
#' }
#' @keywords internal
#' @noRd
count_unrated_cases_db <- function(con, scale_identifier, user_id, mode = "alle", source_id = NULL, permitted_source_ids = NULL) {
  if (is.null(con) || is.null(scale_identifier) || is.na(scale_identifier) || scale_identifier == "") {
    return(0L)
  }

  uid <- as.integer(user_id)

  base_sql <- "
    SELECT COUNT(*) AS anzahl
    FROM texts t
    WHERE t.text_id NOT IN (
      SELECT ur.text_id
      FROM user_ratings ur
      WHERE ur.kategorie = ?
        AND (ur.user_id = ? OR ur.typ = 'gold_standard')
    )
  "

  params <- list(as.character(scale_identifier), uid)

  if (identical(mode, "quelle") && !is.null(source_id) && !is.na(source_id)) {
    base_sql <- paste0(base_sql, " AND t.source_id = ? ")
    params <- c(params, list(as.integer(source_id)))
  } else if (!is.null(permitted_source_ids) && length(permitted_source_ids) > 0) {
    placeholders <- paste(rep("?", length(permitted_source_ids)), collapse = ",")
    base_sql <- paste0(base_sql, " AND (t.source_id IN (", placeholders, ") OR t.source_id IS NULL) ")
    params <- c(params, as.list(as.integer(permitted_source_ids)))
  }

  res <- tryCatch({
    dbGetQuery(con, base_sql, params = params)$anzahl
  }, error = function(e) 0L)

  if (length(res) > 0 && !is.na(res[1])) as.integer(res[1]) else 0L
}

#' Draw an Unrated Case for Active Coding
#'
#' Fetches a random case from `texts` that has not yet been coded by the user or
#' locked as a gold standard on the given scale.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param scale_identifier Character or integer specifying the `scale_id` or
#'   scale name.
#' @param user_id Integer representing the active user.
#' @param mode Character scalar: either `"alle"` or `"quelle"`. Defaults to
#'   `"alle"`.
#' @param source_id Optional integer filter used when `mode = "quelle"`.
#' @param permitted_source_ids Optional integer vector of sources the user is
#'   allowed to access.
#'
#' @return A 1-row `data.frame` containing case details (`text_id`, `text`,
#'   `source_id`, `befund_text`), or an empty `data.frame` if no cases remain.
#'
#' @examples
#' \dontrun{
#' draw_unrated_case_db(con, scale_identifier = 1L, user_id = 1L)
#' }
#' @keywords internal
#' @noRd
draw_unrated_case_db <- function(con, scale_identifier, user_id, mode = "alle", source_id = NULL, permitted_source_ids = NULL) {
  if (is.null(con) || is.null(scale_identifier) || is.na(scale_identifier) || scale_identifier == "") {
    return(data.frame())
  }

  rand_fn <- get_db_random_function(con)
  uid <- as.integer(user_id)

  text_fields <- tryCatch(dbListFields(con, "texts"), error = function(e) character(0))
  befund_expr <- if ("befund_text" %in% text_fields) {
    "CASE WHEN t.text IS NOT NULL AND t.text != '' THEN t.text ELSE t.befund_text END AS befund_text"
  } else {
    "t.text AS befund_text"
  }

  base_sql <- paste0("
    SELECT t.text_id, t.text, t.source_id,
           ", befund_expr, "
    FROM texts t
    WHERE t.text_id NOT IN (
      SELECT ur.text_id
      FROM user_ratings ur
      WHERE ur.kategorie = ?
        AND (ur.user_id = ? OR ur.typ = 'gold_standard')
    )
  ")

  params <- list(as.character(scale_identifier), uid)

  if (identical(mode, "quelle") && !is.null(source_id) && !is.na(source_id)) {
    base_sql <- paste0(base_sql, " AND t.source_id = ? ")
    params <- c(params, list(as.integer(source_id)))
  } else if (!is.null(permitted_source_ids) && length(permitted_source_ids) > 0) {
    placeholders <- paste(rep("?", length(permitted_source_ids)), collapse = ",")
    base_sql <- paste0(base_sql, " AND (t.source_id IN (", placeholders, ") OR t.source_id IS NULL) ")
    params <- c(params, as.list(as.integer(permitted_source_ids)))
  }

  base_sql <- paste0(base_sql, " ORDER BY ", rand_fn, " LIMIT 1")

  tryCatch({
    dbGetQuery(con, base_sql, params = params)
  }, error = function(e) data.frame())
}

#' Search and Filter Submitted Case Codings Across Scales
#'
#' Queries `user_ratings` joined with `texts`, `scale_definitions`,
#' `user_tokens`, and `sources` to allow administrators to locate specific case
#' ratings by scale, rating type (`kodierung`, `gold_standard`, `schulung`),
#' case ID, text excerpt, or coder username.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object representing the active
#'   database connection.
#' @param scale_filter Character string specifying either `"all"` or a target
#'   `scale_id` (or scale name/short label). Defaults to `"all"`.
#' @param type_filter Character string specifying either `"all"` or one of
#'   `"kodierung"`, `"gold_standard"`, `"schulung"`. Defaults to `"all"`.
#' @param search_query Optional character string used to filter results across
#'   rating ID, text ID, case text content, coder username, and scale labels.
#'   Defaults to `""`.
#'
#' @return A `data.frame` containing matching rating records ordered by
#'   `rating_id DESC`, including resolved scale metadata (`resolved_scale_id`,
#'   `scale_name`, `scale_short_label`, `scale_max_value`) and case context.
#'
#' @examples
#' \dontrun{
#' results <- search_case_codings_db(con, scale_filter = "1",
#'   type_filter = "kodierung", search_query = "101")
#' }
#' @keywords internal
#' @noRd
search_case_codings_db <- function(con, scale_filter = "all", type_filter = "all", search_query = "") {
  if (is.null(con)) return(data.frame())

  is_mysql <- is_mysql_connection(con)
  cast_type <- if (is_mysql) "CHAR" else "TEXT"

  rating_fields <- tryCatch(dbListFields(con, "user_ratings"), error = function(e) character(0))
  has_uid <- "user_id" %in% rating_fields
  user_join <- if (has_uid) {
    "LEFT JOIN user_tokens ut ON ur.user_id = ut.user_id"
  } else {
    "LEFT JOIN user_tokens ut ON ur.username = ut.username"
  }
  user_select <- if (has_uid) {
    "COALESCE(ut.username, CASE WHEN ur.typ = 'gold_standard' THEN 'gold_standard' ELSE CAST(ur.user_id AS CHAR) END) AS username"
  } else {
    "COALESCE(ur.username, 'unbekannt') AS username"
  }
  if (!is_mysql && has_uid) {
    user_select <- "COALESCE(ut.username, CASE WHEN ur.typ = 'gold_standard' THEN 'gold_standard' ELSE CAST(ur.user_id AS TEXT) END) AS username"
  }

  sql <- paste0("
    SELECT
      ur.rating_id,
      ur.text_id,
      ur.kategorie,
      ur.bewertung,
      ur.typ,
      ur.source_id AS coding_source_id,
      ur.zeitstempel,
      ", user_select, ",
      COALESCE(t.text, '') AS case_text,
      sd.scale_id AS resolved_scale_id,
      COALESCE(sd.name, ur.kategorie) AS scale_name,
      COALESCE(sd.short_label, ur.kategorie) AS scale_short_label,
      COALESCE(sd.max_value, 5) AS scale_max_value,
      ts.Kurzreferenz AS text_source_ref,
      cs.Kurzreferenz AS coding_source_ref
    FROM user_ratings ur
    LEFT JOIN texts t ON ur.text_id = t.text_id
    ", user_join, "
    LEFT JOIN scale_definitions sd ON (
      CAST(sd.scale_id AS ", cast_type, ") = CAST(ur.kategorie AS ", cast_type, ") OR
      sd.name = ur.kategorie OR
      sd.short_label = ur.kategorie
    )
    LEFT JOIN sources ts ON t.source_id = ts.source_id
    LEFT JOIN sources cs ON ur.source_id = cs.source_id
    ORDER BY ur.rating_id DESC
  ")

  df <- tryCatch({
    dbGetQuery(con, sql)
  }, error = function(e) data.frame())

  if (nrow(df) == 0) return(df)

  # Filter by scale
  if (!is.null(scale_filter) && scale_filter != "" && scale_filter != "all") {
    sf <- as.character(scale_filter)
    match_scale <- (as.character(df$kategorie) == sf) |
      (!is.na(df$resolved_scale_id) & as.character(df$resolved_scale_id) == sf) |
      (!is.na(df$scale_name) & as.character(df$scale_name) == sf) |
      (!is.na(df$scale_short_label) & as.character(df$scale_short_label) == sf)
    df <- df[match_scale, , drop = FALSE]
  }

  # Filter by rating type
  if (!is.null(type_filter) && type_filter != "" && type_filter != "all" && nrow(df) > 0) {
    df <- df[as.character(df$typ) == as.character(type_filter), , drop = FALSE]
  }

  # Filter by search query (Rating ID, Text ID, Case Text, Username, Scale)
  q_raw <- if (!is.null(search_query)) trimws(as.character(search_query)) else ""
  if (q_raw != "" && nrow(df) > 0) {
    q_lower <- tolower(q_raw)
    q_no_hash <- tolower(gsub("^#", "", q_raw))

    r_id_str <- as.character(df$rating_id)
    t_id_str <- as.character(df$text_id)
    txt_l <- tolower(ifelse(is.na(df$case_text), "", df$case_text))
    usr_l <- tolower(ifelse(is.na(df$username), "", df$username))
    scl_l <- tolower(paste(ifelse(is.na(df$scale_name), "", df$scale_name), ifelse(is.na(df$scale_short_label), "", df$scale_short_label)))

    hits <- grepl(q_no_hash, r_id_str, fixed = TRUE) |
      grepl(q_no_hash, t_id_str, fixed = TRUE) |
      grepl(q_lower, txt_l, fixed = TRUE) |
      grepl(q_lower, usr_l, fixed = TRUE) |
      grepl(q_lower, scl_l, fixed = TRUE)

    df <- df[hits, , drop = FALSE]
  }

  df
}

#' Retrieve Detailed Context for a Single Rating Record
#'
#' Fetches a single rating from `user_ratings` together with its full case text
#' and complete `scale_definitions` stage descriptions (`def_n_0` through
#' `def_n_5`) to populate the administrator value-correction dialog.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param rating_id Integer primary key identifying the target record in
#'   `user_ratings`.
#'
#' @return A 1-row `data.frame` containing rating, case, coder, and scale stage
#'   fields, or an empty `data.frame` if the record cannot be found.
#'
#' @examples
#' \dontrun{
#' get_coding_detail_db(con, rating_id = 201L)
#' }
#' @keywords internal
#' @noRd
get_coding_detail_db <- function(con, rating_id) {
  if (is.null(con) || is.null(rating_id) || is.na(rating_id)) return(data.frame())

  is_mysql <- is_mysql_connection(con)
  cast_type <- if (is_mysql) "CHAR" else "TEXT"

  rating_fields <- tryCatch(dbListFields(con, "user_ratings"), error = function(e) character(0))
  has_uid <- "user_id" %in% rating_fields
  user_join <- if (has_uid) {
    "LEFT JOIN user_tokens ut ON ur.user_id = ut.user_id"
  } else {
    "LEFT JOIN user_tokens ut ON ur.username = ut.username"
  }
  user_select <- if (has_uid) {
    paste0("COALESCE(ut.username, CASE WHEN ur.typ = 'gold_standard' THEN 'gold_standard' ELSE CAST(ur.user_id AS ", cast_type, ") END) AS username")
  } else {
    "COALESCE(ur.username, 'unbekannt') AS username"
  }

  sql <- paste0("
    SELECT
      ur.rating_id,
      ur.text_id,
      ur.kategorie,
      ur.bewertung,
      ur.typ,
      ur.zeitstempel,
      ", user_select, ",
      COALESCE(t.text, '') AS case_text,
      sd.scale_id AS resolved_scale_id,
      COALESCE(sd.name, ur.kategorie) AS scale_name,
      COALESCE(sd.short_label, ur.kategorie) AS scale_short_label,
      COALESCE(sd.max_value, 5) AS scale_max_value,
      COALESCE(sd.def_desc, '') AS scale_def_desc,
      sd.def_n_0, sd.def_n_1, sd.def_n_2, sd.def_n_3, sd.def_n_4, sd.def_n_5
    FROM user_ratings ur
    LEFT JOIN texts t ON ur.text_id = t.text_id
    ", user_join, "
    LEFT JOIN scale_definitions sd ON (
      CAST(sd.scale_id AS ", cast_type, ") = CAST(ur.kategorie AS ", cast_type, ") OR
      sd.name = ur.kategorie OR
      sd.short_label = ur.kategorie
    )
    WHERE ur.rating_id = ?
    LIMIT 1
  ")

  tryCatch({
    dbGetQuery(con, sql, params = list(as.integer(rating_id)))
  }, error = function(e) data.frame())
}

#' Update Only the Numeric Scale Rating Value for a Stored Coding
#'
#' Validates that the specified `rating_id` exists and that `new_value` falls
#' strictly within `0..max_value` of the associated scale definition, then
#' updates `user_ratings.bewertung` in place without altering coder, type, case,
#' or source metadata.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param rating_id Integer primary key of the record in `user_ratings`.
#' @param new_value Numeric or integer scalar representing the corrected score
#'   on the scale.
#'
#' @return A named list with `success` (logical), `old_value` (integer),
#'   `new_value` (integer), `text_id` (integer), and `message` (character).
#'
#' @examples
#' \dontrun{
#' res <- update_coding_rating_value_db(con, rating_id = 201, new_value = 2)
#' }
#' @keywords internal
#' @noRd
update_coding_rating_value_db <- function(con, rating_id, new_value) {
  if (is.null(con) || is.null(rating_id) || is.na(rating_id)) {
    return(list(success = FALSE, message = "Invalid database connection or rating_id."))
  }

  detail <- get_coding_detail_db(con, rating_id)
  if (nrow(detail) == 0) {
    return(list(success = FALSE, message = paste0("Rating #", rating_id, " not found.")))
  }

  val_int <- suppressWarnings(as.integer(new_value))
  max_v <- as.integer(detail$scale_max_value[1])
  if (is.na(val_int) || val_int < 0L || val_int > max_v) {
    return(list(
      success = FALSE,
      message = paste0("Value must be an integer between 0 and ", max_v, ".")
    ))
  }

  old_v <- as.integer(detail$bewertung[1])
  t_id  <- as.integer(detail$text_id[1])

  tryCatch({
    dbExecute(
      con,
      "UPDATE user_ratings SET bewertung = ? WHERE rating_id = ?",
      params = list(val_int, as.integer(rating_id))
    )
    list(
      success = TRUE,
      rating_id = as.integer(rating_id),
      text_id = t_id,
      old_value = old_v,
      new_value = val_int,
      message = paste0("Rating #", rating_id, " updated from ", old_v, " to ", val_int, ".")
    )
  }, error = function(e) {
    list(success = FALSE, message = paste0("Database update failed: ", e$message))
  })
}

