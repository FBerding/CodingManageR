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
# Module Server & UI Tests: Coding Training & Calibration Module
# Covers: R/modul_training.R (schulungUI and schulungServer)
# ==============================================================================

test_that("schulungUI renders namespaced dynamic container", {
  # Verifies schulungUI() produces the expected namespaced uiOutput container.
  html <- ui_to_html(schulungUI("train_mod"))
  expect_match(html, "train_mod-schulungs_bereich")
})

test_that("schulungServer runs complete stratified training workflow, persists metrics, and exports CSV", {
  # End-to-end server test of schulungServer() covering:
  # 1) Initial configuration screen & dynamic minimum units calculation (max_value + 1)
  # 2) Error path when starting training on a scale with 0 gold-standard cases
  # 3) Starting a stratified training session on S2_Instructional_Structure (max_value = 3, 4 units)
  # 4) Inspecting active case text, stage definition (wert_definition), and abort flow (back_to_config_btn)
  # 5) Completing all 4 training items via naechster_fall_btn, verifying:
  #    - 4 'schulung' rows written to user_ratings
  #    - 1 reliability summary row written to coding_training
  #    - trigger_parent incremented
  #    - external_metrics_panel renders computed aifeducation metrics
  #    - session_summary_table renders 4 rows with localized columns
  #    - download_session_csv writes a valid semicolon-delimited UTF-8 CSV with 7 columns
  # 6) Restarting training resets reactive state cleanly
  testthat::skip_if_not_installed("aifeducation")

  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  seed_full_gold_standards(con, scale_id = 2L, max_value = 3L)

  # Insert an extra scale #4 with NO gold standards to test empty-pool error notification
  DBI::dbExecute(
    con,
    "INSERT INTO scale_definitions (scale_id, short_label, name, max_value, def_desc)
     VALUES (4, 'EmptyScale', 'K4_EmptyScale', 2, 'Scale without gold standards')"
  )

  user1_id <- get_user_info_db(con, "user1")$id
  scales_rx <- make_scale_reactives(con)
  rx_trig   <- shiny::reactiveVal(0L)
  rx_strig  <- shiny::reactiveVal(0L)
  rx_lang   <- shiny::reactiveVal("en")

  shiny::testServer(
    schulungServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(user1_id),
      username_reactive = shiny::reactiveVal("user1"),
      kategorie_spalten = scales_rx$kategorie_spalten,
      kategorien_liste = scales_rx$kategorien_liste,
      trigger_parent = rx_trig,
      scales_trigger = rx_strig,
      current_lang = rx_lang
    ),
    {
      # 1. Config UI renders before start
      session$setInputs(gewaehlte_kategorie = "2")
      session$flushReact()
      expect_false(schulung_gestartet())
      expect_equal(max_bewertung_wert(), 3L)
      expect_match(ui_to_html(output$schulungs_bereich), "start_schulung_btn")
      expect_match(ui_to_html(output$dynamischer_einheiten_input), "min=\"4\"")

      # 2. Starting on scale #4 (no gold standards) keeps schulung_gestartet == FALSE
      session$setInputs(gewaehlte_kategorie = "4", kodiereinheiten = 3L)
      session$setInputs(start_schulung_btn = 1L)
      session$flushReact()
      expect_false(schulung_gestartet())

      # 3. Start valid training on scale #2 with 4 units (covering levels 0..3)
      session$setInputs(gewaehlte_kategorie = "2", kodiereinheiten = 4L)
      session$setInputs(start_schulung_btn = 2L)
      session$flushReact()

      expect_true(schulung_gestartet())
      expect_false(schulung_abgeschlossen())
      expect_equal(nrow(fall_pool()), 4L)
      expect_equal(nrow(aktueller_fall()), 1L)

      # Verify active case UI and stage definition output
      session$setInputs(bewertung_slider = 2L)
      session$flushReact()
      expect_match(ui_to_html(output$schulungs_bereich), "naechster_fall_btn")
      expect_true(nzchar(output$wert_definition))

      # Verify abort button returns to config cleanly
      session$setInputs(back_to_config_btn = 1L)
      session$flushReact()
      expect_false(schulung_gestartet())
      expect_null(aktueller_fall())

      # 4. Restart and complete all 4 items
      before_ratings   <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM user_ratings WHERE typ = 'schulung'")$n[1]
      before_trainings <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM coding_training")$n[1]
      before_trig      <- rx_trig()

      session$setInputs(gewaehlte_kategorie = "2", kodiereinheiten = 4L)
      session$setInputs(start_schulung_btn = 3L)
      session$flushReact()

      for (step in 1:4) {
        session$setInputs(bewertung_slider = (step - 1L) %% 4L)
        session$setInputs(naechster_fall_btn = step)
        session$flushReact()
      }

      expect_true(schulung_abgeschlossen())
      expect_equal(rx_trig(), before_trig + 1L)

      after_ratings   <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM user_ratings WHERE typ = 'schulung'")$n[1]
      after_trainings <- DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM coding_training")$n[1]
      expect_equal(after_ratings, before_ratings + 4L)
      expect_equal(after_trainings, before_trainings + 1L)

      # 5. Completed summary screen, aifeducation metrics panel, summary table, and CSV downloadHandler
      expect_match(ui_to_html(output$schulungs_bereich), "restart_schulung_btn")
      metrics_html <- ui_to_html(output$external_metrics_panel)
      expect_match(metrics_html, "<code>")
      expect_match(metrics_html, "%")

      expect_match(output$session_summary_table, "<table")

      csv_file <- output$download_session_csv
      expect_true(file.exists(csv_file))
      dl_df <- utils::read.table(csv_file, sep = ";", dec = ",", header = TRUE, check.names = FALSE, fileEncoding = "UTF-8")
      expect_equal(nrow(dl_df), 4L)
      expect_equal(ncol(dl_df), 9L)
      expect_true(all(c(tr("training.col_source_full", "en"), tr("training.col_license", "en")) %in% colnames(dl_df)))

      # 6. Restart button resets back to config screen
      session$setInputs(restart_schulung_btn = 1L)
      session$flushReact()
      expect_false(schulung_gestartet())
      expect_false(schulung_abgeschlossen())
      expect_equal(zaehler(), 0L)
    }
  )
})

