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
# DEVELOPMENT MODULE: OVERVIEW & CODING VIEWS (modul_reliability_sessions_views.R)
# ==============================================================================

#' Format a Reliability Metric Value for Display
#' @keywords internal
rel_sessions_fmt_metric_val <- function(val, is_pct = FALSE) {
  if (is.null(val) || length(val) == 0L || is.na(val) || !is.finite(as.numeric(val))) {
    return("\u2014")
  }
  format_metric_display(as.numeric(val), is_percentage = is_pct)
}

#' Render a Compact Reliability Metric Badge Pill
#' @keywords internal
rel_sessions_render_metric_pill <- function(label, val, is_pct = FALSE, lang = "de") {
  val_txt <- rel_sessions_fmt_metric_val(val, is_pct = is_pct)
  badge_cls <- if (is.null(val) || is.na(val)) {
    "bg-light text-muted border"
  } else if (is_pct) {
    if (as.numeric(val) >= 80) "bg-success-subtle text-success border border-success-subtle" else "bg-light text-dark border"
  } else {
    cls <- classify_reliability_magnitude(as.numeric(val), lang = lang)$css_class
    paste("border", cls)
  }
  tags$span(
    class = paste("badge font-monospace me-1 mb-1", badge_cls),
    paste0(label, ": ", val_txt)
  )
}

