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
# ADMIN TAB 4: CODING SCALES MANAGEMENT (modul_admin_scales.R)
# ==============================================================================

#' Register Admin Tab 4 Coding Scale Management Server Logic
#'
#' Registers reactive outputs and observers for viewing, creating, and editing
#' ordinal coding scale definitions inside the admin module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_scales_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  scales_trigger <- ctx$scales_trigger
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  scales_table_trigger <- ctx$scales_table_trigger
  scale_to_edit <- reactiveVal(NULL)

  scales_data <- reactive({
    scales_table_trigger()
    if (!is.null(scales_trigger) && is.function(scales_trigger)) {
      scales_trigger()
    }
    tryCatch({
      dbGetQuery(db_con, "SELECT scale_id, short_label, name, max_value, def_desc, def_n_0, def_n_1, def_n_2, def_n_3, def_n_4, def_n_5 FROM scale_definitions ORDER BY scale_id ASC")
    }, error = function(e) {
      data.frame(scale_id = integer(0), short_label = character(0), name = character(0),
                 max_value = integer(0), def_desc = character(0),
                 def_n_0 = character(0), def_n_1 = character(0), def_n_2 = character(0),
                 def_n_3 = character(0), def_n_4 = character(0), def_n_5 = character(0),
                 stringsAsFactors = FALSE)
    })
  })

  scales_page <- reactiveVal(1)
  scales_page_size <- 25

  # Automatically reset to page 1 on search query change
  observeEvent(input$scale_search_query, {
    scales_page(1)
  }, ignoreInit = TRUE)

  # Previous/next pagination event handlers
  observeEvent(input$btn_scales_prev_page, {
    cur <- scales_page()
    if (cur > 1) scales_page(cur - 1)
  })

  observeEvent(input$btn_scales_next_page, {
    cur <- scales_page()
    scales_page(cur + 1)
  })

  output$scales_counter_text <- renderUI({
    lang <- get_lang()
    df <- scales_data()
    suchtext <- trimws(input$scale_search_query)
    n_total <- nrow(df)
    if (!is.null(suchtext) && suchtext != "" && n_total > 0) {
      treffer <- grepl(tolower(suchtext), tolower(as.character(df$scale_id))) |
                 grepl(tolower(suchtext), tolower(paste0("#", df$scale_id))) |
                 grepl(tolower(suchtext), tolower(df$short_label)) |
                 grepl(tolower(suchtext), tolower(df$name)) |
                 grepl(tolower(suchtext), tolower(ifelse(is.na(df$def_desc), "", df$def_desc)))
      n_filtered <- sum(treffer)
      tr("admin.scales.count_filtered", lang, n_total, n_filtered)
    } else {
      tr("admin.scales.count_total", lang, n_total)
    }
  })

  output$scales_table_container <- renderUI({
    lang <- get_lang()
    df <- scales_data()
    suchtext <- trimws(input$scale_search_query)

    if (!is.null(suchtext) && suchtext != "" && nrow(df) > 0) {
      treffer <- grepl(tolower(suchtext), tolower(as.character(df$scale_id))) |
                 grepl(tolower(suchtext), tolower(paste0("#", df$scale_id))) |
                 grepl(tolower(suchtext), tolower(df$short_label)) |
                 grepl(tolower(suchtext), tolower(df$name)) |
                 grepl(tolower(suchtext), tolower(ifelse(is.na(df$def_desc), "", df$def_desc)))
      df <- df[treffer, , drop = FALSE]
    }

    n_total <- nrow(df)
    if (n_total == 0) {
      return(div(class = "alert alert-light border text-center py-4",
                 icon("info-circle", class = "me-2 text-muted"),
                 tr("admin.scales.empty", lang)))
    }

    total_pages <- max(1, ceiling(n_total / scales_page_size))
    cur_page <- scales_page()
    if (cur_page > total_pages) {
      cur_page <- total_pages
      scales_page(cur_page)
    } else if (cur_page < 1) {
      cur_page <- 1
      scales_page(cur_page)
    }

    start_idx <- (cur_page - 1) * scales_page_size + 1
    end_idx <- min(cur_page * scales_page_size, n_total)
    df_page <- df[start_idx:end_idx, , drop = FALSE]

    rows <- lapply(1:nrow(df_page), function(i) {
      s_id    <- df_page$scale_id[i]
      s_short <- df_page$short_label[i]
      s_name  <- df_page$name[i]
      s_max   <- df_page$max_value[i]
      s_desc  <- df_page$def_desc[i]

      safe_btn_id <- paste0("sc_", s_id)

      edit_btn <- actionButton(
        inputId = ns(paste0("btn_edit_", safe_btn_id)),
        label = tr("common.edit", lang),
        icon = icon("pen"),
        class = "btn-sm btn-outline-primary",
        onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_edit_scale"), s_id)
      )

      stufen_tags <- lapply(0:s_max, function(lvl) {
        col_name <- paste0("def_n_", lvl)
        lvl_text <- if (col_name %in% colnames(df_page)) df_page[[col_name]][i] else ""
        if (is.na(lvl_text)) lvl_text <- ""
        tags$span(
          class = "badge bg-light text-dark border me-1 mb-1",
          title = paste0(tr("common.level_label", lang, lvl), if (lvl_text != "") paste0(": ", lvl_text) else ""),
          paste0(lvl, if (lvl_text != "") paste0(": ", substr(lvl_text, 1, 25), if (nchar(lvl_text) > 25) "\u2026" else "") else "")
        )
      })

      tags$tr(
        tags$td(
          style = "vertical-align: middle; width: 7%; font-family: var(--cm-font-mono); font-weight: bold; color: #495057;",
          tags$span(
            style = "background-color: #f1f3f5; padding: 3px 7px; border-radius: 4px; border: 1px solid #dee2e6;",
            paste0("#", s_id)
          )
        ),
        tags$td(
          style = "vertical-align: middle; font-weight: 700; width: 14%;",
          tags$span(class = "badge bg-primary-subtle text-primary border border-primary-subtle", style = "font-size: 0.9em;", s_short)
        ),
        tags$td(
          style = "vertical-align: middle; font-weight: 600; width: 22%; color: var(--cm-ink);",
          s_name
        ),
        tags$td(
          style = "vertical-align: middle; width: 12%;",
          tags$span(
            class = "badge bg-secondary",
            style = "font-size: 0.85em; font-family: var(--cm-font-mono);",
            tr("admin.scales.range_text", lang, s_max)
          ),
          tags$div(class = "text-muted small", style = "font-size: 0.75em;", tr("admin.scales.steps_count", lang, s_max + 1))
        ),
        tags$td(
          style = "vertical-align: middle; width: 33%; font-size: 0.88em; line-height: 1.4;",
          if (!is.na(s_desc) && s_desc != "") tags$div(class = "mb-1 text-secondary", s_desc),
          tags$div(stufen_tags)
        ),
        tags$td(
          style = "vertical-align: middle; text-align: right; width: 12%;",
          edit_btn
        )
      )
    })

    pagination_bar <- div(
      class = "d-flex flex-wrap justify-content-between align-items-center mt-3 pt-2 border-top gap-2",
      div(
        class = "text-muted small",
        tr("admin.scales.pagination_showing", lang, start_idx, end_idx, n_total)
      ),
      div(
        class = "d-flex align-items-center gap-2",
        actionButton(
          ns("btn_scales_prev_page"),
          label = tr("common.back", lang),
          icon = icon("chevron-left"),
          class = paste0("btn btn-sm ", if (cur_page <= 1) "btn-outline-secondary disabled" else "btn-outline-primary")
        ),
        span(
          class = "text-muted small px-2 font-monospace",
          tr("common.page_x_of_y", lang, cur_page, total_pages)
        ),
        actionButton(
          ns("btn_scales_next_page"),
          label = tr("common.next", lang),
          icon = icon("chevron-right"),
          class = paste0("btn btn-sm ", if (cur_page >= total_pages) "btn-outline-secondary disabled" else "btn-outline-primary")
        )
      )
    )

    tagList(
      tags$div(
        class = "table-responsive",
        tags$table(
          class = "table table-hover align-middle mb-0",
          tags$thead(
            class = "table-light",
            tags$tr(
              tags$th(style = "width: 7%;", tr("admin.scales.col_id", lang)),
              tags$th(style = "width: 14%;", tr("admin.scales.col_short_label", lang)),
              tags$th(style = "width: 22%;", tr("admin.scales.col_name", lang)),
              tags$th(style = "width: 12%;", tr("admin.scales.col_range", lang)),
              tags$th(style = "width: 33%;", tr("admin.scales.col_steps", lang)),
              tags$th(style = "width: 12%; text-align: right;", tr("common.actions", lang))
            )
          ),
          tags$tbody(rows)
        )
      ),
      pagination_bar
    )
  })

  # Modal: Create new scale definition
  observeEvent(input$btn_open_add_scale, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    showModal(modalDialog(
      title = div(icon("plus-circle", class = "me-2 text-success"), tr("admin.scales.modal_add_title", lang)),
      size = "l",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_new_scale"), tr("admin.scales.btn_submit_add", lang), class = "btn-success")
      ),
      div(
        fluidRow(
          column(width = 6,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", tr("admin.scales.label_short_label_req", lang)),
                     textInput(ns("new_scale_short_label"), label = NULL, placeholder = tr("admin.scales.placeholder_short_label", lang)),
                     tags$small(class = "text-muted", tr("admin.scales.hint_short_label", lang))
                 )
          ),
          column(width = 6,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", tr("admin.scales.label_name_req", lang)),
                     textInput(ns("new_scale_name"), label = NULL, placeholder = tr("admin.scales.placeholder_name", lang)),
                     tags$small(class = "text-muted", tr("admin.scales.hint_name", lang))
                 )
          )
        ),
        fluidRow(
          column(width = 6,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", tr("admin.scales.label_max_req", lang)),
                     numericInput(ns("new_scale_max_value"), label = NULL, value = 5, min = 1, max = 5, step = 1),
                     tags$small(class = "text-warning fw-bold", icon("exclamation-triangle", class = "me-1"),
                                tr("admin.scales.warn_max_immutable", lang))
                 )
          ),
          column(width = 6,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", tr("admin.scales.label_def_desc", lang)),
                     textAreaInput(ns("new_scale_def_desc"), label = NULL, rows = 3,
                                   placeholder = tr("admin.scales.placeholder_def_desc", lang))
                 )
          )
        ),
        div(class = "card p-3 mb-3 bg-light border",
            h6(class = "fw-bold mb-2 text-secondary", icon("list-ol", class = "me-1"), tr("admin.scales.step_defs_add_heading", lang)),
            fluidRow(
              column(width = 6,
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 0), ":")),
                         textInput(ns("new_scale_def_n_0"), label = NULL, placeholder = tr("admin.scales.step_placeholder", lang, 0))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 1), ":")),
                         textInput(ns("new_scale_def_n_1"), label = NULL, placeholder = tr("admin.scales.step_placeholder", lang, 1))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 2), ":")),
                         textInput(ns("new_scale_def_n_2"), label = NULL, placeholder = tr("admin.scales.step_placeholder", lang, 2))
                     )
              ),
              column(width = 6,
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 3), ":")),
                         textInput(ns("new_scale_def_n_3"), label = NULL, placeholder = tr("admin.scales.step_placeholder", lang, 3))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 4), ":")),
                         textInput(ns("new_scale_def_n_4"), label = NULL, placeholder = tr("admin.scales.step_placeholder", lang, 4))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 5), ":")),
                         textInput(ns("new_scale_def_n_5"), label = NULL, placeholder = tr("admin.scales.step_placeholder", lang, 5))
                     )
              )
            ),
            tags$small(class = "text-muted", tr("admin.scales.hint_steps_needed", lang, 5))
        ),
        uiOutput(ns("add_scale_feedback"))
      )
    ))
  })

  observeEvent(input$btn_save_new_scale, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    safe_trim <- function(x) {
      if (is.null(x) || length(x) == 0 || is.na(x[1])) "" else trimws(as.character(x[1]))
    }
    short_val <- safe_trim(input$new_scale_short_label)
    name_val  <- safe_trim(input$new_scale_name)
    max_val   <- suppressWarnings(as.integer(input$new_scale_max_value))
    desc_val  <- safe_trim(input$new_scale_def_desc)
    n0        <- safe_trim(input$new_scale_def_n_0)
    n1        <- safe_trim(input$new_scale_def_n_1)
    n2        <- safe_trim(input$new_scale_def_n_2)
    n3        <- safe_trim(input$new_scale_def_n_3)
    n4        <- safe_trim(input$new_scale_def_n_4)
    n5        <- safe_trim(input$new_scale_def_n_5)

    if (is.null(short_val) || nchar(short_val) < 1) {
      output$add_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_short_label", lang))
      })
      return()
    }

    if (is.null(name_val) || nchar(name_val) < 2) {
      output$add_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_name_short", lang))
      })
      return()
    }

    if (is.na(max_val) || max_val < 1 || max_val > 5) {
      output$add_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_max_range", lang))
      })
      return()
    }

    existiert <- dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM scale_definitions WHERE LOWER(name) = LOWER(?)",
                            params = list(name_val))$n
    if (existiert > 0) {
      output$add_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_name_exists", lang, name_val))
      })
      return()
    }

    tryCatch({
      dbExecute(db_con,
                "INSERT INTO scale_definitions (short_label, name, max_value, def_desc, def_n_0, def_n_1, def_n_2, def_n_3, def_n_4, def_n_5) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                params = list(short_val, name_val, max_val, desc_val, n0, n1, n2, n3, n4, n5))

      removeModal()
      scales_table_trigger(scales_table_trigger() + 1)
      if (!is.null(scales_trigger) && is.function(scales_trigger)) {
        scales_trigger(scales_trigger() + 1)
      }
      showNotification(tr("admin.scales.notif_created", lang, short_val), type = "message")
    }, error = function(e) {
      output$add_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", paste0(tr("common.error", lang), ": ", e$message))
      })
    })
  })

  # Modal: Edit scale definition (max_value is strictly immutable/locked)
  observeEvent(input$trigger_edit_scale, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    s_id <- as.integer(input$trigger_edit_scale)
    req(s_id)

    row <- dbGetQuery(db_con,
                      "SELECT scale_id, short_label, name, max_value, def_desc, def_n_0, def_n_1, def_n_2, def_n_3, def_n_4, def_n_5 FROM scale_definitions WHERE scale_id = ?",
                      params = list(s_id))
    if (nrow(row) == 0) return()

    scale_to_edit(row)

    showModal(modalDialog(
      title = div(icon("edit", class = "me-2 text-primary"), tr("admin.scales.modal_edit_title", lang, row$name, s_id)),
      size = "l",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_edit_scale"), tr("common.save_changes", lang), class = "btn-primary")
      ),
      div(
        fluidRow(
          column(width = 4,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", tr("admin.scales.label_pk_scale", lang)),
                     tags$input(type = "text", class = "form-control font-monospace", value = paste0("#", s_id), disabled = "disabled"),
                     tags$small(class = "text-muted", tr("admin.scales.hint_pk_scale", lang))
                 )
          ),
          column(width = 4,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", paste0(tr("admin.scales.col_short_label", lang), ":")),
                     textInput(ns("edit_scale_short_label"), label = NULL, value = row$short_label)
                 )
          ),
          column(width = 4,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", paste0(tr("admin.scales.col_name", lang), ":")),
                     textInput(ns("edit_scale_name"), label = NULL, value = row$name)
                 )
          )
        ),
        fluidRow(
          column(width = 5,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold d-flex justify-content-between align-items-center",
                                span(tr("admin.scales.label_max_req", lang)),
                                span(class = "badge bg-warning text-dark border", icon("lock", class = "me-1"), tr("admin.scales.badge_locked", lang))
                     ),
                     tags$input(type = "text", class = "form-control bg-light font-monospace text-muted",
                                value = tr("admin.scales.locked_max_value", lang, as.integer(row$max_value), as.integer(row$max_value)),
                                disabled = "disabled"),
                     tags$small(class = "text-danger d-block mt-1",
                                icon("shield-alt", class = "me-1"),
                                tr("admin.scales.warn_max_locked_edit", lang))
                 )
          ),
          column(width = 7,
                 div(class = "mb-3",
                     tags$label(class = "form-label fw-bold", tr("admin.scales.label_def_desc", lang)),
                     textAreaInput(ns("edit_scale_def_desc"), label = NULL, rows = 3,
                                   value = ifelse(is.na(row$def_desc), "", row$def_desc))
                 )
          )
        ),
        div(class = "card p-3 mb-3 bg-light border",
            h6(class = "fw-bold mb-2 text-secondary", icon("list-ol", class = "me-1"),
               tr("admin.scales.step_defs_heading", lang, as.integer(row$max_value))),
            fluidRow(
              column(width = 6,
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 0), ":")),
                         textInput(ns("edit_scale_def_n_0"), label = NULL,
                                   value = ifelse(is.na(row$def_n_0), "", row$def_n_0))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 1), ":")),
                         textInput(ns("edit_scale_def_n_1"), label = NULL,
                                   value = ifelse(is.na(row$def_n_1), "", row$def_n_1))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 2), ":")),
                         textInput(ns("edit_scale_def_n_2"), label = NULL,
                                   value = ifelse(is.na(row$def_n_2), "", row$def_n_2))
                     )
              ),
              column(width = 6,
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 3), ":")),
                         textInput(ns("edit_scale_def_n_3"), label = NULL,
                                   value = ifelse(is.na(row$def_n_3), "", row$def_n_3))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 4), ":")),
                         textInput(ns("edit_scale_def_n_4"), label = NULL,
                                   value = ifelse(is.na(row$def_n_4), "", row$def_n_4))
                     ),
                     div(class = "mb-2",
                         tags$label(class = "form-label small fw-bold", paste0(tr("common.level_label", lang, 5), ":")),
                         textInput(ns("edit_scale_def_n_5"), label = NULL,
                                   value = ifelse(is.na(row$def_n_5), "", row$def_n_5))
                     )
              )
            )
        ),
        uiOutput(ns("edit_scale_feedback"))
      )
    ))
  })

  observeEvent(input$btn_save_edit_scale, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    row <- scale_to_edit()
    req(row)
    s_id <- as.integer(row$scale_id)

    safe_trim <- function(x) {
      if (is.null(x) || length(x) == 0 || is.na(x[1])) "" else trimws(as.character(x[1]))
    }
    short_val <- safe_trim(input$edit_scale_short_label)
    name_val  <- safe_trim(input$edit_scale_name)
    desc_val  <- safe_trim(input$edit_scale_def_desc)
    n0        <- safe_trim(input$edit_scale_def_n_0)
    n1        <- safe_trim(input$edit_scale_def_n_1)
    n2        <- safe_trim(input$edit_scale_def_n_2)
    n3        <- safe_trim(input$edit_scale_def_n_3)
    n4        <- safe_trim(input$edit_scale_def_n_4)
    n5        <- safe_trim(input$edit_scale_def_n_5)

    if (is.null(short_val) || nchar(short_val) < 1) {
      output$edit_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_short_label", lang))
      })
      return()
    }

    if (is.null(name_val) || nchar(name_val) < 2) {
      output$edit_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_name_short", lang))
      })
      return()
    }

    existiert <- dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM scale_definitions WHERE LOWER(name) = LOWER(?) AND scale_id != ?",
                            params = list(name_val, s_id))$n
    if (existiert > 0) {
      output$edit_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.scales.err_name_exists_other", lang, name_val))
      })
      return()
    }

    tryCatch({
      dbExecute(db_con,
                "UPDATE scale_definitions SET short_label = ?, name = ?, def_desc = ?, def_n_0 = ?, def_n_1 = ?, def_n_2 = ?, def_n_3 = ?, def_n_4 = ?, def_n_5 = ? WHERE scale_id = ?",
                params = list(short_val, name_val, desc_val, n0, n1, n2, n3, n4, n5, s_id))

      removeModal()
      scales_table_trigger(scales_table_trigger() + 1)
      if (!is.null(scales_trigger) && is.function(scales_trigger)) {
        scales_trigger(scales_trigger() + 1)
      }
      showNotification(tr("admin.scales.notif_updated", lang, short_val), type = "message")
    }, error = function(e) {
      output$edit_scale_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", paste0(tr("common.error", lang), ": ", e$message))
      })
    })
  })

  invisible(NULL)
}