test_that("schulungServer examples modal displays reference cases, handles empty levels, and cycles via skip", {
  # Verifies the reference Examples modal inside schulungServer():
  # 1) Opening from config screen (btn_beispiele_config) and active screen (btn_beispiele)
  # 2) modal_stufen_selector adapts choices to the selected scale's max_value
  # 3) modal_beispiel_content renders a gold_standard/kodierung case with source citation when available,
  #    and renders a warning alert when no example exists for a given scale level
  # 4) btn_anderes_beispiel increments beispiel_offset to cycle examples
  # 5) external_metrics_panel renders a warning alert when <2 training ratings exist
  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  scales_rx <- make_scale_reactives(con)

  shiny::testServer(
    schulungServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(1L),
      username_reactive = shiny::reactiveVal("admin"),
      kategorie_spalten = scales_rx$kategorie_spalten,
      kategorien_liste = scales_rx$kategorien_liste,
      trigger_parent = shiny::reactiveVal(0L),
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = shiny::reactiveVal("de")
    ),
    {
      # Fewer than 2 training ratings -> external_metrics_panel shows warning alert
      session$setInputs(gewaehlte_kategorie = "1")
      ziel_einheiten(4L)
      session$flushReact()
      expect_match(ui_to_html(output$external_metrics_panel), "alert-warning")

      # Open examples modal from config and active buttons
      expect_no_error({
        session$setInputs(btn_beispiele_config = 1L)
        session$setInputs(btn_beispiele = 1L)
        session$flushReact()
      })

      # Scale 1 has gold_standard ratings for levels 2, 3, 4; level 0 has none (only 'field' ratings)
      session$setInputs(modal_beispiel_kategorie = "1")
      session$flushReact()
      expect_match(ui_to_html(output$modal_stufen_selector), "modal_gewaehlte_stufe")

      # Populated gold_standard level (level 3 on scale 1 -> texts 101, 104)
      session$setInputs(modal_gewaehlte_stufe = "3")
      session$flushReact()
      ex_ok <- ui_to_html(output$modal_beispiel_content)
      expect_match(ex_ok, "bg-warning|bg-primary")
      expect_match(ex_ok, "Example1|Example2")

      # Empty level (level 0 on scale 1 has no gold_standard/kodierung ratings)
      session$setInputs(modal_gewaehlte_stufe = "0")
      session$flushReact()
      expect_match(ui_to_html(output$modal_beispiel_content), "alert-warning")

      # Skip button increments offset
      prev_off <- beispiel_offset()
      session$setInputs(btn_anderes_beispiel = 1L)
      session$flushReact()
      expect_equal(beispiel_offset(), prev_off + 1L)
    }
  )
})