#' Build Overview Workspace UI for Development Reliability Sessions
#' @keywords internal
rel_sessions_build_overview_ui <- function(lang, input, ctx) {
  ns                         <- ctx$ns
  get_user_info              <- ctx$get_user_info
  get_permitted_scales       <- ctx$get_permitted_scales
  all_accessible_sessions_df <- ctx$all_accessible_sessions_df
  sessions_df                <- ctx$sessions_df

    u_info <- get_user_info()
    is_adm <- identical(u_info$permissions, "admin")
    all_df <- all_accessible_sessions_df()
    filt_df <- sessions_df()

    n_total <- nrow(all_df)
    n_eval <- if (n_total > 0L) sum(as.integer(all_df$n_raters) >= 2L, na.rm = TRUE) else 0L
    n_my_done <- if (n_total > 0L) sum(as.integer(all_df$my_rated_count) >= as.integer(all_df$n_texts), na.rm = TRUE) else 0L

    scales_choices <- get_permitted_scales()
    scale_filter_choices <- c(setNames("all", tr("rel_sessions.filter_all_scales", lang)), scales_choices)
    sel_scale <- isolate(input$filter_scale)
    if (is.null(sel_scale) || !(sel_scale %in% unname(scale_filter_choices))) sel_scale <- "all"

    status_filter_choices <- setNames(
      c("all", "open", "evaluable", "waiting", "closed"),
      c(
        tr("rel_sessions.filter_status_all", lang),
        tr("rel_sessions.filter_status_open", lang),
        tr("rel_sessions.filter_status_evaluable", lang),
        tr("rel_sessions.filter_status_waiting", lang),
        tr("rel_sessions.filter_status_closed", lang)
      )
    )
    sel_status <- isolate(input$filter_status)
    if (is.null(sel_status) || !(sel_status %in% unname(status_filter_choices))) sel_status <- "all"

    rows_ui <- if (nrow(filt_df) == 0L) {
      div(
        class = "alert alert-light border text-center py-4 mb-0",
        icon("clipboard-list", class = "me-2 text-muted"),
        tags$strong(tr("rel_sessions.empty_title", lang)),
        tags$p(class = "text-muted small mb-0 mt-1", tr("rel_sessions.empty_desc", lang))
      )
    } else {
      tr_list <- lapply(seq_len(nrow(filt_df)), function(i) {
        r <- filt_df[i, , drop = FALSE]
        sid <- as.integer(r$session_id[1])
        n_txt <- as.integer(r$n_texts[1])
        n_rat <- as.integer(r$n_raters[1])
        my_done <- as.integer(r$my_rated_count[1])
        is_open <- identical(as.character(r$status[1]), "open")
        can_mgr <- is_adm || identical(as.integer(r$created_by[1]), as.integer(u_info$id))
        pct_me <- if (n_txt > 0L) min(100L, as.integer(round(100 * my_done / n_txt))) else 0L

        status_badge <- if (!is_open) {
          tags$span(class = "badge bg-secondary", icon("lock", class = "me-1"), tr("rel_sessions.status_closed", lang))
        } else if (n_rat >= 2L) {
          tags$span(class = "badge bg-success", icon("check-double", class = "me-1"), tr("rel_sessions.status_evaluable", lang, n_rat))
        } else if (n_rat == 1L) {
          tags$span(class = "badge bg-warning text-dark", icon("hourglass-half", class = "me-1"), tr("rel_sessions.status_one_rater", lang))
        } else {
          tags$span(class = "badge bg-primary", icon("folder-open", class = "me-1"), tr("rel_sessions.status_open", lang))
        }

        # Strict >= 2 raters rule: NEVER display reliability values if n_rat < 2
        rel_cell <- if (n_rat < 2L) {
          tags$span(class = "text-muted small fst-italic", tr("rel_sessions.metrics_need_two_short", lang))
        } else {
          div(
            class = "d-flex flex-wrap",
            rel_sessions_render_metric_pill("Agree", r$agreement_pct[1], is_pct = TRUE, lang = lang),
            rel_sessions_render_metric_pill("\u03b1 (ord)", r$alpha_ordinal[1], lang = lang),
            rel_sessions_render_metric_pill("Fleiss \u03ba", r$fleiss_kappa[1], lang = lang),
            rel_sessions_render_metric_pill("AC2", r$gwet_ac2_quadratic[1], lang = lang),
            rel_sessions_render_metric_pill("Iota2", r$avg_iota2[1], lang = lang)
          )
        }

        src_txt <- if (is.na(r$source_id[1]) || is.null(r$source_short_ref[1]) || is.na(r$source_short_ref[1])) {
          tr("rel_sessions.all_sources_badge", lang)
        } else {
          as.character(r$source_short_ref[1])
        }

        code_btn_lbl <- if (my_done == 0L) {
          tr("rel_sessions.btn_start_coding", lang)
        } else if (my_done < n_txt) {
          tr("rel_sessions.btn_resume_coding", lang)
        } else {
          tr("rel_sessions.btn_review_coding", lang)
        }

        tags$tr(
          tags$td(
            tags$div(
              class = "fw-semibold text-dark",
              tags$span(class = "font-monospace text-muted small me-1", paste0("#", sid)),
              as.character(r$title[1])
            ),
            tags$div(
              class = "small text-muted",
              tr("rel_sessions.created_meta", lang,
                 if (is.na(r$creator_name[1])) "\u2014" else as.character(r$creator_name[1]),
                 substr(as.character(r$created_at[1]), 1, 10))
            )
          ),
          tags$td(
            tags$div(class = "fw-semibold small", as.character(r$scale_short_label[1])),
            tags$div(class = "small text-muted", paste0(n_txt, " ", tr("rel_sessions.texts_unit", lang), " \u00b7 ", src_txt))
          ),
          tags$td(status_badge),
          tags$td(
            div(class = "small font-monospace mb-1", paste0(my_done, " / ", n_txt, if (my_done >= n_txt) " \u2713" else "")),
            div(
              class = "progress",
              style = "height: 6px; min-width: 85px;",
              div(
                class = paste("progress-bar", if (my_done >= n_txt) "bg-success" else "bg-primary"),
                role = "progressbar",
                style = paste0("width: ", pct_me, "%;")
              )
            )
          ),
          tags$td(rel_cell),
          tags$td(
            class = "text-end text-nowrap",
            if (is_open) {
              tags$button(
                type = "button",
                class = "btn btn-sm btn-primary me-1",
                onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("action_code_session"), sid),
                tags$i(class = "fa fa-pen-to-square me-1"),
                code_btn_lbl
              )
            },
            tags$button(
              type = "button",
              class = "btn btn-sm btn-outline-primary me-1",
              onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("action_detail_session"), sid),
              tags$i(class = "fa fa-chart-bar me-1"),
              tr("rel_sessions.btn_details", lang)
            ),
            if (can_mgr) {
              tagList(
                tags$button(
                  type = "button",
                  class = "btn btn-sm btn-outline-secondary me-1",
                  title = if (is_open) tr("rel_sessions.btn_close", lang) else tr("rel_sessions.btn_reopen", lang),
                  onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("action_toggle_status"), sid),
                  tags$i(class = if (is_open) "fa fa-lock" else "fa fa-lock-open")
                ),
                tags$button(
                  type = "button",
                  class = "btn btn-sm btn-outline-danger",
                  title = tr("common.delete", lang),
                  onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("action_delete_session"), sid),
                  tags$i(class = "fa fa-trash")
                )
              )
            }
          )
        )
      })

      div(
        class = "table-responsive",
        tags$table(
          class = "table table-hover align-middle bg-white mb-0",
          tags$thead(
            tags$tr(
              tags$th(tr("rel_sessions.col_session", lang)),
              tags$th(tr("rel_sessions.col_scale_texts", lang)),
              tags$th(tr("rel_sessions.col_status", lang)),
              tags$th(tr("rel_sessions.col_my_progress", lang)),
              tags$th(tr("rel_sessions.col_reliability", lang)),
              tags$th(class = "text-end", tr("common.actions", lang))
            )
          ),
          tags$tbody(tr_list)
        )
      )
    }

    div(
      class = "cm-module-section",
      div(
        class = "d-flex flex-wrap justify-content-between align-items-start gap-3 mb-3",
        div(
          class = "cm-page-intro mb-0",
          h3(tr("rel_sessions.title", lang)),
          p(class = "mb-0", tr("rel_sessions.subtitle", lang))
        ),
        div(
          class = "d-flex gap-2",
          actionButton(
            ns("btn_open_create_modal"),
            tr("rel_sessions.btn_new_session", lang),
            icon = icon("plus"),
            class = "btn btn-primary"
          ),
          actionButton(
            ns("btn_refresh_sessions"),
            tr("rel_sessions.btn_refresh", lang),
            icon = icon("rotate"),
            class = "btn btn-outline-secondary"
          )
        )
      ),

      fluidRow(
        render_kpi_card_ui(tr("rel_sessions.kpi_total", lang), n_total, subtitle = tr("rel_sessions.kpi_total_sub", lang), bg_class = "bg-dark", width = 4),
        render_kpi_card_ui(tr("rel_sessions.kpi_evaluable", lang), n_eval, subtitle = tr("rel_sessions.kpi_evaluable_sub", lang), bg_class = "bg-success", width = 4),
        render_kpi_card_ui(tr("rel_sessions.kpi_my_done", lang), n_my_done, subtitle = tr("rel_sessions.kpi_my_done_sub", lang), bg_class = "bg-info", width = 4)
      ),

      div(
        class = "cm-surface",
        div(
          class = "d-flex flex-wrap justify-content-between align-items-end gap-3 mb-3",
          div(
            h4(class = "mb-1", tr("rel_sessions.overview_heading", lang)),
            p(class = "text-muted small mb-0", tr("rel_sessions.overview_hint", lang))
          ),
          div(
            class = "d-flex flex-wrap gap-2",
            div(
              style = "min-width: 220px;",
              selectInput(ns("filter_scale"), tr("rel_sessions.filter_scale_label", lang), choices = scale_filter_choices, selected = sel_scale)
            ),
            div(
              style = "min-width: 200px;",
              selectInput(ns("filter_status"), tr("rel_sessions.filter_status_label", lang), choices = status_filter_choices, selected = sel_status)
            )
          )
        ),
        rows_ui
      )
    )
  }

