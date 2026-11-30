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
# DEVELOPMENT MODULE: DETAIL & METRICS VIEW (modul_reliability_sessions_detail.R)
# ==============================================================================

#' Render a Compact Reliability Summary Metric Tile
#' @keywords internal
#' @noRd
rel_sessions_metric_tile_ui <- function(label, value_txt, bg_class = "bg-light text-dark border") {
  div(
    class = paste("rounded p-2 text-center h-100", bg_class),
    div(class = "small text-muted", label),
    div(class = "fw-bold fs-5 font-monospace", as.character(value_txt))
  )
}

#' Build Detail, Reliability Metrics, Pairwise Comparison & Matrix UI
#' @keywords internal
rel_sessions_build_detail_ui <- function(lang, ctx) {
  ns            <- ctx$ns
  get_user_info <- ctx$get_user_info
  active_detail <- ctx$active_detail

    det <- active_detail()
    if (is.null(det)) {
      return(div(
        class = "cm-surface",
        p(class = "text-muted", tr("rel_sessions.err_not_found", lang)),
        actionButton(ns("btn_back_overview"), tr("rel_sessions.btn_back_overview", lang), class = "btn btn-outline-secondary")
      ))
    }

    u_info <- get_user_info()
    is_adm <- identical(u_info$permissions, "admin")
    sess <- det$session
    n_tot <- nrow(det$items)
    n_rat <- det$n_raters
    is_open <- identical(as.character(sess$status[1]), "open")
    m <- det$metrics
    pw <- det$pairwise
    existing_gold_ids <- if (!is.null(det$existing_gold_text_ids)) as.integer(det$existing_gold_text_ids) else integer(0)
    n_unanimous <- if (!is.null(det$n_unanimous_candidates)) as.integer(det$n_unanimous_candidates) else 0L

    # 1. Reliability Panel (strictly hidden if n_raters < 2)
    reliability_section <- if (n_rat < 2L || is.null(m)) {
      div(
        class = "cm-surface",
        h4(class = "mb-2", icon("chart-bar", class = "me-2 text-primary"), tr("rel_sessions.reliability_heading", lang)),
        div(
          class = "alert alert-info mb-0",
          icon("info-circle", class = "me-2"),
          tags$strong(tr("rel_sessions.need_two_title", lang)),
          tags$p(class = "mb-0 mt-1 small", tr("rel_sessions.need_two_desc", lang, n_rat))
        )
      )
    } else {
      metric_specs <- list(
        list(key = "agreement_pct",      label = tr("rel_sessions.m_agreement_pct", lang),      val = m$agreement_pct,      is_pct = TRUE),
        list(key = "fleiss_kappa",       label = tr("metrics.fleiss_kappa.label", lang),        val = m$fleiss_kappa,       is_pct = FALSE),
        list(key = "alpha_nominal",      label = tr("metrics.alpha_nominal.label", lang),       val = m$alpha_nominal,      is_pct = FALSE),
        list(key = "alpha_ordinal",      label = tr("metrics.alpha_ordinal.label", lang),       val = m$alpha_ordinal,      is_pct = FALSE),
        list(key = "gwet_ac1",           label = tr("metrics.gwet_ac1.label", lang),            val = m$gwet_ac1,           is_pct = FALSE),
        list(key = "gwet_ac2_quadratic", label = tr("metrics.gwet_ac2_quadratic.label", lang),  val = m$gwet_ac2_quadratic, is_pct = FALSE),
        list(key = "kendall_w",          label = tr("metrics.kendall_w.label", lang),           val = m$kendall_w,          is_pct = FALSE),
        list(key = "avg_iota2",          label = tr("metrics.avg_iota2.label", lang),           val = m$avg_iota2,          is_pct = FALSE),
        list(key = "iota_index",         label = tr("metrics.iota_index.label", lang),          val = m$iota_index,         is_pct = FALSE)
      )

      metric_rows <- lapply(metric_specs, function(sp) {
        bench <- if (isTRUE(sp$is_pct)) {
          list(label = "\u2014", css_class = "text-muted bg-light")
        } else {
          classify_reliability_magnitude(sp$val, lang = lang)
        }
        tags$tr(
          tags$td(class = "fw-semibold", sp$label),
          tags$td(class = "font-monospace fw-bold text-end", rel_sessions_fmt_metric_val(sp$val, is_pct = sp$is_pct)),
          tags$td(
            if (!isTRUE(sp$is_pct)) {
              tags$span(class = paste("badge border", bench$css_class), bench$label)
            } else {
              tags$span(class = "text-muted small", "\u2014")
            }
          )
        )
      })

      pw_ui <- if (!is.null(pw) && nrow(pw) > 0L) {
        pw_rows <- lapply(seq_len(nrow(pw)), function(k) {
          pr <- pw[k, , drop = FALSE]
          tags$tr(
            tags$td(class = "fw-semibold", paste0(as.character(pr$rater_1[1]), " vs. ", as.character(pr$rater_2[1]))),
            tags$td(class = "text-center font-monospace", as.integer(pr$n_common_items[1])),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$agreement_pct[1], is_pct = TRUE)),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$cohens_kappa[1])),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$kappa_linear[1])),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$kappa_squared[1])),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$alpha_ordinal[1])),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$gwet_ac2_quadratic[1])),
            tags$td(class = "text-end font-monospace", rel_sessions_fmt_metric_val(pr$avg_iota2[1]))
          )
        })

        div(
          class = "mt-4",
          h5(class = "mb-2", icon("people-arrows", class = "me-2 text-primary"), tr("rel_sessions.pairwise_heading", lang)),
          p(class = "text-muted small mb-2", tr("rel_sessions.pairwise_desc", lang)),
          div(
            class = "table-responsive",
            tags$table(
              class = "table table-sm table-hover align-middle bg-white mb-0",
              tags$thead(
                tags$tr(
                  tags$th(tr("rel_sessions.col_pair", lang)),
                  tags$th(class = "text-center", tr("rel_sessions.col_common_n", lang)),
                  tags$th(class = "text-end", "Agree %"),
                  tags$th(class = "text-end", "Cohen \u03ba"),
                  tags$th(class = "text-end", "\u03ba (lin)"),
                  tags$th(class = "text-end", "\u03ba (quad)"),
                  tags$th(class = "text-end", "\u03b1 (ord)"),
                  tags$th(class = "text-end", "Gwet AC2"),
                  tags$th(class = "text-end", "Iota2")
                )
              ),
              tags$tbody(pw_rows)
            )
          )
        )
      } else {
        NULL
      }

      div(
        class = "cm-surface",
        div(
          class = "d-flex flex-wrap justify-content-between align-items-start gap-2 mb-3",
          div(
            h4(class = "mb-1", icon("chart-bar", class = "me-2 text-primary"), tr("rel_sessions.reliability_heading", lang)),
            p(
              class = "text-muted small mb-0",
              tr("rel_sessions.calc_basis", lang, as.integer(m$n_raters), as.integer(m$n_complete_raters), as.integer(m$n_common_items), substr(as.character(m$calculated_at), 1, 16))
            )
          ),
          if (isTRUE(det$can_view_individual_ratings)) {
            downloadButton(
              ns("download_session_metrics_csv"),
              tr("rel_sessions.btn_export_metrics_csv", lang),
              class = "btn btn-sm btn-outline-primary"
            )
          }
        ),
        div(
          class = "row g-2 mb-3",
          div(class = "col-6 col-md", rel_sessions_metric_tile_ui(tr("rel_sessions.m_agreement_pct", lang), rel_sessions_fmt_metric_val(m$agreement_pct, is_pct = TRUE), bg_class = "bg-light text-dark border")),
          div(class = "col-6 col-md", rel_sessions_metric_tile_ui("Krippendorff \u03b1 (ord)", rel_sessions_fmt_metric_val(m$alpha_ordinal), bg_class = paste("border", classify_reliability_magnitude(m$alpha_ordinal, lang)$css_class))),
          div(class = "col-6 col-md", rel_sessions_metric_tile_ui("Fleiss \u03ba", rel_sessions_fmt_metric_val(m$fleiss_kappa), bg_class = paste("border", classify_reliability_magnitude(m$fleiss_kappa, lang)$css_class))),
          div(class = "col-6 col-md", rel_sessions_metric_tile_ui("Gwet AC2", rel_sessions_fmt_metric_val(m$gwet_ac2_quadratic), bg_class = paste("border", classify_reliability_magnitude(m$gwet_ac2_quadratic, lang)$css_class))),
          div(class = "col-6 col-md", rel_sessions_metric_tile_ui("Iota2 (\u00d8)", rel_sessions_fmt_metric_val(m$avg_iota2), bg_class = paste("border", classify_reliability_magnitude(m$avg_iota2, lang)$css_class)))
        ),
        div(
          class = "table-responsive",
          tags$table(
            class = "table table-sm table-hover align-middle bg-white mb-0",
            tags$thead(
              tags$tr(
                tags$th(tr("rel_sessions.col_metric", lang)),
                tags$th(class = "text-end", tr("rel_sessions.col_value", lang)),
                tags$th(tr("rel_sessions.col_interpretation", lang))
              )
            ),
            tags$tbody(metric_rows)
          )
        ),
        pw_ui
      )
    }

    # 2. Participating Coders Progress Table (scores never exposed here)
    raters_ui <- if (nrow(det$raters_progress) == 0L) {
      p(class = "text-muted small mb-0", tr("rel_sessions.no_raters_yet", lang))
    } else {
      r_rows <- lapply(seq_len(nrow(det$raters_progress)), function(k) {
        rp <- det$raters_progress[k, , drop = FALSE]
        nr <- as.integer(rp$n_rated[1])
        pct_r <- if (n_tot > 0L) min(100L, as.integer(round(100 * nr / n_tot))) else 0L
        tags$tr(
          tags$td(class = "fw-semibold", as.character(rp$username[1])),
          tags$td(class = "font-monospace", paste0(nr, " / ", n_tot)),
          tags$td(
            style = "min-width: 140px;",
            div(
              class = "progress",
              style = "height: 8px;",
              div(class = paste("progress-bar", if (nr >= n_tot) "bg-success" else "bg-primary"), style = paste0("width: ", pct_r, "%;"))
            )
          ),
          tags$td(
            if (nr >= n_tot) {
              tags$span(class = "badge bg-success", tr("rel_sessions.rater_done", lang))
            } else {
              tags$span(class = "badge bg-warning text-dark", tr("rel_sessions.rater_in_progress", lang))
            }
          ),
          tags$td(class = "font-monospace small text-muted", substr(as.character(rp$last_rated_at[1]), 1, 16))
        )
      })
      div(
        class = "table-responsive",
        tags$table(
          class = "table table-sm align-middle bg-white mb-0",
          tags$thead(
            tags$tr(
              tags$th(tr("admin.col_coder", lang)),
              tags$th(tr("rel_sessions.col_rated_count", lang)),
              tags$th(tr("rel_sessions.col_progress_bar", lang)),
              tags$th(tr("rel_sessions.col_status", lang)),
              tags$th(tr("rel_sessions.col_last_activity", lang))
            )
          ),
          tags$tbody(r_rows)
        )
      )
    }

    # 3. Blind-Coding-Guarded Individual Item Matrix & CSV Export
    matrix_section <- if (!isTRUE(det$can_view_individual_ratings)) {
      div(
        class = "cm-surface",
        h4(class = "mb-2", icon("table", class = "me-2 text-primary"), tr("rel_sessions.matrix_heading", lang)),
        div(
          class = "alert alert-warning mb-0",
          icon("eye-slash", class = "me-2"),
          tags$strong(tr("rel_sessions.blind_locked_title", lang)),
          tags$p(class = "mb-0 mt-1 small", tr("rel_sessions.blind_locked_desc", lang))
        )
      )
    } else {
      wdf <- det$rating_matrix_wide
      meta_cols <- c("item_order", "text_id", "source_id", "source_ref", "source_license", "text")
      rater_cols <- setdiff(colnames(wdf), meta_cols)

      m_rows <- lapply(seq_len(nrow(wdf)), function(k) {
        rw <- wdf[k, , drop = FALSE]
        txt_raw <- as.character(rw$text[1])
        txt_prev <- if (nchar(txt_raw) > 95L) paste0(substr(txt_raw, 1, 95L), "...") else txt_raw
        vals_k <- if (length(rater_cols) > 0L) as.numeric(unlist(rw[, rater_cols, drop = TRUE])) else numeric(0)
        vals_non_na <- vals_k[!is.na(vals_k)]

        agree_badge <- if (length(vals_non_na) < 2L) {
          tags$span(class = "badge bg-light text-muted border", "\u2014")
        } else if (length(unique(vals_non_na)) == 1L) {
          tags$span(class = "badge bg-success-subtle text-success border border-success-subtle", tr("rel_sessions.agree_full", lang))
        } else {
          tags$span(class = "badge bg-warning-subtle text-warning border border-warning-subtle", tr("rel_sessions.agree_diff", lang))
        }

        is_already_gold <- as.integer(rw$text_id[1]) %in% existing_gold_ids
        status_cell <- if (is_already_gold) {
          tagList(
            agree_badge,
            tags$span(
              class = "badge bg-warning text-dark ms-1",
              icon("award", class = "me-1"),
              tr("rel_sessions.gold_badge_short", lang)
            )
          )
        } else {
          agree_badge
        }

        rater_tds <- lapply(rater_cols, function(rc) {
          v <- rw[[rc]][1]
          tags$td(
            class = "text-center font-monospace",
            if (is.na(v)) tags$span(class = "text-muted", "\u2014") else tags$span(class = "badge bg-dark", as.character(v))
          )
        })

        do.call(
          tags$tr,
          c(
            list(
              tags$td(class = "font-monospace text-muted small", as.integer(rw$item_order[1])),
              tags$td(class = "font-monospace small fw-semibold", paste0("#", as.integer(rw$text_id[1]))),
              tags$td(
                tags$div(class = "small text-dark", txt_prev),
                tags$div(class = "small text-muted", paste0(rw$source_ref[1], if (nzchar(rw$source_license[1])) paste0(" \u00b7 ", rw$source_license[1]) else ""))
              )
            ),
            rater_tds,
            list(tags$td(class = "text-center", status_cell))
          )
        )
      })

      header_ths <- c(
        list(
          tags$th("#"),
          tags$th("Text-ID"),
          tags$th(tr("admin.col_case_text", lang))
        ),
        lapply(rater_cols, function(rc) tags$th(class = "text-center", rc)),
        list(tags$th(class = "text-center", tr("rel_sessions.col_agreement", lang)))
      )

      div(
        class = "cm-surface",
        div(
          class = "d-flex flex-wrap justify-content-between align-items-center gap-2 mb-3",
          div(
            h4(class = "mb-0", icon("table", class = "me-2 text-primary"), tr("rel_sessions.matrix_heading", lang)),
            p(class = "text-muted small mb-0", tr("rel_sessions.matrix_desc", lang))
          ),
          div(
            class = "d-flex flex-wrap gap-2",
            if (is_adm && n_rat >= 2L) {
              actionButton(
                ns("btn_matrix_promote_gold"),
                tr("rel_sessions.btn_promote_gold", lang, n_unanimous),
                icon = icon("award"),
                class = "btn btn-sm btn-warning text-dark fw-semibold"
              )
            },
            downloadButton(
              ns("download_session_matrix_csv"),
              tr("rel_sessions.btn_export_matrix_csv", lang),
              class = "btn btn-sm btn-outline-primary"
            )
          )
        ),
        div(
          class = "table-responsive",
          tags$table(
            class = "table table-sm table-hover align-middle bg-white mb-0",
            tags$thead(do.call(tags$tr, header_ths)),
            tags$tbody(m_rows)
          )
        )
      )
    }

    div(
      class = "cm-module-section",
      div(
        class = "cm-session-banner",
        div(
          class = "d-flex flex-wrap justify-content-between align-items-start gap-3",
          div(
            div(
              class = "d-flex flex-wrap align-items-center gap-2 mb-1",
              h4(class = "mb-0", paste0("#", as.integer(sess$session_id[1]), " \u2013 ", as.character(sess$title[1]))),
              tags$span(class = "badge bg-primary", as.character(sess$scale_short_label[1])),
              if (is_open) {
                tags$span(class = "badge bg-success", tr("rel_sessions.status_open", lang))
              } else {
                tags$span(class = "badge bg-secondary", tr("rel_sessions.status_closed", lang))
              }
            ),
            div(
              class = "cm-session-meta",
              tags$span(paste0(n_tot, " ", tr("rel_sessions.texts_unit", lang))),
              tags$span("\u00b7"),
              tags$span(tr("rel_sessions.created_meta", lang,
                           if (is.na(sess$creator_name[1])) "\u2014" else as.character(sess$creator_name[1]),
                           substr(as.character(sess$created_at[1]), 1, 10)))
            )
          ),
          div(
            class = "d-flex flex-wrap gap-2",
            if (is_open) {
              actionButton(ns("btn_detail_start_coding"), tr("rel_sessions.btn_start_coding", lang), icon = icon("pen-to-square"), class = "btn btn-sm btn-primary")
            },
            if (is_adm && n_rat >= 2L) {
              actionButton(
                ns("btn_detail_promote_gold"),
                tr("rel_sessions.btn_promote_gold", lang, n_unanimous),
                icon = icon("award"),
                class = "btn btn-sm btn-warning text-dark fw-semibold"
              )
            },
            if (isTRUE(det$can_manage)) {
              tagList(
                actionButton(
                  ns("btn_detail_toggle_status"),
                  if (is_open) tr("rel_sessions.btn_close", lang) else tr("rel_sessions.btn_reopen", lang),
                  icon = icon(if (is_open) "lock" else "lock-open"),
                  class = "btn btn-sm btn-outline-secondary"
                ),
                actionButton(
                  ns("btn_detail_delete"),
                  tr("common.delete", lang),
                  icon = icon("trash"),
                  class = "btn btn-sm btn-outline-danger"
                )
              )
            },
            actionButton(ns("btn_back_overview"), tr("rel_sessions.btn_back_overview", lang), icon = icon("arrow-left"), class = "btn btn-sm btn-outline-secondary")
          )
        )
      ),

      reliability_section,

      div(
        class = "cm-surface",
        h4(class = "mb-2", icon("users", class = "me-2 text-primary"), tr("rel_sessions.raters_heading", lang)),
        raters_ui
      ),

      matrix_section
    )
  }
