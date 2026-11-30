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
# TABLE DEFINITIONS AND SCHEMA MANAGEMENT (utils_table_definitions.R)
# ==============================================================================
# Encapsulates all DDL statements (CREATE TABLE) for CodingManageR.
# Supports both MySQL/MariaDB and SQLite backends.
#
# Included tables:
#  1. user_tokens                    - Users, access tokens, roles, and active flag (is_active)
#  2. sources                        - Scientific sources and licenses with IDs
#  3. texts                          - Case texts with foreign key to sources(source_id)
#  4. user_ratings                   - Field ratings, training ratings, and gold standards
#  5. coding_training                - Training session logs and 16 reliability metrics
#  6. scale_definitions              - Coding scale catalog and ordinal definitions
#  7. user_source_permissions        - Authorization matrix (user -> case text sources)
#  8. user_coding_source_permissions - Authorization matrix (user -> scientific coding sources)
#  9. user_scale_permissions         - Authorization matrix (user -> coding scales)
# ==============================================================================

# DBI is imported via NAMESPACE

#' Check Whether a Connection Uses MySQL or MariaDB
#'
#' Tests whether a direct `DBIConnection` or `pool::dbPool` handle targets
#' MySQL or MariaDB (`MariaDBConnection` or `MySQLConnection`).
#'
#' @param con A `DBIConnection`, `pool::dbPool`, or `NULL`.
#'
#' @return A logical scalar: `TRUE` for MySQL/MariaDB connections, `FALSE`
#'   otherwise.
#' @examples
#' is_mysql(NULL)
#' @keywords internal
#' @noRd
is_mysql <- function(con) {
  is_mysql_connection(con)
}

