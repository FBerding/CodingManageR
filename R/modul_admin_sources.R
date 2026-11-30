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
# ADMIN TAB 3: BIBLIOGRAPHIC SOURCES DIRECTORY (modul_admin_sources.R)
# ==============================================================================

#' Register Admin Tab 3 Bibliographic Source Management Server Logic
#'
#' Registers reactive outputs and observers for listing, creating, editing,
#' and deleting bibliographic sources inside the admin module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_sources_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  user_table_trigger <- ctx$user_table_trigger
  texts_table_trigger <- ctx$texts_table_trigger
  sources_trigger <- ctx$sources_trigger
  source_to_edit   <- reactiveVal(NULL)
  source_to_delete <- reactiveVal(NULL)

  get_lizenz_optionen <- function(lang) {
    get_source_license_choices(lang)
  }

  output$sources_counter_text <- renderUI({
    lang <- get_lang()
    sources_trigger()
    count_res <- tryCatch({
      dbGetQuery(db_con, "SELECT COUNT(*) AS total FROM sources")$total
    }, error = function(e) 0)

    tr("admin.sources.counter_all", lang, as.integer(count_res))
  })

  output$sources_table_container <- renderUI({
    lang <- get_lang()
    sources_trigger()

    query <- "SELECT source_id, Kurzreferenz, Referenz, Lizenz, erfasst_am FROM sources ORDER BY source_id ASC"
    df <- tryCatch({
      dbGetQuery(db_con, query)
    }, error = function(e) {
      data.frame(source_id = integer(0), Kurzreferenz = character(0), Referenz = character(0), Lizenz = character(0), erfasst_am = character(0))
    })

    suchtext <- trimws(input$source_search_query)
    if (!is.null(suchtext) && suchtext != "" && nrow(df) > 0) {
      such_bereinigt <- gsub("^#", "", suchtext)
      muster <- tolower(such_bereinigt)
      treffer <- grepl(muster, as.character(df$source_id)) |
                 grepl(tolower(suchtext), tolower(df$Kurzreferenz)) |
                 grepl(tolower(suchtext), tolower(df$Referenz)) |
                 grepl(tolower(suchtext), tolower(df$Lizenz))
      df <- df[treffer, , drop = FALSE]
    }

    if (nrow(df) == 0) {
      return(div(class = "alert alert-light border text-center py-4",
                 icon("info-circle", class = "me-2 text-muted"),
                 tr("admin.sources.empty", lang)))
    }

    rows <- lapply(1:nrow(df), function(i) {
      s_id    <- df$source_id[i]
      s_kurz  <- df$Kurzreferenz[i]
      s_ref   <- df$Referenz[i]
      s_liz   <- df$Lizenz[i]
      s_date  <- df$erfasst_am[i]

      s_date_str <- tryCatch({
        if (is.null(s_date) || all(is.na(s_date))) {
          ""
        } else if (inherits(s_date, "POSIXt") || inherits(s_date, "Date")) {
          format(s_date, "%Y-%m-%d")
        } else {
          trimws(as.character(s_date))
        }
      }, error = function(e) "")

      safe_btn_id <- paste0("s_", s_id)

      edit_btn <- actionButton(
        inputId = ns(paste0("btn_edit_", safe_btn_id)),
        label = tr("common.edit", lang),
        icon = icon("pen"),
        class = "btn-sm btn-outline-primary me-2",
        onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_edit_source"), s_id)
      )

      delete_btn <- actionButton(
        inputId = ns(paste0("btn_delete_", safe_btn_id)),
        label = tr("common.delete", lang),
        icon = icon("trash"),
        class = "btn-sm btn-outline-danger",
        onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_delete_source"), s_id)
      )

      lizenz_badge <- tags$span(
        class = "badge bg-light text-dark border",
        style = "font-size: 0.85em; font-family: var(--cm-font-mono); padding: 4px 8px;",
        s_liz
      )

      tags$tr(
        tags$td(
          style = "vertical-align: middle; width: 8%; font-family: var(--cm-font-mono); font-weight: bold; color: #495057;",
          tags$span(
            style = "background-color: #f1f3f5; padding: 3px 7px; border-radius: 4px; border: 1px solid #dee2e6;",
            paste0("#", s_id)
          )
        ),
        tags$td(
          style = "vertical-align: middle; font-weight: 700; width: 22%;",
          tags$span(class = "text-primary", s_kurz),
          if (nzchar(s_date_str) && s_date_str != "NA") {
            tags$div(class = "text-muted small", style = "font-size: 0.75em; font-weight: normal;", tr("admin.sources.captured_at", lang, substr(s_date_str, 1, 10)))
          }
        ),
        tags$td(
          style = "vertical-align: middle; width: 43%; line-height: 1.4;",
          s_ref
        ),
        tags$td(
          style = "vertical-align: middle; width: 12%;",
          lizenz_badge
        ),
        tags$td(
          style = "vertical-align: middle; text-align: right; width: 15%;",
          div(edit_btn, delete_btn)
        )
      )
    })

    tags$div(
      class = "table-responsive",
      tags$table(
        class = "table table-hover align-middle mb-0",
        tags$thead(
          class = "table-light",
          tags$tr(
            tags$th(style = "width: 8%;", tr("admin.sources.col_id", lang)),
            tags$th(style = "width: 22%;", tr("admin.sources.col_short_ref", lang)),
            tags$th(style = "width: 43%;", tr("admin.sources.col_full_ref", lang)),
            tags$th(style = "width: 12%;", tr("admin.sources.col_license", lang)),
            tags$th(style = "width: 15%; text-align: right;", tr("common.actions", lang))
          )
        ),
        tags$tbody(rows)
      )
    )
  })

  # Modal: Add new source
  observeEvent(input$btn_open_add_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    showModal(modalDialog(
      title = div(icon("plus-circle", class = "me-2 text-success"), tr("admin.sources.modal_add_title", lang)),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_new_source"), tr("admin.sources.btn_save_source", lang), class = "btn-success")
      ),
      div(
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_short_ref_req", lang)),
            textInput(ns("new_kurzreferenz"), label = NULL, placeholder = tr("admin.sources.placeholder_short_ref", lang)),
            tags$small(class = "text-muted", tr("admin.sources.hint_short_ref", lang))
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_full_ref_req", lang)),
            textAreaInput(ns("new_referenz"), label = NULL, rows = 3,
                          placeholder = tr("admin.sources.placeholder_full_ref", lang)),
            tags$small(class = "text-muted", tr("admin.sources.placeholder_full_ref", lang))
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_license_req", lang)),
            selectInput(ns("new_lizenz_select"), label = NULL, choices = get_lizenz_optionen(lang), selected = "CC-BY 4.0"),
            uiOutput(ns("new_custom_lizenz_ui"))
        ),
        tags$p(class = "text-muted small mb-2", icon("copyright", class = "me-1"), tr("admin.sources.copyright_notice", lang)),
        uiOutput(ns("add_source_feedback"))
      )
    ))
  })

  output$new_custom_lizenz_ui <- renderUI({
    lang <- get_lang()
    if (identical(input$new_lizenz_select, "__custom__")) {
      textInput(ns("new_lizenz_custom"), tr("admin.sources.label_license_req", lang), placeholder = tr("admin.sources.placeholder_custom_license", lang))
    }
  })

  observeEvent(input$btn_save_new_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    kurz <- trimws(input$new_kurzreferenz)
    ref  <- trimws(input$new_referenz)

    liz <- if (identical(input$new_lizenz_select, "__custom__")) {
      trimws(input$new_lizenz_custom)
    } else {
      input$new_lizenz_select
    }

    if (is.null(kurz) || nchar(kurz) < 2) {
      output$add_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.sources.err_short_ref", lang))
      })
      return()
    }

    if (is.null(ref) || nchar(ref) < 5) {
      output$add_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.sources.err_full_ref", lang))
      })
      return()
    }

    if (is.null(liz) || liz == "") {
      output$add_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.sources.err_license", lang))
      })
      return()
    }

    existiert <- dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM sources WHERE LOWER(Kurzreferenz) = LOWER(?)", params = list(kurz))$n
    if (existiert > 0) {
      output$add_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.sources.err_duplicate", lang, kurz))
      })
      return()
    }

    tryCatch({
      dbExecute(db_con, "INSERT INTO sources (Kurzreferenz, Referenz, Lizenz) VALUES (?, ?, ?)",
                params = list(kurz, ref, liz))

      removeModal()
      sources_trigger(sources_trigger() + 1)
      texts_table_trigger(texts_table_trigger() + 1)
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.sources.notif_created", lang, kurz), type = "message")
    }, error = function(e) {
      output$add_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", paste0(tr("common.error", lang), ": ", e$message))
      })
    })
  })

  # Modal: Edit source
  observeEvent(input$trigger_edit_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    s_id <- as.integer(input$trigger_edit_source)
    req(s_id)

    row <- dbGetQuery(db_con, "SELECT source_id, Kurzreferenz, Referenz, Lizenz FROM sources WHERE source_id = ?", params = list(s_id))
    if (nrow(row) == 0) return()

    source_to_edit(row)

    liz_opts <- get_lizenz_optionen(lang)
    is_preset <- row$Lizenz %in% liz_opts
    selected_liz <- if (is_preset) row$Lizenz else "__custom__"

    showModal(modalDialog(
      title = div(icon("edit", class = "me-2 text-primary"), tr("admin.sources.modal_edit_title", lang, s_id)),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_edit_source"), tr("common.save_changes", lang), class = "btn-primary")
      ),
      div(
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_pk_source", lang)),
            tags$input(type = "text", class = "form-control font-monospace", value = paste0("#", s_id), disabled = "disabled"),
            tags$small(class = "text-muted", tr("admin.sources.hint_pk_source", lang))
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_short_ref_req", lang)),
            textInput(ns("edit_kurzreferenz"), label = NULL, value = row$Kurzreferenz)
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_full_ref_req", lang)),
            textAreaInput(ns("edit_referenz"), label = NULL, rows = 3, value = row$Referenz)
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.sources.label_license_req", lang)),
            selectInput(ns("edit_lizenz_select"), label = NULL, choices = liz_opts, selected = selected_liz),
            uiOutput(ns("edit_custom_lizenz_ui"))
        ),
        tags$p(class = "text-muted small mb-2", icon("copyright", class = "me-1"), tr("admin.sources.copyright_notice", lang)),
        uiOutput(ns("edit_source_feedback"))
      )
    ))
  })

  output$edit_custom_lizenz_ui <- renderUI({
    lang <- get_lang()
    row <- source_to_edit()
    liz_opts <- get_lizenz_optionen(lang)
    if (identical(input$edit_lizenz_select, "__custom__")) {
      def_val <- if (!is.null(row) && !(row$Lizenz %in% liz_opts)) row$Lizenz else ""
      textInput(ns("edit_lizenz_custom"), tr("admin.sources.label_license_req", lang), value = def_val)
    }
  })

  observeEvent(input$btn_save_edit_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    row <- source_to_edit()
    req(row)

    s_id <- as.integer(row$source_id)
    kurz <- trimws(input$edit_kurzreferenz)
    ref  <- trimws(input$edit_referenz)

    liz <- if (identical(input$edit_lizenz_select, "__custom__")) {
      trimws(input$edit_lizenz_custom)
    } else {
      input$edit_lizenz_select
    }

    if (is.null(kurz) || nchar(kurz) < 2) {
      output$edit_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.sources.err_short_ref", lang))
      })
      return()
    }

    existiert <- dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM sources WHERE LOWER(Kurzreferenz) = LOWER(?) AND source_id != ?", params = list(kurz, s_id))$n
    if (existiert > 0) {
      output$edit_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.sources.err_duplicate_other", lang, kurz))
      })
      return()
    }

    tryCatch({
      dbExecute(db_con, "UPDATE sources SET Kurzreferenz = ?, Referenz = ?, Lizenz = ? WHERE source_id = ?",
                params = list(kurz, ref, liz, s_id))

      removeModal()
      sources_trigger(sources_trigger() + 1)
      texts_table_trigger(texts_table_trigger() + 1)
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.sources.notif_updated", lang, s_id), type = "message")
    }, error = function(e) {
      output$edit_source_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", paste0(tr("common.error", lang), ": ", e$message))
      })
    })
  })

  # Modal: Delete source
  observeEvent(input$trigger_delete_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    s_id <- as.integer(input$trigger_delete_source)
    req(s_id)

    row <- dbGetQuery(db_con, "SELECT source_id, Kurzreferenz, Referenz FROM sources WHERE source_id = ?", params = list(s_id))
    if (nrow(row) == 0) return()

    source_to_delete(row)

    texts_count <- tryCatch({
      as.integer(dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM texts WHERE source_id = ?", params = list(s_id))$n[1])
    }, error = function(e) 0L)

    showModal(modalDialog(
      title = div(icon("exclamation-triangle", class = "me-2 text-danger"), tr("admin.sources.modal_delete_title", lang, s_id)),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        if (texts_count == 0) {
          actionButton(ns("btn_confirm_delete_source"), tr("admin.sources.btn_confirm_delete", lang), class = "btn-danger")
        } else {
          actionButton(ns("btn_blocked_delete_source"), tr("admin.sources.btn_blocked_delete", lang), class = "btn-secondary", disabled = "disabled")
        }
      ),
      div(
        p(tags$strong(tr("admin.sources.modal_delete_confirm", lang, as.integer(row$source_id), row$Kurzreferenz))),
        p(class = "text-muted small", tags$em(row$Referenz)),
        if (texts_count > 0) {
          div(class = "alert alert-danger py-2",
              icon("ban", class = "me-2 text-danger fs-5"),
              tags$strong(tr("admin.sources.integrity_protect_label", lang)),
              tr("admin.sources.integrity_protect_desc", lang, texts_count)
          )
        } else {
          p(tr("admin.sources.delete_clean_desc", lang))
        }
      )
    ))
  })

  observeEvent(input$btn_confirm_delete_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    row <- source_to_delete()
    req(row)
    s_id <- as.integer(row$source_id)

    ref_count <- tryCatch({
      dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM texts WHERE source_id = ?", params = list(s_id))$n
    }, error = function(e) 999)

    if (ref_count > 0) {
      showNotification(tr("admin.sources.notif_delete_blocked", lang), type = "error")
      removeModal()
      return()
    }

    tryCatch({
      with_db_transaction(db_con, function(tx_con) {
        dbExecute(tx_con, "DELETE FROM user_source_permissions WHERE source_id = ?", params = list(s_id))
        dbExecute(tx_con, "DELETE FROM user_coding_source_permissions WHERE source_id = ?", params = list(s_id))
        dbExecute(tx_con, "DELETE FROM sources WHERE source_id = ?", params = list(s_id))
      })

      removeModal()
      sources_trigger(sources_trigger() + 1)
      texts_table_trigger(texts_table_trigger() + 1)
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.sources.notif_deleted_kurz", lang, s_id, row$Kurzreferenz), type = "warning")
    }, error = function(e) {
      showNotification(paste0(tr("common.error", lang), ": ", e$message), type = "error")
    })
  })

  invisible(NULL)
}
