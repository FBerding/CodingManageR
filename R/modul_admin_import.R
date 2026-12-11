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
# ADMIN TAB 7A: CSV IMPORT & RAW TABLE DOWNLOADS (modul_admin_import.R)
# ==============================================================================

#' Register Admin Tab 7 CSV Import, Schema Validation & Table Download Logic
#'
#' Registers reactive outputs, file upload observers, schema confirmation
#' modals, raw table CSV downloads, and empty CSV template download handlers.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_import_export_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  scales_trigger <- ctx$scales_trigger
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  user_table_trigger <- ctx$user_table_trigger
  texts_table_trigger <- ctx$texts_table_trigger
  sources_trigger <- ctx$sources_trigger
  scales_table_trigger <- ctx$scales_table_trigger
  pending_import <- ctx$pending_import

  clean_columns <- function(df) {
    clean_table_columns(df)
  }

  get_table_pk <- function(tbl) {
    get_table_pk_definition(tbl)
  }

  allowed_import_tables <- c(
    "user_tokens", "scale_definitions", "sources", "texts", "user_ratings",
    "coding_training", "user_source_permissions", "user_coding_source_permissions",
    "user_scale_permissions", "reliability_sessions", "reliability_session_items",
    "reliability_session_ratings", "reliability_session_metrics", "reliability_session_pairwise"
  )

  validiere_schema_und_starte_bestaetigung <- function(tabellen_name, neues_df) {
    lang <- get_lang()
    if (is.null(tabellen_name) || !(as.character(tabellen_name) %in% allowed_import_tables)) {
      showNotification(tr("common.safe_operation_error", lang), type = "error")
      return(FALSE)
    }
    tabelle_existiert <- dbExistsTable(db_con, tabellen_name)
    if (tabelle_existiert) {
      alte_spalten <- dbListFields(db_con, tabellen_name)
      neue_spalten <- colnames(neues_df)
      if (length(alte_spalten) != length(neue_spalten) || !all(alte_spalten %in% neue_spalten)) {
        fehlende_oder_falsche <- setdiff(union(alte_spalten, neue_spalten), intersect(alte_spalten, neue_spalten))
        showNotification(
          tr("admin.upload_schema_err_r", lang, tabellen_name, paste(fehlende_oder_falsche, collapse = ", ")),
          type = "error", duration = 15
        )
        return(FALSE)
      }
      neues_df <- neues_df[, alte_spalten, drop = FALSE]
    }

    pk_col <- get_table_pk(tabellen_name)
    existing_ids <- if (!is.null(pk_col) && pk_col %in% colnames(neues_df)) {
      tryCatch({
        dbGetQuery(db_con, paste0("SELECT DISTINCT ", pk_col, " FROM ", tabellen_name))[[pk_col]]
      }, error = function(e) c())
    } else {
      c()
    }

    conflicts <- if (length(existing_ids) > 0) {
      intersect(as.character(neues_df[[pk_col]]), as.character(existing_ids))
    } else {
      character(0)
    }

    n_conflicts <- length(conflicts)
    n_new <- nrow(neues_df) - n_conflicts
    old_count <- length(existing_ids)

    pending_import(list(
      table = tabellen_name,
      data = neues_df,
      pk = pk_col,
      conflicts = conflicts,
      old_rows = old_count,
      new_rows = nrow(neues_df),
      brand_new_rows = n_new
    ))

    conflict_choices <- setNames(
      c("overwrite", "skip"),
      c(tr("admin.upload_mode_overwrite", lang), tr("admin.upload_mode_skip", lang))
    )

    showModal(modalDialog(
      title = div(icon("file-import", class = "text-primary me-2"), paste0("\U0001f4e5 ", tr("admin.upload_modal_title", lang, tabellen_name))),
      size = "m",
      easyClose = FALSE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_confirm_append_table"), tr("admin.btn_confirm_import", lang), class = "btn-success", icon = icon("plus-circle"))
      ),
      div(
        p(tr("admin.upload_modal_desc", lang, tabellen_name)),
        div(class = "alert alert-light border py-2 mb-3",
            tags$ul(style = "margin: 0; padding-left: 20px;",
                    tags$li(paste0(tr("admin.upload_old_rows", lang), " ", old_count)),
                    tags$li(paste0(tr("admin.upload_new_rows", lang), " ", nrow(neues_df))),
                    tags$li(tr("admin.upload_new_brand_new_rows", lang, n_new))
            )
        ),
        if (n_conflicts > 0) {
          tagList(
            div(class = "alert alert-warning py-2 mb-3",
                div(class = "d-flex align-items-center mb-1",
                    icon("exclamation-triangle", class = "me-2 text-warning fs-5"),
                    tags$strong(tr("admin.upload_conflict_warning", lang, n_conflicts))
                ),
                p(class = "small mb-1 text-muted",
                  tr("admin.upload_conflict_ids", lang, paste0(paste(head(conflicts, 8), collapse = ", "), if (n_conflicts > 8) "..." else ""))
                )
            ),
            div(class = "mb-3 p-3 bg-light rounded border",
                tags$label(class = "form-label fw-bold small text-dark",
                           icon("question-circle", class = "me-1 text-primary"),
                           tr("admin.upload_conflict_choice", lang)),
                radioButtons(
                  ns("conflict_resolution_mode"),
                  label = NULL,
                  choices = conflict_choices,
                  selected = "overwrite"
                )
            )
          )
        } else {
          div(class = "alert alert-success py-2 mb-3",
              icon("check-circle", class = "me-2 text-success"),
              tr("admin.upload_no_conflicts", lang, nrow(neues_df))
          )
        },
        p(class = "text-muted small mb-0",
          icon("info-circle", class = "me-1 text-primary"),
          tr("admin.upload_modal_tx_hint", lang, tabellen_name)
        )
      )
    ))
    return(TRUE)
  }

  observeEvent(input$btn_confirm_append_table, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    req(pending_import())
    target <- pending_import()

    mode <- if (!is.null(input$conflict_resolution_mode)) input$conflict_resolution_mode else "overwrite"

    tryCatch({
      if (is.null(target$table) || !(as.character(target$table) %in% allowed_import_tables)) {
        stop("Disallowed import target table.", call. = FALSE)
      }
      df_to_process <- target$data
      if (identical(target$table, "user_tokens") && nrow(df_to_process) > 0L) {
        if ("permissions" %in% colnames(df_to_process)) {
          perms_vec <- as.character(df_to_process$permissions)
          if (any(is.na(perms_vec) | !(perms_vec %in% c("admin", "user")))) {
            showNotification(tr("common.safe_operation_error", lang), type = "error", duration = 10)
            return()
          }
        }
        if ("token" %in% colnames(df_to_process)) {
          raw_tokens <- as.character(df_to_process$token)
          # Validate every non-hashed plaintext password against the same hygiene rules as UI forms
          for (tok in raw_tokens) {
            if (!is_password_hashed(tok)) {
              pw_chk <- validate_new_password(tok, tok)
              if (!isTRUE(pw_chk$valid)) {
                showNotification(tr(pw_chk$error_key, lang), type = "error", duration = 10)
                return()
              }
            }
          }
          # Hash plaintext tokens on bulk CSV import while preserving existing Argon2id hashes
          df_to_process$token <- vapply(
            raw_tokens,
            ensure_password_hashed,
            character(1),
            USE.NAMES = FALSE
          )
        }
      }
      pk <- target$pk
      conflicts <- target$conflicts

      rows_added <- 0
      rows_updated <- 0

      # Create rotated local SQLite backup before applying bulk import mutations
      create_sqlite_backup_if_applicable(db_con)

      with_db_transaction(db_con, function(tx_con) {
        if (length(conflicts) > 0 && !is.null(pk)) {
          if (mode == "skip") {
            df_to_insert <- df_to_process[!as.character(df_to_process[[pk]]) %in% conflicts, , drop = FALSE]
            if (nrow(df_to_insert) > 0) {
              dbAppendTable(tx_con, name = target$table, value = df_to_insert)
            }
            rows_added <<- nrow(df_to_insert)
            rows_updated <<- 0
          } else {
            for (cid in conflicts) {
              cid_val <- if (grepl("^[0-9]+$", as.character(cid))) as.integer(cid) else as.character(cid)
              dbExecute(tx_con, paste0("DELETE FROM ", target$table, " WHERE ", pk, " = ?"), params = list(cid_val))
            }
            dbAppendTable(tx_con, name = target$table, value = df_to_process)
            rows_updated <<- length(conflicts)
            rows_added <<- nrow(df_to_process) - length(conflicts)
          }
        } else {
          dbAppendTable(tx_con, name = target$table, value = df_to_process)
          rows_added <<- nrow(df_to_process)
          rows_updated <<- 0
        }
      })

      removeModal()
      pending_import(NULL)

      actor_name <- if (is.function(ctx$aktiver_admin)) ctx$aktiver_admin() else "admin"
      log_security_event(
        db_con,
        event_type = "csv_import",
        actor_user = actor_name,
        target_user = target$table,
        details = sprintf("added=%d, updated=%d, mode=%s", as.integer(rows_added), as.integer(rows_updated), mode)
      )

      if (target$table == "texts") texts_table_trigger(texts_table_trigger() + 1)
      if (target$table == "sources") {
        sources_trigger(sources_trigger() + 1)
        texts_table_trigger(texts_table_trigger() + 1)
        user_table_trigger(user_table_trigger() + 1)
      }
      if (target$table == "user_tokens") user_table_trigger(user_table_trigger() + 1)
      if (target$table == "scale_definitions") {
        scales_table_trigger(scales_table_trigger() + 1)
        if (!is.null(scales_trigger) && is.function(scales_trigger)) {
          scales_trigger(scales_trigger() + 1)
        }
      }

      summary_txt <- if (rows_updated > 0) {
        tr("admin.upload_summary_overwrite", lang, rows_added, rows_updated)
      } else {
        tr("admin.upload_summary_skip", lang, rows_added)
      }
      showNotification(tr("admin.upload_success", lang, target$table, summary_txt), type = "message", duration = 8)
    }, error = function(e) {
      safe_err <- format_safe_ui_error(e, lang, "csv_import")
      showNotification(
        tr("admin.upload_tx_error", lang, target$table, safe_err),
        type = "error",
        duration = 15
      )
    })
  })

  observeEvent(input$upload_scales_file, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    req(input$upload_scales_file)
    tryCatch({
      data <- read.csv(input$upload_scales_file$datapath, stringsAsFactors = FALSE, sep = ";", fileEncoding = "UTF-8", blank.lines.skip = TRUE, strip.white = TRUE)
      data <- clean_columns(data)
      validiere_schema_und_starte_bestaetigung("scale_definitions", data)
    }, error = function(e) { showNotification(format_safe_ui_error(e, lang, "csv_upload_scales"), type = "error") })
  })

  observeEvent(input$upload_texts_file, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    req(input$upload_texts_file)
    tryCatch({
      data <- read.csv(input$upload_texts_file$datapath, stringsAsFactors = FALSE, sep = ";", fileEncoding = "UTF-8", blank.lines.skip = TRUE, strip.white = TRUE)
      data <- clean_columns(data)
      colnames(data)[colnames(data) == "id"]   <- "text_id"
      colnames(data)[colnames(data) %in% c("befund_text", "inhalt")] <- "text"

      if (!"source_id" %in% colnames(data)) {
        showNotification(tr("admin.upload_missing_col_source", lang), type = "error", duration = 12)
        return()
      }

      gueltige_sources <- tryCatch({
        dbGetQuery(db_con, "SELECT source_id FROM sources")$source_id
      }, error = function(e) integer(0))

      ungueltige_ids <- setdiff(unique(as.integer(data$source_id)), gueltige_sources)
      if (length(ungueltige_ids) > 0) {
        showNotification(
          tr("admin.upload_err_fk_ids", lang, paste(ungueltige_ids, collapse = ", ")),
          type = "error", duration = 15
        )
        return()
      }

      validiere_schema_und_starte_bestaetigung("texts", data)
    }, error = function(e) { showNotification(format_safe_ui_error(e, lang, "csv_upload_texts"), type = "error") })
  })

  observeEvent(input$upload_sources_file, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    req(input$upload_sources_file)
    tryCatch({
      data <- read.csv(input$upload_sources_file$datapath, stringsAsFactors = FALSE, sep = ";", fileEncoding = "UTF-8", blank.lines.skip = TRUE, strip.white = TRUE)
      data <- clean_columns(data)
      colnames(data)[colnames(data) == "id"] <- "source_id"

      aktuelle_zeit <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
      if (!"erfasst_am" %in% colnames(data)) {
        data$erfasst_am <- aktuelle_zeit
      } else {
        leere_idx <- is.na(data$erfasst_am) | trimws(as.character(data$erfasst_am)) == "" | tolower(trimws(as.character(data$erfasst_am))) == "na"
        if (any(leere_idx)) {
          data$erfasst_am[leere_idx] <- aktuelle_zeit
        }
      }

      validiere_schema_und_starte_bestaetigung("sources", data)
    }, error = function(e) { showNotification(format_safe_ui_error(e, lang, "csv_upload_sources"), type = "error") })
  })

  observeEvent(input$upload_ratings_file, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    req(input$upload_ratings_file)
    tryCatch({
      data <- read.csv(input$upload_ratings_file$datapath, stringsAsFactors = FALSE, sep = ";", fileEncoding = "UTF-8", blank.lines.skip = TRUE, strip.white = TRUE)
      data <- clean_columns(data)
      validiere_schema_und_starte_bestaetigung("user_ratings", data)
    }, error = function(e) { showNotification(format_safe_ui_error(e, lang, "csv_upload_ratings"), type = "error") })
  })

  observeEvent(input$upload_training_file, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    req(input$upload_training_file)
    tryCatch({
      data <- read.csv(input$upload_training_file$datapath, stringsAsFactors = FALSE, sep = ";", fileEncoding = "UTF-8", blank.lines.skip = TRUE, strip.white = TRUE)
      data <- clean_columns(data)
      validiere_schema_und_starte_bestaetigung("coding_training", data)
    }, error = function(e) { showNotification(format_safe_ui_error(e, lang, "csv_upload_training"), type = "error") })
  })

  erzeuge_csv_download <- function(tabellen_name) {
    allowed_export_tables <- c("scale_definitions", "texts", "sources", "user_ratings", "coding_training")
    downloadHandler(
      filename = function() { paste0(tabellen_name, "_export_", Sys.Date(), ".csv") },
      content = function(file) {
        if (!is_admin_authorized() || !tabellen_name %in% allowed_export_tables) {
          stop("Unauthorized export request.", call. = FALSE)
        }
        data <- sanitize_csv_dataframe(dbReadTable(db_con, tabellen_name))
        write.csv2(data, file, row.names = FALSE, fileEncoding = "UTF-8")
      }
    )
  }

  # CSV template generation: produces an empty CSV with exact column headers (0 rows)
  erzeuge_csv_vorlage <- function(tabellen_name) {
    downloadHandler(
      filename = function() { paste0(tabellen_name, "_vorlage.csv") },
      content = function(file) {
        if (!is_admin_authorized()) stop("Unauthorized template request.", call. = FALSE)
        cols <- tryCatch({
          dbListFields(db_con, tabellen_name)
        }, error = function(e) character(0))

        if (length(cols) == 0) {
          cols <- switch(tabellen_name,
            "user_tokens" = c("user_id", "username", "token", "permissions", "is_active"),
            "scale_definitions" = c("scale_id", "short_label", "name", "max_value", "def_desc", "def_n_0", "def_n_1", "def_n_2", "def_n_3", "def_n_4", "def_n_5"),
            "texts" = c("text_id", "text", "source_id"),
            "sources" = c("source_id", "Kurzreferenz", "Referenz", "Lizenz", "erfasst_am"),
            "user_ratings" = c("rating_id", "text_id", "user_id", "kategorie", "bewertung", "zeitstempel", "typ", "source_id"),
            "coding_training" = c("training_id", "user_id", "kategorie", "datum", "anzahl_einheiten", "accuracy", "balanced_accuracy", "iota_index", "avg_iota2", "cohens_kappa", "kappa_linear", "kappa_squared", "fleiss_kappa", "kendall_w", "alpha_nominal", "alpha_ordinal", "gwet_ac1", "gwet_ac2_quadratic", "macro_precision", "macro_recall", "macro_f1", "zeitstempel"),
            "user_source_permissions" = c("user_id", "source_id", "erstellt_am"),
            "user_coding_source_permissions" = c("user_id", "source_id", "erstellt_am"),
            "user_scale_permissions" = c("user_id", "scale_id", "erstellt_am"),
            character(0)
          )
        }

        template_df <- as.data.frame(matrix(character(0), nrow = 0, ncol = length(cols)))
        colnames(template_df) <- cols
        write.csv2(template_df, file, row.names = FALSE, fileEncoding = "UTF-8")
      }
    )
  }

  # ==========================================================================
  # CSV DOWNLOADS & EXPORT HELPERS
  # ==========================================================================

  output$download_scales_btn       <- erzeuge_csv_download("scale_definitions")
  output$download_texts_btn        <- erzeuge_csv_download("texts")
  output$download_sources_btn      <- erzeuge_csv_download("sources")
  output$download_ratings_btn      <- erzeuge_csv_download("user_ratings")
  output$download_training_log_btn <- erzeuge_csv_download("coding_training")

  # Outputs for CSV templates (column headers only)
  output$download_template_scales   <- erzeuge_csv_vorlage("scale_definitions")
  output$download_template_texts    <- erzeuge_csv_vorlage("texts")
  output$download_template_sources  <- erzeuge_csv_vorlage("sources")
  output$download_template_ratings  <- erzeuge_csv_vorlage("user_ratings")
  output$download_template_training <- erzeuge_csv_vorlage("coding_training")

  invisible(NULL)
}