test_that("schulungServer handles rest-pool backfill, empty descriptions, scalar language, and non-gold source-free examples", {
  # Verifies remaining schulungServer() edge cases:
  # 1) Non-reactive scalar current_lang = "en"
  # 2) Starting training with kodiereinheiten > max_value + 1 (e.g., 6 units on max_value = 3)
  #    exercises the secondary rest_faelle backfill SQL query & rbind()
  # 3) Scale with empty def_desc and empty def_n_0 triggers no-description fallbacks
  # 4) Examples modal displaying a 'kodierung' (non-gold) rating on canonical DB (source_id = 1)
  #    and a source-free text (source_id = NULL) in an isolated legacy SQLite DB
  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  seed_full_gold_standards(con, scale_id = 2L, max_value = 3L)

  # Scale #5 with empty def_desc / empty def_n_0 + a canonical text (source_id = 1) with 'kodierung' rating
  DBI::dbExecute(
    con,
    "INSERT INTO scale_definitions (scale_id, short_label, name, max_value, def_desc, def_n_0, def_n_1)
     VALUES (5, 'Bare', 'K5_BareScale', 1, '', '', 'Present')"
  )
  DBI::dbExecute(con, "INSERT INTO texts (text_id, text, source_id) VALUES (950, 'Training kodierung example case.', 1)")
  DBI::dbExecute(
    con,
    "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id)
     VALUES (1, 950, '5', 1, 'kodierung', 1)"
  )

  scales_rx <- make_scale_reactives(con)

  shiny::testServer(
    schulungServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(1L),
      username_reactive = shiny::reactiveVal("admin"),
      kategorie_spalten = scales_rx$kategorie_spalten,
      kategorien_liste = scales_rx$kategorien_liste,
      trigger_parent = shiny::reactiveVal(0L),
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = "en"
    ),
    {
      # 1. Start session with 6 units on scale #2 (max_value = 3 -> 4 forced + 2 rest_faelle)
      session$setInputs(gewaehlte_kategorie = "2", kodiereinheiten = 6L)
      session$setInputs(start_schulung_btn = 1L)
      session$flushReact()
      expect_true(schulung_gestartet())
      expect_equal(nrow(fall_pool()), 6L)

      # Abort back to config
      session$setInputs(back_to_config_btn = 1L)
      session$flushReact()

      # 2. Scale #5 has empty def_desc and empty def_n_0
      session$setInputs(gewaehlte_kategorie = "5", kodiereinheiten = 2L)
      session$setInputs(start_schulung_btn = 2L)
      session$flushReact()
      expect_true(schulung_gestartet())
      expect_equal(beschreibung_text(), "")
      expect_match(ui_to_html(output$schulungs_bereich), "cm-case-text")
      session$setInputs(bewertung_slider = 0L)
      session$flushReact()
      expect_true(nzchar(output$wert_definition))

      # 3. Examples modal for scale #5 level 1: 'kodierung' badge (bg-primary) with assigned source
      session$setInputs(modal_beispiel_kategorie = "5", modal_gewaehlte_stufe = "1")
      session$flushReact()
      ex_html <- ui_to_html(output$modal_beispiel_content)
      expect_match(ex_html, "bg-primary")
      expect_match(ex_html, "Training kodierung example case")
      expect_match(ex_html, "text-primary")
    }
  )

  # 4. Isolated legacy SQLite DB (nullable texts.source_id) -> covers no_source_assigned fallback
  con_legacy <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con_legacy))
  DBI::dbExecute(con_legacy, "CREATE TABLE user_tokens (user_id INT, username TEXT, token TEXT, permissions TEXT, is_active INT);")
  DBI::dbExecute(con_legacy, "CREATE TABLE sources (source_id INT, Kurzreferenz TEXT, Referenz TEXT, Lizenz TEXT);")
  DBI::dbExecute(con_legacy, "CREATE TABLE texts (text_id INT, text TEXT, source_id INT);")
  DBI::dbExecute(con_legacy, "CREATE TABLE scale_definitions (scale_id INT, short_label TEXT, name TEXT, max_value INT, def_desc TEXT, def_n_0 TEXT, def_n_1 TEXT);")
  DBI::dbExecute(con_legacy, "CREATE TABLE user_ratings (rating_id INT, user_id INT, text_id INT, kategorie TEXT, bewertung INT, typ TEXT, source_id INT);")
  DBI::dbExecute(con_legacy, "INSERT INTO user_tokens VALUES (1, 'admin', 'pw', 'admin', 1);")
  DBI::dbExecute(con_legacy, "INSERT INTO scale_definitions VALUES (1, 'Leg', 'K1_Legacy', 1, '', '', 'Present');")
  DBI::dbExecute(con_legacy, "INSERT INTO texts VALUES (951, 'Source-free training example case.', NULL);")
  DBI::dbExecute(con_legacy, "INSERT INTO user_ratings VALUES (1, 1, 951, '1', 1, 'kodierung', NULL);")

  leg_scales_rx <- make_scale_reactives(con_legacy)
  shiny::testServer(
    schulungServer,
    args = list(
      db_con = con_legacy,
      user_id_reactive = shiny::reactiveVal(1L),
      username_reactive = shiny::reactiveVal("admin"),
      kategorie_spalten = leg_scales_rx$kategorie_spalten,
      kategorien_liste = leg_scales_rx$kategorien_liste,
      trigger_parent = shiny::reactiveVal(0L),
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = "en"
    ),
    {
      session$setInputs(modal_beispiel_kategorie = "1", modal_gewaehlte_stufe = "1")
      session$flushReact()
      leg_ex_html <- ui_to_html(output$modal_beispiel_content)
      expect_match(leg_ex_html, "bg-primary")
      expect_match(leg_ex_html, "Source-free training example case")
      expect_match(leg_ex_html, "text-muted")
    }
  )
})

