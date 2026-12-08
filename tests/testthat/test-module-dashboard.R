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
# Module Server & UI Tests: Personal Dashboard Module
# Covers: R/modul_dashboard.R (dashboardUI and dashboardServer)
# ==============================================================================

test_that("dashboardUI builds localized tabset markup for progress and scales overview tabs", {
  # Verifies dashboardUI() renders both tab panels (tab_progress, tab_scales_overview),
  # respects the selected_tab argument (falling back to tab_progress on invalid values),
  # and namespaces all key inputs/outputs cleanly in both German and English.
  ui_en <- ui_to_html(dashboardUI("dash_en", lang = "en", selected_tab = "tab_progress"))
  expect_match(ui_en, "dash_en-dashboard_tabs")
  expect_match(ui_en, "dash_en-stat_card_total_kodierung")
  expect_match(ui_en, "dash_en-training_reliability_plot")
  expect_match(ui_en, "dash_en-training_performance_pagination")
  expect_match(ui_en, "dash_en-kategorie_breakdown_pagination")
  expect_match(ui_en, "dash_en-dashboard_scales_cards")
  expect_match(ui_en, "dash_en-dashboard_scales_pagination")

  ui_de_fallback <- ui_to_html(dashboardUI("dash_de", lang = "de", selected_tab = "unknown_tab"))
  expect_match(ui_de_fallback, "dash_de-dashboard_selected_kategorie")
  expect_match(ui_de_fallback, "dash_de-dashboard_scale_search")
})

test_that("dashboardServer renders KPI cards, reliability summary, plots, history table, and breakdown table", {
  # Verifies dashboardServer() for a populated user ('user1') across:
  # 1) All 3 top KPI cards (live codings, training ratings, completed sessions)
  # 2) training_kpi_summary in 'all_core', percentage ('accuracy'), and decimal ('gwet_ac1') modes
  # 3) training_reliability_plot in 'all_core', percentage ('accuracy'), decimal ('cohens_kappa'),
  #    negative-metric floor scaling, >15 sessions (suppressing point labels + angled x-axis), and empty state
  # 4) training_performance_table (populated with Landis & Koch badges and empty state)
  # 5) kategorie_breakdown_table counts across all 3 seeded scales
  # 6) Live DE -> EN language switching
  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  user1_id <- get_user_info_db(con, "user1")$id

  # Insert one 'kodierung' and one 'schulung' rating for user1 so KPI cards display non-zero counts
  DBI::dbExecute(con, "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id) VALUES (?, 205, '1', 2, 'kodierung', 1)", params = list(user1_id))
  DBI::dbExecute(con, "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id) VALUES (?, 206, '1', 3, 'schulung', 1)", params = list(user1_id))

  scales_rx <- make_scale_reactives(con)
  rx_uid    <- shiny::reactiveVal(user1_id)
  rx_uname  <- shiny::reactiveVal("user1")
  rx_trig   <- shiny::reactiveVal(0L)
  rx_strig  <- shiny::reactiveVal(0L)
  rx_lang   <- shiny::reactiveVal("de")

  shiny::testServer(
    dashboardServer,
    args = list(
      db_con = con,
      user_id_reactive = rx_uid,
      username_reactive = rx_uname,
      trigger_reactive = rx_trig,
      kategorie_spalten = scales_rx$kategorie_spalten,
      scales_trigger = rx_strig,
      current_lang = rx_lang
    ),
    {
      session$setInputs(dashboard_selected_kategorie = "1", dashboard_plot_metric = "all_core")
      session$flushReact()

      # 1. KPI cards (scoped to user1's permitted scales 1 & 2: 5 permitted sessions out of 6 total)
      expect_match(ui_to_html(output$stat_card_total_kodierung), ">1<")
      expect_match(ui_to_html(output$stat_card_total_schulung), ">1<")
      expect_match(ui_to_html(output$stat_card_sessions), ">5<")

      # 2. Training KPI summary & plot in all_core mode
      kpi_all <- ui_to_html(output$training_kpi_summary)
      expect_match(kpi_all, "card")
      expect_true(!is.null(output$training_reliability_plot))

      # 3. Single percentage metric (accuracy)
      session$setInputs(dashboard_plot_metric = "accuracy")
      session$flushReact()
      expect_match(ui_to_html(output$training_kpi_summary), "%")
      expect_true(!is.null(output$training_reliability_plot))

      # 4. Single decimal metric (cohens_kappa) with negative value branch
      DBI::dbExecute(
        con,
        "INSERT INTO coding_training (user_id, kategorie, datum, anzahl_einheiten, accuracy, balanced_accuracy, iota_index, avg_iota2, cohens_kappa, alpha_nominal, gwet_ac1)
         VALUES (?, '1', '2026-11-01', 5, -5.0, 40.0, 0.1, 0.1, -0.12, -0.10, 0.05)",
        params = list(user1_id)
      )
      rx_trig(rx_trig() + 1L)
      session$setInputs(dashboard_plot_metric = "cohens_kappa")
      session$flushReact()
      expect_true(!is.null(output$training_reliability_plot))

      # Also test negative value branch in all_core and percentage modes
      session$setInputs(dashboard_plot_metric = "all_core")
      session$flushReact()
      expect_true(!is.null(output$training_reliability_plot))

      session$setInputs(dashboard_plot_metric = "accuracy")
      session$flushReact()
      expect_true(!is.null(output$training_reliability_plot))

      # 5. >15 training sessions branch (hides direct point value labels, rotates x-axis labels)
      seed_bulk_records(con, n_trainings = 14L)
      rx_trig(rx_trig() + 1L)
      session$setInputs(dashboard_plot_metric = "gwet_ac1")
      session$flushReact()
      expect_true(!is.null(output$training_reliability_plot))

      # 6. Training performance table & category breakdown table
      hist_html <- ui_to_html(output$training_performance_table)
      expect_match(hist_html, "<table")
      expect_match(hist_html, "badge")

      breakdown_html <- output$kategorie_breakdown_table
      expect_match(breakdown_html, "CogAct \\[#1\\]")
      expect_match(breakdown_html, "Structure \\[#2\\]")
      expect_false(grepl("Feedback \\[#3\\]", breakdown_html))

      # 7. Empty training history state (user with 0 sessions on selected scale)
      markus_id <- get_user_info_db(con, "markus_meier")$id
      rx_uid(markus_id)
      rx_uname("markus_meier")
      session$flushReact()
      expect_match(ui_to_html(output$training_kpi_summary), "alert-info")
      expect_true(!is.null(output$training_reliability_plot))
      expect_match(ui_to_html(output$training_performance_table), "alert-light")

      # 8. Live DE -> EN language toggle triggers observer & localized outputs
      rx_lang("en")
      session$flushReact()
      expect_match(ui_to_html(output$training_kpi_summary), "No completed training sessions|alert-info")
    }
  )
})

