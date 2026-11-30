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
# ADMIN TAB 2: CASE TEXTS & SOURCE ASSIGNMENT (modul_admin_texts.R)
# ==============================================================================

#' Register Admin Tab 2 Case Texts & Source Assignment Server Logic
#'
#' Registers reactive outputs and observers for the paginated case text table
#' and source assignment modal inside the admin module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_texts_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  texts_table_trigger <- ctx$texts_table_trigger
  current_page_texts <- ctx$current_page_texts
  text_to_assign_source <- reactiveVal(NULL)

  page_size_texts    <- 25

  # Reactive filtering of case texts by ID, content, or source reference
  filtered_texts_data <- reactive({
    texts_table_trigger()

    texts_df <- tryCatch({
      dbGetQuery(db_con, "
        SELECT t.text_id, t.text, t.source_id, s.Kurzreferenz, s.Referenz, s.Lizenz
        FROM texts t
        LEFT JOIN sources s ON t.source_id = s.source_id
        ORDER BY t.text_id ASC
      ")
    }, error = function(e) data.frame())

    suchtext <- trimws(input$texts_search_query)
    if (!is.null(suchtext) && suchtext != "" && nrow(texts_df) > 0) {
      such_bereinigt <- gsub("^#", "", suchtext)
      muster <- tolower(such_bereinigt)
      s_kurz <- tolower(ifelse(is.na(texts_df$Kurzreferenz), "", texts_df$Kurzreferenz))
      s_ref  <- tolower(ifelse(is.na(texts_df$Referenz), "", texts_df$Referenz))
      b_text <- tolower(ifelse(is.na(texts_df$text), "", texts_df$text))
      t_id   <- as.character(texts_df$text_id)

      treffer <- grepl(muster, t_id) |
                 grepl(tolower(suchtext), b_text) |
                 grepl(tolower(suchtext), s_kurz) |
                 grepl(tolower(suchtext), s_ref)
      texts_df <- texts_df[treffer, , drop = FALSE]
    }

    texts_df
  })

  # Reset pagination to page 1 when the search query changes
  observeEvent(input$texts_search_query, {
    current_page_texts(1)
  })

  # Compute total number of available pages
  total_pages_texts <- reactive({
    df <- filtered_texts_data()
    max(1, ceiling(nrow(df) / page_size_texts))
  })

  # Counter badge (total vs. filtered)
  output$texts_counter_badge <- renderUI({
    lang <- get_lang()
    df <- filtered_texts_data()
    total_count <- tryCatch({
      dbGetQuery(db_con, "SELECT COUNT(*) AS total FROM texts")$total
    }, error = function(e) nrow(df))

    if (nrow(df) == total_count) {
      tr("admin.texts.counter_all", lang, as.integer(total_count))
    } else {
      tr("admin.texts.count_filtered", lang, nrow(df), as.integer(total_count))
    }
  })

  # Paging and pagination bar
  output$texts_pagination_controls <- renderUI({
    lang <- get_lang()
    df <- filtered_texts_data()
    total_rows <- nrow(df)
    if (total_rows == 0) return(NULL)

    tot_pages <- total_pages_texts()
    cur_page <- min(max(1, current_page_texts()), tot_pages)

    start_idx <- (cur_page - 1) * page_size_texts + 1
    end_idx <- min(total_rows, cur_page * page_size_texts)

    div(
      class = "d-flex flex-wrap justify-content-between align-items-center gap-3 p-3 bg-light rounded border",
      div(
        class = "text-muted small",
        tags$strong(tr("admin.texts.pagination_showing", lang, start_idx, end_idx, total_rows)),
        paste0(" (", tr("common.page_x_of_y", lang, cur_page, tot_pages), ")")
      ),
      div(
        class = "d-flex align-items-center gap-2",
        actionButton(ns("btn_texts_first"), paste0("\u00ab ", tr("common.first", lang)), class = "btn-sm btn-outline-secondary", disabled = if (cur_page <= 1) "disabled" else NULL),
        actionButton(ns("btn_texts_prev"), paste0("\u2039 ", tr("common.previous", lang)), class = "btn-sm btn-outline-primary", disabled = if (cur_page <= 1) "disabled" else NULL),
        div(
          class = "d-flex align-items-center gap-1",
          span(class = "small text-muted", tr("common.page_label", lang)),
          tags$input(
            id = ns("input_texts_jump_page"),
            type = "number",
            class = "form-control form-control-sm text-center",
            style = "width: 65px; display: inline-block;",
            value = cur_page,
            min = 1,
            max = tot_pages,
            onchange = sprintf("Shiny.setInputValue('%s', this.value, {priority: 'event'});", ns("trigger_jump_texts_page"))
          ),
          span(class = "small text-muted", paste0("/ ", tot_pages))
        ),
        actionButton(ns("btn_texts_next"), paste0(tr("common.next", lang), " \u203a"), class = "btn-sm btn-outline-primary", disabled = if (cur_page >= tot_pages) "disabled" else NULL),
        actionButton(ns("btn_texts_last"), paste0(tr("common.last", lang), " \u00bb"), class = "btn-sm btn-outline-secondary", disabled = if (cur_page >= tot_pages) "disabled" else NULL)
      )
    )
  })

  # Paging event handlers for page navigation
  observeEvent(input$btn_texts_first, {
    current_page_texts(1)
  })

  observeEvent(input$btn_texts_prev, {
    cur <- current_page_texts()
    if (cur > 1) current_page_texts(cur - 1)
  })

  observeEvent(input$btn_texts_next, {
    cur <- current_page_texts()
    tot <- total_pages_texts()
    if (cur < tot) current_page_texts(cur + 1)
  })

  observeEvent(input$btn_texts_last, {
    tot <- total_pages_texts()
    current_page_texts(tot)
  })

  observeEvent(input$trigger_jump_texts_page, {
    ziel <- as.integer(input$trigger_jump_texts_page)
    tot <- total_pages_texts()
    if (!is.na(ziel)) {
      sichere_seite <- max(1, min(tot, ziel))
      current_page_texts(sichere_seite)
    }
  })

  # Render case text table (maximum 25 rows per page)
  output$texts_management_table_container <- renderUI({
    lang <- get_lang()
    texts_df <- filtered_texts_data()

    if (nrow(texts_df) == 0) {
      return(div(class = "alert alert-warning text-center py-4",
                 icon("info-circle", class = "me-2"),
                 tr("admin.texts.empty", lang)))
    }

    tot_pages <- total_pages_texts()
    cur_page <- min(max(1, current_page_texts()), tot_pages)

    start_idx <- (cur_page - 1) * page_size_texts + 1
    end_idx <- min(nrow(texts_df), cur_page * page_size_texts)

    page_df <- texts_df[start_idx:end_idx, , drop = FALSE]

    rows <- lapply(1:nrow(page_df), function(i) {
      t_id    <- page_df$text_id[i]
      t_text  <- page_df$text[i]
      s_id    <- page_df$source_id[i]
      s_kurz  <- ifelse(is.na(page_df$Kurzreferenz[i]) || page_df$Kurzreferenz[i] == "", tr("admin.texts.no_source_assigned", lang), page_df$Kurzreferenz[i])
      s_ref   <- ifelse(is.na(page_df$Referenz[i]), "", page_df$Referenz[i])
      s_liz   <- ifelse(is.na(page_df$Lizenz[i]), "", page_df$Lizenz[i])

      tags$tr(
        tags$td(
          style = "font-family: var(--cm-font-mono); font-weight: bold;",
          tags$span(class = "badge bg-light text-dark border", paste0("#", t_id))
        ),
        tags$td(
          style = "max-width: 450px; font-size: 0.9em; line-height: 1.4;",
          if (nchar(t_text) > 130) paste0(substr(t_text, 1, 130), "...") else t_text
        ),
        tags$td(
          tags$span(class = "badge bg-primary me-1", icon("book", class = "me-1"), s_kurz),
          if (s_liz != "") tags$span(class = "badge bg-light text-dark border", s_liz)
        ),
        tags$td(
          actionButton(
            inputId = ns(paste0("btn_assign_source_", t_id)),
            label = tr("admin.texts.btn_assign_source", lang),
            icon = icon("link"),
            class = "btn-sm btn-outline-primary",
            onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_assign_text_source"), t_id)
          )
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
            tags$th(style = "width: 90px;", tr("admin.texts.col_id", lang)),
            tags$th(tr("admin.texts.col_excerpt", lang)),
            tags$th(style = "width: 250px;", tr("admin.texts.col_source", lang)),
            tags$th(style = "width: 160px;", tr("common.action", lang))
          )
        ),
        tags$tbody(rows)
      )
    )
  })

  observeEvent(input$trigger_assign_text_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    t_id <- as.integer(input$trigger_assign_text_source)
    req(t_id)
    text_to_assign_source(t_id)

    all_sources <- tryCatch({
      dbGetQuery(db_con, "SELECT source_id, Kurzreferenz, Referenz, Lizenz FROM sources ORDER BY source_id ASC")
    }, error = function(e) data.frame())

    cur_source <- tryCatch({
      dbGetQuery(db_con, "SELECT source_id FROM texts WHERE text_id = ?", params = list(t_id))$source_id
    }, error = function(e) 1)

    choices <- if (nrow(all_sources) > 0) {
      setNames(all_sources$source_id, paste0(all_sources$Kurzreferenz, " (", all_sources$Lizenz, ") - ", substr(all_sources$Referenz, 1, 55), "..."))
    } else {
      character(0)
    }

    showModal(modalDialog(
      title = div(icon("link", class = "me-2 text-primary"), tr("admin.texts.modal_assign_title", lang, t_id)),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_assigned_source"), tr("admin.texts.btn_assign_source", lang), class = "btn-primary")
      ),
      div(
        p(tr("admin.texts.modal_assign_desc", lang)),
        selectInput(ns("select_new_source_id"), tr("admin.texts.select_source_label", lang), choices = choices, selected = cur_source, width = "100%"),
        p(tags$small(class = "text-muted", tr("admin.texts.modal_assign_hint", lang)))
      )
    ))
  })

  observeEvent(input$btn_save_assigned_source, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    t_id <- text_to_assign_source()
    new_s_id <- as.integer(input$select_new_source_id)
    req(t_id, new_s_id)

    tryCatch({
      dbExecute(db_con, "UPDATE texts SET source_id = ? WHERE text_id = ?", params = list(new_s_id, t_id))
      removeModal()
      texts_table_trigger(texts_table_trigger() + 1)
      showNotification(tr("admin.texts.notif_assigned_id", lang, t_id, new_s_id), type = "message")
    }, error = function(e) {
      showNotification(paste0(tr("common.error", lang), ": ", e$message), type = "error")
    })
  })

  invisible(NULL)
}