#' Build Blind-Coding Workspace UI for an Active Reliability Session
#' @keywords internal
rel_sessions_build_coding_ui <- function(lang, ctx) {
  ns               <- ctx$ns
  active_detail    <- ctx$active_detail
  current_item_idx <- ctx$current_item_idx

    det <- active_detail()
    if (is.null(det) || nrow(det$items) == 0L) {
      return(div(
        class = "cm-surface",
        p(class = "text-muted", tr("rel_sessions.err_not_found", lang)),
        actionButton(ns("btn_back_overview"), tr("rel_sessions.btn_back_overview", lang), class = "btn btn-outline-secondary")
      ))
    }

    sess <- det$session
    items <- det$items
    n_tot <- nrow(items)
    idx <- current_item_idx()
    if (is.null(idx) || is.na(idx) || idx < 1L || idx > n_tot) idx <- 1L
    item <- items[idx, , drop = FALSE]
    tid <- as.integer(item$text_id[1])

    rated_map <- setNames(as.integer(det$my_ratings$bewertung), as.character(det$my_ratings$text_id))
    n_done <- length(rated_map)
    existing_score <- if (as.character(tid) %in% names(rated_map)) as.integer(rated_map[[as.character(tid)]]) else 0L
    max_v <- max(1L, as.integer(sess$scale_max_value[1]))
    pct_done <- min(100L, as.integer(round(100 * n_done / n_tot)))

    # Compact numbered item-stepper strip
    stepper_btns <- lapply(seq_len(n_tot), function(k) {
      k_tid <- as.character(items$text_id[k])
      is_rated <- k_tid %in% names(rated_map)
      is_cur <- (k == idx)
      cls <- if (is_cur) {
        "btn btn-sm btn-primary font-monospace"
      } else if (is_rated) {
        "btn btn-sm btn-success font-monospace"
      } else {
        "btn btn-sm btn-outline-secondary font-monospace"
      }
      tags$button(
        type = "button",
        class = cls,
        style = "min-width: 34px;",
        onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("jump_item_idx"), k),
        as.character(k)
      )
    })

    div(
      class = "cm-module-section",
      div(
        class = "cm-session-banner",
        div(
          class = "d-flex flex-wrap justify-content-between align-items-start gap-3",
          div(
            div(
              class = "d-flex flex-wrap align-items-center gap-2 mb-1",
              h5(class = "mb-0", as.character(sess$title[1])),
              tags$span(class = "badge bg-primary", as.character(sess$scale_short_label[1])),
              tags$span(class = "badge bg-light text-dark border", icon("eye-slash", class = "me-1"), tr("rel_sessions.blind_badge", lang))
            ),
            div(
              class = "cm-session-meta",
              tags$span(tr("rel_sessions.coding_progress_label", lang, n_done, n_tot)),
              tags$span("\u00b7"),
              tags$span(tr("rel_sessions.item_position_label", lang, idx, n_tot))
            )
          ),
          div(
            class = "d-flex gap-2",
            actionButton(ns("btn_coding_view_detail"), tr("rel_sessions.btn_details", lang), icon = icon("chart-bar"), class = "btn btn-sm btn-outline-primary"),
            actionButton(ns("btn_back_overview"), tr("rel_sessions.btn_back_overview", lang), icon = icon("arrow-left"), class = "btn btn-sm btn-outline-secondary")
          )
        ),
        div(
          class = "progress mt-3",
          style = "height: 8px;",
          div(
            class = paste("progress-bar", if (n_done >= n_tot) "bg-success" else "bg-primary"),
            role = "progressbar",
            style = paste0("width: ", pct_done, "%;")
          )
        )
      ),

      if (n_done >= n_tot) {
        div(
          class = "alert alert-success d-flex flex-wrap justify-content-between align-items-center gap-2",
          div(
            icon("check-circle", class = "me-2"),
            tags$strong(tr("rel_sessions.completed_banner_title", lang)),
            " ",
            tr("rel_sessions.completed_banner_desc", lang)
          ),
          actionButton(ns("btn_coding_view_detail"), tr("rel_sessions.btn_goto_results", lang), icon = icon("chart-bar"), class = "btn btn-sm btn-success")
        )
      },

      div(
        class = "cm-surface py-2 px-3 mb-3",
        div(
          class = "d-flex flex-wrap align-items-center gap-1",
          tags$span(class = "small text-muted fw-semibold me-2", tr("rel_sessions.stepper_label", lang)),
          stepper_btns
        )
      ),

      fluidRow(
        column(
          width = 8,
          div(
            class = "cm-surface",
            div(
              class = "d-flex justify-content-between align-items-center mb-2",
              h5(class = "mb-0", paste0(tr("coding.text_content", lang), " (", idx, " / ", n_tot, ")")),
              tags$span(class = "text-muted small font-monospace", tr("common.case_number", lang, tid))
            ),
            hr(),
            div(
              class = "cm-case-text",
              tabindex = "-1",
              role = "region",
              `aria-label` = tr("coding.text_content", lang),
              as.character(item$text[1])
            ),
            hr(),
            div(
              class = "d-flex flex-wrap justify-content-between align-items-center text-muted small gap-2",
              div(
                class = "d-flex flex-wrap align-items-center gap-2",
                tags$span(paste0(
                  tr("coding.source_info", lang), " ",
                  if (is.na(item$source_short_ref[1]) || !nzchar(as.character(item$source_short_ref[1]))) tr("common.none", lang) else as.character(item$source_short_ref[1])
                )),
                if (!is.na(item$source_license[1]) && nzchar(trimws(as.character(item$source_license[1])))) {
                  tags$span(
                    class = "badge bg-light text-secondary border",
                    tr("admin.permissions.license_inline", lang, as.character(item$source_license[1]))
                  )
                }
              ),
              if (as.character(tid) %in% names(rated_map)) {
                tags$span(class = "badge bg-success-subtle text-success border border-success-subtle",
                          icon("check", class = "me-1"),
                          tr("rel_sessions.item_saved_badge", lang, existing_score))
              } else {
                tags$span(class = "badge bg-light text-muted border", tr("rel_sessions.item_open_badge", lang))
              }
            )
          )
        ),
        column(
          width = 4,
          div(
            class = "cm-surface",
            h5(class = "mb-2", tr("coding.ratings_header", lang)),
            hr(),
            sliderInput(
              ns("session_rating_slider"),
              label = tr("coding.slider_label", lang, as.character(sess$scale_short_label[1]), max_v),
              min = 0L,
              max = max_v,
              value = existing_score,
              step = 1L,
              width = "100%"
            ),
            p(class = "small text-muted mb-2", tr("a11y.kbd_coding_hint", lang, as.integer(max_v))),
            div(
              class = "cm-surface-subtle mt-2 mb-3",
              role = "status",
              `aria-live` = "polite",
              tags$div(class = "small fw-semibold text-muted mb-1", tr("examples.definition_label", lang)),
              p(class = "mb-0 fw-semibold", style = "font-size: 0.92rem;", textOutput(ns("coding_level_anchor_text")))
            ),
            div(
              class = "cm-surface-subtle",
              tags$div(class = "small fw-semibold text-muted mb-1", tr("examples.general_def", lang)),
              p(
                class = "mb-0 text-muted",
                style = "font-size: 0.88rem;",
                if (!is.na(sess$def_desc[1]) && nzchar(trimws(as.character(sess$def_desc[1])))) as.character(sess$def_desc[1]) else tr("common.no_description", lang)
              )
            )
          )
        )
      ),

      fluidRow(
        class = "mt-2",
        column(
          width = 3,
          actionButton(
            ns("btn_prev_item"),
            tr("rel_sessions.btn_prev", lang),
            icon = icon("arrow-left"),
            class = "btn btn-outline-secondary w-100",
            disabled = if (idx <= 1L) "disabled" else NULL
          )
        ),
        column(
          width = 5,
          actionButton(
            ns("btn_save_item_rating"),
            if (idx < n_tot) tr("rel_sessions.btn_save_next", lang) else tr("rel_sessions.btn_save_finish", lang),
            icon = icon("check"),
            class = "btn btn-primary w-100"
          )
        ),
        column(
          width = 4,
          actionButton(
            ns("btn_back_overview"),
            tr("rel_sessions.btn_back_overview", lang),
            class = "btn btn-outline-secondary w-100"
          )
        )
      )
    )
  }