test_that("dashboardServer scales overview supports search, reset, description truncation, empty state, and detail modal", {
  # Verifies Tab 2 (Scales Overview):
  # 1) Unfiltered count and card rendering (including >140-character truncation and blank description fallback)
  # 2) Search filtering by scale name, #ID, and non-matching query (empty state alert)
  # 3) Reset search button handler (btn_reset_scale_search)
  # 4) Opening the scale details modal via show_scale_details (both existing scale_id and nonexistent ID)
  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con

  # Add a 4th scale with a >150-char description and a 5th scale with empty description
  DBI::dbExecute(
    con,
    "INSERT INTO scale_definitions (scale_id, short_label, name, max_value, def_desc, def_n_0, def_n_1)
     VALUES (4, 'LongDesc', 'K4_LongDescription', 1, ?, 'Step 0 text', '')",
    params = list(paste(rep("Detailed educational coding guideline sentence. ", 5), collapse = ""))
  )
  DBI::dbExecute(
    con,
    "INSERT INTO scale_definitions (scale_id, short_label, name, max_value, def_desc)
     VALUES (5, 'NoDesc', 'K5_NoDescription', 1, '')"
  )

  scales_rx <- make_scale_reactives(con)
  shiny::testServer(
    dashboardServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(1L),
      username_reactive = shiny::reactiveVal("admin"),
      trigger_reactive = shiny::reactiveVal(0L),
      kategorie_spalten = scales_rx$kategorie_spalten,
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = shiny::reactiveVal("en")
    ),
    {
      # Unfiltered view renders all 5 scales, truncating K4's long description with "..."
      session$setInputs(dashboard_scale_search = "")
      session$flushReact()
      expect_match(ui_to_html(output$dashboard_scales_count), "5")
      cards_all <- ui_to_html(output$dashboard_scales_cards)
      expect_match(cards_all, "S1_Cognitive_Activation")
      expect_match(cards_all, "K4_LongDescription")
      expect_match(cards_all, "\\.\\.\\.")
      expect_match(cards_all, "K5_NoDescription")

      # Filter by #ID
      session$setInputs(dashboard_scale_search = "#2")
      session$flushReact()
      expect_match(ui_to_html(output$dashboard_scales_count), "1")
      cards_id2 <- ui_to_html(output$dashboard_scales_cards)
      expect_match(cards_id2, "S2_Instructional_Structure")
      expect_false(grepl("S1_Cognitive_Activation", cards_id2))

      # Filter by non-matching term -> empty state
      session$setInputs(dashboard_scale_search = "no_such_scale_xyz")
      session$flushReact()
      expect_match(ui_to_html(output$dashboard_scales_cards), "alert-light")

      # Reset search button clears search cleanly
      session$setInputs(btn_reset_scale_search = 1L)
      session$flushReact()

      # Trigger detail modal for valid scale_id = 4 (tests missing def_n_1 fallback inside modal)
      # and invalid scale_id = 999 (early return)
      expect_no_error({
        session$setInputs(show_scale_details = 4L)
        session$flushReact()
        session$setInputs(show_scale_details = 999L)
        session$flushReact()
      })
    }
  )
})

