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
# ADMIN TAB 1A: USER TABLE & SOURCE PERMISSIONS (modul_admin_users_table.R)
# ==============================================================================

#' Check Whether a User Role Has Protected (Hidden) Credentials
#'
#' @param perm Character role value from `user_tokens.permissions`.
#' @return Logical scalar; `TRUE` for `"admin"` and `"system"` roles.
#' @keywords internal
#' @noRd
is_protected_token_role <- function(perm) {
  !is.null(perm) && !is.na(perm) && tolower(trimws(as.character(perm))) %in% c("admin", "system")
}

#' Register Admin Tab 1 User Table, Search, Toggle, and Source Permissions
#'
#' Registers reactive outputs and observers for the paginated user table,
#' one-click active/inactive status toggle, and source permission modal inside
#' the admin module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_users_table_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  aktiver_admin <- ctx$aktiver_admin
  aktiver_admin_id <- ctx$aktiver_admin_id
  user_table_trigger <- ctx$user_table_trigger
  current_page_users <- ctx$current_page_users
  target_user_for_sources <- reactiveVal(NULL)

  page_size_users    <- 25

  # Reactive filtering of users by ID, username, role, or active status
  filtered_users_data <- reactive({
    user_table_trigger()

    # Never fetch password hashes into the browser-rendered user table
    users_df <- tryCatch({
      dbGetQuery(
        db_con,
        "SELECT user_id, username, permissions, is_active FROM user_tokens ORDER BY permissions ASC, user_id ASC"
      )
    }, error = function(e) {
      data.frame(user_id = integer(0), username = character(0), permissions = character(0), is_active = integer(0))
    })

    suchtext <- trimws(input$user_search_query)
    if (!is.null(suchtext) && suchtext != "" && nrow(users_df) > 0) {
      muster <- tolower(suchtext)
      u_name <- tolower(ifelse(is.na(users_df$username), "", users_df$username))
      u_id_str <- paste0("#", users_df$user_id, " ", users_df$user_id)
      u_perm <- tolower(ifelse(is.na(users_df$permissions), "", users_df$permissions))
      status_text <- ifelse(as.integer(users_df$is_active) == 1, "aktiv active enabled freigeschaltet", "inaktiv inactive disabled locked gesperrt")
      perm_display <- ifelse(users_df$permissions == "admin", "administrator admin", "kodierer coder user")

      treffer <- grepl(muster, u_name, fixed = TRUE) |
                 grepl(muster, u_id_str, fixed = TRUE) |
                 grepl(muster, u_perm, fixed = TRUE) |
                 grepl(muster, status_text, fixed = TRUE) |
                 grepl(muster, perm_display, fixed = TRUE)
      users_df <- users_df[treffer, , drop = FALSE]
    }

    users_df
  })

  # Reset pagination to page 1 when the search query changes
  observeEvent(input$user_search_query, {
    current_page_users(1)
  })

  # Compute total number of available pages
  total_pages_users <- reactive({
    df <- filtered_users_data()
    max(1, ceiling(nrow(df) / page_size_users))
  })

  # Counter badge (total vs. filtered)
  output$users_counter_badge <- renderUI({
    lang <- get_lang()
    df <- filtered_users_data()
    total_count <- tryCatch({
      dbGetQuery(db_con, "SELECT COUNT(*) AS total FROM user_tokens")$total
    }, error = function(e) nrow(df))

    if (nrow(df) == total_count) {
      tr("admin.users.counter_all", lang, as.integer(total_count))
    } else {
      tr("admin.users.counter_filtered", lang, nrow(df), as.integer(total_count))
    }
  })

  # Paging and pagination bar for user management
  output$users_pagination_controls <- renderUI({
    lang <- get_lang()
    df <- filtered_users_data()
    total_rows <- nrow(df)
    if (total_rows == 0) return(NULL)

    tot_pages <- total_pages_users()
    cur_page <- min(max(1, current_page_users()), tot_pages)

    start_idx <- (cur_page - 1) * page_size_users + 1
    end_idx <- min(total_rows, cur_page * page_size_users)

    div(
      class = "d-flex flex-wrap justify-content-between align-items-center gap-3 p-3 bg-light rounded border",
      div(
        class = "text-muted small",
        tags$strong(tr("admin.users.pagination_showing", lang, start_idx, end_idx, total_rows)),
        paste0(" (", tr("common.page_x_of_y", lang, cur_page, tot_pages), ")")
      ),
      tags$nav(
        `aria-label` = tr("common.page_label", lang),
        class = "d-flex align-items-center gap-2",
        actionButton(ns("btn_users_first"), paste0("\u00ab ", tr("common.first", lang)), class = "btn-sm btn-outline-secondary", disabled = if (cur_page <= 1) "disabled" else NULL),
        actionButton(ns("btn_users_prev"), paste0("\u2039 ", tr("common.previous", lang)), class = "btn-sm btn-outline-primary", disabled = if (cur_page <= 1) "disabled" else NULL),
        div(
          class = "d-flex align-items-center gap-1",
          span(class = "small text-muted", tr("common.page_label", lang)),
          tags$input(
            id = ns("input_users_jump_page"),
            type = "number",
            class = "form-control form-control-sm text-center",
            style = "width: 65px; display: inline-block;",
            `aria-label` = tr("common.page_label", lang),
            value = cur_page,
            min = 1,
            max = tot_pages,
            onchange = sprintf("Shiny.setInputValue('%s', this.value, {priority: 'event'});", ns("trigger_jump_users_page"))
          ),
          span(class = "small text-muted", paste0("/ ", tot_pages))
        ),
        actionButton(ns("btn_users_next"), paste0(tr("common.next", lang), " \u203a"), class = "btn-sm btn-outline-primary", disabled = if (cur_page >= tot_pages) "disabled" else NULL),
        actionButton(ns("btn_users_last"), paste0(tr("common.last", lang), " \u00bb"), class = "btn-sm btn-outline-secondary", disabled = if (cur_page >= tot_pages) "disabled" else NULL)
      )
    )
  })

  # Paging event handlers for user page navigation
  observeEvent(input$btn_users_first, {
    current_page_users(1)
  })

  observeEvent(input$btn_users_prev, {
    cur <- current_page_users()
    if (cur > 1) current_page_users(cur - 1)
  })

  observeEvent(input$btn_users_next, {
    cur <- current_page_users()
    tot <- total_pages_users()
    if (cur < tot) current_page_users(cur + 1)
  })

  observeEvent(input$btn_users_last, {
    tot <- total_pages_users()
    current_page_users(tot)
  })

  observeEvent(input$trigger_jump_users_page, {
    ziel <- as.integer(input$trigger_jump_users_page)
    tot <- total_pages_users()
    if (!is.na(ziel)) {
      sichere_seite <- max(1, min(tot, ziel))
      current_page_users(sichere_seite)
    }
  })

  output$users_table_container <- renderUI({
    lang <- get_lang()
    users_df <- filtered_users_data()

    if (nrow(users_df) == 0) {
      return(div(class = "alert alert-warning text-center py-4",
                 icon("info-circle", class = "me-2"),
                 tr("admin.users.empty", lang)))
    }

    tot_pages <- total_pages_users()
    cur_page <- min(max(1, current_page_users()), tot_pages)

    start_idx <- (cur_page - 1) * page_size_users + 1
    end_idx <- min(nrow(users_df), cur_page * page_size_users)

    page_df <- users_df[start_idx:end_idx, , drop = FALSE]

    logged_in <- aktiver_admin()
    logged_in_id <- aktiver_admin_id()
    all_sources_df <- tryCatch({ dbGetQuery(db_con, "SELECT source_id, Kurzreferenz FROM sources ORDER BY source_id ASC") }, error = function(e) data.frame())
    total_sources_count <- nrow(all_sources_df)
    all_scales_df <- tryCatch({ dbGetQuery(db_con, "SELECT scale_id, short_label FROM scale_definitions ORDER BY scale_id ASC") }, error = function(e) data.frame())
    total_scales_count <- nrow(all_scales_df)

    rows <- lapply(1:nrow(page_df), function(i) {
      u_id     <- as.integer(page_df$user_id[i])
      u_name   <- page_df$username[i]
      u_perm   <- page_df$permissions[i]
      u_active <- as.integer(page_df$is_active[i])
      is_self  <- (!is.null(logged_in_id) && u_id == logged_in_id) || (u_name == logged_in)

      safe_id <- paste0("user_", u_id)

      role_badge <- if (u_perm == "admin") {
        tags$span(class = "badge bg-dark", style = "font-size: 0.85em; padding: 5px 9px;", paste0("\U0001f451 ", tr("common.role_admin", lang)))
      } else {
        tags$span(class = "badge bg-info text-dark", style = "font-size: 0.85em; padding: 5px 9px;", paste0("\U0001f464 ", tr("common.role_coder", lang)))
      }

      status_widget <- if (is_self) {
        tags$span(
          class = "badge bg-success",
          style = "font-size: 0.85em; padding: 5px 9px; cursor: default;",
          icon("shield-alt", class = "me-1"),
          tr("admin.users.badge_self_active", lang)
        )
      } else if (u_active == 1) {
        actionButton(
          inputId = ns(paste0("btn_toggle_active_", safe_id)),
          label = tr("admin.users.status_active_btn_short", lang),
          icon = icon("check-circle"),
          class = "btn-sm btn-outline-success",
          style = "font-weight: 500; min-width: 90px;",
          title = tr("admin.users.status_active_tip", lang),
          onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_toggle_user_status"), u_id)
        )
      } else {
        actionButton(
          inputId = ns(paste0("btn_toggle_inactive_", safe_id)),
          label = tr("admin.users.status_inactive_btn_short", lang),
          icon = icon("ban"),
          class = "btn-sm btn-outline-danger",
          style = "font-weight: 500; min-width: 90px; background-color: #fff5f5;",
          title = tr("admin.users.status_inactive_tip", lang),
          onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_toggle_user_status"), u_id)
        )
      }

      sources_widget <- if (u_perm == "admin") {
        tags$span(class = "badge bg-secondary", style = "font-size: 0.8em;", icon("globe", class = "me-1"), tr("admin.users.full_access_admin", lang))
      } else {
        user_text_sources <- tryCatch({
          dbGetQuery(db_con, "SELECT source_id FROM user_source_permissions WHERE user_id = ?", params = list(u_id))$source_id
        }, error = function(e) integer(0))
        user_coding_sources <- tryCatch({
          dbGetQuery(db_con, "SELECT source_id FROM user_coding_source_permissions WHERE user_id = ?", params = list(u_id))$source_id
        }, error = function(e) integer(0))

        n_text <- length(user_text_sources)
        n_code <- length(user_coding_sources)

        btn_label <- tr("admin.users.btn_sources_label", lang, n_text, total_sources_count, n_code, total_sources_count)
        is_locked <- (n_text == 0 && n_code == 0)

        actionButton(
          inputId = ns(paste0("btn_sources_", safe_id)),
          label = btn_label,
          icon = icon("book"),
          class = if (is_locked) "btn-sm btn-outline-danger" else "btn-sm btn-outline-secondary",
          style = "font-size: 0.8em;",
          onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_manage_user_sources"), u_id)
        )
      }

      scales_widget <- if (u_perm == "admin") {
        tags$span(class = "badge bg-secondary", style = "font-size: 0.8em;", icon("sliders-h", class = "me-1"), tr("admin.users.full_access_admin", lang))
      } else {
        user_scales <- tryCatch({
          dbGetQuery(db_con, "SELECT scale_id FROM user_scale_permissions WHERE user_id = ?", params = list(u_id))$scale_id
        }, error = function(e) integer(0))

        n_scales <- length(user_scales)
        btn_label_scales <- tr("admin.users.btn_scales_label", lang, n_scales, total_scales_count)
        is_scales_locked <- (n_scales == 0)

        actionButton(
          inputId = ns(paste0("btn_scales_", safe_id)),
          label = btn_label_scales,
          icon = icon("sliders-h"),
          class = if (is_scales_locked) "btn-sm btn-outline-danger" else "btn-sm btn-outline-primary",
          style = "font-size: 0.8em;",
          onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_manage_user_scales"), u_id)
        )
      }

      edit_btn <- actionButton(
        inputId = ns(paste0("btn_edit_", safe_id)),
        label = tr("common.edit", lang),
        icon = icon("edit"),
        class = "btn-sm btn-outline-primary me-1",
        onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_edit_user"), u_id)
      )

      delete_btn <- if (is_self) {
        tags$button(type = "button", class = "btn btn-sm btn-outline-secondary", disabled = "disabled", title = tr("admin.users.self_protect_tip", lang), `aria-label` = tr("admin.users.self_protect_tip", lang), icon("trash"))
      } else {
        actionButton(
          inputId = ns(paste0("btn_del_", safe_id)),
          label = tr("common.delete", lang),
          icon = icon("trash"),
          class = "btn-sm btn-outline-danger",
          onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'});", ns("trigger_delete_user"), u_id)
        )
      }

      # All credentials are stored as one-way sodium hashes and always masked in UI
      token_cell <- tags$span(
        class = "text-muted small",
        title = tr("admin.users.token_hidden_tip", lang),
        icon("lock", class = "me-1"),
        "\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022"
      )

      tags$tr(
        class = if (u_active == 0) "table-light text-muted" else "",
        tags$td(
          style = "vertical-align: middle;",
          tags$span(class = "badge bg-light text-secondary border font-monospace", paste0("#", u_id))
        ),
        tags$td(
          style = "vertical-align: middle;",
          tags$strong(u_name),
          if (is_self) tags$span(class = "badge bg-secondary ms-1", tr("admin.users.badge_currently_logged_in", lang))
        ),
        tags$td(style = "vertical-align: middle; font-family: var(--cm-font-mono);", token_cell),
        tags$td(style = "vertical-align: middle;", role_badge),
        tags$td(style = "vertical-align: middle;", status_widget),
        tags$td(style = "vertical-align: middle;", sources_widget),
        tags$td(style = "vertical-align: middle;", scales_widget),
        tags$td(style = "vertical-align: middle; text-align: right;", div(edit_btn, delete_btn))
      )
    })

    tags$div(
      class = "table-responsive",
      tags$table(
        class = "table table-hover align-middle mb-0",
        tags$thead(
          class = "table-light",
          tags$tr(
            tags$th(scope = "col", style = "width: 70px;", tr("admin.users.col_id", lang)),
            tags$th(scope = "col", tr("admin.users.col_username", lang)),
            tags$th(scope = "col", tr("admin.users.col_token_header", lang)),
            tags$th(scope = "col", tr("admin.users.col_role", lang)),
            tags$th(scope = "col", tr("admin.users.col_status_login", lang)),
            tags$th(scope = "col", tr("admin.users.col_sources", lang)),
            tags$th(scope = "col", tr("admin.users.col_scales", lang)),
            tags$th(scope = "col", style = "text-align: right;", tr("common.actions", lang))
          )
        ),
        tags$tbody(rows)
      )
    )
  })

  # 1-click active status toggle by user_id
  observeEvent(input$trigger_toggle_user_status, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_target <- input$trigger_toggle_user_status
    req(u_target)

    user_row <- if (grepl("^[0-9]+$", as.character(u_target))) {
      dbGetQuery(db_con, "SELECT user_id, username, is_active FROM user_tokens WHERE user_id = ?", params = list(as.integer(u_target)))
    } else {
      dbGetQuery(db_con, "SELECT user_id, username, is_active FROM user_tokens WHERE username = ?", params = list(as.character(u_target)))
    }

    if (nrow(user_row) == 0) return()
    u_id <- as.integer(user_row$user_id[1])
    u_name <- as.character(user_row$username[1])

    if (u_id == aktiver_admin_id() || u_name == aktiver_admin()) {
      showNotification(tr("admin.users.notif_self_deactivate_err", lang), type = "error")
      return()
    }

    current_status <- user_row$is_active[1]
    new_status <- if (as.integer(current_status) == 1) 0 else 1

    tryCatch({
      dbExecute(db_con, "UPDATE user_tokens SET is_active = ? WHERE user_id = ?", params = list(new_status, u_id))
      log_security_event(db_con, "user_status_changed", actor_user = aktiver_admin(), target_user = u_name, details = paste0("is_active=", new_status))
      user_table_trigger(user_table_trigger() + 1)
      if (new_status == 1) {
        showNotification(tr("admin.users.notif_status_active", lang, u_name, u_id), type = "message")
      } else {
        showNotification(tr("admin.users.notif_status_inactive", lang, u_name, u_id), type = "warning")
      }
    }, error = function(e) {
      showNotification(format_safe_ui_error(e, lang, "toggle_user_status"), type = "error")
    })
  })

  # Manage source permissions by user_id
  observeEvent(input$trigger_manage_user_sources, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_target <- input$trigger_manage_user_sources
    req(u_target)

    user_row <- if (grepl("^[0-9]+$", as.character(u_target))) {
      dbGetQuery(db_con, "SELECT user_id, username FROM user_tokens WHERE user_id = ?", params = list(as.integer(u_target)))
    } else {
      dbGetQuery(db_con, "SELECT user_id, username FROM user_tokens WHERE username = ?", params = list(as.character(u_target)))
    }

    if (nrow(user_row) == 0) return()
    u_id <- as.integer(user_row$user_id[1])
    u_name <- as.character(user_row$username[1])

    target_user_for_sources(list(user_id = u_id, username = u_name))

    all_sources <- dbGetQuery(db_con, "SELECT source_id, Kurzreferenz, Referenz FROM sources ORDER BY source_id ASC")
    if (nrow(all_sources) == 0) {
      showNotification(tr("admin.users.notif_no_sources", lang), type = "warning")
      return()
    }

    assigned_text <- tryCatch({
      dbGetQuery(db_con, "SELECT source_id FROM user_source_permissions WHERE user_id = ?", params = list(u_id))$source_id
    }, error = function(e) integer(0))

    assigned_coding <- tryCatch({
      dbGetQuery(db_con, "SELECT source_id FROM user_coding_source_permissions WHERE user_id = ?", params = list(u_id))$source_id
    }, error = function(e) integer(0))

    choices_list <- setNames(
      as.character(all_sources$source_id),
      paste0("[#", all_sources$source_id, "] ", all_sources$Kurzreferenz, " - ", substr(all_sources$Referenz, 1, 65), "...")
    )

    showModal(modalDialog(
      title = div(icon("shield-alt", class = "me-2 text-primary"), tr("admin.permissions.sources_modal_title", lang, paste0(u_name, " [#", u_id, "]"))),
      size = "l",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_user_sources"), tr("admin.permissions.btn_save_permissions", lang), class = "btn-primary")
      ),
      div(
        p(class = "text-muted small", tr("admin.permissions.sources_modal_subtitle", lang)),

        tabsetPanel(
          id = ns("tabs_user_sources"),
          type = "tabs",

          tabPanel(
            title = tagList(icon("file-lines", class = "me-1 text-primary"), tr("admin.permissions.tab_text_sources", lang)),
            br(),
            div(class = "d-flex justify-content-between align-items-center mb-2 p-2 bg-light rounded border",
                div(
                  tags$strong("Status: "),
                  tags$span(class = "text-muted small", paste0("(", length(assigned_text), " / ", nrow(all_sources), ")"))
                ),
                div(class = "d-flex gap-2",
                    actionButton(ns("btn_select_all_text_sources"), tr("admin.permissions.btn_select_all", lang),
                                 icon = icon("check-square"), class = "btn-sm btn-outline-primary"),
                    actionButton(ns("btn_deselect_all_text_sources"), tr("admin.permissions.btn_deselect_all", lang),
                                 icon = icon("square"), class = "btn-sm btn-outline-secondary")
                )
            ),

            div(style = "max-height: 340px; overflow-y: auto; padding: 12px; border: 1px solid #ced4da; border-radius: 4px; background-color: #ffffff;",
                checkboxGroupInput(ns("selected_user_text_sources"), label = NULL, choices = choices_list, selected = as.character(assigned_text))
            )
          ),

          tabPanel(
            title = tagList(icon("tag", class = "me-1 text-success"), tr("admin.permissions.tab_coding_sources", lang)),
            br(),
            div(class = "d-flex justify-content-between align-items-center mb-2 p-2 bg-light rounded border",
                div(
                  tags$strong("Status: "),
                  tags$span(class = "text-muted small", paste0("(", length(assigned_coding), " / ", nrow(all_sources), ")"))
                ),
                div(class = "d-flex gap-2",
                    actionButton(ns("btn_select_all_coding_sources"), tr("admin.permissions.btn_select_all", lang),
                                 icon = icon("check-square"), class = "btn-sm btn-outline-success"),
                    actionButton(ns("btn_deselect_all_coding_sources"), tr("admin.permissions.btn_deselect_all", lang),
                                 icon = icon("square"), class = "btn-sm btn-outline-secondary")
                )
            ),

            div(style = "max-height: 340px; overflow-y: auto; padding: 12px; border: 1px solid #ced4da; border-radius: 4px; background-color: #ffffff;",
                checkboxGroupInput(ns("selected_user_coding_sources"), label = NULL, choices = choices_list, selected = as.character(assigned_coding))
            )
          )
        ),
        tags$input(type = "hidden", id = ns("target_sources_user_id"), value = as.character(u_id)),
        tags$input(type = "hidden", id = ns("target_sources_username"), value = u_name)
      )
    ))
  })

  # Quick selection for text sources
  observeEvent(input$btn_select_all_text_sources, {
    all_ids <- dbGetQuery(db_con, "SELECT source_id FROM sources ORDER BY source_id ASC")$source_id
    updateCheckboxGroupInput(session, "selected_user_text_sources", selected = as.character(all_ids))
  })

  observeEvent(input$btn_deselect_all_text_sources, {
    updateCheckboxGroupInput(session, "selected_user_text_sources", selected = character(0))
  })

  # Quick selection for coding sources
  observeEvent(input$btn_select_all_coding_sources, {
    all_ids <- dbGetQuery(db_con, "SELECT source_id FROM sources ORDER BY source_id ASC")$source_id
    updateCheckboxGroupInput(session, "selected_user_coding_sources", selected = as.character(all_ids))
  })

  observeEvent(input$btn_deselect_all_coding_sources, {
    updateCheckboxGroupInput(session, "selected_user_coding_sources", selected = character(0))
  })

  # Save both source permission types
  observeEvent(input$btn_save_user_sources, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_info <- target_user_for_sources()
    req(u_info)
    u_id <- as.integer(u_info$user_id)
    u_name <- as.character(u_info$username)

    selected_text_ids <- as.integer(input$selected_user_text_sources)
    selected_coding_ids <- as.integer(input$selected_user_coding_sources)

    tryCatch({
      with_db_transaction(db_con, function(tx_con) {
        dbExecute(tx_con, "DELETE FROM user_source_permissions WHERE user_id = ?", params = list(u_id))
        if (length(selected_text_ids) > 0) {
          for (sid in selected_text_ids) {
            dbExecute(tx_con, "INSERT INTO user_source_permissions (user_id, source_id) VALUES (?, ?)", params = list(u_id, sid))
          }
        }

        dbExecute(tx_con, "DELETE FROM user_coding_source_permissions WHERE user_id = ?", params = list(u_id))
        if (length(selected_coding_ids) > 0) {
          for (sid in selected_coding_ids) {
            dbExecute(tx_con, "INSERT INTO user_coding_source_permissions (user_id, source_id) VALUES (?, ?)", params = list(u_id, sid))
          }
        }
      })

      removeModal()
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.users.notif_sources_updated", lang, u_name, u_id), type = "message")
    }, error = function(e) {
      showNotification(format_safe_ui_error(e, lang, "save_user_sources"), type = "error")
    })
  })

  invisible(NULL)
}
