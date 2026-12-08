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
# ADMIN TAB 7B: MASTER DATASET EXPORT & FILTERS (modul_admin_master_export.R)
# ==============================================================================

#' Register Admin Tab 7 Configurable Master Dataset Export Server Logic
#'
#' Registers the three paginated filter modals (scales, sources, users),
#' filter summary badges, reset observer, and consolidated master dataset
#' CSV download handler.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_master_export_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  scales_trigger <- ctx$scales_trigger
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  user_table_trigger <- ctx$user_table_trigger
  sources_trigger <- ctx$sources_trigger
  scales_table_trigger <- ctx$scales_table_trigger

  # --------------------------------------------------------------------------
  # CONFIGURABLE MASTER DATA EXPORT (FILTERS & DYNAMIC DOWNLOAD)
  # --------------------------------------------------------------------------
  # Reactive state for filter selections (IDs / usernames)
  selected_export_scales  <- reactiveVal(NULL)
  selected_export_sources <- reactiveVal(NULL)
  selected_export_users   <- reactiveVal(NULL)

  # Initialization on startup & table refreshes
  observe({
    scales_table_trigger()
    if (is.function(scales_trigger)) scales_trigger()
    scales_df <- tryCatch(dbGetQuery(db_con, "SELECT scale_id FROM scale_definitions ORDER BY scale_id ASC"), error = function(e) data.frame())
    if (nrow(scales_df) > 0 && is.null(selected_export_scales())) {
      selected_export_scales(as.character(scales_df$scale_id))
    }
  })

  observe({
    sources_trigger()
    sources_df <- tryCatch(dbGetQuery(db_con, "SELECT source_id FROM sources ORDER BY source_id ASC"), error = function(e) data.frame())
    if (nrow(sources_df) > 0 && is.null(selected_export_sources())) {
      selected_export_sources(as.character(sources_df$source_id))
    }
  })

  observe({
    user_table_trigger()
    users_df <- tryCatch(dbGetQuery(db_con, "SELECT username FROM user_tokens ORDER BY username ASC"), error = function(e) data.frame())
    if (nrow(users_df) > 0 && is.null(selected_export_users())) {
      selected_export_users(users_df$username)
    }
  })

  # Status indicators on the 3 main filter cards
  output$export_scales_status_badge <- renderUI({
    lang <- get_lang()
    scales_df <- tryCatch(dbGetQuery(db_con, "SELECT scale_id FROM scale_definitions"), error = function(e) data.frame())
    total_n <- nrow(scales_df)
    sel <- selected_export_scales()
    sel_n <- if (is.null(sel)) total_n else length(sel)
    if (sel_n == 0) {
      tags$span(class = "badge bg-warning text-dark", tr("admin.none_selected", lang))
    } else if (sel_n == total_n) {
      tags$span(class = "badge bg-success", tr("admin.all_active", lang))
    } else {
      tags$span(class = "badge bg-primary", tr("admin.selected_count", lang, sel_n))
    }
  })

  output$export_scales_counter_ui <- renderUI({
    lang <- get_lang()
    scales_df <- tryCatch(dbGetQuery(db_con, "SELECT scale_id FROM scale_definitions"), error = function(e) data.frame())
    total_n <- nrow(scales_df)
    sel <- selected_export_scales()
    sel_n <- if (is.null(sel)) total_n else length(sel)
    div(
      tags$h4(class = "mb-0 fw-bold text-dark", sel_n),
      tags$small(class = "text-muted", tr("admin.scales_selected_of", lang, total_n))
    )
  })

  output$export_sources_status_badge <- renderUI({
    lang <- get_lang()
    sources_df <- tryCatch(dbGetQuery(db_con, "SELECT source_id FROM sources"), error = function(e) data.frame())
    total_n <- nrow(sources_df)
    sel <- selected_export_sources()
    sel_n <- if (is.null(sel)) total_n else length(sel)
    if (sel_n == 0) {
      tags$span(class = "badge bg-warning text-dark", tr("admin.none_selected", lang))
    } else if (sel_n == total_n) {
      tags$span(class = "badge bg-success", tr("admin.all_active", lang))
    } else {
      tags$span(class = "badge bg-info text-dark", tr("admin.selected_count", lang, sel_n))
    }
  })

  output$export_sources_counter_ui <- renderUI({
    lang <- get_lang()
    sources_df <- tryCatch(dbGetQuery(db_con, "SELECT source_id FROM sources"), error = function(e) data.frame())
    total_n <- nrow(sources_df)
    sel <- selected_export_sources()
    sel_n <- if (is.null(sel)) total_n else length(sel)
    div(
      tags$h4(class = "mb-0 fw-bold text-dark", sel_n),
      tags$small(class = "text-muted", tr("admin.sources_selected_of", lang, total_n))
    )
  })

  output$export_users_status_badge <- renderUI({
    lang <- get_lang()
    users_df <- tryCatch(dbGetQuery(db_con, "SELECT username FROM user_tokens"), error = function(e) data.frame())
    total_n <- nrow(users_df)
    sel <- selected_export_users()
    sel_n <- if (is.null(sel)) total_n else length(sel)
    if (sel_n == 0) {
      tags$span(class = "badge bg-warning text-dark", tr("admin.none_selected", lang))
    } else if (sel_n == total_n) {
      tags$span(class = "badge bg-success", tr("admin.all_active", lang))
    } else {
      tags$span(class = "badge bg-secondary", tr("admin.selected_count", lang, sel_n))
    }
  })

  output$export_users_counter_ui <- renderUI({
    lang <- get_lang()
    users_df <- tryCatch(dbGetQuery(db_con, "SELECT username FROM user_tokens"), error = function(e) data.frame())
    total_n <- nrow(users_df)
    sel <- selected_export_users()
    sel_n <- if (is.null(sel)) total_n else length(sel)
    div(
      tags$h4(class = "mb-0 fw-bold text-dark", sel_n),
      tags$small(class = "text-muted", tr("admin.users_selected_of", lang, total_n))
    )
  })

  # ==========================================================================
  # MODAL 1: SCALE SELECTION WITH PAGINATION (25 PER PAGE) & SEARCH
  # ==========================================================================
  page_scales_modal <- reactiveVal(1)
  current_modal_scales_page_ids <- reactiveVal(character(0))
  filtered_modal_scales_ids     <- reactiveVal(character(0))

  observeEvent(input$input_modal_scales_search, {
    page_scales_modal(1)
  }, ignoreInit = TRUE)

  observeEvent(input$btn_open_modal_export_scales, {
    lang <- get_lang()
    page_scales_modal(1)
    showModal(modalDialog(
      title = tagList(icon("sliders-h", class = "me-2 text-primary"), tr("admin.modal_scales_title", lang)),
      size = "l",
      easyClose = TRUE,
      fade = TRUE,
      div(
        div(class = "row g-2 align-items-center mb-3",
          div(class = "col-md-7",
            textInput(ns("input_modal_scales_search"), label = NULL, placeholder = tr("admin.filter_by_name_id", lang), width = "100%")
          ),
          div(class = "col-md-5 text-end",
            actionButton(ns("btn_modal_scales_select_all"), tr("admin.btn_select_all", lang), class = "btn btn-sm btn-outline-primary me-1"),
            actionButton(ns("btn_modal_scales_deselect_all"), tr("admin.btn_deselect_all", lang), class = "btn btn-sm btn-outline-danger")
          )
        ),
        hr(class = "my-2"),
        uiOutput(ns("modal_scales_page_ui")),
        hr(class = "my-2"),
        uiOutput(ns("modal_scales_paging_controls"))
      ),
      footer = tagList(
        actionButton(ns("btn_close_modal_scales"), tr("admin.modal_apply_close", lang), icon = icon("check"), class = "btn btn-dark")
      )
    ))
  })

  observeEvent(input$btn_close_modal_scales, {
    removeModal()
  })

  output$modal_scales_page_ui <- renderUI({
    lang <- get_lang()
    scales_df <- tryCatch({
      dbGetQuery(db_con, "SELECT scale_id, name, short_label FROM scale_definitions ORDER BY scale_id ASC")
    }, error = function(e) data.frame())

    if (nrow(scales_df) == 0) return(div(class = "text-muted text-center py-4", tr("admin.scales.empty", lang)))

    suchtext <- input$input_modal_scales_search
    if (!is.null(suchtext) && trimws(suchtext) != "") {
      st <- tolower(trimws(suchtext))
      match_idx <- grepl(st, tolower(paste0("#", scales_df$scale_id))) |
                   grepl(st, tolower(scales_df$name)) |
                   grepl(st, tolower(scales_df$short_label))
      scales_df <- scales_df[match_idx, , drop = FALSE]
    }

    total_n <- nrow(scales_df)
    filtered_modal_scales_ids(as.character(scales_df$scale_id))

    if (total_n == 0) {
      return(div(class = "text-muted text-center py-4", tr("admin.no_modal_matches", lang)))
    }

    total_pages <- max(1, ceiling(total_n / 25))
    cur_p <- min(page_scales_modal(), total_pages)
    start_i <- (cur_p - 1) * 25 + 1
    end_i   <- min(cur_p * 25, total_n)

    page_df <- scales_df[start_i:end_i, , drop = FALSE]
    page_ids <- as.character(page_df$scale_id)
    current_modal_scales_page_ids(page_ids)

    choices <- setNames(
      page_ids,
      paste0(page_df$name, " (", page_df$short_label, ") [ID: #", page_df$scale_id, "]")
    )

    all_sel <- selected_export_scales()
    cur_sel <- if (is.null(all_sel)) page_ids else intersect(page_ids, all_sel)

    div(style = "max-height: 380px; overflow-y: auto; padding-right: 5px;",
      checkboxGroupInput(
        ns("modal_scales_page_selection"),
        label = NULL,
        choices = choices,
        selected = cur_sel,
        width = "100%"
      )
    )
  })

  observeEvent(input$modal_scales_page_selection, {
    cur_page_ids <- current_modal_scales_page_ids()
    if (length(cur_page_ids) == 0) return()
    new_on_page <- input$modal_scales_page_selection
    cur_all <- selected_export_scales()
    if (is.null(cur_all)) cur_all <- character(0)
    remaining <- setdiff(cur_all, cur_page_ids)
    selected_export_scales(unique(c(remaining, new_on_page)))
  }, ignoreInit = TRUE)

  output$modal_scales_paging_controls <- renderUI({
    lang <- get_lang()
    all_f <- filtered_modal_scales_ids()
    total_n <- length(all_f)
    total_pages <- max(1, ceiling(total_n / 25))
    cur_p <- min(page_scales_modal(), total_pages)

    start_i <- if (total_n == 0) 0 else (cur_p - 1) * 25 + 1
    end_i   <- min(cur_p * 25, total_n)

    div(class = "d-flex justify-content-between align-items-center",
      tags$span(class = "text-muted small", tr("common.showing_entries", lang, start_i, end_i, total_n)),
      div(class = "btn-group btn-group-sm",
        actionButton(ns("btn_modal_scales_prev"), paste0("\u25c0 ", tr("common.previous", lang)), class = "btn btn-outline-secondary", disabled = if (cur_p <= 1) "disabled" else NULL),
        tags$span(class = "btn btn-light disabled px-3", tr("common.page_x_of_y", lang, cur_p, total_pages)),
        actionButton(ns("btn_modal_scales_next"), paste0(tr("common.next", lang), " \u25b6"), class = "btn btn-outline-secondary", disabled = if (cur_p >= total_pages) "disabled" else NULL)
      )
    )
  })

  observeEvent(input$btn_modal_scales_prev, {
    page_scales_modal(max(1, page_scales_modal() - 1))
  })

  observeEvent(input$btn_modal_scales_next, {
    total_n <- length(filtered_modal_scales_ids())
    total_pages <- max(1, ceiling(total_n / 25))
    page_scales_modal(min(total_pages, page_scales_modal() + 1))
  })

  observeEvent(input$btn_modal_scales_select_all, {
    filtered_ids <- filtered_modal_scales_ids()
    cur_all <- selected_export_scales()
    if (is.null(cur_all)) cur_all <- character(0)
    new_sel <- unique(c(cur_all, filtered_ids))
    selected_export_scales(new_sel)
    cur_p_ids <- current_modal_scales_page_ids()
    updateCheckboxGroupInput(session, "modal_scales_page_selection", selected = intersect(cur_p_ids, new_sel))
  })

  observeEvent(input$btn_modal_scales_deselect_all, {
    filtered_ids <- filtered_modal_scales_ids()
    cur_all <- selected_export_scales()
    if (is.null(cur_all)) cur_all <- character(0)
    new_sel <- setdiff(cur_all, filtered_ids)
    selected_export_scales(new_sel)
    updateCheckboxGroupInput(session, "modal_scales_page_selection", selected = character(0))
  })

  # ==========================================================================
  # MODAL 2: SOURCE SELECTION WITH PAGINATION (25 PER PAGE) & SEARCH
  # ==========================================================================
  page_sources_modal <- reactiveVal(1)
  current_modal_sources_page_ids <- reactiveVal(character(0))
  filtered_modal_sources_ids     <- reactiveVal(character(0))

  observeEvent(input$input_modal_sources_search, {
    page_sources_modal(1)
  }, ignoreInit = TRUE)

  observeEvent(input$btn_open_modal_export_sources, {
    lang <- get_lang()
    page_sources_modal(1)
    showModal(modalDialog(
      title = tagList(icon("book", class = "me-2 text-info"), tr("admin.modal_sources_title", lang)),
      size = "l",
      easyClose = TRUE,
      fade = TRUE,
      div(
        div(class = "row g-2 align-items-center mb-3",
          div(class = "col-md-7",
            textInput(ns("input_modal_sources_search"), label = NULL, placeholder = tr("admin.filter_by_source", lang), width = "100%")
          ),
          div(class = "col-md-5 text-end",
            actionButton(ns("btn_modal_sources_select_all"), tr("admin.btn_select_all", lang), class = "btn btn-sm btn-outline-info me-1"),
            actionButton(ns("btn_modal_sources_deselect_all"), tr("admin.btn_deselect_all", lang), class = "btn btn-sm btn-outline-danger")
          )
        ),
        hr(class = "my-2"),
        uiOutput(ns("modal_sources_page_ui")),
        hr(class = "my-2"),
        uiOutput(ns("modal_sources_paging_controls"))
      ),
      footer = tagList(
        actionButton(ns("btn_close_modal_sources"), tr("admin.modal_apply_close", lang), icon = icon("check"), class = "btn btn-dark")
      )
    ))
  })

  observeEvent(input$btn_close_modal_sources, {
    removeModal()
  })

  output$modal_sources_page_ui <- renderUI({
    lang <- get_lang()
    sources_df <- tryCatch({
      dbGetQuery(db_con, "SELECT source_id, Kurzreferenz, Referenz FROM sources ORDER BY source_id ASC")
    }, error = function(e) data.frame())

    if (nrow(sources_df) == 0) return(div(class = "text-muted text-center py-4", tr("admin.sources.empty", lang)))

    suchtext <- input$input_modal_sources_search
    if (!is.null(suchtext) && trimws(suchtext) != "") {
      st <- tolower(trimws(suchtext))
      match_idx <- grepl(st, tolower(paste0("#", sources_df$source_id))) |
                   grepl(st, tolower(sources_df$Kurzreferenz)) |
                   grepl(st, tolower(ifelse(is.na(sources_df$Referenz), "", sources_df$Referenz)))
      sources_df <- sources_df[match_idx, , drop = FALSE]
    }

    total_n <- nrow(sources_df)
    filtered_modal_sources_ids(as.character(sources_df$source_id))

    if (total_n == 0) {
      return(div(class = "text-muted text-center py-4", tr("admin.no_modal_matches", lang)))
    }

    total_pages <- max(1, ceiling(total_n / 25))
    cur_p <- min(page_sources_modal(), total_pages)
    start_i <- (cur_p - 1) * 25 + 1
    end_i   <- min(cur_p * 25, total_n)

    page_df <- sources_df[start_i:end_i, , drop = FALSE]
    page_ids <- as.character(page_df$source_id)
    current_modal_sources_page_ids(page_ids)

    choices <- setNames(
      page_ids,
      paste0("#", page_df$source_id, " ", page_df$Kurzreferenz, ifelse(is.na(page_df$Referenz) | page_df$Referenz == "", "", paste0(" \u2014 ", substr(page_df$Referenz, 1, 60), "...")))
    )

    all_sel <- selected_export_sources()
    cur_sel <- if (is.null(all_sel)) page_ids else intersect(page_ids, all_sel)

    div(style = "max-height: 380px; overflow-y: auto; padding-right: 5px;",
      checkboxGroupInput(
        ns("modal_sources_page_selection"),
        label = NULL,
        choices = choices,
        selected = cur_sel,
        width = "100%"
      )
    )
  })

  observeEvent(input$modal_sources_page_selection, {
    cur_page_ids <- current_modal_sources_page_ids()
    if (length(cur_page_ids) == 0) return()
    new_on_page <- input$modal_sources_page_selection
    cur_all <- selected_export_sources()
    if (is.null(cur_all)) cur_all <- character(0)
    remaining <- setdiff(cur_all, cur_page_ids)
    selected_export_sources(unique(c(remaining, new_on_page)))
  }, ignoreInit = TRUE)

  output$modal_sources_paging_controls <- renderUI({
    lang <- get_lang()
    all_f <- filtered_modal_sources_ids()
    total_n <- length(all_f)
    total_pages <- max(1, ceiling(total_n / 25))
    cur_p <- min(page_sources_modal(), total_pages)

    start_i <- if (total_n == 0) 0 else (cur_p - 1) * 25 + 1
    end_i   <- min(cur_p * 25, total_n)

    div(class = "d-flex justify-content-between align-items-center",
      tags$span(class = "text-muted small", tr("common.showing_entries", lang, start_i, end_i, total_n)),
      div(class = "btn-group btn-group-sm",
        actionButton(ns("btn_modal_sources_prev"), paste0("\u25c0 ", tr("common.previous", lang)), class = "btn btn-outline-secondary", disabled = if (cur_p <= 1) "disabled" else NULL),
        tags$span(class = "btn btn-light disabled px-3", tr("common.page_x_of_y", lang, cur_p, total_pages)),
        actionButton(ns("btn_modal_sources_next"), paste0(tr("common.next", lang), " \u25b6"), class = "btn btn-outline-secondary", disabled = if (cur_p >= total_pages) "disabled" else NULL)
      )
    )
  })

  observeEvent(input$btn_modal_sources_prev, {
    page_sources_modal(max(1, page_sources_modal() - 1))
  })

  observeEvent(input$btn_modal_sources_next, {
    total_n <- length(filtered_modal_sources_ids())
    total_pages <- max(1, ceiling(total_n / 25))
    page_sources_modal(min(total_pages, page_sources_modal() + 1))
  })

  observeEvent(input$btn_modal_sources_select_all, {
    filtered_ids <- filtered_modal_sources_ids()
    cur_all <- selected_export_sources()
    if (is.null(cur_all)) cur_all <- character(0)
    new_sel <- unique(c(cur_all, filtered_ids))
    selected_export_sources(new_sel)
    cur_p_ids <- current_modal_sources_page_ids()
    updateCheckboxGroupInput(session, "modal_sources_page_selection", selected = intersect(cur_p_ids, new_sel))
  })

  observeEvent(input$btn_modal_sources_deselect_all, {
    filtered_ids <- filtered_modal_sources_ids()
    cur_all <- selected_export_sources()
    if (is.null(cur_all)) cur_all <- character(0)
    new_sel <- setdiff(cur_all, filtered_ids)
    selected_export_sources(new_sel)
    updateCheckboxGroupInput(session, "modal_sources_page_selection", selected = character(0))
  })

  # ==========================================================================
  # MODAL 3: USER SELECTION WITH PAGINATION (25 PER PAGE) & SEARCH
  # ==========================================================================
  page_users_modal <- reactiveVal(1)
  current_modal_users_page_ids <- reactiveVal(character(0))
  filtered_modal_users_ids     <- reactiveVal(character(0))

  observeEvent(input$input_modal_users_search, {
    page_users_modal(1)
  }, ignoreInit = TRUE)

  observeEvent(input$btn_open_modal_export_users, {
    lang <- get_lang()
    page_users_modal(1)
    showModal(modalDialog(
      title = tagList(icon("users", class = "me-2 text-success"), tr("admin.modal_users_title", lang)),
      size = "l",
      easyClose = TRUE,
      fade = TRUE,
      div(
        div(class = "row g-2 align-items-center mb-3",
          div(class = "col-md-7",
            textInput(ns("input_modal_users_search"), label = NULL, placeholder = tr("admin.filter_by_user", lang), width = "100%")
          ),
          div(class = "col-md-5 text-end",
            actionButton(ns("btn_modal_users_select_all"), tr("admin.btn_select_all", lang), class = "btn btn-sm btn-outline-success me-1"),
            actionButton(ns("btn_modal_users_deselect_all"), tr("admin.btn_deselect_all", lang), class = "btn btn-sm btn-outline-danger")
          )
        ),
        hr(class = "my-2"),
        uiOutput(ns("modal_users_page_ui")),
        hr(class = "my-2"),
        uiOutput(ns("modal_users_paging_controls"))
      ),
      footer = tagList(
        actionButton(ns("btn_close_modal_users"), tr("admin.modal_apply_close", lang), icon = icon("check"), class = "btn btn-dark")
      )
    ))
  })

  observeEvent(input$btn_close_modal_users, {
    removeModal()
  })

  output$modal_users_page_ui <- renderUI({
    lang <- get_lang()
    users_df <- tryCatch({
      dbGetQuery(db_con, "SELECT user_id, username, permissions FROM user_tokens ORDER BY username ASC")
    }, error = function(e) data.frame())

    if (nrow(users_df) == 0) return(div(class = "text-muted text-center py-4", tr("admin.reliability.no_users_found", lang)))

    suchtext <- input$input_modal_users_search
    if (!is.null(suchtext) && trimws(suchtext) != "") {
      st <- tolower(trimws(suchtext))
      match_idx <- grepl(st, tolower(users_df$username)) |
                   grepl(st, tolower(users_df$permissions))
      users_df <- users_df[match_idx, , drop = FALSE]
    }

    total_n <- nrow(users_df)
    filtered_modal_users_ids(users_df$username)

    if (total_n == 0) {
      return(div(class = "text-muted text-center py-4", tr("admin.no_modal_matches", lang)))
    }

    total_pages <- max(1, ceiling(total_n / 25))
    cur_p <- min(page_users_modal(), total_pages)
    start_i <- (cur_p - 1) * 25 + 1
    end_i   <- min(cur_p * 25, total_n)

    page_df <- users_df[start_i:end_i, , drop = FALSE]
    page_usernames <- page_df$username
    current_modal_users_page_ids(page_usernames)

    choices <- setNames(
      page_usernames,
      paste0(page_df$username, " [", tr("admin.users.col_role", lang), ": ", page_df$permissions, "]")
    )

    all_sel <- selected_export_users()
    cur_sel <- if (is.null(all_sel)) page_usernames else intersect(page_usernames, all_sel)

    div(style = "max-height: 380px; overflow-y: auto; padding-right: 5px;",
      checkboxGroupInput(
        ns("modal_users_page_selection"),
        label = NULL,
        choices = choices,
        selected = cur_sel,
        width = "100%"
      )
    )
  })

  observeEvent(input$modal_users_page_selection, {
    cur_page_ids <- current_modal_users_page_ids()
    if (length(cur_page_ids) == 0) return()
    new_on_page <- input$modal_users_page_selection
    cur_all <- selected_export_users()
    if (is.null(cur_all)) cur_all <- character(0)
    remaining <- setdiff(cur_all, cur_page_ids)
    selected_export_users(unique(c(remaining, new_on_page)))
  }, ignoreInit = TRUE)

  output$modal_users_paging_controls <- renderUI({
    lang <- get_lang()
    all_f <- filtered_modal_users_ids()
    total_n <- length(all_f)
    total_pages <- max(1, ceiling(total_n / 25))
    cur_p <- min(page_users_modal(), total_pages)

    start_i <- if (total_n == 0) 0 else (cur_p - 1) * 25 + 1
    end_i   <- min(cur_p * 25, total_n)

    div(class = "d-flex justify-content-between align-items-center",
      tags$span(class = "text-muted small", tr("common.showing_entries", lang, start_i, end_i, total_n)),
      div(class = "btn-group btn-group-sm",
        actionButton(ns("btn_modal_users_prev"), paste0("\u25c0 ", tr("common.previous", lang)), class = "btn btn-outline-secondary", disabled = if (cur_p <= 1) "disabled" else NULL),
        tags$span(class = "btn btn-light disabled px-3", tr("common.page_x_of_y", lang, cur_p, total_pages)),
        actionButton(ns("btn_modal_users_next"), paste0(tr("common.next", lang), " \u25b6"), class = "btn btn-outline-secondary", disabled = if (cur_p >= total_pages) "disabled" else NULL)
      )
    )
  })

  observeEvent(input$btn_modal_users_prev, {
    page_users_modal(max(1, page_users_modal() - 1))
  })

  observeEvent(input$btn_modal_users_next, {
    total_n <- length(filtered_modal_users_ids())
    total_pages <- max(1, ceiling(total_n / 25))
    page_users_modal(min(total_pages, page_users_modal() + 1))
  })

  observeEvent(input$btn_modal_users_select_all, {
    filtered_ids <- filtered_modal_users_ids()
    cur_all <- selected_export_users()
    if (is.null(cur_all)) cur_all <- character(0)
    new_sel <- unique(c(cur_all, filtered_ids))
    selected_export_users(new_sel)
    cur_p_ids <- current_modal_users_page_ids()
    updateCheckboxGroupInput(session, "modal_users_page_selection", selected = intersect(cur_p_ids, new_sel))
  })

  observeEvent(input$btn_modal_users_deselect_all, {
    filtered_ids <- filtered_modal_users_ids()
    cur_all <- selected_export_users()
    if (is.null(cur_all)) cur_all <- character(0)
    new_sel <- setdiff(cur_all, filtered_ids)
    selected_export_users(new_sel)
    updateCheckboxGroupInput(session, "modal_users_page_selection", selected = character(0))
  })

  # Live status badge showing the count of records queued for export
  output$export_filter_summary_badge <- renderUI({
    lang <- get_lang()
    sel_scales  <- selected_export_scales()
    sel_sources <- selected_export_sources()
    sel_users   <- selected_export_users()

    n_sc <- if (is.null(sel_scales)) 0 else length(sel_scales)
    n_so <- if (is.null(sel_sources)) 0 else length(sel_sources)
    n_us <- if (is.null(sel_users)) 0 else length(sel_users)

    div(class = "d-flex flex-wrap align-items-center gap-2",
      tags$span(class = "badge bg-primary", tr("admin.export_scales_short_selected", lang, n_sc)),
      tags$span(class = "badge bg-info text-dark", tr("admin.export_sources_short_selected", lang, n_so)),
      tags$span(class = "badge bg-secondary", tr("admin.export_users_short_selected", lang, n_us)),
      if (n_sc == 0 || n_so == 0 || n_us == 0) {
        tags$span(class = "badge bg-warning text-dark", icon("exclamation-triangle", class = "me-1"), tr("admin.export_blocked", lang))
      } else {
        tags$span(class = "badge bg-success", icon("check", class = "me-1"), tr("admin.export_ready", lang))
      }
    )
  })

  # Download handler with full support for all three filter dimensions
  output$download_master_dataset_btn <- downloadHandler(
    filename = function() {
      lang <- get_lang()
      paste0(tr("admin.master_export_filename_prefix", lang), "_", Sys.Date(), ".csv")
    },
    content = function(file) {
      if (!is_admin_authorized()) stop("Unauthorized export request.", call. = FALSE)
      lang <- get_lang()
      sel_scales  <- selected_export_scales()
      sel_sources <- selected_export_sources()
      sel_users   <- selected_export_users()

      if (is.null(sel_scales) || length(sel_scales) == 0 ||
          is.null(sel_sources) || length(sel_sources) == 0 ||
          is.null(sel_users) || length(sel_users) == 0) {
        notice_msg <- tr("admin.export_err_missing_group", lang)
        showNotification(notice_msg, type = "warning")
        write.csv2(
          data.frame(notice = notice_msg, stringsAsFactors = FALSE),
          file,
          row.names = FALSE,
          fileEncoding = "UTF-8"
        )
        return(invisible(NULL))
      }

      # 1. Query case texts with their assigned text source and license metadata
      has_source_id <- "source_id" %in% dbListFields(db_con, "texts")
      src_fields <- tryCatch(dbListFields(db_con, "sources"), error = function(e) character(0))
      has_lic_col <- "Lizenz" %in% src_fields
      text_lic_expr <- if (has_lic_col) "s.Lizenz AS text_lizenz" else "'' AS text_lizenz"
      coding_lic_expr <- if (has_lic_col) "s.Lizenz AS coding_lizenz" else "'' AS coding_lizenz"

      base_query <- if (has_source_id) {
        paste0(
          "SELECT t.text_id, t.text, t.source_id, s.Kurzreferenz AS text_kurzreferenz, ",
          "s.Referenz AS text_referenz, ", text_lic_expr, " ",
          "FROM texts t ",
          "LEFT JOIN sources s ON t.source_id = s.source_id ",
          "ORDER BY t.text_id ASC"
        )
      } else {
        "SELECT t.text_id, t.text, 0 AS source_id, '' AS text_kurzreferenz, '' AS text_referenz, '' AS text_lizenz
         FROM texts t
         ORDER BY t.text_id ASC"
      }

      master_dataset <- tryCatch({
        dbGetQuery(db_con, base_query)
      }, error = function(e) {
        dbReadTable(db_con, "texts")
      })

      # Filter by sources if any are selected
      if (!is.null(sel_sources) && length(sel_sources) > 0 && "source_id" %in% colnames(master_dataset)) {
        master_dataset <- master_dataset[as.character(master_dataset$source_id) %in% as.character(sel_sources), , drop = FALSE]
      }

      # 2. Query relevant ratings with active filters
      has_uid_col <- "user_id" %in% dbListFields(db_con, "user_ratings")
      ratings_query <- if (has_uid_col) {
        paste0(
          "SELECT r.text_id, r.kategorie, r.bewertung, r.typ, COALESCE(u.username, '') AS username, r.source_id, ",
          "s.Kurzreferenz AS coding_kurzreferenz, ",
          "s.Referenz AS coding_referenz, ",
          coding_lic_expr, " ",
          "FROM user_ratings r ",
          "LEFT JOIN user_tokens u ON r.user_id = u.user_id ",
          "LEFT JOIN sources s ON r.source_id = s.source_id ",
          "WHERE r.typ IN ('gold_standard', 'kodierung') ",
          "ORDER BY CASE WHEN r.typ = 'gold_standard' THEN 1 ELSE 2 END, r.rating_id DESC"
        )
      } else {
        paste0(
          "SELECT r.text_id, r.kategorie, r.bewertung, r.typ, r.username, r.source_id, ",
          "s.Kurzreferenz AS coding_kurzreferenz, ",
          "s.Referenz AS coding_referenz, ",
          coding_lic_expr, " ",
          "FROM user_ratings r ",
          "LEFT JOIN sources s ON r.source_id = s.source_id ",
          "WHERE r.typ IN ('gold_standard', 'kodierung') ",
          "ORDER BY CASE WHEN r.typ = 'gold_standard' THEN 1 ELSE 2 END, r.rating_id DESC"
        )
      }
      ratings_data <- tryCatch({
        dbGetQuery(db_con, ratings_query)
      }, error = function(e) data.frame())

      # Filter ratings by selected users
      if (nrow(ratings_data) > 0 && !is.null(sel_users) && length(sel_users) > 0) {
        ratings_data <- ratings_data[ratings_data$username %in% sel_users, , drop = FALSE]
      }

      # Filter ratings by coding source (when a source assignment exists)
      if (nrow(ratings_data) > 0 && !is.null(sel_sources) && length(sel_sources) > 0) {
        # Retain ratings without a source_id; otherwise check against permitted sources
        ratings_data <- ratings_data[is.na(ratings_data$source_id) | as.character(ratings_data$source_id) %in% as.character(sel_sources), , drop = FALSE]
      }

      if (nrow(ratings_data) > 0) {
        # Deduplicate per (text_id, kategorie) while keeping gold_standard priority
        ratings_unique <- ratings_data[!duplicated(ratings_data[, c("text_id", "kategorie")]), ]

        # Query scale metadata
        scale_meta <- tryCatch({
          dbGetQuery(db_con, "SELECT scale_id, short_label, name FROM scale_definitions")
        }, error = function(e) data.frame())

        # Process only scales selected by the administrator
        verfuegbare_kats <- unique(ratings_unique$kategorie)
        if (!is.null(sel_scales) && length(sel_scales) > 0) {
          verfuegbare_kats <- intersect(as.character(verfuegbare_kats), as.character(sel_scales))
        }

        for (kat in verfuegbare_kats) {
          sub_df <- ratings_unique[as.character(ratings_unique$kategorie) == as.character(kat), ]
          kat_col_name <- kat
          if (nrow(scale_meta) > 0) {
            match_idx <- which(as.character(scale_meta$scale_id) == as.character(kat) | scale_meta$name == as.character(kat))
            if (length(match_idx) > 0) {
              kat_col_name <- scale_meta$name[match_idx[1]]
            }
          }

          kat_val_col   <- kat_col_name
          kat_short_col <- paste0(kat_col_name, "_coding_kurzreferenz")
          kat_long_col  <- paste0(kat_col_name, "_coding_referenz")
          kat_lic_col   <- paste0(kat_col_name, "_coding_lizenz")

          m_part <- data.frame(
            text_id = sub_df$text_id,
            val = sub_df$bewertung,
            short = ifelse(is.na(sub_df$coding_kurzreferenz), "", sub_df$coding_kurzreferenz),
            long = ifelse(is.na(sub_df$coding_referenz), "", sub_df$coding_referenz),
            lic = ifelse(is.na(sub_df$coding_lizenz), "", sub_df$coding_lizenz),
            stringsAsFactors = FALSE
          )
          colnames(m_part) <- c("text_id", kat_val_col, kat_short_col, kat_long_col, kat_lic_col)

          master_dataset <- merge(master_dataset, m_part, by = "text_id", all.x = TRUE)
        }
      }

      # Remove or retain the source_id column prior to export as needed
      if ("source_id" %in% colnames(master_dataset)) {
        master_dataset$source_id <- NULL
      }

      write.csv2(sanitize_csv_dataframe(master_dataset), file, row.names = FALSE, fileEncoding = "UTF-8")
    }
  )

  invisible(NULL)
}