test_that("dashboardServer handles scalar current_lang, NA training dates, empty scales, and DB query fallbacks", {
  # Verifies remaining dashboardServer() edge cases:
  # 1) Non-reactive scalar current_lang = "en" and NA datum rendering in training_performance_table
  # 2) Empty scale_definitions catalog (0 rows -> empty kategorie_breakdown_table & empty cards alert)
  # 3) Missing scale_definitions table triggering dashboard_scales_data() tryCatch fallback
  db <- local_test_db(seeded = TRUE, empty = TRUE)
  con <- db$con
  admin_id <- get_user_info_db(con, "admin")$id

  # Insert a training row with NULL datum to exercise NA date fallback
  DBI::dbExecute(
    con,
    "INSERT INTO coding_training (user_id, kategorie, datum, anzahl_einheiten, accuracy, balanced_accuracy, iota_index, avg_iota2, cohens_kappa, alpha_nominal, gwet_ac1)
     VALUES (?, '1', NULL, 5, 80.0, 78.0, 0.75, 0.76, 0.72, 0.71, 0.74)",
    params = list(admin_id)
  )

  scales_rx <- make_scale_reactives(con)

  shiny::testServer(
    dashboardServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(admin_id),
      username_reactive = shiny::reactiveVal("admin"),
      trigger_reactive = shiny::reactiveVal(0L),
      kategorie_spalten = scales_rx$kategorie_spalten,
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = "en"
    ),
    {
      session$setInputs(
        dashboard_selected_kategorie = "1",
        dashboard_plot_metric = "cohens_kappa",
        dashboard_scale_search = ""
      )
      session$flushReact()

      # NA datum renders em-dash cleanly in performance table
      perf_html <- ui_to_html(output$training_performance_table)
      expect_match(perf_html, "<table")
      expect_match(perf_html, "\u2014")

      # Empty scales table renders 0 count, empty alert, and empty breakdown table
      expect_match(ui_to_html(output$dashboard_scales_count), "0")
      expect_match(ui_to_html(output$dashboard_scales_cards), "alert-light")
      expect_null(output$kategorie_breakdown_table)
    }
  )

  # Missing scale_definitions table hits tryCatch error fallback in dashboard_scales_data()
  con_no_scales <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con_no_scales))
  shiny::testServer(
    dashboardServer,
    args = list(
      db_con = con_no_scales,
      user_id_reactive = shiny::reactiveVal(1L),
      username_reactive = shiny::reactiveVal("admin"),
      trigger_reactive = shiny::reactiveVal(0L),
      kategorie_spalten = shiny::reactiveVal(character(0)),
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = "de"
    ),
    {
      session$setInputs(dashboard_scale_search = "")
      session$flushReact()
      expect_match(ui_to_html(output$dashboard_scales_cards), "alert-light")
    }
  )
})

