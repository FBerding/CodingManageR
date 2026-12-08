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
# RELIABILITY SESSIONS MODULE (BLIND MULTI-RATER CATEGORY QUALITY ASSESSMENT)
# ==============================================================================
# Enables users to create fixed-sample blind coding sessions without requiring
# pre-existing codings or gold standards. Multiple coders rate identical texts
# sequentially (SQLite) or concurrently (MySQL/MariaDB), automatically
# computing and persisting multi-rater and pairwise reliability metrics once
# at least 2 coders have participated.
# ==============================================================================

#' Reliability Sessions Module UI
#'
#' Creates the Shiny UI container for the blind multi-rater reliability
#' sessions workspace (overview, blind coding workflow, and reliability detail
#' inspection).
#'
#' @param id Character string specifying the Shiny module namespace identifier.
#'
#' @return A `shiny.tag` (`uiOutput`) rendering the reliability sessions area.
#'
#' @examples
#' if (interactive()) {
#'   ui <- shiny::fluidPage(reliabilitySessionsUI("mod_reliability_sessions"))
#' }
#' @keywords internal
#' @noRd
reliabilitySessionsUI <- function(id) {
  ns <- NS(id)
  uiOutput(ns("reliability_sessions_workspace"))
}

#' Reliability Sessions Module Server
#'
#' Implements the server-side logic for creating fixed-sample blind coding
#' sessions, rating frozen text sets sequentially (SQLite) or concurrently
#' (MySQL/MariaDB), computing and persisting multi-rater and pairwise
#' reliability metrics (strictly hidden whenever fewer than 2 coders have
#' rated), managing session lifecycle (open/close/delete), and exporting
#' blind-coding-protected full-text CSV reports.
#'
#' @param id Character string specifying the Shiny module namespace identifier.
#' @param db_con Active `DBIConnection` or `pool::dbPool` database handle.
#' @param user_id_reactive Optional reactive expression returning the active
#'   user's integer ID.
#' @param username_reactive Reactive expression returning the active username.
#' @param role_reactive Optional reactive expression returning the active
#'   user's role (`"admin"` or `"user"`).
#' @param kategorie_spalten Reactive expression returning configured scale
#'   identifiers (`scale_id` values named by `short_label`).
#' @param kategorien_liste Reactive expression returning a named character
#'   vector of available coding scales.
#' @param trigger_parent Optional `reactiveVal` triggered when shared workspace
#'   data updates.
#' @param scales_trigger Optional `reactiveVal` triggered when scale definitions
#'   change in the admin panel.
#' @param current_lang Reactive expression or character scalar providing the
#'   active UI language code (`"de"` or `"en"`).
#'
#' @return The return value of `shiny::moduleServer()`.
#'
#' @examples
#' \dontrun{
#' reliabilitySessionsServer(
#'   id = "mod_reliability_sessions",
#'   db_con = db_con,
#'   user_id_reactive = reactive(1L),
#'   username_reactive = reactive("admin"),
#'   role_reactive = reactive("admin"),
#'   kategorie_spalten = reactive(character(0)),
#'   kategorien_liste = reactive(c("Scale 1" = "1"))
#' )
#' }
#' @keywords internal
#' @noRd
reliabilitySessionsServer <- function(id,
                                      db_con,
                                      user_id_reactive = NULL,
                                      username_reactive,
                                      role_reactive = NULL,
                                      kategorie_spalten,
                                      kategorien_liste,
                                      trigger_parent = NULL,
                                      scales_trigger = NULL,
                                      current_lang = reactiveVal("de")) {
  moduleServer(id, function(input, output, session) {
    ns <- session$ns

    get_lang <- function() {
      if (is.reactive(current_lang) || is.function(current_lang)) current_lang() else as.character(current_lang)
    }

    get_user_info <- function() {
      u_info <- get_user_info_db(db_con, username_reactive, user_id_reactive)
      if (!is.null(role_reactive)) {
        r_val <- if (is.reactive(role_reactive) || is.function(role_reactive)) role_reactive() else role_reactive
        if (!is.null(r_val) && !is.na(r_val) && nzchar(as.character(r_val))) {
          u_info$permissions <- as.character(r_val)
        }
      }
      u_info
    }

    get_permitted_scales <- reactive({
      if (!is.null(scales_trigger) && is.function(scales_trigger)) scales_trigger()
      if (!is.null(trigger_parent) && is.function(trigger_parent)) trigger_parent()
      all_choices <- kategorien_liste()
      u_info <- get_user_info()
      if (identical(u_info$permissions, "admin")) {
        return(all_choices)
      }
      permitted_ids <- tryCatch({
        as.character(dbGetQuery(
          db_con,
          "SELECT scale_id FROM user_scale_permissions WHERE user_id = ?",
          params = list(u_info$id)
        )$scale_id)
      }, error = function(e) character(0))
      if (length(permitted_ids) == 0L) return(character(0))
      all_choices[as.character(all_choices) %in% permitted_ids]
    })

    get_permitted_sources_df <- function(u_info) {
      is_adm <- identical(u_info$permissions, "admin")
      if (is_adm) {
        return(tryCatch(
          dbGetQuery(db_con, "SELECT source_id, Kurzreferenz, Lizenz FROM sources ORDER BY source_id ASC"),
          error = function(e) data.frame(source_id = integer(0), Kurzreferenz = character(0), Lizenz = character(0))
        ))
      }
      sids <- get_user_permitted_sources_db(db_con, u_info$id, is_admin = FALSE)
      if (length(sids) == 0L) {
        return(data.frame(source_id = integer(0), Kurzreferenz = character(0), Lizenz = character(0)))
      }
      placeholders <- paste(rep("?", length(sids)), collapse = ",")
      tryCatch(
        dbGetQuery(
          db_con,
          sprintf("SELECT source_id, Kurzreferenz, Lizenz FROM sources WHERE source_id IN (%s) ORDER BY source_id ASC", placeholders),
          params = as.list(as.integer(sids))
        ),
        error = function(e) data.frame(source_id = integer(0), Kurzreferenz = character(0), Lizenz = character(0))
      )
    }

    # Internal module navigation & refresh state
    active_view <- reactiveVal("overview")       # "overview" | "coding" | "detail"
    active_session_id <- reactiveVal(NULL)
    current_item_idx <- reactiveVal(1L)
    sessions_trigger <- reactiveVal(0L)
    pending_delete_sid <- reactiveVal(NULL)
    pending_gold_sid <- reactiveVal(NULL)
    pending_gold_candidates <- reactiveVal(NULL)

    # Reset view cleanly when user switches account
    observeEvent(username_reactive(), {
      active_view("overview")
      active_session_id(NULL)
      current_item_idx(1L)
      pending_gold_sid(NULL)
      pending_gold_candidates(NULL)
      sessions_trigger(sessions_trigger() + 1L)
    }, ignoreInit = TRUE)

    # Reactive session list for the overview
    sessions_df <- reactive({
      sessions_trigger()
      if (!is.null(trigger_parent) && is.function(trigger_parent)) trigger_parent()
      if (!is.null(scales_trigger) && is.function(scales_trigger)) scales_trigger()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      list_reliability_sessions_db(
        con = db_con,
        user_id = u_info$id,
        is_admin = is_adm,
        scale_filter = input$filter_scale,
        status_filter = input$filter_status
      )
    })

    # Unfiltered list for overview KPI cards
    all_accessible_sessions_df <- reactive({
      sessions_trigger()
      if (!is.null(trigger_parent) && is.function(trigger_parent)) trigger_parent()
      if (!is.null(scales_trigger) && is.function(scales_trigger)) scales_trigger()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      list_reliability_sessions_db(
        con = db_con,
        user_id = u_info$id,
        is_admin = is_adm
      )
    })

    # Reactive detail payload for the active session
    active_detail <- reactive({
      sessions_trigger()
      sid <- active_session_id()
      if (is.null(sid) || is.na(suppressWarnings(as.integer(sid)))) return(NULL)
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      get_reliability_session_detail_db(
        con = db_con,
        session_id = as.integer(sid),
        user_id = u_info$id,
        is_admin = is_adm
      )
    })

    # --------------------------------------------------------------------------
    # CREATE SESSION MODAL & HANDLERS
    # --------------------------------------------------------------------------
    observeEvent(input$btn_open_create_modal, {
      lang <- get_lang()
      u_info <- get_user_info()
      scales_choices <- get_permitted_scales()
      src_df <- get_permitted_sources_df(u_info)

      src_choices <- if (nrow(src_df) > 0L) {
        setNames(as.character(src_df$source_id), paste0("[#", src_df$source_id, "] ", src_df$Kurzreferenz))
      } else {
        character(0)
      }

      source_mode_choices <- setNames(
        c("alle", "quelle"),
        c(tr("rel_sessions.source_mode_all", lang, nrow(src_df)), tr("rel_sessions.source_mode_single", lang))
      )

      showModal(modalDialog(
        title = tagList(icon("plus-circle", class = "text-primary me-2"), tr("rel_sessions.create_modal_title", lang)),
        size = "m",
        easyClose = TRUE,
        footer = tagList(
          modalButton(tr("common.cancel", lang)),
          actionButton(
            ns("btn_confirm_create_session"),
            tr("rel_sessions.btn_create_confirm", lang),
            icon = icon("check"),
            class = "btn btn-primary"
          )
        ),
        div(
          p(class = "text-muted small mb-3", tr("rel_sessions.create_modal_desc", lang)),
          if (length(scales_choices) == 0L) {
            div(class = "alert alert-warning mb-3", icon("lock", class = "me-2"), tr("rel_sessions.err_no_scales", lang))
          } else {
            tagList(
              textInput(
                ns("new_session_title"),
                label = tr("rel_sessions.field_title", lang),
                placeholder = tr("rel_sessions.field_title_placeholder", lang),
                width = "100%"
              ),
              selectInput(
                ns("new_session_scale"),
                label = tr("rel_sessions.field_scale", lang),
                choices = scales_choices,
                width = "100%"
              ),
              div(
                class = "cm-surface-subtle my-3",
                tags$label(class = "form-label fw-semibold small mb-1", tr("rel_sessions.field_source_scope", lang)),
                radioButtons(
                  ns("new_session_source_mode"),
                  label = NULL,
                  choices = source_mode_choices,
                  selected = "alle",
                  width = "100%"
                ),
                conditionalPanel(
                  condition = sprintf("input['%s'] == 'quelle'", ns("new_session_source_mode")),
                  div(
                    class = "pt-2 border-top",
                    if (length(src_choices) > 0L) {
                      selectInput(
                        ns("new_session_source_id"),
                        label = tr("rel_sessions.field_source_select", lang),
                        choices = src_choices,
                        width = "100%"
                      )
                    } else {
                      p(class = "text-danger small mb-0", tr("rel_sessions.err_no_sources", lang))
                    }
                  )
                )
              ),
              numericInput(
                ns("new_session_n_texts"),
                label = tr("rel_sessions.field_n_texts", lang),
                value = 10L,
                min = 2L,
                max = 5000L,
                step = 1L,
                width = "100%"
              ),
              uiOutput(ns("create_avail_ui"))
            )
          }
        )
      ))
    })

    output$create_avail_ui <- renderUI({
      lang <- get_lang()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      perm_sids <- if (is_adm) NULL else get_user_permitted_sources_db(db_con, u_info$id, is_admin = FALSE)

      mode <- if (is.null(input$new_session_source_mode)) "alle" else as.character(input$new_session_source_mode)
      src_id <- if (identical(mode, "quelle") && !is.null(input$new_session_source_id) && nzchar(input$new_session_source_id)) {
        suppressWarnings(as.integer(input$new_session_source_id))
      } else {
        NULL
      }

      n_avail <- count_reliability_session_candidates_db(
        con = db_con,
        source_id = src_id,
        permitted_source_ids = perm_sids
      )

      req_n <- suppressWarnings(as.integer(input$new_session_n_texts))
      is_ok <- !is.na(req_n) && req_n >= 2L && n_avail >= req_n

      if (n_avail < 2L) {
        div(
          class = "alert alert-danger py-2 small mb-0",
          icon("exclamation-triangle", class = "me-1"),
          tr("rel_sessions.avail_none", lang, n_avail)
        )
      } else if (!is_ok) {
        div(
          class = "alert alert-warning py-2 small mb-0",
          icon("info-circle", class = "me-1"),
          tr("rel_sessions.avail_exceeded", lang, n_avail)
        )
      } else {
        div(
          class = "alert alert-success py-2 small mb-0",
          icon("check-circle", class = "me-1"),
          tr("rel_sessions.avail_ok", lang, n_avail, req_n)
        )
      }
    })

    observeEvent(input$btn_confirm_create_session, {
      lang <- get_lang()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")

      title_val <- if (is.null(input$new_session_title)) "" else trimws(as.character(input$new_session_title))
      scale_val <- if (is.null(input$new_session_scale)) "" else trimws(as.character(input$new_session_scale))
      n_val <- suppressWarnings(as.integer(input$new_session_n_texts))

      if (!nzchar(title_val)) {
        showNotification(tr("rel_sessions.err_title_required", lang), type = "error")
        return()
      }
      if (!nzchar(scale_val)) {
        showNotification(tr("rel_sessions.err_scale_required", lang), type = "error")
        return()
      }
      if (is.na(n_val) || n_val < 2L) {
        showNotification(tr("rel_sessions.err_min_texts", lang), type = "error")
        return()
      }

      # Server-side scale permission check for non-admins
      if (!is_adm) {
        perm_scales <- get_permitted_scales()
        if (!(scale_val %in% as.character(perm_scales))) {
          showNotification(tr("rel_sessions.err_scale_denied", lang), type = "error")
          return()
        }
      }

      perm_sids <- if (is_adm) NULL else get_user_permitted_sources_db(db_con, u_info$id, is_admin = FALSE)
      mode <- if (is.null(input$new_session_source_mode)) "alle" else as.character(input$new_session_source_mode)
      src_id <- if (identical(mode, "quelle") && !is.null(input$new_session_source_id) && nzchar(input$new_session_source_id)) {
        suppressWarnings(as.integer(input$new_session_source_id))
      } else {
        NULL
      }

      tryCatch({
        new_sid <- create_reliability_session_db(
          con = db_con,
          title = title_val,
          scale_id = scale_val,
          n_texts = n_val,
          created_by = u_info$id,
          source_id = src_id,
          permitted_source_ids = perm_sids
        )
        removeModal()
        sessions_trigger(sessions_trigger() + 1L)
        showNotification(tr("rel_sessions.notif_created", lang, title_val, n_val), type = "message", duration = 6)
        invisible(new_sid)
      }, error = function(e) {
        showNotification(format_safe_ui_error(e, lang, "rel_session_create"), type = "error", duration = 10)
      })
    })

    # --------------------------------------------------------------------------
    # NAVIGATION & LIFECYCLE ACTIONS
    # --------------------------------------------------------------------------
    observeEvent(input$btn_refresh_sessions, {
      sessions_trigger(sessions_trigger() + 1L)
    })

    observeEvent(input$btn_back_overview, {
      active_view("overview")
      active_session_id(NULL)
      sessions_trigger(sessions_trigger() + 1L)
    })

    open_coding_for_session <- function(sid) {
      lang <- get_lang()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      det <- get_reliability_session_detail_db(db_con, session_id = sid, user_id = u_info$id, is_admin = is_adm)
      if (is.null(det)) {
        showNotification(tr("rel_sessions.err_not_found", lang), type = "error")
        return()
      }
      if (!identical(as.character(det$session$status[1]), "open")) {
        showNotification(tr("rel_sessions.err_session_closed", lang), type = "warning")
        active_session_id(as.integer(sid))
        active_view("detail")
        return()
      }

      # Jump to the first unrated text for this user (or item 1 if all are already rated)
      rated_tids <- as.integer(det$my_ratings$text_id)
      item_tids <- as.integer(det$items$text_id)
      first_open <- which(!(item_tids %in% rated_tids))
      start_idx <- if (length(first_open) > 0L) as.integer(first_open[1]) else 1L

      active_session_id(as.integer(sid))
      current_item_idx(start_idx)
      active_view("coding")
    }

    observeEvent(input$action_code_session, {
      sid <- suppressWarnings(as.integer(input$action_code_session))
      if (!is.na(sid)) open_coding_for_session(sid)
    })

    observeEvent(input$btn_detail_start_coding, {
      sid <- active_session_id()
      if (!is.null(sid)) open_coding_for_session(as.integer(sid))
    })

    observeEvent(input$action_detail_session, {
      sid <- suppressWarnings(as.integer(input$action_detail_session))
      if (!is.na(sid)) {
        active_session_id(sid)
        active_view("detail")
        sessions_trigger(sessions_trigger() + 1L)
      }
    })

    observeEvent(input$btn_coding_view_detail, {
      if (!is.null(active_session_id())) {
        active_view("detail")
        sessions_trigger(sessions_trigger() + 1L)
      }
    })

    # Toggle open/closed status (creator or admin only)
    toggle_session_status <- function(sid) {
      lang <- get_lang()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      det <- get_reliability_session_detail_db(db_con, session_id = sid, user_id = u_info$id, is_admin = is_adm)
      if (is.null(det)) return()

      cur_st <- as.character(det$session$status[1])
      new_st <- if (identical(cur_st, "open")) "closed" else "open"

      tryCatch({
        update_reliability_session_status_db(
          con = db_con,
          session_id = sid,
          new_status = new_st,
          actor_user_id = u_info$id,
          is_admin = is_adm
        )
        sessions_trigger(sessions_trigger() + 1L)
        msg_key <- if (identical(new_st, "closed")) "rel_sessions.notif_closed" else "rel_sessions.notif_reopened"
        showNotification(tr(msg_key, lang), type = "message")
      }, error = function(e) {
        showNotification(format_safe_ui_error(e, lang, "rel_session_status"), type = "error")
      })
    }

    observeEvent(input$action_toggle_status, {
      sid <- suppressWarnings(as.integer(input$action_toggle_status))
      if (!is.na(sid)) toggle_session_status(sid)
    })

    observeEvent(input$btn_detail_toggle_status, {
      sid <- active_session_id()
      if (!is.null(sid)) toggle_session_status(as.integer(sid))
    })

    # Delete confirmation modal (creator or admin only)
    request_delete_session <- function(sid) {
      lang <- get_lang()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")
      det <- get_reliability_session_detail_db(db_con, session_id = sid, user_id = u_info$id, is_admin = is_adm)
      if (is.null(det)) return()
      if (!isTRUE(det$can_manage)) {
        showNotification(tr("rel_sessions.err_manage_denied", lang), type = "error")
        return()
      }

      pending_delete_sid(as.integer(sid))
      showModal(modalDialog(
        title = tagList(icon("trash", class = "text-danger me-2"), tr("rel_sessions.delete_modal_title", lang)),
        size = "s",
        easyClose = TRUE,
        footer = tagList(
          modalButton(tr("common.cancel", lang)),
          actionButton(ns("btn_confirm_delete_session"), tr("common.delete", lang), icon = icon("trash"), class = "btn btn-danger")
        ),
        p(class = "mb-0", tr("rel_sessions.delete_modal_confirm", lang, as.character(det$session$title[1])))
      ))
    }

    observeEvent(input$action_delete_session, {
      sid <- suppressWarnings(as.integer(input$action_delete_session))
      if (!is.na(sid)) request_delete_session(sid)
    })

    observeEvent(input$btn_detail_delete, {
      sid <- active_session_id()
      if (!is.null(sid)) request_delete_session(as.integer(sid))
    })

    observeEvent(input$btn_confirm_delete_session, {
      lang <- get_lang()
      sid <- pending_delete_sid()
      if (is.null(sid)) return()
      u_info <- get_user_info()
      is_adm <- identical(u_info$permissions, "admin")

      tryCatch({
        delete_reliability_session_db(
          con = db_con,
          session_id = as.integer(sid),
          actor_user_id = u_info$id,
          is_admin = is_adm
        )
        removeModal()
        pending_delete_sid(NULL)
        if (identical(active_session_id(), as.integer(sid))) {
          active_session_id(NULL)
          active_view("overview")
        }
        sessions_trigger(sessions_trigger() + 1L)
        showNotification(tr("rel_sessions.notif_deleted", lang), type = "message")
      }, error = function(e) {
        showNotification(format_safe_ui_error(e, lang, "rel_session_delete"), type = "error")
      })
    })

    # --------------------------------------------------------------------------
    # SHARED CONTEXT & MODULAR SUB-REGISTRARS
    # --------------------------------------------------------------------------
    ctx <- list(
      db_con                     = db_con,
      ns                         = ns,
      get_lang                   = get_lang,
      get_user_info              = get_user_info,
      get_permitted_scales       = get_permitted_scales,
      all_accessible_sessions_df = all_accessible_sessions_df,
      sessions_df                = sessions_df,
      active_detail              = active_detail,
      active_session_id          = active_session_id,
      current_item_idx           = current_item_idx,
      sessions_trigger           = sessions_trigger,
      trigger_parent             = trigger_parent,
      pending_gold_sid           = pending_gold_sid,
      pending_gold_candidates    = pending_gold_candidates
    )

    rel_sessions_register_gold_promotion_server(input, output, session, ctx)

    # --------------------------------------------------------------------------
    # BLIND CODING STEPPER & RATING PERSISTENCE
    # --------------------------------------------------------------------------
    observeEvent(input$jump_item_idx, {
      idx <- suppressWarnings(as.integer(input$jump_item_idx))
      det <- active_detail()
      if (!is.na(idx) && !is.null(det) && idx >= 1L && idx <= nrow(det$items)) {
        current_item_idx(idx)
      }
    })

    observeEvent(input$btn_prev_item, {
      idx <- current_item_idx()
      if (!is.null(idx) && idx > 1L) {
        current_item_idx(idx - 1L)
      }
    })

    observeEvent(input$btn_save_item_rating, {
      lang <- get_lang()
      det <- active_detail()
      req(!is.null(det))
      if (nrow(det$items) == 0L) return()

      idx <- current_item_idx()
      if (idx < 1L || idx > nrow(det$items)) idx <- 1L
      item_row <- det$items[idx, , drop = FALSE]
      tid <- as.integer(item_row$text_id[1])
      sid <- as.integer(det$session$session_id[1])
      u_info <- get_user_info()
      val <- suppressWarnings(as.integer(input$session_rating_slider))
      if (is.na(val)) val <- 0L

      tryCatch({
        save_reliability_session_rating_db(
          con = db_con,
          session_id = sid,
          text_id = tid,
          user_id = u_info$id,
          bewertung = val,
          is_admin = identical(u_info$permissions, "admin")
        )
        sessions_trigger(sessions_trigger() + 1L)

        # Advance to next unrated item or next sequential item
        updated_det <- get_reliability_session_detail_db(
          db_con, session_id = sid, user_id = u_info$id,
          is_admin = identical(u_info$permissions, "admin")
        )
        n_tot <- nrow(updated_det$items)
        n_done <- nrow(updated_det$my_ratings)

        if (n_done >= n_tot) {
          showNotification(tr("rel_sessions.notif_all_rated", lang, n_tot), type = "message", duration = 6)
        } else if (idx < n_tot) {
          current_item_idx(idx + 1L)
        } else {
          # Wrap to first remaining unrated item
          rated_ids <- as.integer(updated_det$my_ratings$text_id)
          rem <- which(!(as.integer(updated_det$items$text_id) %in% rated_ids))
          if (length(rem) > 0L) current_item_idx(as.integer(rem[1]))
        }
      }, error = function(e) {
        showNotification(format_safe_ui_error(e, lang, "rel_session_save_rating"), type = "error", duration = 8)
      })
    })

    # Live selected-level anchor text for blind coding slider
    output$coding_level_anchor_text <- renderText({
      lang <- get_lang()
      det <- active_detail()
      if (is.null(det)) return("")
      val <- input$session_rating_slider
      if (is.null(val) || is.na(val)) val <- 0L
      col_nm <- paste0("def_n_", as.integer(val))
      sess <- det$session
      if (col_nm %in% colnames(sess) && !is.na(sess[[col_nm]][1]) && nzchar(trimws(as.character(sess[[col_nm]][1])))) {
        as.character(sess[[col_nm]][1])
      } else {
        tr("common.no_description", lang)
      }
    })

    # --------------------------------------------------------------------------
    # CSV DOWNLOAD HANDLERS (BLIND-CODING PROTECTED, FULL-TEXT EXPORT)
    # --------------------------------------------------------------------------
    output$download_session_matrix_csv <- downloadHandler(
      filename = function() {
        sid <- active_session_id()
        paste0("CodingManageR_RelSession_", if (is.null(sid)) "0" else sid, "_Matrix_", format(Sys.Date(), "%Y-%m-%d"), ".csv")
      },
      content = function(file) {
        lang <- get_lang()
        sid <- active_session_id()
        u_info <- get_user_info()
        is_adm <- identical(u_info$permissions, "admin")
        df <- export_reliability_session_csv_data(
          con = db_con,
          session_id = sid,
          user_id = u_info$id,
          is_admin = is_adm,
          lang = lang
        )
        if (is.null(df)) {
          df <- data.frame(notice = tr("rel_sessions.blind_locked_desc", lang), stringsAsFactors = FALSE)
        }
        write_utf8_semicolon_csv(df, file)
      }
    )

    output$download_session_metrics_csv <- downloadHandler(
      filename = function() {
        sid <- active_session_id()
        paste0("CodingManageR_RelSession_", if (is.null(sid)) "0" else sid, "_Metrics_", format(Sys.Date(), "%Y-%m-%d"), ".csv")
      },
      content = function(file) {
        det <- active_detail()
        if (is.null(det) || is.null(det$metrics) || det$n_raters < 2L) {
          df <- data.frame(section = character(0), metric = character(0), value = character(0), stringsAsFactors = FALSE)
        } else {
          m <- det$metrics
          overall_df <- data.frame(
            section = "multi_rater",
            pair = paste0("All (", m$n_raters, " coders)"),
            n_common_items = as.integer(m$n_common_items),
            agreement_pct = m$agreement_pct,
            cohens_kappa = NA_real_,
            kappa_linear = NA_real_,
            kappa_squared = NA_real_,
            fleiss_kappa = m$fleiss_kappa,
            alpha_nominal = m$alpha_nominal,
            alpha_ordinal = m$alpha_ordinal,
            gwet_ac1 = m$gwet_ac1,
            gwet_ac2_quadratic = m$gwet_ac2_quadratic,
            kendall_w = m$kendall_w,
            avg_iota2 = m$avg_iota2,
            iota_index = m$iota_index,
            stringsAsFactors = FALSE
          )

          pw <- det$pairwise
          if (!is.null(pw) && nrow(pw) > 0L) {
            pw_df <- data.frame(
              section = "pairwise",
              pair = paste0(pw$rater_1, " vs. ", pw$rater_2),
              n_common_items = as.integer(pw$n_common_items),
              agreement_pct = pw$agreement_pct,
              cohens_kappa = pw$cohens_kappa,
              kappa_linear = pw$kappa_linear,
              kappa_squared = pw$kappa_squared,
              fleiss_kappa = NA_real_,
              alpha_nominal = pw$alpha_nominal,
              alpha_ordinal = pw$alpha_ordinal,
              gwet_ac1 = pw$gwet_ac1,
              gwet_ac2_quadratic = pw$gwet_ac2_quadratic,
              kendall_w = pw$kendall_w,
              avg_iota2 = pw$avg_iota2,
              iota_index = pw$iota_index,
              stringsAsFactors = FALSE
            )
            df <- rbind(overall_df, pw_df)
          } else {
            df <- overall_df
          }
        }
        write_utf8_semicolon_csv(df, file)
      }
    )


    # Root UI router for the module (delegates to modular view builders)
    output$reliability_sessions_workspace <- renderUI({
      lang <- get_lang()
      vw <- active_view()
      if (identical(vw, "coding")) {
        rel_sessions_build_coding_ui(lang, ctx)
      } else if (identical(vw, "detail")) {
        rel_sessions_build_detail_ui(lang, ctx)
      } else {
        rel_sessions_build_overview_ui(lang, input, ctx)
      }
    })
  })
}
