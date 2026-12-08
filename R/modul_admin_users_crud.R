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
# ADMIN TAB 1B: SCALE PERMISSIONS & USER CRUD MODALS (modul_admin_users_crud.R)
# ==============================================================================

#' Register Admin Tab 1 Scale Permissions and User CRUD Modals
#'
#' Registers observers and outputs for scale-level coding permissions and
#' creating, editing, and deleting user accounts inside the admin module server.
#'
#' @param input Shiny module `input` object.
#' @param output Shiny module `output` object.
#' @param session Shiny module `session` object.
#' @param ctx Shared reactive context list created by `adminServer()`.
#'
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
admin_register_users_crud_server <- function(input, output, session, ctx) {
  ns <- ctx$ns
  db_con <- ctx$db_con
  get_lang <- ctx$get_lang
  is_admin_authorized <- if (is.function(ctx$is_admin_authorized)) ctx$is_admin_authorized else function() TRUE
  aktiver_admin <- ctx$aktiver_admin
  aktiver_admin_id <- ctx$aktiver_admin_id
  user_table_trigger <- ctx$user_table_trigger
  user_to_edit   <- reactiveVal(NULL)
  user_to_delete <- reactiveVal(NULL)

  generiere_zufalls_token <- function(laenge = 12) {
    generate_security_token(laenge)
  }

  # Render a compact Bootstrap strength badge for password inputs
  render_pw_strength_badge <- function(pw, lang) {
    if (is.null(pw) || !nzchar(as.character(pw))) return(NULL)
    st <- evaluate_password_strength(pw)
    cls <- switch(st$level, strong = "bg-success", medium = "bg-warning text-dark", "bg-danger")
    div(class = "mt-1 small", role = "status", `aria-live` = "polite",
        tags$span(class = "text-muted me-1", tr("auth.pw_strength_label", lang)),
        tags$span(class = paste("badge", cls), tr(paste0("auth.pw_strength_", st$level), lang))
    )
  }

  output$new_token_strength_ui <- renderUI({
    render_pw_strength_badge(input$new_token, get_lang())
  })

  output$edit_token_strength_ui <- renderUI({
    render_pw_strength_badge(input$edit_token, get_lang())
  })

  # ==========================================================================
  # MODAL: SCALE PERMISSIONS (CODING MODULE ONLY)
  # ==========================================================================
  target_user_for_scales <- reactiveVal(NULL)

  observeEvent(input$trigger_manage_user_scales, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_target <- input$trigger_manage_user_scales
    req(u_target)

    user_row <- if (grepl("^[0-9]+$", as.character(u_target))) {
      dbGetQuery(db_con, "SELECT user_id, username, permissions FROM user_tokens WHERE user_id = ?", params = list(as.integer(u_target)))
    } else {
      dbGetQuery(db_con, "SELECT user_id, username, permissions FROM user_tokens WHERE username = ?", params = list(as.character(u_target)))
    }

    if (nrow(user_row) == 0) return()
    u_id <- as.integer(user_row$user_id[1])
    u_name <- as.character(user_row$username[1])
    u_perm <- as.character(user_row$permissions[1])

    if (u_perm == "admin") {
      showNotification(tr("admin.users.notif_admin_full_scales", lang), type = "message")
      return()
    }

    target_user_for_scales(list(user_id = u_id, username = u_name))

    all_scales <- dbGetQuery(db_con, "SELECT scale_id, short_label, name, max_value FROM scale_definitions ORDER BY scale_id ASC")
    if (nrow(all_scales) == 0) {
      showNotification(tr("admin.users.notif_no_scales", lang), type = "warning")
      return()
    }

    assigned_scales <- tryCatch({
      dbGetQuery(db_con, "SELECT scale_id FROM user_scale_permissions WHERE user_id = ?", params = list(u_id))$scale_id
    }, error = function(e) integer(0))

    choices_list <- setNames(
      as.character(all_scales$scale_id),
      paste0("[#", all_scales$scale_id, "] ", all_scales$short_label, " - ", all_scales$name, " (0..", all_scales$max_value, ")")
    )

    showModal(modalDialog(
      title = div(icon("sliders-h", class = "me-2 text-primary"), tr("admin.permissions.scales_modal_title", lang, paste0(u_name, " [#", u_id, "]"))),
      size = "l",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_user_scales"), tr("admin.permissions.btn_save_permissions", lang), class = "btn-primary")
      ),
      div(
        div(class = "alert alert-info py-2 px-3 mb-3 small",
            icon("info-circle", class = "me-2"),
            tr("admin.permissions.scales_modal_subtitle", lang)
        ),
        div(class = "d-flex justify-content-between align-items-center mb-2 p-2 bg-light rounded border",
            div(
              tags$strong("Status: "),
              tags$span(class = "text-muted small", tr("admin.permissions.scales_summary", lang, length(assigned_scales), nrow(all_scales)))
            ),
            div(class = "d-flex gap-2",
                actionButton(ns("btn_select_all_scales"), tr("admin.permissions.btn_select_all", lang),
                             icon = icon("check-square"), class = "btn-sm btn-outline-primary"),
                actionButton(ns("btn_deselect_all_scales"), tr("admin.permissions.btn_deselect_all", lang),
                             icon = icon("square"), class = "btn-sm btn-outline-secondary")
            )
        ),
        div(style = "max-height: 360px; overflow-y: auto; padding: 12px; border: 1px solid #ced4da; border-radius: 4px; background-color: #ffffff;",
            checkboxGroupInput(ns("selected_user_scales"), label = NULL, choices = choices_list, selected = as.character(assigned_scales))
        )
      )
    ))
  })

  # Quick selection for scales
  observeEvent(input$btn_select_all_scales, {
    all_ids <- dbGetQuery(db_con, "SELECT scale_id FROM scale_definitions ORDER BY scale_id ASC")$scale_id
    updateCheckboxGroupInput(session, "selected_user_scales", selected = as.character(all_ids))
  })

  observeEvent(input$btn_deselect_all_scales, {
    updateCheckboxGroupInput(session, "selected_user_scales", selected = character(0))
  })

  # Save scale permissions
  observeEvent(input$btn_save_user_scales, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_info <- target_user_for_scales()
    req(u_info)
    u_id <- as.integer(u_info$user_id)
    u_name <- as.character(u_info$username)

    selected_scale_ids <- as.integer(input$selected_user_scales)

    tryCatch({
      with_db_transaction(db_con, function(tx_con) {
        dbExecute(tx_con, "DELETE FROM user_scale_permissions WHERE user_id = ?", params = list(u_id))
        if (length(selected_scale_ids) > 0) {
          for (sid in selected_scale_ids) {
            dbExecute(tx_con, "INSERT INTO user_scale_permissions (user_id, scale_id) VALUES (?, ?)", params = list(u_id, sid))
          }
        }
      })

      removeModal()
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.users.notif_scales_updated", lang, u_name, u_id), type = "message")
    }, error = function(e) {
      showNotification(format_safe_ui_error(e, lang, "save_user_scales"), type = "error")
    })
  })

  # Modal: Create new user
  observeEvent(input$btn_open_add_user, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    zufall <- generiere_zufalls_token(10)
    role_choices <- setNames(c("user", "admin"), c(tr("admin.users.opt_user_desc", lang), tr("admin.users.opt_admin_desc", lang)))
    status_choices <- setNames(c(1, 0), c(tr("admin.users.opt_active_desc", lang), tr("admin.users.opt_inactive_desc", lang)))

    showModal(modalDialog(
      title = div(icon("user-plus", class = "me-2 text-success"), tr("admin.users.modal_add_title", lang)),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_new_user"), tr("admin.users.btn_submit_add", lang), class = "btn-success")
      ),
      div(
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_username_req", lang)),
            textInput(ns("new_username"), label = NULL, placeholder = tr("admin.users.placeholder_username", lang)),
            tags$small(class = "text-muted", tr("admin.users.hint_username", lang))
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_token_req", lang)),
            div(class = "input-group",
                textInput(ns("new_token"), label = NULL, value = zufall),
                tags$button(
                  type = "button",
                  class = "btn btn-outline-secondary",
                  onclick = sprintf("window.cmCopyInputValue('%s', '%s')", ns("new_token"), gsub("'", "", tr("common.copied", lang), fixed = TRUE)),
                  title = tr("admin.users.btn_copy", lang),
                  `aria-label` = tr("admin.users.btn_copy", lang),
                  icon("copy")
                ),
                actionButton(ns("btn_generate_new_token"), tr("admin.users.btn_generate", lang), icon = icon("sync"), class = "btn-outline-secondary")
            ),
            uiOutput(ns("new_token_strength_ui")),
            tags$small(class = "text-muted", tr("admin.users.placeholder_token", lang)),
            div(class = "mt-2",
                tags$label(class = "form-label fw-bold", tr("admin.users.label_token_confirm_req", lang)),
                textInput(ns("new_token_confirm"), label = NULL, value = "", placeholder = tr("admin.users.placeholder_token_confirm", lang))
            ),
            div(class = "alert alert-warning py-2 px-3 mt-2 mb-0 small",
                icon("exclamation-triangle", class = "me-1"),
                tr("admin.users.modal_no_recovery_note", lang)
            )
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_role_req", lang)),
            selectInput(ns("new_permissions"), label = NULL, choices = role_choices, selected = "user")
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_status_req", lang)),
            selectInput(ns("new_is_active"), label = NULL, choices = status_choices, selected = 1)
        ),
        uiOutput(ns("add_user_feedback"))
      )
    ))
  })

  observeEvent(input$btn_generate_new_token, {
    # Populate primary field and clear confirmation to enforce manual verification
    updateTextInput(session, "new_token", value = generiere_zufalls_token(10))
    updateTextInput(session, "new_token_confirm", value = "")
  })

  observeEvent(input$btn_save_new_user, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_name <- trimws(input$new_username)
    # Keep raw password inputs without silent trimws() so edge spaces are rejected explicitly
    u_token <- if (is.null(input$new_token)) "" else as.character(input$new_token)
    u_token_confirm <- if (is.null(input$new_token_confirm)) "" else as.character(input$new_token_confirm)
    u_perm <- if (!is.null(input$new_permissions) && as.character(input$new_permissions) %in% c("admin", "user")) as.character(input$new_permissions) else "user"
    u_active <- suppressWarnings(as.integer(input$new_is_active))
    if (is.na(u_active) || !(u_active %in% c(0L, 1L))) u_active <- 1L

    if (is.null(u_name) || nchar(u_name) < 3) {
      output$add_user_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.users.err_username_short", lang))
      })
      return()
    }

    pw_check <- validate_new_password(u_token, u_token_confirm)
    if (!isTRUE(pw_check$valid)) {
      output$add_user_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr(pw_check$error_key, lang))
      })
      return()
    }

    existiert <- dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM user_tokens WHERE username = ?", params = list(u_name))$n
    if (existiert > 0) {
      output$add_user_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", tr("admin.users.err_username_exists", lang, u_name))
      })
      return()
    }

    tryCatch({
      # Store exclusively as salted Argon2id hash via sodium
      dbExecute(db_con, "INSERT INTO user_tokens (username, token, permissions, is_active) VALUES (?, ?, ?, ?)",
                params = list(u_name, hash_password(u_token), u_perm, u_active))

      new_user_res <- dbGetQuery(db_con, "SELECT user_id FROM user_tokens WHERE username = ?", params = list(u_name))
      new_u_id <- if (nrow(new_user_res) > 0) as.integer(new_user_res$user_id[1]) else 0L

      log_security_event(db_con, "user_created", actor_user = aktiver_admin(), target_user = u_name, details = paste0("role=", u_perm))
      removeModal()
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.users.notif_created_id", lang, u_name, new_u_id), type = "message")
    }, error = function(e) {
      safe_err <- format_safe_ui_error(e, lang, "create_user")
      output$add_user_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", safe_err)
      })
    })
  })

  # Modal: Edit user by user_id
  observeEvent(input$trigger_edit_user, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_target <- input$trigger_edit_user
    req(u_target)

    # Never query or pre-fill stored password hashes in the edit modal
    user_row <- if (grepl("^[0-9]+$", as.character(u_target))) {
      dbGetQuery(
        db_con,
        "SELECT user_id, username, permissions, is_active FROM user_tokens WHERE user_id = ?",
        params = list(as.integer(u_target))
      )
    } else {
      dbGetQuery(
        db_con,
        "SELECT user_id, username, permissions, is_active FROM user_tokens WHERE username = ?",
        params = list(as.character(u_target))
      )
    }

    if (nrow(user_row) == 0) return()

    user_to_edit(user_row)
    u_id <- as.integer(user_row$user_id[1])
    u_name <- as.character(user_row$username[1])
    is_self <- (u_id == aktiver_admin_id() || u_name == aktiver_admin())

    role_choices <- setNames(c("user", "admin"), c(tr("admin.users.opt_user_desc", lang), tr("admin.users.opt_admin_desc", lang)))
    status_choices <- setNames(c(1, 0), c(tr("admin.users.opt_active_desc", lang), tr("admin.users.opt_inactive_desc", lang)))

    # Empty by default (keep hash); visible once if admin enters or generates a new password
    token_input_ui <- tagList(
      div(class = "input-group",
          textInput(ns("edit_token"), label = NULL, value = "", placeholder = tr("admin.users.placeholder_token_unchanged", lang)),
          tags$button(
            type = "button",
            class = "btn btn-outline-secondary",
            onclick = sprintf("window.cmCopyInputValue('%s', '%s')", ns("edit_token"), gsub("'", "", tr("common.copied", lang), fixed = TRUE)),
            title = tr("admin.users.btn_copy", lang),
            `aria-label` = tr("admin.users.btn_copy", lang),
            icon("copy")
          ),
          actionButton(ns("btn_generate_edit_token"), tr("admin.users.btn_generate", lang), icon = icon("sync"), class = "btn-outline-secondary")
      ),
      uiOutput(ns("edit_token_strength_ui")),
      div(class = "mt-2",
          tags$label(class = "form-label fw-bold", tr("admin.users.label_token_confirm_req", lang)),
          textInput(ns("edit_token_confirm"), label = NULL, value = "", placeholder = tr("admin.users.placeholder_token_confirm_unchanged", lang))
      ),
      tags$small(class = "text-muted", tr("admin.users.hint_token_unchanged", lang)),
      div(class = "alert alert-warning py-2 px-3 mt-2 mb-0 small",
          icon("exclamation-triangle", class = "me-1"),
          tr("admin.users.modal_no_recovery_note", lang)
      )
    )

    showModal(modalDialog(
      title = div(icon("user-edit", class = "me-2 text-primary"), tr("admin.users.modal_edit_title", lang, paste0(u_name, " [#", u_id, "]"))),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_save_edited_user"), tr("common.save_changes", lang), class = "btn-primary")
      ),
      div(
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_id_and_name", lang)),
            tags$div(
              class = "input-group",
              tags$span(class = "input-group-text font-monospace bg-light", paste0("#", u_id)),
              tags$input(type = "text", class = "form-control", value = u_name, disabled = "disabled")
            ),
            tags$small(class = "text-muted", tr("admin.users.hint_id_immutable", lang))
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_token_req", lang)),
            token_input_ui
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_role", lang)),
            if (is_self) {
              tagList(
                tags$input(type = "text", class = "form-control", value = tr("admin.users.self_admin_immutable", lang), disabled = "disabled"),
                tags$input(type = "hidden", id = ns("edit_permissions"), value = "admin")
              )
            } else {
              selectInput(ns("edit_permissions"), label = NULL, choices = role_choices, selected = user_row$permissions)
            }
        ),
        div(class = "mb-3",
            tags$label(class = "form-label fw-bold", tr("admin.users.label_account_status", lang)),
            if (is_self) {
              tagList(
                tags$span(class = "badge bg-success p-2", icon("shield-alt", class = "me-1"), tr("admin.users.self_active_protected", lang)),
                p(class = "text-muted small mt-1", tr("admin.users.err_self_deactivate", lang))
              )
            } else {
              selectInput(ns("edit_is_active"), label = NULL, choices = status_choices, selected = as.integer(user_row$is_active))
            }
        ),
        uiOutput(ns("edit_user_feedback"))
      )
    ))
  })

  observeEvent(input$btn_generate_edit_token, {
    # Populate primary field and clear confirmation to enforce manual verification
    updateTextInput(session, "edit_token", value = generiere_zufalls_token(10))
    updateTextInput(session, "edit_token_confirm", value = "")
  })

  observeEvent(input$btn_save_edited_user, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    row <- user_to_edit()
    req(row)

    u_id <- as.integer(row$user_id[1])
    u_name <- as.character(row$username[1])
    is_self <- (u_id == aktiver_admin_id() || u_name == aktiver_admin())
    # Keep raw inputs without silent trimws() so edge whitespace is caught strictly
    new_token <- if (is.null(input$edit_token)) "" else as.character(input$edit_token)
    new_token_confirm <- if (is.null(input$edit_token_confirm)) "" else as.character(input$edit_token_confirm)

    raw_perm <- if (is.null(input$edit_permissions)) "" else as.character(input$edit_permissions)
    new_perm <- if (is_self) "admin" else if (raw_perm %in% c("admin", "user")) raw_perm else as.character(row$permissions[1])
    raw_active <- suppressWarnings(as.integer(input$edit_is_active))
    new_active <- if (is_self) 1L else if (!is.na(raw_active) && raw_active %in% c(0L, 1L)) raw_active else as.integer(row$is_active[1])

    # Both fields empty preserves the existing stored password hash for every role
    keep_existing_token <- !nzchar(new_token) && !nzchar(new_token_confirm)

    if (!keep_existing_token) {
      pw_check <- validate_new_password(new_token, new_token_confirm)
      if (!isTRUE(pw_check$valid)) {
        output$edit_user_feedback <- renderUI({
          div(class = "alert alert-danger py-2 mt-2", tr(pw_check$error_key, lang))
        })
        return()
      }
    }

    tryCatch({
      if (keep_existing_token) {
        dbExecute(db_con, "UPDATE user_tokens SET permissions = ?, is_active = ? WHERE user_id = ?",
                  params = list(new_perm, new_active, u_id))
      } else {
        dbExecute(db_con, "UPDATE user_tokens SET token = ?, permissions = ?, is_active = ? WHERE user_id = ?",
                  params = list(hash_password(new_token), new_perm, new_active, u_id))
      }

      log_security_event(
        db_con,
        if (keep_existing_token) "user_updated" else "user_password_reset",
        actor_user = aktiver_admin(),
        target_user = u_name,
        details = paste0("role=", new_perm, ",active=", new_active)
      )
      removeModal()
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.users.notif_updated_id", lang, u_name, u_id), type = "message")
    }, error = function(e) {
      safe_err <- format_safe_ui_error(e, lang, "edit_user")
      output$edit_user_feedback <- renderUI({
        div(class = "alert alert-danger py-2 mt-2", safe_err)
      })
    })
  })

  # Modal: Delete user by user_id
  observeEvent(input$trigger_delete_user, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_target <- input$trigger_delete_user
    req(u_target)

    user_row <- if (grepl("^[0-9]+$", as.character(u_target))) {
      dbGetQuery(db_con, "SELECT user_id, username FROM user_tokens WHERE user_id = ?", params = list(as.integer(u_target)))
    } else {
      dbGetQuery(db_con, "SELECT user_id, username FROM user_tokens WHERE username = ?", params = list(as.character(u_target)))
    }

    if (nrow(user_row) == 0) return()
    u_id <- as.integer(user_row$user_id[1])
    u_name <- as.character(user_row$username[1])

    if (u_id == aktiver_admin_id() || u_name == aktiver_admin()) {
      showNotification(tr("admin.users.notif_self_delete_err", lang), type = "error")
      return()
    }

    user_to_delete(list(user_id = u_id, username = u_name))

    bewertungs_count <- tryCatch({
      as.integer(dbGetQuery(db_con, "SELECT COUNT(*) AS n FROM user_ratings WHERE user_id = ?", params = list(u_id))$n[1])
    }, error = function(e) 0L)

    showModal(modalDialog(
      title = div(icon("trash", class = "me-2 text-danger"), tr("admin.users.modal_delete_title_id", lang, u_name, u_id)),
      size = "m",
      easyClose = TRUE,
      footer = tagList(
        modalButton(tr("common.cancel", lang)),
        actionButton(ns("btn_confirm_delete_user"), tr("admin.users.btn_confirm_delete", lang), class = "btn-danger")
      ),
      div(
        p(tags$strong(tr("admin.users.modal_delete_confirm_id", lang, u_name, u_id))),
        p(tr("admin.users.modal_delete_desc", lang), " ", tags$code("user_tokens"), "."),
        p(tags$small(class = "text-muted", tr("admin.users.modal_delete_hint", lang))),
        if (bewertungs_count > 0) {
          div(class = "alert alert-info py-2",
              icon("info-circle", class = "me-1"),
              tr("admin.users.modal_delete_ratings_info", lang, bewertungs_count, u_id)
          )
        } else {
          p(class = "text-muted small", tr("admin.users.modal_delete_no_ratings", lang))
        }
      )
    ))
  })

  observeEvent(input$btn_confirm_delete_user, {
    if (!is_admin_authorized()) return()
    lang <- get_lang()
    u_info <- user_to_delete()
    req(u_info)
    u_id <- as.integer(u_info$user_id)
    u_name <- as.character(u_info$username)

    if (u_id == aktiver_admin_id() || u_name == aktiver_admin()) {
      removeModal()
      showNotification(tr("admin.users.notif_self_delete_denied", lang), type = "error")
      return()
    }

    tryCatch({
      with_db_transaction(db_con, function(tx_con) {
        dbExecute(tx_con, "DELETE FROM user_ratings WHERE user_id = ?", params = list(u_id))
        dbExecute(tx_con, "DELETE FROM coding_training WHERE user_id = ?", params = list(u_id))
        dbExecute(tx_con, "DELETE FROM user_source_permissions WHERE user_id = ?", params = list(u_id))
        dbExecute(tx_con, "DELETE FROM user_coding_source_permissions WHERE user_id = ?", params = list(u_id))
        dbExecute(tx_con, "DELETE FROM user_scale_permissions WHERE user_id = ?", params = list(u_id))
        dbExecute(tx_con, "DELETE FROM user_tokens WHERE user_id = ?", params = list(u_id))
      })

      log_security_event(db_con, "user_deleted", actor_user = aktiver_admin(), target_user = u_name, details = paste0("user_id=", u_id))
      removeModal()
      user_table_trigger(user_table_trigger() + 1)
      showNotification(tr("admin.users.notif_deleted_id", lang, u_name, u_id), type = "warning")
    }, error = function(e) {
      showNotification(format_safe_ui_error(e, lang, "delete_user"), type = "error")
    })
  })

  invisible(NULL)
}
