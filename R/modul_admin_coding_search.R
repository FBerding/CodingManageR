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
# ADMIN TAB 6: CODING SEARCH & VALUE CORRECTION (modul_admin_coding_search.R)
# ==============================================================================

#' Register Admin Tab 6 Targeted Coding Search & Value Correction Logic
#'
#' Registers filter controls, paginated coding search results, and the single
#' coding score edit modal inside the admin module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_coding_search_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  scales_trigger <- ctx$scales_trigger
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  aktiver_admin <- ctx$aktiver_admin
  user_table_trigger <- ctx$user_table_trigger
  texts_table_trigger <- ctx$texts_table_trigger
  scales_table_trigger <- ctx$scales_table_trigger
  ratings_edit_trigger <- ctx$ratings_edit_trigger
  current_page_coding_search <- ctx$current_page_coding_search

  page_size_coding_search    <- 25L
  coding_to_edit_id          <- reactiveVal(NULL)

  output$tab_coding_search_title <- renderUI({
    tr("admin.tab_coding_search", get_lang())
  })

  output$coding_search_header_ui <- renderUI({
    lang <- get_lang()
    div(
      h4(class = "mb-0", icon("search", class = "me-2 text-primary"), tr("admin.coding_search_title", lang)),
      p(class = "text-muted mb-0 mt-1", tr("admin.coding_search_desc", lang))
    )
  })

  # Dynamically update scale and type filters on language or scale-list changes
  observe({
    lang <- get_lang()
    scales_table_trigger()
    if (is.function(scales_trigger)) scales_trigger()

    scale_choices <- setNames("all", tr("admin.filter_all_scales", lang))
    df_scales <- tryCatch({
      dbGetQuery(db_con, "SELECT scale_id, name, short_label FROM scale_definitions ORDER BY scale_id ASC")
    }, error = function(e) data.frame())

    if (nrow(df_scales) > 0) {
      spec_choices <- setNames(
        as.character(df_scales$scale_id),
        paste0(df_scales$name, " (", df_scales$short_label, " #", df_scales$scale_id, ")")
      )
      scale_choices <- c(scale_choices, spec_choices)
    }

    cur_scale <- isolate(input$coding_search_scale_filter)
    sel_scale <- if (!is.null(cur_scale) && cur_scale %in% scale_choices) cur_scale else "all"
    updateSelectInput(
      session,
      "coding_search_scale_filter",
      label = tr("admin.filter_scale_label", lang),
      choices = scale_choices,
      selected = sel_scale
    )

    type_choices <- setNames(
      c("all", "kodierung", "gold_standard", "schulung"),
      c(
        tr("admin.filter_type_all", lang),
        tr("admin.filter_type_kodierung", lang),
        tr("admin.filter_type_gold", lang),
        tr("admin.filter_type_schulung", lang)
      )
    )
    cur_type <- isolate(input$coding_search_type_filter)
    sel_type <- if (!is.null(cur_type) && cur_type %in% type_choices) cur_type else "all"
    updateSelectInput(
      session,
      "coding_search_type_filter",
      label = tr("admin.filter_type_label", lang),
      choices = type_choices,
      selected = sel_type
    )

    updateTextInput(
      session,
      "coding_search_query",
      placeholder = tr("admin.coding_search_placeholder", lang)
    )
    updateActionButton(
      session,
      "btn_coding_search_reset",
      label = tr("common.reset", lang)
    )
  })

  observeEvent(list(input$coding_search_scale_filter, input$coding_search_type_filter, input$coding_search_query), {
    current_page_coding_search(1L)
  }, ignoreInit = TRUE)

  observeEvent(input$btn_coding_search_reset, {
    updateSelectInput(session, "coding_search_scale_filter", selected = "all")
    updateSelectInput(session, "coding_search_type_filter", selected = "all")
    updateTextInput(session, "coding_search_query", value = "")
    current_page_coding_search(1L)
  })

  filtered_coding_search_data <- reactive({
    ratings_edit_trigger()
    scales_table_trigger()
    texts_table_trigger()
    user_table_trigger()
    if (is.function(scales_trigger)) scales_trigger()

    search_case_codings_db(
      con = db_con,
      scale_filter = if (is.null(input$coding_search_scale_filter)) "all" else input$coding_search_scale_filter,
      type_filter = if (is.null(input$coding_search_type_filter)) "all" else input$coding_search_type_filter,
      search_query = if (is.null(input$coding_search_query)) "" else input$coding_search_query
    )
  })

  total_pages_coding_search <- reactive({
    df <- filtered_coding_search_data()
    max(1L, as.integer(ceiling(nrow(df) / page_size_coding_search)))
  })

  output$coding_search_counter_ui <- renderUI({
    df <- filtered_coding_search_data()
    lang <- get_lang()
    total_n <- tryCatch({
      as.integer(dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM user_ratings")$n[1])
    }, error = function(e) nrow(df))
    tags$span(
      class = "small text-muted font-monospace",
      paste0(nrow(df), " / ", total_n, " (", tr("common.filter", lang), ")")
    )
  })

  output$coding_search_table_container <- renderUI({
    df <- filtered_coding_search_data()
    tot_pages <- total_pages_coding_search()
    cur_page <- min(max(1L, current_page_coding_search()), tot_pages)

    page_df <- if (nrow(df) > 0) {
      start_i <- (cur_page - 1L) * page_size_coding_search + 1L
      end_i <- min(nrow(df), cur_page * page_size_coding_search)
      df[start_i:end_i, , drop = FALSE]
    } else {
      df
    }

    build_coding_search_table_ui(ns, page_df, lang = get_lang())
  })

  output$coding_search_pagination_controls <- renderUI({
    df <- filtered_coding_search_data()
    tot_pages <- total_pages_coding_search()
    cur_page <- min(max(1L, current_page_coding_search()), tot_pages)
    build_coding_search_pagination_ui(ns, nrow(df), cur_page, tot_pages, page_size = page_size_coding_search, lang = get_lang())
  })

  observeEvent(input$btn_cs_first, { current_page_coding_search(1L) })
  observeEvent(input$btn_cs_prev, {
    cur <- current_page_coding_search()
    if (cur > 1L) current_page_coding_search(cur - 1L)
  })
  observeEvent(input$btn_cs_next, {
    cur <- current_page_coding_search()
    tot <- total_pages_coding_search()
    if (cur < tot) current_page_coding_search(cur + 1L)
  })
  observeEvent(input$btn_cs_last, {
    current_page_coding_search(total_pages_coding_search())
  })
  observeEvent(input$trigger_jump_cs_page, {
    ziel <- suppressWarnings(as.integer(input$trigger_jump_cs_page))
    tot <- total_pages_coding_search()
    if (!is.na(ziel)) {
      current_page_coding_search(max(1L, min(tot, ziel)))
    }
  })

  observeEvent(input$trigger_edit_coding_rating, {
    if (!is_admin_authorized()) return()
    r_id <- suppressWarnings(as.integer(input$trigger_edit_coding_rating))
    req(r_id)
    detail <- get_coding_detail_db(db_con, r_id)
    if (nrow(detail) == 0) {
      showNotification(tr("admin.no_codings_found", get_lang()), type = "error", duration = 4)
      return()
    }
    coding_to_edit_id(r_id)
    showModal(build_edit_coding_value_modal(ns, detail, lang = get_lang()))
  })

  observeEvent(input$btn_confirm_edit_coding, {
    if (!is_admin_authorized()) return()
    r_id <- coding_to_edit_id()
    req(r_id, input$edit_coding_new_value)
    new_val <- suppressWarnings(as.integer(input$edit_coding_new_value))
    res <- update_coding_rating_value_db(db_con, r_id, new_val)

    if (isTRUE(res$success)) {
      actor_name <- if (is.function(aktiver_admin)) aktiver_admin() else "admin"
      log_security_event(
        db_con,
        "rating_corrected",
        actor_user = actor_name,
        target_user = paste0("rating#", res$rating_id),
        details = sprintf("text=%s, %s->%s", res$text_id, res$old_value, res$new_value)
      )
      removeModal()
      coding_to_edit_id(NULL)
      ratings_edit_trigger(ratings_edit_trigger() + 1)
      showNotification(
        tr("admin.rating_updated_success", get_lang(), res$rating_id, res$text_id, res$old_value, res$new_value),
        type = "message",
        duration = 4
      )
    } else {
      showNotification(res$message, type = "error", duration = 5)
    }
  })

  invisible(NULL)
}