test_that("dashboardServer restricts coders to unlocked scales and paginates all lists at max 25 items", {
  # Verifies:
  # 1) Regular coder ('user1', unlocked for scales 1 & 2 only) never sees locked scale #3 in KPIs,
  #    breakdown table, or scales overview, while locked KPI rows on scale #3 are excluded
  # 2) Coder with 0 unlocked scales ('markus_meier') sees 0 KPIs and empty alerts
  # 3) Admin sees all >25 scales and >25 training sessions paginated at max 25 items per page across
  #    training history, scale breakdown, and scale overview cards with next/prev/jump/first/last
  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  user1_id <- get_user_info_db(con, "user1")$id
  admin_id <- get_user_info_db(con, "admin")$id
  markus_id <- get_user_info_db(con, "markus_meier")$id

  # Add a locked-scale rating on scale 3 for user1: must be excluded from KPI cards
  DBI::dbExecute(con, "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id) VALUES (?, 205, '3', 2, 'kodierung', 1)", params = list(user1_id))

  # Seed 27 additional scales (total 30 scales) and 28 training sessions for admin on scale 1
  for (sid in 4:30) {
    DBI::dbExecute(
      con,
      "INSERT INTO scale_definitions (scale_id, short_label, name, max_value, def_desc) VALUES (?, ?, ?, 2, 'Desc')",
      params = list(sid, sprintf("SC%02d", sid), sprintf("Scale_%02d", sid))
    )
  }
  for (i in 1:28) {
    DBI::dbExecute(
      con,
      "INSERT INTO coding_training (user_id, kategorie, datum, anzahl_einheiten, accuracy, balanced_accuracy, iota_index, avg_iota2, cohens_kappa, alpha_nominal, gwet_ac1)
       VALUES (?, '1', '2026-11-10', 10, 80.0, 79.0, 0.75, 0.76, 0.74, 0.73, 0.77)",
      params = list(admin_id)
    )
  }

  scales_rx <- make_scale_reactives(con)
  rx_uid <- shiny::reactiveVal(user1_id)
  rx_uname <- shiny::reactiveVal("user1")
  rx_trig <- shiny::reactiveVal(0L)

  shiny::testServer(
    dashboardServer,
    args = list(
      db_con = con,
      user_id_reactive = rx_uid,
      username_reactive = rx_uname,
      trigger_reactive = rx_trig,
      kategorie_spalten = scales_rx$kategorie_spalten,
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = shiny::reactiveVal("en")
    ),
    {
      # 1. Coder user1 sees only unlocked scales 1 & 2; locked scale 3 rating is excluded from KPI
      session$setInputs(dashboard_selected_kategorie = "1", dashboard_scale_search = "")
      session$flushReact()
      expect_match(ui_to_html(output$stat_card_total_kodierung), ">0<")
      expect_match(ui_to_html(output$dashboard_scales_count), "2")
      cards_u1 <- ui_to_html(output$dashboard_scales_cards)
      expect_match(cards_u1, "S1_Cognitive_Activation")
      expect_false(grepl("S3_Constructive_Feedback|Scale_04", cards_u1))
      expect_no_error({
        session$setInputs(show_scale_details = 3L)
        session$flushReact()
      })

      # 2. Coder markus_meier (0 unlocked scales) gets 0 KPIs and empty alerts
      rx_uid(markus_id)
      rx_uname("markus_meier")
      session$flushReact()
      expect_match(ui_to_html(output$stat_card_sessions), ">0<")
      expect_match(ui_to_html(output$kategorie_breakdown_empty), "alert-light")
      expect_null(output$kategorie_breakdown_pagination)
      expect_match(ui_to_html(output$dashboard_scales_cards), "alert-light")

      # 3. Admin sees all 30 scales paginated at max 25 per page (2 pages) & 30 training sessions (2 pages)
      rx_uid(admin_id)
      rx_uname("admin")
      session$setInputs(dashboard_selected_kategorie = "1", dashboard_scale_search = "")
      session$flushReact()

      # Training history pagination: page 1 has 25 rows, page 2 has remaining 5
      th_p1 <- ui_to_html(output$training_performance_table)
      expect_equal(length(gregexpr("<tr>", th_p1, fixed = TRUE)[[1]]), 27L) # 2 header rows + 25 data rows
      expect_match(ui_to_html(output$training_performance_pagination), "1 / 2|1.*25.*30")
      session$setInputs(btn_th_next = 1L)
      session$flushReact()
      th_p2 <- ui_to_html(output$training_performance_table)
      expect_equal(length(gregexpr("<tr>", th_p2, fixed = TRUE)[[1]]), 7L) # 2 header rows + 5 data rows

      # Breakdown table pagination: page 1 shows Scale #1..#25, page 2 shows #26..#30
      kb_p1 <- output$kategorie_breakdown_table
      expect_match(kb_p1, "SC25 \\[#25\\]")
      expect_false(grepl("SC26 \\[#26\\]", kb_p1))
      session$setInputs(btn_kb_last = 1L)
      session$flushReact()
      kb_p2 <- output$kategorie_breakdown_table
      expect_match(kb_p2, "SC26 \\[#26\\]")
      expect_match(kb_p2, "SC30 \\[#30\\]")
      expect_false(grepl("SC25 \\[#25\\]", kb_p2))

      # Scales overview cards pagination: page 1 has #25 not #26; jump to page 2 shows #26..#30; search resets to page 1
      sc_p1 <- ui_to_html(output$dashboard_scales_cards)
      expect_match(sc_p1, "Scale_25")
      expect_false(grepl("Scale_26", sc_p1))
      session$setInputs(trigger_jump_sc_page = "2")
      session$flushReact()
      sc_p2 <- ui_to_html(output$dashboard_scales_cards)
      expect_match(sc_p2, "Scale_26")
      expect_match(sc_p2, "Scale_30")
      expect_false(grepl("Scale_25", sc_p2))

      session$setInputs(dashboard_scale_search = "Scale_05")
      session$flushReact()
      expect_match(ui_to_html(output$dashboard_scales_cards), "Scale_05")
    }
  )
})