#' Create All CodingManageR Database Tables
#'
#' Initializes the complete 14-table relational schema (users, permissions,
#' sources, texts, scales, ratings, and training logs) in the target SQLite or
#' MySQL/MariaDB database. Existing tables are detected via `DBI::dbListTables()`
#' and skipped so already-provisioned production databases do not receive
#' unnecessary DDL statements.
#'
#' @param con A `DBIConnection` or `pool::dbPool` object.
#' @param verbose Logical; if `TRUE` (default), prints status messages during
#'   schema creation.
#'
#' @return Logical `TRUE` upon successful table initialization.
#' @examples
#' \dontrun{
#' con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
#' create_all_tables(con, verbose = FALSE)
#' DBI::dbDisconnect(con)
#' }
#' @keywords internal
#' @noRd
create_all_tables <- function(con, verbose = TRUE) {
  if (is.null(con)) stop("Invalid database connection supplied (NULL).")

  mysql_mode <- is_mysql_connection(con)
  existing_tables <- tryCatch(tolower(dbListTables(con)), error = function(e) character(0))

  # Backend-specific SQL data type aliases
  pk_auto  <- if (mysql_mode) "INT AUTO_INCREMENT PRIMARY KEY" else "INTEGER PRIMARY KEY AUTOINCREMENT"
  t_stamp  <- if (mysql_mode) "DATETIME DEFAULT CURRENT_TIMESTAMP" else "TEXT DEFAULT CURRENT_TIMESTAMP"
  t_date   <- if (mysql_mode) "DATE" else "TEXT DEFAULT CURRENT_DATE"
  num_real <- if (mysql_mode) "DOUBLE" else "REAL"
  tbl_opts <- if (mysql_mode) " ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci" else ""

  n_created <- 0L
  exec_create_if_missing <- function(tbl_name, sql_stmt) {
    if (tolower(tbl_name) %in% existing_tables) {
      return(invisible(FALSE))
    }
    dbExecute(con, sql_stmt)
    n_created <<- n_created + 1L
    invisible(TRUE)
  }

  if (verbose) {
    message("Checking tables for backend: ", if (mysql_mode) "MySQL/MariaDB" else "SQLite", "...")
  }

  # ----------------------------------------------------------------------------
  # 1. TABLE: user_tokens (authentication and account status)
  # ----------------------------------------------------------------------------
  sql_user_tokens <- paste0("
    CREATE TABLE IF NOT EXISTS user_tokens (
      user_id ", pk_auto, ",
      username VARCHAR(64) UNIQUE NOT NULL,
      token VARCHAR(255) NOT NULL,
      permissions VARCHAR(32) NOT NULL,
      is_active INT DEFAULT 1 NOT NULL,
      created_at ", t_stamp, "
    )", tbl_opts, ";
  ")
  exec_create_if_missing("user_tokens", sql_user_tokens)

  # ----------------------------------------------------------------------------
  # 2. TABLE: sources (scientific sources and licenses)
  # ----------------------------------------------------------------------------
  sql_sources <- paste0("
    CREATE TABLE IF NOT EXISTS sources (
      source_id ", pk_auto, ",
      Kurzreferenz VARCHAR(128) UNIQUE NOT NULL,
      Referenz TEXT NOT NULL,
      Lizenz VARCHAR(128) NOT NULL,
      erfasst_am ", t_stamp, "
    )", tbl_opts, ";
  ")
  exec_create_if_missing("sources", sql_sources)

  # ----------------------------------------------------------------------------
  # 3. TABLE: texts (case texts with foreign key to sources)
  # ----------------------------------------------------------------------------
  sql_texts <- paste0("
    CREATE TABLE IF NOT EXISTS texts (
      text_id ", pk_auto, ",
      text MEDIUMTEXT NOT NULL,
      source_id INT NOT NULL,
      FOREIGN KEY (source_id) REFERENCES sources (source_id) ON DELETE RESTRICT
    )", tbl_opts, ";
  ")
  exec_create_if_missing("texts", sql_texts)

  # ----------------------------------------------------------------------------
  # 4. TABLE: user_ratings (recorded codings and gold standards)
  # ----------------------------------------------------------------------------
  sql_user_ratings <- paste0("
    CREATE TABLE IF NOT EXISTS user_ratings (
      rating_id ", pk_auto, ",
      user_id INT NOT NULL,
      text_id INT NOT NULL,
      kategorie VARCHAR(128) NOT NULL,
      bewertung INT NOT NULL,
      typ VARCHAR(64) NOT NULL,
      source_id INT,
      zeitstempel ", t_stamp, ",
      FOREIGN KEY (text_id) REFERENCES texts (text_id),
      FOREIGN KEY (source_id) REFERENCES sources (source_id)
    )", tbl_opts, ";
  ")
  exec_create_if_missing("user_ratings", sql_user_ratings)

  # ----------------------------------------------------------------------------
  # 5. TABLE: coding_training (training logs with reliability metrics)
  # ----------------------------------------------------------------------------
  sql_coding_training <- paste0("
    CREATE TABLE IF NOT EXISTS coding_training (
      training_id ", pk_auto, ",
      user_id INT NOT NULL,
      kategorie VARCHAR(128) NOT NULL,
      datum ", t_date, ",
      anzahl_einheiten INT NOT NULL,
      accuracy ", num_real, ",
      balanced_accuracy ", num_real, ",
      iota_index ", num_real, ",
      avg_iota2 ", num_real, ",
      cohens_kappa ", num_real, ",
      kappa_linear ", num_real, ",
      kappa_squared ", num_real, ",
      fleiss_kappa ", num_real, ",
      kendall_w ", num_real, ",
      alpha_nominal ", num_real, ",
      alpha_ordinal ", num_real, ",
      gwet_ac1 ", num_real, ",
      gwet_ac2_quadratic ", num_real, ",
      macro_precision ", num_real, ",
      macro_recall ", num_real, ",
      macro_f1 ", num_real, ",
      zeitstempel ", t_stamp, "
    )", tbl_opts, ";
  ")
  exec_create_if_missing("coding_training", sql_coding_training)

  # ----------------------------------------------------------------------------
  # 6. TABLE: scale_definitions (coding scale catalog)
  # ----------------------------------------------------------------------------
  sql_scale_definitions <- paste0("
    CREATE TABLE IF NOT EXISTS scale_definitions (
      scale_id ", pk_auto, ",
      short_label VARCHAR(64) NOT NULL,
      name VARCHAR(255) UNIQUE NOT NULL,
      max_value INT NOT NULL,
      def_desc TEXT,
      def_n_0 TEXT,
      def_n_1 TEXT,
      def_n_2 TEXT,
      def_n_3 TEXT,
      def_n_4 TEXT,
      def_n_5 TEXT
    )", tbl_opts, ";
  ")
  exec_create_if_missing("scale_definitions", sql_scale_definitions)

  # ----------------------------------------------------------------------------
  # 7. TABLE: user_source_permissions (per-user text source authorization)
  # ----------------------------------------------------------------------------
  sql_user_source_permissions <- paste0("
    CREATE TABLE IF NOT EXISTS user_source_permissions (
      user_id INT NOT NULL,
      source_id INT NOT NULL,
      erstellt_am ", t_stamp, ",
      PRIMARY KEY (user_id, source_id),
      FOREIGN KEY (source_id) REFERENCES sources (source_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("user_source_permissions", sql_user_source_permissions)

  # ----------------------------------------------------------------------------
  # 8. TABLE: user_coding_source_permissions (per-user coding source access)
  # ----------------------------------------------------------------------------
  sql_user_coding_source_permissions <- paste0("
    CREATE TABLE IF NOT EXISTS user_coding_source_permissions (
      user_id INT NOT NULL,
      source_id INT NOT NULL,
      erstellt_am ", t_stamp, ",
      PRIMARY KEY (user_id, source_id),
      FOREIGN KEY (source_id) REFERENCES sources (source_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("user_coding_source_permissions", sql_user_coding_source_permissions)

  # ----------------------------------------------------------------------------
  # 9. TABLE: user_scale_permissions (per-user scale authorization)
  # ----------------------------------------------------------------------------
  sql_user_scale_permissions <- paste0("
    CREATE TABLE IF NOT EXISTS user_scale_permissions (
      user_id INT NOT NULL,
      scale_id INT NOT NULL,
      erstellt_am ", t_stamp, ",
      PRIMARY KEY (user_id, scale_id),
      FOREIGN KEY (scale_id) REFERENCES scale_definitions (scale_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("user_scale_permissions", sql_user_scale_permissions)

  # ----------------------------------------------------------------------------
  # 10. TABLE: reliability_sessions (blind multi-rater category quality sessions)
  # ----------------------------------------------------------------------------
  sql_reliability_sessions <- paste0("
    CREATE TABLE IF NOT EXISTS reliability_sessions (
      session_id ", pk_auto, ",
      title VARCHAR(255) NOT NULL,
      kategorie VARCHAR(128) NOT NULL,
      source_id INT,
      n_texts INT NOT NULL,
      created_by INT NOT NULL,
      status VARCHAR(32) DEFAULT 'open' NOT NULL,
      created_at ", t_stamp, ",
      updated_at ", t_stamp, ",
      FOREIGN KEY (created_by) REFERENCES user_tokens (user_id),
      FOREIGN KEY (source_id) REFERENCES sources (source_id) ON DELETE SET NULL
    )", tbl_opts, ";
  ")
  exec_create_if_missing("reliability_sessions", sql_reliability_sessions)

  # ----------------------------------------------------------------------------
  # 11. TABLE: reliability_session_items (frozen identical text set per session)
  # ----------------------------------------------------------------------------
  sql_reliability_session_items <- paste0("
    CREATE TABLE IF NOT EXISTS reliability_session_items (
      session_id INT NOT NULL,
      text_id INT NOT NULL,
      item_order INT NOT NULL,
      PRIMARY KEY (session_id, text_id),
      FOREIGN KEY (session_id) REFERENCES reliability_sessions (session_id) ON DELETE CASCADE,
      FOREIGN KEY (text_id) REFERENCES texts (text_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("reliability_session_items", sql_reliability_session_items)

  # ----------------------------------------------------------------------------
  # 12. TABLE: reliability_session_ratings (blind coder ratings, isolated store)
  # ----------------------------------------------------------------------------
  sql_reliability_session_ratings <- paste0("
    CREATE TABLE IF NOT EXISTS reliability_session_ratings (
      session_rating_id ", pk_auto, ",
      session_id INT NOT NULL,
      text_id INT NOT NULL,
      user_id INT NOT NULL,
      bewertung INT NOT NULL,
      zeitstempel ", t_stamp, ",
      UNIQUE (session_id, text_id, user_id),
      FOREIGN KEY (session_id) REFERENCES reliability_sessions (session_id) ON DELETE CASCADE,
      FOREIGN KEY (text_id) REFERENCES texts (text_id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES user_tokens (user_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("reliability_session_ratings", sql_reliability_session_ratings)

  # ----------------------------------------------------------------------------
  # 13. TABLE: reliability_session_metrics (persisted multi-rater reliability)
  # ----------------------------------------------------------------------------
  sql_reliability_session_metrics <- paste0("
    CREATE TABLE IF NOT EXISTS reliability_session_metrics (
      session_id INT PRIMARY KEY,
      n_raters INT NOT NULL,
      n_complete_raters INT NOT NULL,
      n_common_items INT NOT NULL,
      agreement_pct ", num_real, ",
      fleiss_kappa ", num_real, ",
      alpha_nominal ", num_real, ",
      alpha_ordinal ", num_real, ",
      gwet_ac1 ", num_real, ",
      gwet_ac2_quadratic ", num_real, ",
      kendall_w ", num_real, ",
      avg_iota2 ", num_real, ",
      iota_index ", num_real, ",
      calculated_at ", t_stamp, ",
      FOREIGN KEY (session_id) REFERENCES reliability_sessions (session_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("reliability_session_metrics", sql_reliability_session_metrics)

  # ----------------------------------------------------------------------------
  # 14. TABLE: reliability_session_pairwise (persisted pairwise coder metrics)
  # ----------------------------------------------------------------------------
  sql_reliability_session_pairwise <- paste0("
    CREATE TABLE IF NOT EXISTS reliability_session_pairwise (
      pairwise_id ", pk_auto, ",
      session_id INT NOT NULL,
      user_id_1 INT NOT NULL,
      user_id_2 INT NOT NULL,
      n_common_items INT NOT NULL,
      agreement_pct ", num_real, ",
      cohens_kappa ", num_real, ",
      kappa_linear ", num_real, ",
      kappa_squared ", num_real, ",
      alpha_nominal ", num_real, ",
      alpha_ordinal ", num_real, ",
      gwet_ac1 ", num_real, ",
      gwet_ac2_quadratic ", num_real, ",
      kendall_w ", num_real, ",
      avg_iota2 ", num_real, ",
      iota_index ", num_real, ",
      calculated_at ", t_stamp, ",
      UNIQUE (session_id, user_id_1, user_id_2),
      FOREIGN KEY (session_id) REFERENCES reliability_sessions (session_id) ON DELETE CASCADE
    )", tbl_opts, ";
  ")
  exec_create_if_missing("reliability_session_pairwise", sql_reliability_session_pairwise)

  if (verbose) {
    if (n_created > 0L) {
      message("Tables initialized successfully (", n_created, " created).")
    } else {
      message("All required tables already exist (no DDL executed).")
    }
  }

  return(TRUE)
}
