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
# ADMIN TAB 5: TEAM RELIABILITY & PROGRESS (modul_admin_reliability.R)
# ==============================================================================

#' Register Admin Tab 5 Team Reliability & Coding Progress Server Logic
#'
#' Registers reactive aggregations, KPI cards, comparison chart rendering,
#' reliability table output, and per-coder drilldown modal inside the admin
#' module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_reliability_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  scales_trigger <- ctx$scales_trigger
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  user_table_trigger <- ctx$user_table_trigger
  scales_table_trigger <- ctx$scales_table_trigger
  ratings_edit_trigger <- ctx$ratings_edit_trigger

  rel_refresh_trigger <- reactiveVal(0)

  observeEvent(input$btn_refresh_reliability, {
    lang <- get_lang()
    rel_refresh_trigger(rel_refresh_trigger() + 1)
    showNotification(tr("admin.reliability.notif_refreshed", lang), type = "message", duration = 3)
  })

  # Dynamically update scale and metric choices for the reliability filter
  observe({
    lang <- get_lang()
    scales_table_trigger()
    if (is.function(scales_trigger)) scales_trigger()

    kat_choices <- setNames("all", tr("admin.reliability.all_dimensions", lang))
    df_scales <- tryCatch({
      dbGetQuery(db_con, "SELECT scale_id, name, short_label FROM scale_definitions ORDER BY scale_id ASC")
    }, error = function(e) data.frame())

    if (nrow(df_scales) > 0) {
      spec_choices <- setNames(
        as.character(df_scales$scale_id),
        paste0(df_scales$name, " (", df_scales$short_label, " #", df_scales$scale_id, ")")
      )
      kat_choices <- c(kat_choices, spec_choices)
    }

    cur_sel <- isolate(input$rel_scale_select)
    new_sel <- if (!is.null(cur_sel) && cur_sel %in% kat_choices) cur_sel else "all"
    updateSelectInput(session, "rel_scale_select", choices = kat_choices, selected = new_sel)

    metric_choices <- get_reliability_metric_choices(lang, include_all_core = FALSE)
    cur_metric <- isolate(input$rel_metric_select)
    sel_metric <- if (!is.null(cur_metric) && nzchar(cur_metric)) cur_metric else "cohens_kappa"
    updateSelectInput(session, "rel_metric_select", choices = metric_choices, selected = sel_metric)
  })

  # Reactive dataset: users + production codings + reliability metrics
  user_reliability_data <- reactive({
    rel_refresh_trigger()
    ratings_edit_trigger()
    user_table_trigger()
    if (is.function(scales_trigger)) scales_trigger()

    users_df <- tryCatch({
      dbGetQuery(db_con, "SELECT user_id, username, permissions, is_active FROM user_tokens ORDER BY username ASC")
    }, error = function(e) data.frame())

    if (nrow(users_df) == 0) return(data.frame())

    # 1. Production codings per user (typ = 'kodierung')
    real_codings_all <- tryCatch({
      dbGetQuery(db_con, "
        SELECT user_id,
               COUNT(*) AS n_echte_kodierungen,
               COUNT(DISTINCT text_id) AS n_kodierte_texte
        FROM user_ratings
        WHERE typ = 'kodierung'
        GROUP BY user_id
      ")
    }, error = function(e) data.frame())

    # 2. Total training sessions per user
    training_all <- tryCatch({
      dbGetQuery(db_con, "
        SELECT user_id,
               COUNT(*) AS n_sessions,
               AVG(cohens_kappa) AS avg_kappa_all,
               AVG(alpha_nominal) AS avg_alpha_all,
               AVG(alpha_ordinal) AS avg_alpha_ord_all,
               AVG(fleiss_kappa) AS avg_fleiss_all,
               AVG(kappa_linear) AS avg_kappa_lin_all,
               AVG(kappa_squared) AS avg_kappa_sq_all,
               AVG(gwet_ac1) AS avg_gwet_all,
               AVG(gwet_ac2_quadratic) AS avg_gwet2_all,
               AVG(kendall_w) AS avg_kendall_all,
               AVG(avg_iota2) AS avg_iota_all,
               AVG(iota_index) AS avg_iota_idx_all,
               AVG(accuracy) AS avg_accuracy_all,
               AVG(balanced_accuracy) AS avg_bal_acc_all,
               AVG(macro_f1) AS avg_f1_all,
               AVG(macro_precision) AS avg_prec_all,
               AVG(macro_recall) AS avg_rec_all,
               MAX(datum) AS letztes_training
        FROM coding_training
        GROUP BY user_id
      ")
    }, error = function(e) data.frame())

    kat_sel <- input$rel_scale_select
    if (is.null(kat_sel)) kat_sel <- "all"

    if (kat_sel != "all") {
      # Scale-specific aggregation from coding_training
      training_scale <- tryCatch({
        dbGetQuery(db_con, "
          SELECT user_id,
                 COUNT(*) AS n_scale_sessions,
                 AVG(cohens_kappa) AS avg_kappa,
                 AVG(alpha_nominal) AS avg_alpha,
                 AVG(alpha_ordinal) AS avg_alpha_ord,
                 AVG(fleiss_kappa) AS avg_fleiss,
                 AVG(kappa_linear) AS avg_kappa_lin,
                 AVG(kappa_squared) AS avg_kappa_sq,
                 AVG(gwet_ac1) AS avg_gwet,
                 AVG(gwet_ac2_quadratic) AS avg_gwet2,
                 AVG(kendall_w) AS avg_kendall,
                 AVG(avg_iota2) AS avg_iota,
                 AVG(iota_index) AS avg_iota_idx,
                 AVG(accuracy) AS avg_accuracy,
                 AVG(balanced_accuracy) AS avg_bal_acc,
                 AVG(macro_f1) AS avg_f1,
                 AVG(macro_precision) AS avg_prec,
                 AVG(macro_recall) AS avg_rec,
                 MAX(datum) AS letztes_training_scale
          FROM coding_training
          WHERE kategorie = ?
          GROUP BY user_id
        ", params = list(kat_sel))
      }, error = function(e) data.frame())

      # Scale-specific production codings
      real_codings_scale <- tryCatch({
        dbGetQuery(db_con, "
          SELECT user_id,
                 COUNT(*) AS n_echte_scale,
                 COUNT(DISTINCT text_id) AS n_texte_scale
          FROM user_ratings
          WHERE typ = 'kodierung' AND kategorie = ?
          GROUP BY user_id
        ", params = list(kat_sel))
      }, error = function(e) data.frame())
    } else {
      training_scale <- data.frame()
      real_codings_scale <- data.frame()
    }

    # Consolidate data
    res <- users_df

    if (nrow(real_codings_all) > 0) {
      res <- merge(res, real_codings_all, by = "user_id", all.x = TRUE)
    } else {
      res$n_echte_kodierungen <- 0
      res$n_kodierte_texte <- 0
    }
    res$n_echte_kodierungen[is.na(res$n_echte_kodierungen)] <- 0
    res$n_kodierte_texte[is.na(res$n_kodierte_texte)] <- 0

    if (nrow(training_all) > 0) {
      res <- merge(res, training_all, by = "user_id", all.x = TRUE)
    } else {
      res$n_sessions <- 0
      res$avg_kappa_all <- NA_real_
      res$avg_alpha_all <- NA_real_
      res$avg_alpha_ord_all <- NA_real_
      res$avg_fleiss_all <- NA_real_
      res$avg_kappa_lin_all <- NA_real_
      res$avg_kappa_sq_all <- NA_real_
      res$avg_gwet_all <- NA_real_
      res$avg_gwet2_all <- NA_real_
      res$avg_kendall_all <- NA_real_
      res$avg_iota_all <- NA_real_
      res$avg_iota_idx_all <- NA_real_
      res$avg_accuracy_all <- NA_real_
      res$avg_bal_acc_all <- NA_real_
      res$avg_f1_all <- NA_real_
      res$avg_prec_all <- NA_real_
      res$avg_rec_all <- NA_real_
      res$letztes_training <- NA_character_
    }
    res$n_sessions[is.na(res$n_sessions)] <- 0

    if (kat_sel != "all" && nrow(training_scale) > 0) {
      res <- merge(res, training_scale, by = "user_id", all.x = TRUE)
    } else if (kat_sel != "all") {
      res$n_scale_sessions <- 0
      res$avg_kappa <- NA_real_
      res$avg_alpha <- NA_real_
      res$avg_alpha_ord <- NA_real_
      res$avg_fleiss <- NA_real_
      res$avg_kappa_lin <- NA_real_
      res$avg_kappa_sq <- NA_real_
      res$avg_gwet <- NA_real_
      res$avg_gwet2 <- NA_real_
      res$avg_kendall <- NA_real_
      res$avg_iota <- NA_real_
      res$avg_iota_idx <- NA_real_
      res$avg_accuracy <- NA_real_
      res$avg_bal_acc <- NA_real_
      res$avg_f1 <- NA_real_
      res$avg_prec <- NA_real_
      res$avg_rec <- NA_real_
      res$letztes_training_scale <- NA_character_
    } else {
      res$n_scale_sessions <- res$n_sessions
      res$avg_kappa <- res$avg_kappa_all
      res$avg_alpha <- res$avg_alpha_all
      res$avg_alpha_ord <- res$avg_alpha_ord_all
      res$avg_fleiss <- res$avg_fleiss_all
      res$avg_kappa_lin <- res$avg_kappa_lin_all
      res$avg_kappa_sq <- res$avg_kappa_sq_all
      res$avg_gwet <- res$avg_gwet_all
      res$avg_gwet2 <- res$avg_gwet2_all
      res$avg_kendall <- res$avg_kendall_all
      res$avg_iota <- res$avg_iota_all
      res$avg_iota_idx <- res$avg_iota_idx_all
      res$avg_accuracy <- res$avg_accuracy_all
      res$avg_bal_acc <- res$avg_bal_acc_all
      res$avg_f1 <- res$avg_f1_all
      res$avg_prec <- res$avg_prec_all
      res$avg_rec <- res$avg_rec_all
      res$letztes_training_scale <- res$letztes_training
    }
    res$n_scale_sessions[is.na(res$n_scale_sessions)] <- 0

    if (kat_sel != "all" && nrow(real_codings_scale) > 0) {
      res <- merge(res, real_codings_scale, by = "user_id", all.x = TRUE)
    } else if (kat_sel != "all") {
      res$n_echte_scale <- 0
      res$n_texte_scale <- 0
    } else {
      res$n_echte_scale <- res$n_echte_kodierungen
      res$n_texte_scale <- res$n_kodierte_texte
    }
    res$n_echte_scale[is.na(res$n_echte_scale)] <- 0
    res$n_texte_scale[is.na(res$n_texte_scale)] <- 0

    # Apply search filter
    q <- trimws(tolower(if (is.null(input$rel_search_query)) "" else input$rel_search_query))
    if (nzchar(q)) {
      res <- res[
        grepl(q, tolower(res$username)) |
        grepl(q, tolower(res$permissions)),
      ]
    }

    res
  })

  # KPI cards for the reliability tab
  output$admin_reliability_kpis <- renderUI({
    lang <- get_lang()
    df <- user_reliability_data()
    if (nrow(df) == 0) return(NULL)

    n_total_users <- nrow(df)
    n_active_users <- sum(df$is_active == 1, na.rm = TRUE)
    sum_echte <- sum(df$n_echte_scale, na.rm = TRUE)
    sum_sessions <- sum(df$n_scale_sessions, na.rm = TRUE)

    metric_col <- if (is.null(input$rel_metric_select)) "cohens_kappa" else input$rel_metric_select
    meta <- get_reliability_metric_meta(metric_col, lang)
    is_pct <- isTRUE(meta$is_pct)

    metric_vals <- switch(
      metric_col,
      "cohens_kappa"       = df$avg_kappa,
      "alpha_nominal"      = df$avg_alpha,
      "alpha_ordinal"      = df$avg_alpha_ord,
      "fleiss_kappa"       = df$avg_fleiss,
      "kappa_linear"       = df$avg_kappa_lin,
      "kappa_squared"      = df$avg_kappa_sq,
      "gwet_ac1"           = df$avg_gwet,
      "gwet_ac2_quadratic" = df$avg_gwet2,
      "kendall_w"          = df$avg_kendall,
      "avg_iota2"          = df$avg_iota,
      "iota_index"         = df$avg_iota_idx,
      "accuracy"           = df$avg_accuracy,
      "balanced_accuracy"  = df$avg_bal_acc,
      "macro_f1"           = df$avg_f1,
      "macro_precision"    = df$avg_prec,
      "macro_recall"       = df$avg_rec,
      df$avg_kappa
    )

    valid_vals <- metric_vals[!is.na(metric_vals)]
    mean_val <- if (length(valid_vals) > 0) mean(valid_vals) else NA

    val_display <- if (is.na(mean_val)) tr("common.not_available", lang) else if (is_pct) paste0(sprintf("%.1f", mean_val), " %") else sprintf("%.3f", mean_val)
    threshold_gut <- if (is_pct) 80 else 0.80
    threshold_mod <- if (is_pct) 60 else 0.60
    val_color <- if (is.na(mean_val)) "text-muted" else if (mean_val >= threshold_gut) "text-success" else if (mean_val >= threshold_mod) "text-warning" else "text-danger"

    fluidRow(
      column(
        width = 3,
        div(
          class = "card cm-kpi-card bg-primary mb-3",
          div(
            class = "card-body p-3",
            h3(class = "cm-kpi-value", n_total_users),
            p(class = "cm-kpi-title", tr("admin.reliability.kpi_coders_total", lang, n_active_users))
          )
        )
      ),
      column(
        width = 3,
        div(
          class = "card cm-kpi-card bg-success mb-3",
          div(
            class = "card-body p-3",
            h3(class = "cm-kpi-value", sum_echte),
            p(class = "cm-kpi-title", tr("admin.reliability.kpi_real_codings", lang))
          )
        )
      ),
      column(
        width = 3,
        div(
          class = "card cm-kpi-card bg-info mb-3",
          div(
            class = "card-body p-3",
            h3(class = "cm-kpi-value", sum_sessions),
            p(class = "cm-kpi-title", tr("admin.reliability.kpi_sessions_total", lang))
          )
        )
      ),
      column(
        width = 3,
        div(
          class = "card cm-kpi-card mb-3",
          div(
            class = "card-body p-3",
            h3(class = paste0("cm-kpi-value ", val_color), val_display),
            p(class = "cm-kpi-title", tr("admin.reliability.kpi_mean_active", lang, meta$short_label))
          )
        )
      )
    )
  })

  # ggplot2 comparison chart
  output$admin_reliability_comparison_plot <- renderPlot({
    lang <- get_lang()
    plot_font <- coding_manager_font_stacks()$plot_family
    df <- user_reliability_data()
    if (nrow(df) == 0) {
      p <- ggplot() +
        annotate("text", x = 1, y = 0.5, label = tr("admin.reliability.chart_no_users", lang), size = 5, color = "gray50", family = plot_font) +
        theme_void(base_family = plot_font)
      return(p)
    }

    metric_col <- if (is.null(input$rel_metric_select)) "cohens_kappa" else input$rel_metric_select
    meta <- get_reliability_metric_meta(metric_col, lang)
    is_pct <- isTRUE(meta$is_pct)
    metric_label <- meta$label

    metric_vals <- switch(
      metric_col,
      "cohens_kappa"       = df$avg_kappa,
      "alpha_nominal"      = df$avg_alpha,
      "alpha_ordinal"      = df$avg_alpha_ord,
      "fleiss_kappa"       = df$avg_fleiss,
      "kappa_linear"       = df$avg_kappa_lin,
      "kappa_squared"      = df$avg_kappa_sq,
      "gwet_ac1"           = df$avg_gwet,
      "gwet_ac2_quadratic" = df$avg_gwet2,
      "kendall_w"          = df$avg_kendall,
      "avg_iota2"          = df$avg_iota,
      "iota_index"         = df$avg_iota_idx,
      "accuracy"           = df$avg_accuracy,
      "balanced_accuracy"  = df$avg_bal_acc,
      "macro_f1"           = df$avg_f1,
      "macro_precision"    = df$avg_prec,
      "macro_recall"       = df$avg_rec,
      df$avg_kappa
    )

    plot_data <- data.frame(
      username = df$username,
      val = metric_vals,
      echte = df$n_echte_scale,
      stringsAsFactors = FALSE
    )

    bench_moderat <- if (is_pct) 60 else 0.60
    bench_gut     <- if (is_pct) 80 else 0.80

    tier_none <- tr("admin.reliability.tier_no_trainings", lang)
    tier_good <- if (is_pct) tr("admin.reliability.tier_good_pct", lang) else tr("admin.reliability.tier_good_dec", lang)
    tier_mod  <- if (is_pct) tr("admin.reliability.tier_mod_pct", lang) else tr("admin.reliability.tier_mod_dec", lang)
    tier_low  <- if (is_pct) tr("admin.reliability.tier_low_pct", lang) else tr("admin.reliability.tier_low_dec", lang)

    plot_data$tier <- ifelse(is.na(plot_data$val), tier_none,
                      ifelse(plot_data$val >= bench_gut, tier_good,
                      ifelse(plot_data$val >= bench_moderat, tier_mod, tier_low)))

    plot_data$plot_val <- ifelse(is.na(plot_data$val), 0, plot_data$val)
    plot_data$username <- factor(plot_data$username, levels = plot_data$username[order(plot_data$plot_val, decreasing = FALSE)])

    oi <- cm_okabe_ito_palette()
    color_map <- setNames(
      c(oi[["blue"]], oi[["orange"]], oi[["vermilion"]], oi[["neutral"]]),
      c(tier_good, tier_mod, tier_low, tier_none)
    )

    p <- ggplot(plot_data, aes(x = username, y = plot_val, fill = tier)) +
      geom_col(width = 0.55, alpha = 0.94) +
      geom_hline(yintercept = bench_moderat, linetype = "dotdash", color = "#92400E", linewidth = 0.65) +
      geom_hline(yintercept = bench_gut, linetype = "dashed", color = "#005A8D", linewidth = 0.65) +
      annotate("text", x = 0.7, y = bench_moderat,
               label = paste0(tr("metrics.bench_mod_short", lang), " (", bench_moderat, if (is_pct) "%" else "", ")"),
               color = "#92400E", size = 3.2, hjust = 1.05, family = plot_font) +
      annotate("text", x = 0.7, y = bench_gut,
               label = paste0(tr("metrics.bench_good_short", lang), " (", bench_gut, if (is_pct) "%" else "", ")"),
               color = "#005A8D", size = 3.2, hjust = 1.05, family = plot_font) +
      geom_text(aes(label = ifelse(is.na(val), tr("common.no_data", lang),
                                   if (is_pct) paste0(sprintf("%.1f", val), " %") else sprintf("%.3f", val))),
                hjust = -0.15, size = 3.3, fontface = "bold", color = "#1C234A", family = plot_font) +
      scale_fill_manual(values = color_map, name = tr("admin.reliability.legend_classification", lang)) +
      coord_flip(ylim = c(0, if (is_pct) 115 else 1.18)) +
      labs(
        x = NULL,
        y = tr("admin.reliability.yaxis_aggregated", lang, metric_label),
        title = NULL
      ) +
      coding_manager_plot_theme(base_size = 12) +
      theme(
        panel.grid.minor = element_blank(),
        panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(color = "#E2E5F0"),
        axis.text.y = element_text(face = "bold", color = "#1C234A"),
        axis.text.x = element_text(color = "#475066"),
        legend.position = "bottom",
        legend.title = element_text(size = 9, face = "bold", color = "#1C234A"),
        legend.text = element_text(size = 9, color = "#475066")
      )

    p
  }, alt = reactive({
    lang <- get_lang()
    df <- user_reliability_data()
    metric_col <- if (is.null(input$rel_metric_select)) "cohens_kappa" else input$rel_metric_select
    meta <- get_reliability_metric_meta(metric_col, lang)
    vals <- if (nrow(df) > 0L) switch(
      metric_col,
      "cohens_kappa" = df$avg_kappa, "alpha_nominal" = df$avg_alpha, "alpha_ordinal" = df$avg_alpha_ord,
      "fleiss_kappa" = df$avg_fleiss, "kappa_linear" = df$avg_kappa_lin, "kappa_squared" = df$avg_kappa_sq,
      "gwet_ac1" = df$avg_gwet, "gwet_ac2_quadratic" = df$avg_gwet2, "kendall_w" = df$avg_kendall,
      "avg_iota2" = df$avg_iota, "iota_index" = df$avg_iota_idx, "accuracy" = df$avg_accuracy,
      "balanced_accuracy" = df$avg_bal_acc, "macro_f1" = df$avg_f1, "macro_precision" = df$avg_prec,
      "macro_recall" = df$avg_rec, df$avg_kappa
    ) else numeric(0)
    build_plot_alt_text(
      title = meta$label,
      values = vals,
      n_items = nrow(df),
      is_pct = isTRUE(meta$is_pct),
      lang = lang,
      empty_msg = tr("admin.reliability.chart_no_users", lang)
    )
  }))

  # Main overview table of all users
  output$admin_reliability_table_container <- renderUI({
    lang <- get_lang()
    df <- user_reliability_data()
    if (nrow(df) == 0) {
      return(div(class = "alert alert-warning text-center", tr("admin.reliability.no_users_found", lang)))
    }

    ns <- session$ns

    rows <- lapply(seq_len(nrow(df)), function(i) {
      row <- df[i, ]
      u_id <- row$user_id

      role_badge <- if (row$permissions == "admin") {
        tags$span(class = "badge bg-dark me-1", tr("common.role_admin", lang))
      } else {
        tags$span(class = "badge bg-secondary me-1", tr("common.role_coder_short", lang))
      }

      status_badge <- if (row$is_active == 1) {
        tags$span(class = "badge bg-success", tr("common.status_active", lang))
      } else {
        tags$span(class = "badge bg-danger", tr("common.status_inactive", lang))
      }

      fmt_metric <- function(val, is_pct = FALSE) {
        render_metric_badge_ui(val, is_percentage = is_pct)
      }

      tags$tr(
        tags$td(class = "text-start",
          tags$strong(row$username),
          tags$div(class = "small text-muted", tr("common.user_number", lang, u_id))
        ),
        tags$td(class = "text-center",
          role_badge,
          status_badge
        ),
        tags$td(class = "text-center",
          tags$span(class = "badge bg-primary", style = "font-size: 0.85rem;",
                    tr("admin.reliability.codings_badge", lang, as.integer(row$n_echte_scale))),
          tags$div(class = "small text-muted mt-1",
                   tr("admin.reliability.codings_texts", lang, as.integer(row$n_texte_scale)))
        ),
        tags$td(class = "text-center",
          tags$span(class = "badge bg-info text-dark",
                    tr("admin.reliability.sessions_badge", lang, as.integer(row$n_scale_sessions))),
          if (!is.na(row$letztes_training_scale)) {
            tags$div(class = "small text-muted mt-1", tr("admin.reliability.last_training", lang, as.character(row$letztes_training_scale)))
          } else {
            tags$div(class = "small text-muted mt-1", tr("admin.reliability.no_training", lang))
          }
        ),
        tags$td(class = "text-center", fmt_metric(row$avg_accuracy, is_pct = TRUE)),
        tags$td(class = "text-center", fmt_metric(row$avg_bal_acc, is_pct = TRUE)),
        tags$td(class = "text-center", fmt_metric(row$avg_iota)),
        tags$td(class = "text-center", fmt_metric(row$avg_iota_idx)),
        tags$td(class = "text-center", fmt_metric(row$avg_kappa)),
        tags$td(class = "text-center", fmt_metric(row$avg_alpha)),
        tags$td(class = "text-center", fmt_metric(row$avg_gwet)),
        tags$td(class = "text-end",
          tags$button(
            type = "button",
            class = "btn btn-outline-primary btn-sm",
            onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_rel_user_detail"), u_id),
            tags$i(class = "fa fa-eye me-1"), tr("common.details", lang)
          )
        )
      )
    })

    tags$div(class = "table-responsive mt-3",
      tags$table(class = "table table-hover align-middle table-bordered bg-white shadow-sm text-center",
        tags$thead(class = "table-light text-muted small text-uppercase",
          tags$tr(
            tags$th(rowspan = 2, class = "text-start align-middle", style = "min-width: 130px;", tr("admin.reliability.col_coder", lang)),
            tags$th(rowspan = 2, class = "text-center align-middle", style = "min-width: 90px;", tr("admin.reliability.col_role_status", lang)),
            tags$th(rowspan = 2, class = "text-center align-middle", style = "min-width: 125px;", tr("admin.reliability.col_real_codings", lang)),
            tags$th(rowspan = 2, class = "text-center align-middle", style = "min-width: 110px;", tr("admin.reliability.col_trainings", lang)),
            tags$th(colspan = 2, class = "text-center bg-light text-primary border-bottom-0 py-1", tr("admin.reliability.group_classification", lang)),
            tags$th(colspan = 2, class = "text-center bg-light text-info border-bottom-0 py-1", tr("admin.reliability.group_iota", lang)),
            tags$th(colspan = 3, class = "text-center bg-light text-success border-bottom-0 py-1", tr("admin.reliability.group_intercoder", lang)),
            tags$th(rowspan = 2, class = "text-end align-middle", style = "min-width: 75px;", tr("common.actions", lang))
          ),
          tags$tr(
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_accuracy", lang)),
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_bal_acc", lang)),
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_iota2", lang)),
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_dyn_iota", lang)),
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_kappa", lang)),
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_alpha", lang)),
            tags$th(class = "text-center small py-1", tr("admin.reliability.col_avg_gwet", lang))
          )
        ),
        tags$tbody(rows)
      )
    )
  })

  # Drilldown detail modal for an individual coder
  observeEvent(input$trigger_rel_user_detail, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_target <- as.integer(input$trigger_rel_user_detail)
    req(u_target)

    user_row <- tryCatch({
      dbGetQuery(db_con, "SELECT username, permissions, is_active FROM user_tokens WHERE user_id = ?", params = list(u_target))
    }, error = function(e) data.frame())

    if (nrow(user_row) == 0) return()
    uname <- user_row$username[1]

    history_df <- tryCatch({
      dbGetQuery(db_con, "
        SELECT training_id, datum, kategorie, anzahl_einheiten, accuracy, balanced_accuracy, iota_index, avg_iota2, cohens_kappa, alpha_nominal, gwet_ac1
        FROM coding_training
        WHERE user_id = ?
        ORDER BY training_id DESC
      ", params = list(u_target))
    }, error = function(e) data.frame())

    real_codings_detail <- tryCatch({
      dbGetQuery(db_con, "
        SELECT text_id, kategorie, bewertung, source_id
        FROM user_ratings
        WHERE user_id = ? AND typ = 'kodierung'
        ORDER BY text_id ASC
      ", params = list(u_target))
    }, error = function(e) data.frame())

    showModal(modalDialog(
      title = tagList(icon("user-graduate", class = "me-2 text-primary"), tr("admin.reliability.modal_detail_title", lang, paste0(uname, " (ID #", u_target, ")"))),
      size = "xl",
      easyClose = TRUE,
      footer = modalButton(tr("common.close", lang)),

      tabsetPanel(
        type = "tabs",
        tabPanel(
          title = tagList(icon("graduation-cap"), " ", tr("admin.reliability.modal_tab_trainings_title", lang)),
          br(),
          if (nrow(history_df) == 0) {
            div(class = "alert alert-info text-center", tr("admin.reliability.modal_no_trainings", lang))
          } else {
            tagList(
              p(class = "text-muted small", tr("admin.reliability.modal_sessions_completed", lang, nrow(history_df))),
              div(class = "table-responsive",
                tags$table(class = "table table-sm table-striped table-bordered text-center align-middle",
                  tags$thead(class = "table-light small",
                    tags$tr(
                      tags$th("#"),
                      tags$th(tr("dashboard.col_date", lang)),
                      tags$th(tr("dashboard.col_dimension", lang)),
                      tags$th(tr("dashboard.col_cases", lang)),
                      tags$th(tr("metrics.accuracy.short", lang)),
                      tags$th(tr("metrics.balanced_accuracy.short", lang)),
                      tags$th(tr("metrics.avg_iota2.short", lang)),
                      tags$th(tr("metrics.iota_index.short", lang)),
                      tags$th(tr("metrics.cohens_kappa.label", lang)),
                      tags$th(tr("metrics.alpha_nominal.label", lang)),
                      tags$th(tr("metrics.gwet_ac1.label", lang))
                    )
                  ),
                  tags$tbody(
                    lapply(seq_len(nrow(history_df)), function(j) {
                      h <- history_df[j, ]
                      tags$tr(
                        tags$td(h$training_id),
                        tags$td(as.character(h$datum)),
                        tags$td(tags$strong(h$kategorie)),
                        tags$td(h$anzahl_einheiten),
                        tags$td(paste0(sprintf("%.1f", h$accuracy), " %")),
                        tags$td(if (!is.null(h$balanced_accuracy) && !is.na(h$balanced_accuracy)) paste0(sprintf("%.1f", h$balanced_accuracy), " %") else tr("common.not_available", lang)),
                        tags$td(if (!is.null(h$avg_iota2) && !is.na(h$avg_iota2)) sprintf("%.3f", h$avg_iota2) else tr("common.not_available", lang)),
                        tags$td(if (!is.null(h$iota_index) && !is.na(h$iota_index)) sprintf("%.3f", h$iota_index) else tr("common.not_available", lang)),
                        tags$td(tags$span(class = if (h$cohens_kappa >= 0.8) "text-success fw-bold" else if (h$cohens_kappa >= 0.6) "text-warning fw-bold" else "text-danger fw-bold", sprintf("%.3f", h$cohens_kappa))),
                        tags$td(sprintf("%.3f", h$alpha_nominal)),
                        tags$td(sprintf("%.3f", h$gwet_ac1))
                      )
                    })
                  )
                )
              )
            )
          }
        ),
        tabPanel(
          title = tagList(icon("pen-to-square"), " ", tr("admin.reliability.modal_tab_codings_title", lang)),
          br(),
          if (nrow(real_codings_detail) == 0) {
            div(class = "alert alert-info text-center", tr("admin.reliability.modal_no_codings", lang))
          } else {
            tagList(
              p(class = "text-muted small", tr("admin.reliability.modal_codings_total", lang, nrow(real_codings_detail))),
              div(class = "table-responsive", style = "max-height: 380px; overflow-y: auto;",
                tags$table(class = "table table-sm table-hover table-bordered text-center align-middle",
                  tags$thead(class = "table-light small sticky-top",
                    tags$tr(
                      tags$th(tr("training.col_text_id", lang)),
                      tags$th(tr("dashboard.col_dimension", lang)),
                      tags$th(tr("admin.reliability.modal_col_rating_given", lang)),
                      tags$th(tr("admin.reliability.col_assigned_source", lang))
                    )
                  ),
                  tags$tbody(
                    lapply(seq_len(nrow(real_codings_detail)), function(k) {
                      r <- real_codings_detail[k, ]
                      tags$tr(
                        tags$td(tr("common.case_number", lang, as.integer(r$text_id))),
                        tags$td(tags$strong(r$kategorie)),
                        tags$td(tags$span(class = "badge bg-dark font-monospace", r$bewertung)),
                        tags$td(tr("common.source_number", lang, as.integer(r$source_id)))
                      )
                    })
                  )
                )
              )
            )
          }
        )
      )
    ))
  })

  invisible(NULL)
}