test_that("schulungServer preserves all coded texts in training and exports full unredacted case texts in CSV downloads", {
  # Verifies that:
  # 1) Non-admin user1 (permitted only for sources 1 and 2, NOT source 3) still trains on
  #    coded texts from source 3 during interactive training sessions.
  # 2) In download_session_csv, non-admin user1 receives full unredacted case texts for all
  #    trained cases (both source 1 and source 3), along with citations, licenses, ratings,
  #    and gold-standard values.
  # 3) Admin users likewise receive full unredacted texts for all sources in download_session_csv.
  testthat::skip_if_not_installed("aifeducation")

  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con

  # Create dedicated scale #6 with exactly 2 coded cases:
  # - text 960 from source 1 (permitted for user1)
  # - text 961 from source 3 (NOT in user1's live-coding source permissions)
  DBI::dbExecute(
    con,
    "INSERT INTO scale_definitions (scale_id, short_label, name, max_value, def_desc, def_n_0, def_n_1)
     VALUES (6, 'LicChk', 'K6_LicenseCheck', 1, 'Check download text permissions', 'Absent', 'Present')"
  )
  DBI::dbExecute(con, "INSERT INTO texts (text_id, text, source_id) VALUES (960, 'Permitted source 1 training case.', 1)")
  DBI::dbExecute(con, "INSERT INTO texts (text_id, text, source_id) VALUES (961, 'Restricted source 3 training case.', 3)")
  DBI::dbExecute(
    con,
    "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id)
     VALUES (1, 960, '6', 0, 'gold_standard', 1), (1, 961, '6', 1, 'gold_standard', 3)"
  )

  scales_rx <- make_scale_reactives(con)
  user1_id <- get_user_info_db(con, "user1")$id
  admin_id <- get_user_info_db(con, "admin")$id

  # 1 & 2: Non-admin user1 trains on both source 1 & source 3 and receives full texts in CSV
  shiny::testServer(
    schulungServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(user1_id),
      username_reactive = shiny::reactiveVal("user1"),
      kategorie_spalten = scales_rx$kategorie_spalten,
      kategorien_liste = scales_rx$kategorien_liste,
      trigger_parent = shiny::reactiveVal(0L),
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = shiny::reactiveVal("en")
    ),
    {
      session$setInputs(gewaehlte_kategorie = "6", kodiereinheiten = 2L)
      session$setInputs(start_schulung_btn = 1L)
      session$flushReact()

      pool_df <- fall_pool()
      expect_equal(nrow(pool_df), 2L)
      expect_true(all(c(960L, 961L) %in% as.integer(pool_df$text_id)))
      expect_true(3L %in% as.integer(pool_df$source_id))

      for (step in 1:2) {
        session$setInputs(bewertung_slider = step - 1L)
        session$setInputs(naechster_fall_btn = step)
        session$flushReact()
      }
      expect_true(schulung_abgeschlossen())

      csv_u1 <- output$download_session_csv
      df_u1 <- utils::read.table(csv_u1, sep = ";", dec = ",", header = TRUE, check.names = FALSE, fileEncoding = "UTF-8")
      expect_equal(nrow(df_u1), 2L)
      expect_equal(ncol(df_u1), 9L)

      id_col  <- tr("training.col_text_id", "en")
      txt_col <- tr("coding.text_content", "en")
      lic_col <- tr("training.col_license", "en")

      row_960 <- df_u1[as.integer(df_u1[[id_col]]) == 960L, , drop = FALSE]
      row_961 <- df_u1[as.integer(df_u1[[id_col]]) == 961L, , drop = FALSE]

      expect_equal(as.character(row_960[[txt_col]]), "Permitted source 1 training case.")
      expect_equal(as.character(row_961[[txt_col]]), "Restricted source 3 training case.")
      expect_true(nzchar(as.character(row_961[[lic_col]])))
    }
  )

  # 3: Admin receives full unredacted text for both source 1 and source 3 in CSV
  shiny::testServer(
    schulungServer,
    args = list(
      db_con = con,
      user_id_reactive = shiny::reactiveVal(admin_id),
      username_reactive = shiny::reactiveVal("admin"),
      kategorie_spalten = scales_rx$kategorie_spalten,
      kategorien_liste = scales_rx$kategorien_liste,
      trigger_parent = shiny::reactiveVal(0L),
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = shiny::reactiveVal("en")
    ),
    {
      session$setInputs(gewaehlte_kategorie = "6", kodiereinheiten = 2L)
      session$setInputs(start_schulung_btn = 1L)
      session$flushReact()

      for (step in 1:2) {
        session$setInputs(bewertung_slider = step - 1L)
        session$setInputs(naechster_fall_btn = step)
        session$flushReact()
      }
      expect_true(schulung_abgeschlossen())

      csv_adm <- output$download_session_csv
      df_adm <- utils::read.table(csv_adm, sep = ";", dec = ",", header = TRUE, check.names = FALSE, fileEncoding = "UTF-8")
      id_col  <- tr("training.col_text_id", "en")
      txt_col <- tr("coding.text_content", "en")

      row_961_adm <- df_adm[as.integer(df_adm[[id_col]]) == 961L, , drop = FALSE]
      expect_equal(as.character(row_961_adm[[txt_col]]), "Restricted source 3 training case.")
    }
  )
})



