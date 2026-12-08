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
# DEVELOPMENT MODULE: GOLD-STANDARD PROMOTION (modul_reliability_sessions_gold.R)
# ==============================================================================

#' Register Admin Gold-Standard Promotion Modal and Handlers
#'
#' Registers the preview modal, conflict-handling controls (skip vs. overwrite),
#' and transactional confirmation handler for promoting unanimously coded
#' reliability session cases (>= 2 coders, 100% agreement) into gold standards.
#'
#' @param input Shiny module input object.
#' @param output Shiny module output object.
#' @param session Shiny module session object.
#' @param ctx Shared reactive context list created in \code{reliabilitySessionsServer}.
#' @keywords internal
rel_sessions_register_gold_promotion_server <- function(input, output, session, ctx) {
  db_con                  <- ctx$db_con
  ns                      <- ctx$ns
  get_lang                <- ctx$get_lang
  get_user_info           <- ctx$get_user_info
  active_session_id       <- ctx$active_session_id
  sessions_trigger        <- ctx$sessions_trigger
  trigger_parent          <- ctx$trigger_parent
  pending_gold_sid        <- ctx$pending_gold_sid
  pending_gold_candidates <- ctx$pending_gold_candidates

  open_promote_gold_modal <- function(sid) {
    lang <- get_lang()
    u_info <- get_user_info()
    is_adm <- identical(u_info$permissions, "admin")
    if (!is_adm) {
      showNotification(tr("rel_sessions.err_admin_only_gold", lang), type = "error")
      return()
    }

    det <- get_reliability_session_detail_db(db_con, session_id = as.integer(sid), user_id = u_info$id, is_admin = TRUE)
    if (is.null(det)) {
      showNotification(tr("rel_sessions.err_not_found", lang), type = "error")
      return()
    }

    cand <- get_reliability_session_gold_candidates_db(db_con, session_id = as.integer(sid))
    pending_gold_sid(as.integer(sid))
    pending_gold_candidates(cand)

    n_cand <- nrow(cand)
    n_existing <- if (n_cand > 0L) sum(as.logical(cand$has_existing_gold), na.rm = TRUE) else 0L
    n_new <- max(0L, n_cand - n_existing)

    modal_body <- if (n_cand == 0L) {
      tagList(
        p(class = "text-muted small mb-3", tr("rel_sessions.gold_modal_desc", lang)),
        div(
          class = "alert alert-info mb-0",
          icon("info-circle", class = "me-2"),
          tr("rel_sessions.gold_no_candidates", lang)
        )
      )
    } else {
      cand_rows <- lapply(seq_len(n_cand), function(i) {
        rw <- cand[i, , drop = FALSE]
        txt_raw <- as.character(rw$text[1])
        txt_prev <- if (nchar(txt_raw) > 80L) paste0(substr(txt_raw, 1, 80L), "...") else txt_raw
        status_badge <- if (!isTRUE(rw$has_existing_gold[1])) {
          tags$span(class = "badge bg-success-subtle text-success border border-success-subtle", tr("rel_sessions.gold_status_new", lang))
        } else if (isTRUE(rw$gold_matches_existing[1])) {
          tags$span(
            class = "badge bg-secondary-subtle text-secondary border",
            tr("rel_sessions.gold_status_same", lang, as.character(rw$existing_gold_value[1]))
          )
        } else {
          tags$span(
            class = "badge bg-warning text-dark",
            tr("rel_sessions.gold_status_diff", lang, as.character(rw$existing_gold_value[1]), as.character(rw$consensus_value[1]))
          )
        }

        tags$tr(
          tags$td(class = "font-monospace text-muted small", as.integer(rw$item_order[1])),
          tags$td(class = "font-monospace small fw-semibold", paste0("#", as.integer(rw$text_id[1]))),
          tags$td(
            tags$div(class = "small text-dark", txt_prev),
            if (nzchar(rw$source_ref[1])) tags$div(class = "small text-muted", as.character(rw$source_ref[1]))
          ),
          tags$td(class = "text-center font-monospace", tags$span(class = "badge bg-light text-dark border", as.integer(rw$n_raters[1]))),
          tags$td(class = "text-center font-monospace", tags$span(class = "badge bg-dark", as.character(rw$consensus_value[1]))),
          tags$td(class = "text-center", status_badge)
        )
      })

      tagList(
        p(class = "text-muted small mb-3", tr("rel_sessions.gold_modal_desc", lang)),
        fluidRow(
          class = "g-2 mb-3",
          column(
            width = 4,
            div(
              class = "p-2 border rounded bg-light text-center",
              div(class = "small text-muted", tr("rel_sessions.gold_kpi_total", lang)),
              div(class = "fs-5 fw-bold text-dark font-monospace", n_cand)
            )
          ),
          column(
            width = 4,
            div(
              class = "p-2 border rounded bg-success-subtle text-center",
              div(class = "small text-success", tr("rel_sessions.gold_kpi_new", lang)),
              div(class = "fs-5 fw-bold text-success font-monospace", n_new)
            )
          ),
          column(
            width = 4,
            div(
              class = "p-2 border rounded bg-warning-subtle text-center",
              div(class = "small text-dark", tr("rel_sessions.gold_kpi_existing", lang)),
              div(class = "fs-5 fw-bold text-dark font-monospace", n_existing)
            )
          )
        ),
        div(
          class = "mb-3 p-2 border rounded bg-white",
          radioButtons(
            ns("gold_conflict_mode"),
            label = tags$span(class = "fw-semibold small", tr("rel_sessions.gold_conflict_label", lang)),
            choices = setNames(
              c("skip", "overwrite"),
              c(
                tr("rel_sessions.gold_conflict_skip", lang),
                tr("rel_sessions.gold_conflict_overwrite", lang)
              )
            ),
            selected = "skip",
            width = "100%"
          )
        ),
        div(
          class = "table-responsive border rounded",
          style = "max-height: 280px; overflow-y: auto;",
          tags$table(
            class = "table table-sm table-hover align-middle mb-0 bg-white",
            tags$thead(
              class = "table-light sticky-top",
              tags$tr(
                tags$th("#"),
                tags$th("Text-ID"),
                tags$th(tr("admin.col_case_text", lang)),
                tags$th(class = "text-center", tr("rel_sessions.gold_col_raters", lang)),
                tags$th(class = "text-center", tr("rel_sessions.gold_col_value", lang)),
                tags$th(class = "text-center", tr("rel_sessions.gold_col_status", lang))
              )
            ),
            tags$tbody(cand_rows)
          )
        ),
        uiOutput(ns("gold_modal_notice_ui"))
      )
    }

    showModal(modalDialog(
      title = tagList(icon("award", class = "text-warning me-2"), tr("rel_sessions.gold_modal_title", lang)),
      size = "l",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        if (n_cand > 0L) uiOutput(ns("gold_modal_confirm_ui"), inline = TRUE)
      ),
      modal_body
    ))
  }

  observeEvent(input$btn_detail_promote_gold, {
    sid <- active_session_id()
    if (!is.null(sid)) open_promote_gold_modal(as.integer(sid))
  })

  observeEvent(input$btn_matrix_promote_gold, {
    sid <- active_session_id()
    if (!is.null(sid)) open_promote_gold_modal(as.integer(sid))
  })

  output$gold_modal_notice_ui <- renderUI({
    lang <- get_lang()
    cand <- pending_gold_candidates()
    if (is.null(cand) || nrow(cand) == 0L) return(NULL)
    mode <- if (is.null(input$gold_conflict_mode)) "skip" else as.character(input$gold_conflict_mode)
    n_existing <- sum(cand$has_existing_gold, na.rm = TRUE)
    n_new <- nrow(cand) - n_existing
    if (identical(mode, "skip") && n_new == 0L) {
      div(
        class = "alert alert-warning small mt-3 mb-0 py-2",
        icon("exclamation-triangle", class = "me-2"),
        tr("rel_sessions.gold_nothing_to_write", lang)
      )
    } else {
      NULL
    }
  })

  output$gold_modal_confirm_ui <- renderUI({
    lang <- get_lang()
    cand <- pending_gold_candidates()
    if (is.null(cand) || nrow(cand) == 0L) return(NULL)
    mode <- if (is.null(input$gold_conflict_mode)) "skip" else as.character(input$gold_conflict_mode)
    n_existing <- sum(cand$has_existing_gold, na.rm = TRUE)
    n_new <- nrow(cand) - n_existing
    n_to_write <- if (identical(mode, "overwrite")) nrow(cand) else n_new

    actionButton(
      ns("btn_confirm_promote_gold"),
      tr("rel_sessions.gold_confirm_btn", lang, as.integer(n_to_write)),
      icon = icon("award"),
      class = "btn btn-warning text-dark fw-semibold",
      disabled = if (n_to_write <= 0L) "disabled" else NULL
    )
  })

  observeEvent(input$btn_confirm_promote_gold, {
    lang <- get_lang()
    sid <- pending_gold_sid()
    if (is.null(sid)) return()

    u_info <- get_user_info()
    is_adm <- identical(u_info$permissions, "admin")
    if (!is_adm) {
      showNotification(tr("rel_sessions.err_admin_only_gold", lang), type = "error")
      return()
    }

    mode <- if (is.null(input$gold_conflict_mode) || !(as.character(input$gold_conflict_mode) %in% c("skip", "overwrite"))) {
      "skip"
    } else {
      as.character(input$gold_conflict_mode)
    }

    tryCatch({
      res <- promote_reliability_session_gold_standards_db(
        con = db_con,
        session_id = as.integer(sid),
        actor_user_id = u_info$id,
        is_admin = is_adm,
        conflict_mode = mode
      )
      removeModal()
      pending_gold_sid(NULL)
      pending_gold_candidates(NULL)
      sessions_trigger(sessions_trigger() + 1L)
      if (!is.null(trigger_parent) && is.function(trigger_parent)) {
        trigger_parent(trigger_parent() + 1L)
      }
      showNotification(
        tr("rel_sessions.gold_notif_result", lang, res$n_inserted, res$n_updated, res$n_skipped),
        type = "message",
        duration = 8
      )
    }, error = function(e) {
      showNotification(format_safe_ui_error(e, lang, "rel_session_promote_gold"), type = "error", duration = 8)
    })
  })

  # --------------------------------------------------------------------------
}
