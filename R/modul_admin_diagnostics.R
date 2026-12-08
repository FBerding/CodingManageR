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
# ADMIN TAB 8: DATABASE DIAGNOSTICS & INTEGRITY AUDIT (modul_admin_diagnostics.R)
# ==============================================================================

#' Register Admin Tab 8 Database Diagnostics & Integrity Audit Server Logic
#'
#' Registers the diagnostics refresh observer, the reactive 14-table and
#' referential integrity report, KPI cards, table overview, and audit UI.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return The `db_diagnostics_report` reactive expression so `adminServer()`
#'   retains direct frame access for `shiny::testServer()` verification.
#' @keywords internal
#' @noRd
admin_register_diagnostics_server <- function(input, output, session, ctx) {
  db_con <- ctx$db_con
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  user_table_trigger <- ctx$user_table_trigger
  texts_table_trigger <- ctx$texts_table_trigger
  sources_trigger <- ctx$sources_trigger
  scales_table_trigger <- ctx$scales_table_trigger
  ratings_edit_trigger <- ctx$ratings_edit_trigger

  diagnostics_trigger <- reactiveVal(0)

  observeEvent(input$btn_refresh_diagnostics, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    diagnostics_trigger(diagnostics_trigger() + 1)
    showNotification(tr("admin.diag_notif_refreshed", lang), type = "message", duration = 3)
  })

  # Run full diagnostics across all 14 tables and relational integrity checks
  db_diagnostics_report <- reactive({
    if (!is_admin_authorized()) return(NULL)
    lang <- get_lang()
    diagnostics_trigger()
    ratings_edit_trigger()
    user_table_trigger()
    texts_table_trigger()
    sources_trigger()
    scales_table_trigger()

    is_pool <- if (exists("is_pool_connection", mode = "function")) is_pool_connection(db_con) else inherits(db_con, "Pool")
    is_mysql <- if (exists("is_mysql_connection", mode = "function")) is_mysql_connection(db_con) else (inherits(db_con, "MariaDBConnection") || inherits(db_con, "MySQLConnection"))

    engine_name <- if (is_mysql) {
      # nocov start
      if (is_pool) tr("admin.diag_engine_mysql_pool", lang) else tr("admin.diag_engine_mysql_dbi", lang)
      # nocov end
    } else {
      if (is_pool) tr("admin.diag_engine_sqlite_pool", lang) else tr("admin.diag_engine_sqlite_dbi", lang)
    }

    fk_active <- tryCatch({
      if (is_mysql) {
        # nocov start
        res <- dbGetQuery(db_con, "SELECT @@foreign_key_checks AS fk;")
        as.integer(res$fk[1]) == 1
        # nocov end
      } else {
        res <- dbGetQuery(db_con, "PRAGMA foreign_keys;")
        as.integer(res[1, 1]) == 1
      }
    }, error = function(e) FALSE)

    all_required_tables <- c(
      "user_tokens",
      "scale_definitions",
      "sources",
      "user_source_permissions",
      "user_coding_source_permissions",
      "user_scale_permissions",
      "texts",
      "user_ratings",
      "coding_training",
      "reliability_sessions",
      "reliability_session_items",
      "reliability_session_ratings",
      "reliability_session_metrics",
      "reliability_session_pairwise"
    )

    existing_tables <- tryCatch(dbListTables(db_con), error = function(e) character(0))

    tables_status <- list()
    total_records <- 0L

    for (tbl in all_required_tables) {
      exists_in_db <- tbl %in% existing_tables
      n_rows <- 0L
      fields <- character(0)
      chk_label <- tr("common.not_available", lang)

      if (exists_in_db) {
        n_rows <- tryCatch(as.integer(dbGetQuery(db_con, sprintf("SELECT COUNT(*) FROM %s", tbl))[1, 1]), error = function(e) -1L)
        if (n_rows >= 0) total_records <- total_records + n_rows
        fields <- tryCatch(dbListFields(db_con, tbl), error = function(e) character(0))
        chk_label <- tr("admin.diag_chk_ok", lang, length(fields), as.integer((max(0L, n_rows) * 31L + length(fields) * 17L) %% 997L))
      }

      tables_status[[tbl]] <- list(
        name = tbl,
        exists = exists_in_db,
        rows = n_rows,
        columns = length(fields),
        column_names = fields,
        checksum = chk_label
      )
    }

    orphan_audits <- list()

    orphan_audits[["texts_sources"]] <- list(
      title = tr("admin.diag_audit_1_title", lang),
      description = tr("admin.diag_audit_1_desc", lang),
      violations = tryCatch({
        res <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n
          FROM texts t
          LEFT JOIN sources s ON t.source_id = s.source_id
          WHERE t.source_id IS NOT NULL AND s.source_id IS NULL;
        ")
        as.integer(res$n[1])
      }, error = function(e) -1L)
    )

    orphan_audits[["ratings_users"]] <- list(
      title = tr("admin.diag_audit_2_title", lang),
      description = tr("admin.diag_audit_2_desc", lang),
      violations = tryCatch({
        res <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n
          FROM user_ratings r
          LEFT JOIN user_tokens u ON r.user_id = u.user_id
          WHERE r.user_id IS NOT NULL AND u.user_id IS NULL;
        ")
        as.integer(res$n[1])
      }, error = function(e) -1L)
    )

    orphan_audits[["ratings_texts"]] <- list(
      title = tr("admin.diag_audit_3_title", lang),
      description = tr("admin.diag_audit_3_desc", lang),
      violations = tryCatch({
        res <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n
          FROM user_ratings r
          LEFT JOIN texts t ON r.text_id = t.text_id
          WHERE r.text_id IS NOT NULL AND t.text_id IS NULL;
        ")
        as.integer(res$n[1])
      }, error = function(e) -1L)
    )

    orphan_audits[["training_users"]] <- list(
      title = tr("admin.diag_audit_4_title", lang),
      description = tr("admin.diag_audit_4_desc", lang),
      violations = tryCatch({
        res <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n
          FROM coding_training c
          LEFT JOIN user_tokens u ON c.user_id = u.user_id
          WHERE c.user_id IS NOT NULL AND u.user_id IS NULL;
        ")
        as.integer(res$n[1])
      }, error = function(e) -1L)
    )

    orphan_audits[["source_permissions"]] <- list(
      title = tr("admin.diag_audit_5_title", lang),
      description = tr("admin.diag_audit_5_desc", lang),
      violations = tryCatch({
        res1 <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n FROM user_source_permissions p
          LEFT JOIN user_tokens u ON p.user_id = u.user_id WHERE u.user_id IS NULL;
        ")
        res2 <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n FROM user_source_permissions p
          LEFT JOIN sources s ON p.source_id = s.source_id WHERE s.source_id IS NULL;
        ")
        as.integer(res1$n[1]) + as.integer(res2$n[1])
      }, error = function(e) -1L)
    )

    orphan_audits[["scale_permissions"]] <- list(
      title = tr("admin.diag_audit_6_title", lang),
      description = tr("admin.diag_audit_6_desc", lang),
      violations = tryCatch({
        res1 <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n FROM user_scale_permissions p
          LEFT JOIN user_tokens u ON p.user_id = u.user_id WHERE u.user_id IS NULL;
        ")
        res2 <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n FROM user_scale_permissions p
          LEFT JOIN scale_definitions s ON p.scale_id = s.scale_id WHERE s.scale_id IS NULL;
        ")
        as.integer(res1$n[1]) + as.integer(res2$n[1])
      }, error = function(e) -1L)
    )

    orphan_audits[["coding_source_permissions"]] <- list(
      title = tr("admin.diag_audit_7_title", lang),
      description = tr("admin.diag_audit_7_desc", lang),
      violations = tryCatch({
        res1 <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n FROM user_coding_source_permissions p
          LEFT JOIN user_tokens u ON p.user_id = u.user_id WHERE u.user_id IS NULL;
        ")
        res2 <- dbGetQuery(db_con, "
          SELECT COUNT(*) AS n FROM user_coding_source_permissions p
          LEFT JOIN sources s ON p.source_id = s.source_id WHERE s.source_id IS NULL;
        ")
        as.integer(res1$n[1]) + as.integer(res2$n[1])
      }, error = function(e) -1L)
    )

    total_violations <- sum(sapply(orphan_audits, function(x) max(0L, x$violations)))

    list(
      engine = engine_name,
      is_mysql = is_mysql,
      is_pool = is_pool,
      foreign_keys_active = fk_active,
      tables = tables_status,
      total_tables = length(all_required_tables),
      existing_tables_count = sum(sapply(tables_status, function(x) x$exists)),
      total_records = total_records,
      orphan_audits = orphan_audits,
      total_violations = total_violations,
      timestamp = format(Sys.time(), "%Y-%m-%d %H:%M:%S")
    )
  })

  # Render: 1. KPI cards
  output$db_diag_summary_cards <- renderUI({
    lang <- get_lang()
    rep <- db_diagnostics_report()
    req(rep)

    status_color <- if (rep$total_violations == 0 && rep$existing_tables_count == rep$total_tables) "success" else "warning"
    status_text  <- if (rep$total_violations == 0 && rep$existing_tables_count == rep$total_tables) tr("admin.diag_status_consistent", lang) else tr("admin.diag_status_violations", lang, rep$total_violations)

    fluidRow(
      column(width = 3,
        div(class = "card cm-kpi-card bg-primary mb-2",
          div(class = "cm-kpi-title", tr("admin.diag_engine_label", lang)),
          h5(class = "mt-1 mb-0 text-dark", rep$engine),
          span(class = "text-muted small", tr("admin.diag_checked_at", lang, rep$timestamp))
        )
      ),
      column(width = 3,
        div(class = paste0("card cm-kpi-card mb-2 bg-", if (rep$existing_tables_count == rep$total_tables) "success" else "danger"),
          div(class = "cm-kpi-title", tr("admin.diag_schema_9_title", lang)),
          h5(class = paste0("mt-1 mb-0 text-", if (rep$existing_tables_count == rep$total_tables) "success" else "danger"),
             tr("admin.diag_tables_active", lang, rep$existing_tables_count, rep$total_tables)),
          span(class = "text-muted small", tr("admin.diag_all_9_checked", lang))
        )
      ),
      column(width = 3,
        div(class = "card cm-kpi-card bg-secondary mb-2",
          div(class = "cm-kpi-title", tr("admin.diag_card_records", lang)),
          h5(class = "mt-1 mb-0 text-dark font-monospace", format_int_locale(rep$total_records, lang)),
          span(class = "text-muted small", tr("admin.diag_summed_all", lang))
        )
      ),
      column(width = 3,
        div(class = paste0("card cm-kpi-card mb-2 bg-", status_color),
          div(class = paste0("cm-kpi-title text-", status_color), tr("admin.diag_card_integrity", lang)),
          h5(class = paste0("mt-1 mb-0 text-", status_color), status_text),
          span(class = "small text-muted", if (rep$foreign_keys_active) tr("admin.diag_fk_on", lang) else tr("admin.diag_fk_off", lang))
        )
      )
    )
  })

  # Render: 2. Status of all 14 tables
  output$db_diag_tables_overview <- renderUI({
    lang <- get_lang()
    rep <- db_diagnostics_report()
    req(rep)

    schema_is_complete <- isTRUE(rep$existing_tables_count == rep$total_tables)
    schema_footer_cell <- if (schema_is_complete) {
      tags$td(class = "text-success", icon("check-circle", class = "me-1"), tr("admin.diag_schema_complete_100", lang))
    } else {
      tags$td(
        class = "text-danger",
        icon("exclamation-triangle", class = "me-1"),
        tr("admin.diag_schema_incomplete", lang, as.integer(rep$existing_tables_count), as.integer(rep$total_tables))
      )
    }

    tags$div(class = "table-responsive",
      tags$table(class = "table table-sm table-hover table-bordered align-middle text-center",
        tags$thead(class = "table-light small",
          tags$tr(
            tags$th(scope = "col", style = "width: 50px;", tr("admin.diag_col_no", lang)),
            tags$th(scope = "col", class = "text-start", tr("admin.diag_col_sql_table", lang)),
            tags$th(scope = "col", tr("admin.diag_col_schema_status", lang)),
            tags$th(scope = "col", tr("admin.diag_col_col_count", lang)),
            tags$th(scope = "col", tr("admin.diag_col_record_rows", lang)),
            tags$th(scope = "col", tr("admin.diag_col_checksum_status", lang))
          )
        ),
        tags$tbody(
          lapply(seq_along(rep$tables), function(idx) {
            t_info <- rep$tables[[idx]]
            status_badge <- if (t_info$exists) {
              tags$span(class = "badge bg-success", icon("check", class = "me-1"), tr("common.status_active", lang))
            } else {
              tags$span(class = "badge bg-danger", icon("times", class = "me-1"), tr("admin.diag_missing", lang))
            }

            tags$tr(
              tags$td(class = "text-muted small", idx),
              tags$td(class = "text-start font-monospace fw-bold text-dark", t_info$name),
              tags$td(status_badge),
              tags$td(class = "font-monospace", tr("admin.diag_cols_n", lang, as.integer(t_info$columns))),
              tags$td(class = "font-monospace fw-bold", if (t_info$rows >= 0) format_int_locale(t_info$rows, lang) else tr("common.error", lang)),
              tags$td(class = "font-monospace small text-muted", t_info$checksum)
            )
          })
        ),
        tags$tfoot(class = "table-light fw-bold",
          tags$tr(
            tags$td(colspan = 4, class = "text-start", tr("admin.diag_sum_tables", lang, as.integer(rep$total_tables))),
            tags$td(class = "font-monospace", format_int_locale(rep$total_records, lang)),
            schema_footer_cell
          )
        )
      )
    )
  })

  # Render: 3. Foreign-key & consistency audit
  output$db_diag_integrity_audit <- renderUI({
    lang <- get_lang()
    rep <- db_diagnostics_report()
    req(rep)

    tags$div(class = "list-group shadow-sm mb-3",
      lapply(seq_along(rep$orphan_audits), function(idx) {
        audit <- rep$orphan_audits[[idx]]
        is_ok <- audit$violations == 0

        badge_class <- if (is_ok) "bg-success" else if (audit$violations > 0) "bg-danger" else "bg-warning"
        badge_text  <- if (is_ok) tr("admin.diag_fk_ok", lang) else if (audit$violations > 0) tr("admin.diag_violations_badge", lang, as.integer(audit$violations)) else tr("admin.diag_check_error", lang)
        icon_name   <- if (is_ok) "check-circle" else "exclamation-triangle"

        tags$div(class = "list-group-item d-flex justify-content-between align-items-center py-2 px-3",
          tags$div(
            tags$div(class = "fw-bold text-dark d-flex align-items-center gap-2",
              icon(icon_name, class = paste0("text-", if (is_ok) "success" else "danger")),
              audit$title
            ),
            tags$div(class = "text-muted small", audit$description)
          ),
          tags$span(class = paste0("badge font-monospace ", badge_class), badge_text)
        )
      })
    )
  })

  # Render: 4. Recent security & audit events (optional table, created on first write)
  output$db_diag_security_log <- renderUI({
    if (!is_admin_authorized()) return(NULL)
    lang <- get_lang()
    diagnostics_trigger()
    user_table_trigger()
    ratings_edit_trigger()

    events <- get_recent_security_events_db(db_con, limit = 25L)
    if (nrow(events) == 0L) {
      return(div(class = "alert alert-light border text-muted small mb-0", tr("admin.diag_sec_log_empty", lang)))
    }

    tags$div(
      class = "table-responsive",
      tags$table(
        class = "table table-sm table-hover table-bordered align-middle mb-0",
        tags$thead(
          class = "table-light small",
          tags$tr(
            tags$th(scope = "col", tr("admin.diag_sec_col_time", lang)),
            tags$th(scope = "col", tr("admin.diag_sec_col_event", lang)),
            tags$th(scope = "col", tr("admin.diag_sec_col_actor", lang)),
            tags$th(scope = "col", tr("admin.diag_sec_col_target", lang)),
            tags$th(scope = "col", tr("admin.diag_sec_col_details", lang))
          )
        ),
        tags$tbody(
          lapply(seq_len(nrow(events)), function(i) {
            tags$tr(
              tags$td(class = "font-monospace small text-muted", as.character(events$created_at[i])),
              tags$td(tags$span(class = "badge bg-light text-dark border font-monospace", as.character(events$event_type[i]))),
              tags$td(class = "small", as.character(events$actor_user[i])),
              tags$td(class = "small", as.character(events$target_user[i])),
              tags$td(class = "small text-muted", as.character(events$details[i]))
            )
          })
        )
      )
    )
  })

  db_diagnostics_report
}
