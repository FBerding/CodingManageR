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
# Unit, Database Integration & Shiny Module Tests: Reliability Sessions
# Covers: R/utils_reliability_sessions*.R and R/modul_reliability_sessions*.R
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. Psychometric Engine: Multi-Rater & Pairwise Reliability
# ------------------------------------------------------------------------------

test_that("compute_multirater_reliability returns NULL for < 2 raters and computes exact metrics for K >= 2", {
  # 0 raters / NULL / 1 rater -> strictly NULL
  expect_null(compute_multirater_reliability(NULL, max_val = 2L))
  expect_null(compute_multirater_reliability(matrix(numeric(0), nrow = 0, ncol = 0), max_val = 2L))
  expect_null(compute_multirater_reliability(matrix(c(0, 1, 2, 1), nrow = 4, ncol = 1), max_val = 2L))

  # 2 raters, 0 overlapping items -> NULL
  disjoint_mat <- matrix(c(0, 1, NA, NA, NA, NA, 0, 1), nrow = 4, ncol = 2)
  expect_null(compute_multirater_reliability(disjoint_mat, max_val = 2L))

  # 2 raters with perfect agreement across 6 items
  perf_mat <- matrix(c(0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2), nrow = 6, ncol = 2)
  res_perf <- compute_multirater_reliability(perf_mat, max_val = 2L)
  expect_type(res_perf, "list")
  expect_equal(res_perf$n_raters, 2L)
  expect_equal(res_perf$n_complete_raters, 2L)
  expect_equal(res_perf$n_common_items, 6L)
  expect_equal(res_perf$agreement_pct, 100.0)
  expect_equal(res_perf$fleiss_kappa, 1.0)
  expect_equal(res_perf$alpha_nominal, 1.0)
  expect_equal(res_perf$alpha_ordinal, 1.0)
  expect_equal(res_perf$gwet_ac1, 1.0)
  expect_equal(res_perf$gwet_ac2_quadratic, 1.0)
  expect_equal(res_perf$kendall_w, 1.0)

  # 3 raters with partial disagreement and one missing value (NA)
  mat_3 <- cbind(
    c(0, 1, 2, 0, 1, 2, 1, 0),
    c(0, 1, 2, 0, 2, 2, 1, 0),
    c(0, 1, 1, 0, 1, 2, NA, 0)
  )
  res_3 <- compute_multirater_reliability(mat_3, max_val = 2L)
  expect_type(res_3, "list")
  expect_equal(res_3$n_raters, 3L)
  expect_equal(res_3$n_complete_raters, 2L)
  expect_equal(res_3$n_common_items, 8L)
  expect_gt(res_3$agreement_pct, 50.0)
  expect_lt(res_3$agreement_pct, 100.0)
  expect_true(is.finite(res_3$fleiss_kappa))
  expect_true(is.finite(res_3$alpha_nominal))
  expect_true(is.finite(res_3$alpha_ordinal))
  expect_true(is.finite(res_3$gwet_ac1))
  expect_true(is.finite(res_3$gwet_ac2_quadratic))
  expect_true(is.finite(res_3$kendall_w))

  # Degenerate constant single-category ratings must never throw
  const_mat <- matrix(rep(1, 10), nrow = 5, ncol = 2)
  res_const <- compute_multirater_reliability(const_mat, max_val = 2L)
  expect_type(res_const, "list")
  expect_equal(res_const$agreement_pct, 100.0)
  expect_equal(res_const$gwet_ac1, 1.0)
})

test_that("compute_pairwise_reliability produces C(K, 2) ordered pairs and empty df for < 2 raters", {
  expect_equal(nrow(compute_pairwise_reliability(NULL, max_val = 2L)), 0L)
  expect_equal(nrow(compute_pairwise_reliability(matrix(c(0, 1, 2), ncol = 1), max_val = 2L)), 0L)

  mat_3 <- cbind(
    c(0, 1, 2, 0, 1, 2),
    c(0, 1, 2, 0, 1, 2),
    c(0, 1, 1, 0, 2, 2)
  )
  pw <- compute_pairwise_reliability(mat_3, max_val = 2L, user_ids = c(10L, 20L, 30L))
  expect_s3_class(pw, "data.frame")
  expect_equal(nrow(pw), 3L)
  expect_equal(pw$user_id_1, c(10L, 10L, 20L))
  expect_equal(pw$user_id_2, c(20L, 30L, 30L))
  expect_equal(pw$n_common_items, c(6L, 6L, 6L))

  # Pair (10, 20) has identical ratings -> 100% agreement
  expect_equal(pw$agreement_pct[1], 100.0)
  expect_lt(pw$agreement_pct[2], 100.0)
  expect_equal(pw$agreement_pct[2], pw$agreement_pct[3])
})

# ------------------------------------------------------------------------------
# 2. DB Integration: Zero Gold Standards, Frozen Texts, < 2 Rater Rule, Blind Coding
# ------------------------------------------------------------------------------

test_that("reliability sessions operate with zero prior codings/gold standards, freeze identical texts, and strictly hide metrics for < 2 raters", {
  db <- local_test_db(seeded = TRUE, empty = FALSE, use_pool = FALSE)
  con <- db$con

  # Remove ALL prior ratings & trainings so ZERO gold standards or codings exist
  DBI::dbExecute(con, "DELETE FROM user_ratings;")
  DBI::dbExecute(con, "DELETE FROM coding_training;")
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM user_ratings")$n[1], 0L)

  u1 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'user1'")$user_id[1]
  u2 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'eva_lindner'")$user_id[1]
  u3 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'markus_meier'")$user_id[1]
  admin_id <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'admin'")$user_id[1]

  # Candidate counting respects source_id and permitted_source_ids
  n_all <- count_reliability_session_candidates_db(con)
  n_s1 <- count_reliability_session_candidates_db(con, source_id = 1L)
  expect_gt(n_all, n_s1)
  expect_gt(n_s1, 5L)
  expect_equal(count_reliability_session_candidates_db(con, source_id = 1L, permitted_source_ids = c(2L)), 0L)

  # Create session with N = 6 frozen texts from source 1
  sid <- create_reliability_session_db(
    con = con,
    title = "Pilot Kategorie 1 (ohne Gold-Standard)",
    scale_id = "1",
    n_texts = 6L,
    created_by = u1,
    source_id = 1L,
    permitted_source_ids = c(1L, 2L)
  )
  expect_true(is.integer(sid) && sid > 0L)

  frozen_tids <- DBI::dbGetQuery(
    con,
    "SELECT text_id FROM reliability_session_items WHERE session_id = ? ORDER BY item_order ASC",
    params = list(sid)
  )$text_id
  expect_length(unique(frozen_tids), 6L)

  # 0 raters: NO reliability metrics stored or displayed
  ov0 <- list_reliability_sessions_db(con, user_id = u1, is_admin = FALSE)
  expect_equal(nrow(ov0), 1L)
  expect_equal(as.integer(ov0$n_raters[1]), 0L)
  expect_true(is.na(ov0$fleiss_kappa[1]))
  expect_true(is.na(ov0$alpha_ordinal[1]))

  # User 1 rates all 6 frozen texts
  scores_u1 <- c(0L, 1L, 2L, 3L, 4L, 2L)
  for (i in seq_along(frozen_tids)) {
    expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[i], u1, scores_u1[i]))
  }

  # Strict isolation: user_ratings remains completely untouched (0 rows)
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM user_ratings")$n[1], 0L)

  # CRITICAL RULE: With ONLY 1 rater, NO reliability values are stored or returned
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_metrics WHERE session_id = ?", params = list(sid))$n[1], 0L)
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_pairwise WHERE session_id = ?", params = list(sid))$n[1], 0L)

  ov1 <- list_reliability_sessions_db(con, user_id = u1, is_admin = FALSE)
  expect_equal(as.integer(ov1$n_raters[1]), 1L)
  expect_true(is.na(ov1$agreement_pct[1]))
  expect_true(is.na(ov1$fleiss_kappa[1]))

  det1_u1 <- get_reliability_session_detail_db(con, sid, user_id = u1, is_admin = FALSE)
  expect_null(det1_u1$metrics)
  expect_equal(nrow(det1_u1$pairwise), 0L)
  expect_true(det1_u1$my_complete)
  expect_equal(det1_u1$n_unanimous_candidates, 0L)

  # User 2 opens the session: MUST receive the exact same 6 texts in identical order,
  # and blind coding MUST lock individual ratings until User 2 finishes all 6 texts
  det1_u2 <- get_reliability_session_detail_db(con, sid, user_id = u2, is_admin = FALSE)
  expect_equal(as.integer(det1_u2$items$text_id), as.integer(frozen_tids))
  expect_false(det1_u2$my_complete)
  expect_false(det1_u2$can_view_individual_ratings)
  expect_null(det1_u2$rating_matrix_wide)

  # User 2 rates first 3 texts: metrics NOW become available (2 raters), but blind coding stays locked for User 2
  scores_u2 <- c(0L, 1L, 2L, 3L, 3L, 2L)
  for (i in 1:3) {
    expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[i], u2, scores_u2[i]))
  }
  det2_u2_partial <- get_reliability_session_detail_db(con, sid, user_id = u2, is_admin = FALSE)
  expect_equal(det2_u2_partial$n_raters, 2L)
  expect_false(is.null(det2_u2_partial$metrics))
  expect_false(det2_u2_partial$can_view_individual_ratings)
  expect_null(det2_u2_partial$rating_matrix_wide)

  # User 2 finishes texts 4..6 -> blind coding unlocks for User 2, metrics persisted in DB
  for (i in 4:6) {
    expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[i], u2, scores_u2[i]))
  }

  det2_u2_done <- get_reliability_session_detail_db(con, sid, user_id = u2, is_admin = FALSE)
  expect_true(det2_u2_done$my_complete)
  expect_true(det2_u2_done$can_view_individual_ratings)
  expect_s3_class(det2_u2_done$rating_matrix_wide, "data.frame")
  expect_equal(nrow(det2_u2_done$rating_matrix_wide), 6L)
  expect_equal(nrow(det2_u2_done$pairwise), 1L)
  expect_equal(as.integer(det2_u2_done$metrics$n_raters), 2L)
  expect_equal(as.integer(det2_u2_done$metrics$n_complete_raters), 2L)
  expect_equal(as.integer(det2_u2_done$metrics$n_common_items), 6L)
  expect_gt(as.numeric(det2_u2_done$metrics$agreement_pct), 80.0)
  # 5 out of 6 items unanimous (item 5 differs: 4 vs 3)
  expect_equal(det2_u2_done$n_unanimous_candidates, 5L)

  # Overview now displays stored reliability values
  ov2 <- list_reliability_sessions_db(con, user_id = admin_id, is_admin = TRUE)
  expect_false(is.na(ov2$agreement_pct[1]))
  expect_false(is.na(ov2$alpha_ordinal[1]))

  # User 3 rates all 6 texts -> 3 raters, C(3,2) = 3 pairwise rows persisted
  scores_u3 <- c(0L, 1L, 1L, 3L, 4L, 2L)
  for (i in seq_along(frozen_tids)) {
    expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[i], u3, scores_u3[i]))
  }
  det3 <- get_reliability_session_detail_db(con, sid, user_id = admin_id, is_admin = TRUE)
  expect_equal(det3$n_raters, 3L)
  expect_equal(nrow(det3$pairwise), 3L)
  expect_equal(as.integer(det3$metrics$n_raters), 3L)

  # Upsert rating for User 3 on text 3 (change 1 -> 2) must update in place without duplicate rows
  expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[3], u3, 2L))
  n_rows_u3 <- DBI::dbGetQuery(
    con,
    "SELECT COUNT(*) AS n FROM reliability_session_ratings WHERE session_id = ? AND user_id = ?",
    params = list(sid, u3)
  )$n[1]
  expect_equal(n_rows_u3, 6L)
})

test_that("reliability sessions enforce RBAC, closed-session locks, pool compatibility, and blind-coding-protected full-text CSV exports", {
  db <- local_test_db(seeded = TRUE, empty = FALSE, use_pool = TRUE)
  con <- db$con

  u1 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'user1'")$user_id[1]
  u2 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'eva_lindner'")$user_id[1]
  admin_id <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'admin'")$user_id[1]

  # Ensure eva_lindner has NO live-coding source permission on source 2 (only source 1)
  DBI::dbExecute(con, "DELETE FROM user_source_permissions WHERE user_id = ?", params = list(u2))
  DBI::dbExecute(con, "DELETE FROM user_coding_source_permissions WHERE user_id = ?", params = list(u2))
  DBI::dbExecute(con, "INSERT INTO user_source_permissions (user_id, source_id) VALUES (?, 1)", params = list(u2))
  DBI::dbExecute(con, "INSERT INTO user_coding_source_permissions (user_id, source_id) VALUES (?, 1)", params = list(u2))

  # Create a session drawing from source 2
  sid <- create_reliability_session_db(
    con = con,
    title = "Full-Text Export Session",
    scale_id = "1",
    n_texts = 4L,
    created_by = u1,
    source_id = 2L,
    permitted_source_ids = NULL
  )
  frozen_tids <- DBI::dbGetQuery(
    con,
    "SELECT text_id FROM reliability_session_items WHERE session_id = ? ORDER BY item_order ASC",
    params = list(sid)
  )$text_id

  # Before eva_lindner completes coding, blind coding still blocks CSV export (NULL)
  expect_null(export_reliability_session_csv_data(con, sid, user_id = u2, is_admin = FALSE, lang = "de"))

  # Both user1 and eva_lindner rate all 4 texts
  for (i in seq_along(frozen_tids)) {
    expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[i], u1, i %% 3L))
    expect_true(save_reliability_session_rating_db(con, sid, frozen_tids[i], u2, i %% 3L))
  }

  # Once completed, CSV export for non-admin eva_lindner returns full unredacted texts
  exp_u2 <- export_reliability_session_csv_data(con, sid, user_id = u2, is_admin = FALSE, lang = "de")
  expect_s3_class(exp_u2, "data.frame")
  expect_equal(nrow(exp_u2), 4L)
  expect_true(all(nzchar(trimws(as.character(exp_u2$text)))))

  # CSV export for admin receives identical full unredacted texts
  exp_adm <- export_reliability_session_csv_data(con, sid, user_id = admin_id, is_admin = TRUE, lang = "de")
  expect_equal(nrow(exp_adm), 4L)
  expect_identical(as.character(exp_u2$text), as.character(exp_adm$text))

  # RBAC: non-creator eva_lindner cannot close or delete user1's session
  expect_error(
    update_reliability_session_status_db(con, sid, "closed", actor_user_id = u2, is_admin = FALSE),
    regexp = "Permission denied"
  )
  expect_error(
    delete_reliability_session_db(con, sid, actor_user_id = u2, is_admin = FALSE),
    regexp = "Permission denied"
  )

  # Creator user1 closes the session -> new ratings are rejected
  expect_true(update_reliability_session_status_db(con, sid, "closed", actor_user_id = u1, is_admin = FALSE))
  expect_error(
    save_reliability_session_rating_db(con, sid, frozen_tids[1], u1, 2L),
    regexp = "closed"
  )

  # Admin reopens and deletes the session (cascading all 5 tables)
  expect_true(update_reliability_session_status_db(con, sid, "open", actor_user_id = admin_id, is_admin = TRUE))
  expect_true(delete_reliability_session_db(con, sid, actor_user_id = admin_id, is_admin = TRUE))

  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_sessions WHERE session_id = ?", params = list(sid))$n[1], 0L)
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_items WHERE session_id = ?", params = list(sid))$n[1], 0L)
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_ratings WHERE session_id = ?", params = list(sid))$n[1], 0L)
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_metrics WHERE session_id = ?", params = list(sid))$n[1], 0L)
  expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_pairwise WHERE session_id = ?", params = list(sid))$n[1], 0L)
})

# ------------------------------------------------------------------------------
# 3. Admin Gold-Standard Promotion (Unanimity, Skip/Overwrite, RBAC, Training Pool)
# ------------------------------------------------------------------------------

test_that("admins can identify and promote unanimous session cases to gold standards with skip/overwrite conflict handling and strict RBAC", {
  db <- local_test_db(seeded = TRUE, empty = FALSE, use_pool = FALSE)
  con <- db$con

  # Start with clean user_ratings and remove gold_standard system account to test auto-creation too
  DBI::dbExecute(con, "DELETE FROM user_ratings;")
  DBI::dbExecute(con, "DELETE FROM user_tokens WHERE username = 'gold_standard';")

  u1 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'user1'")$user_id[1]
  u2 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'eva_lindner'")$user_id[1]
  u3 <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'markus_meier'")$user_id[1]
  admin_id <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'admin'")$user_id[1]

  # Create a 5-text session on scale "3" (max_value = 2 -> levels 0, 1, 2)
  sid <- create_reliability_session_db(
    con = con,
    title = "Gold Standard Promotion Test",
    scale_id = "3",
    n_texts = 5L,
    created_by = admin_id
  )
  tids <- DBI::dbGetQuery(
    con,
    "SELECT text_id FROM reliability_session_items WHERE session_id = ? ORDER BY item_order ASC",
    params = list(sid)
  )$text_id

  # Item 1: 3 raters unanimous (0, 0, 0)  -> ELIGIBLE (New)
  # Item 2: 2 raters unanimous (1, 1)     -> ELIGIBLE (Existing gold with DIFFERENT value 2!)
  # Item 3: 2 raters unanimous (2, 2)     -> ELIGIBLE (New)
  # Item 4: 2 raters DISAGREE (0, 2)      -> NOT eligible
  # Item 5: only 1 rater (1)              -> NOT eligible
  save_reliability_session_rating_db(con, sid, tids[1], u1, 0L)
  save_reliability_session_rating_db(con, sid, tids[1], u2, 0L)
  save_reliability_session_rating_db(con, sid, tids[1], u3, 0L)

  save_reliability_session_rating_db(con, sid, tids[2], u1, 1L)
  save_reliability_session_rating_db(con, sid, tids[2], u2, 1L)

  save_reliability_session_rating_db(con, sid, tids[3], u1, 2L)
  save_reliability_session_rating_db(con, sid, tids[3], u2, 2L)

  save_reliability_session_rating_db(con, sid, tids[4], u1, 0L)
  save_reliability_session_rating_db(con, sid, tids[4], u2, 2L)

  save_reliability_session_rating_db(con, sid, tids[5], u1, 1L)

  # Pre-insert an existing gold standard for Item 2 with value 2 (to test conflict skip vs overwrite)
  src2 <- DBI::dbGetQuery(con, "SELECT source_id FROM texts WHERE text_id = ?", params = list(tids[2]))$source_id[1]
  DBI::dbExecute(
    con,
    "INSERT INTO user_ratings (user_id, text_id, kategorie, bewertung, typ, source_id, zeitstempel)
     VALUES (?, ?, '3', 2, 'gold_standard', ?, '2026-10-01 10:00:00')",
    params = list(admin_id, tids[2], src2)
  )

  # 1. Candidate analysis returns EXACTLY items 1, 2, 3
  cand <- get_reliability_session_gold_candidates_db(con, sid)
  expect_equal(nrow(cand), 3L)
  expect_equal(cand$text_id, as.integer(tids[1:3]))
  expect_equal(cand$n_raters, c(3L, 2L, 2L))
  expect_equal(cand$consensus_value, c(0L, 1L, 2L))
  expect_equal(cand$has_existing_gold, c(FALSE, TRUE, FALSE))
  expect_equal(cand$existing_gold_value, c(NA_integer_, 2L, NA_integer_))
  expect_equal(cand$gold_matches_existing, c(FALSE, FALSE, FALSE))

  # 2. Strict server-side RBAC: non-admin MUST be rejected
  expect_error(
    promote_reliability_session_gold_standards_db(
      con, sid, actor_user_id = u1, is_admin = FALSE, conflict_mode = "skip"
    ),
    regexp = "Permission denied"
  )

  # 3. Admin promotes with conflict_mode = "skip" -> inserts items 1 & 3, skips item 2
  res_skip <- promote_reliability_session_gold_standards_db(
    con, sid, actor_user_id = admin_id, is_admin = TRUE, conflict_mode = "skip"
  )
  expect_equal(res_skip$n_candidates, 3L)
  expect_equal(res_skip$n_inserted, 2L)
  expect_equal(res_skip$n_updated, 0L)
  expect_equal(res_skip$n_skipped, 1L)
  expect_equal(res_skip$promoted_text_ids, as.integer(c(tids[1], tids[3])))

  # Canonical gold_standard system account was auto-created and assigned to inserted rows
  gold_uid <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'gold_standard'")$user_id[1]
  expect_true(!is.na(gold_uid))

  # Item 2 still has old gold value 2 because mode was "skip"
  g_item2_skip <- DBI::dbGetQuery(
    con,
    "SELECT bewertung FROM user_ratings WHERE text_id = ? AND kategorie = '3' AND typ = 'gold_standard'",
    params = list(tids[2])
  )$bewertung[1]
  expect_equal(as.integer(g_item2_skip), 2L)

  # 4. Admin promotes with conflict_mode = "overwrite" -> updates all 3 (item 2 now becomes 1)
  res_ow <- promote_reliability_session_gold_standards_db(
    con, sid, actor_user_id = admin_id, is_admin = TRUE, conflict_mode = "overwrite"
  )
  expect_equal(res_ow$n_candidates, 3L)
  expect_equal(res_ow$n_inserted, 0L)
  expect_equal(res_ow$n_updated, 3L)
  expect_equal(res_ow$n_skipped, 0L)

  g_all <- DBI::dbGetQuery(
    con,
    "SELECT text_id, user_id, bewertung, typ FROM user_ratings WHERE kategorie = '3' AND typ = 'gold_standard' ORDER BY text_id ASC"
  )
  expect_equal(nrow(g_all), 3L)
  expect_true(all(g_all$user_id == gold_uid))
  expect_equal(g_all$bewertung[match(tids[1:3], g_all$text_id)], c(0L, 1L, 2L))

  # 5. Session ratings & metrics remain completely intact (audit trail preserved)
  expect_equal(
    DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_session_ratings WHERE session_id = ?", params = list(sid))$n[1],
    10L
  )

  # 6. Promoted gold standards (covering levels 0, 1, 2 on scale 3) are immediately usable in Coding Training!
  pool_train <- generate_stratified_training_pool(con, scale_identifier = "3", target_count = 3L, max_scale_value = 2L)
  expect_equal(nrow(pool_train), 3L)
  expect_setequal(as.integer(pool_train$val_int), c(0L, 1L, 2L))
})

# ------------------------------------------------------------------------------
# 4. Shiny Module Tests (reliabilitySessionsUI & reliabilitySessionsServer)
# ------------------------------------------------------------------------------

test_that("reliabilitySessionsUI and reliabilitySessionsServer execute full overview -> create -> blind coding -> detail -> admin gold promotion workflow", {
  ui_html <- ui_to_html(reliabilitySessionsUI("mod_rel_sessions"))
  expect_match(ui_html, "mod_rel_sessions-reliability_sessions_workspace")

  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  DBI::dbExecute(con, "DELETE FROM user_ratings;")
  scales <- make_scale_reactives(con)

  u1_id <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'user1'")$user_id[1]
  u2_id <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'eva_lindner'")$user_id[1]
  admin_id <- DBI::dbGetQuery(con, "SELECT user_id FROM user_tokens WHERE username = 'admin'")$user_id[1]

  uid_rv <- shiny::reactiveVal(u1_id)
  uname_rv <- shiny::reactiveVal("user1")
  role_rv <- shiny::reactiveVal("user")
  lang_rv <- shiny::reactiveVal("en")
  parent_trig <- shiny::reactiveVal(0L)

  shiny::testServer(
    reliabilitySessionsServer,
    args = list(
      db_con = con,
      user_id_reactive = uid_rv,
      username_reactive = uname_rv,
      role_reactive = role_rv,
      kategorie_spalten = scales$kategorie_spalten,
      kategorien_liste = scales$kategorien_liste,
      trigger_parent = parent_trig,
      scales_trigger = shiny::reactiveVal(0L),
      current_lang = lang_rv
    ),
    {
      # 1. Initial overview renders empty-state message cleanly
      session$flushReact()
      ov_empty_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(ov_empty_html, "No reliability sessions yet")

      # 2. Create a new 3-text session via modal inputs
      session$setInputs(
        btn_open_create_modal = 1L,
        new_session_title = "Shiny Test Pilot",
        new_session_scale = "1",
        new_session_source_mode = "all",
        new_session_n_texts = 3L,
        btn_confirm_create_session = 1L
      )
      session$flushReact()

      s_df <- DBI::dbGetQuery(con, "SELECT session_id, title, n_texts FROM reliability_sessions")
      expect_equal(nrow(s_df), 1L)
      expect_equal(s_df$title[1], "Shiny Test Pilot")
      expect_equal(s_df$n_texts[1], 3L)
      sid <- as.integer(s_df$session_id[1])

      # Overview lists the newly created session and indicates >= 2 coders required
      ov_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(ov_html, "Shiny Test Pilot")
      expect_match(ov_html, "At least 2 coders required")

      # 3. Enter coding view and rate all 3 texts as user1
      session$setInputs(action_code_session = sid)
      session$flushReact()
      expect_equal(active_view(), "coding")
      coding_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(coding_html, "Blind Coding Active")

      for (step_i in 1:3) {
        session$setInputs(session_rating_slider = step_i - 1L, btn_save_item_rating = step_i)
        session$flushReact()
      }

      # 4. Open Detail view with ONLY 1 rater -> MUST NOT show reliability metrics
      session$setInputs(action_detail_session = sid)
      session$flushReact()
      expect_equal(active_view(), "detail")
      det1_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(det1_html, "No reliability metrics available yet")
      expect_false(grepl("Pairwise Coder Comparison", det1_html, fixed = TRUE))

      # 5. Simulate second coder (eva_lindner) agreeing on items 1 & 2, disagreeing on item 3
      item_ids <- DBI::dbGetQuery(
        con,
        "SELECT text_id FROM reliability_session_items WHERE session_id = ? ORDER BY item_order ASC",
        params = list(sid)
      )$text_id
      save_reliability_session_rating_db(con, sid, item_ids[1], u2_id, 0L)
      save_reliability_session_rating_db(con, sid, item_ids[2], u2_id, 1L)
      save_reliability_session_rating_db(con, sid, item_ids[3], u2_id, 0L)

      # Refresh as standard user1 -> metrics visible, but Admin Gold-Standard button MUST NOT appear
      session$setInputs(btn_refresh_sessions = 1L)
      session$flushReact()
      det2_user_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(det2_user_html, "Stored Multi-Rater Reliability")
      expect_match(det2_user_html, "Pairwise Coder Comparison")
      expect_match(det2_user_html, "Item-Level Rating Matrix")
      expect_false(grepl("Promote to Gold Standard", det2_user_html, fixed = TRUE))

      # 6. Switch to Admin -> Gold-Standard button appears with count (2) and promotes cleanly
      uid_rv(admin_id)
      uname_rv("admin")
      role_rv("admin")
      session$flushReact()

      session$setInputs(action_detail_session = sid)
      session$flushReact()
      det2_admin_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(det2_admin_html, "Promote to Gold Standard \\(2\\)")

      # Open preview modal and confirm promotion in skip mode
      prev_parent_trig <- parent_trig()
      session$setInputs(btn_detail_promote_gold = 1L)
      session$flushReact()
      confirm_btn_html <- ui_to_html(output$gold_modal_confirm_ui)
      expect_match(confirm_btn_html, "Promote 2 Case\\(s\\) to Gold Standard")

      session$setInputs(gold_conflict_mode = "skip", btn_confirm_promote_gold = 1L)
      session$flushReact()

      expect_equal(parent_trig(), prev_parent_trig + 1L)
      expect_equal(
        DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM user_ratings WHERE typ = 'gold_standard'")$n[1],
        2L
      )

      # Detail view matrix now shows Gold Standard badges
      det_after_gold_html <- ui_to_html(output$reliability_sessions_workspace)
      expect_match(det_after_gold_html, "Gold Standard")

      # 7. Admin closes and deletes the session
      session$setInputs(btn_detail_toggle_status = 1L)
      session$flushReact()
      expect_equal(
        DBI::dbGetQuery(con, "SELECT status FROM reliability_sessions WHERE session_id = ?", params = list(sid))$status[1],
        "closed"
      )

      session$setInputs(btn_detail_delete = 1L, btn_confirm_delete_session = 1L)
      session$flushReact()
      expect_equal(active_view(), "overview")
      expect_equal(DBI::dbGetQuery(con, "SELECT COUNT(*) AS n FROM reliability_sessions")$n[1], 0L)
    }
  )
})

test_that("reliability session DB helpers enforce object-level access and scale bounds", {
  db <- local_test_db(seeded = TRUE, empty = FALSE)
  con <- db$con
  u_admin <- get_user_info_db(con, "admin")
  u_user1 <- get_user_info_db(con, "user1")
  u_locked <- get_user_info_db(con, "markus_meier") # 0 unlocked scales

  sid <- create_reliability_session_db(
    con,
    title = "Access Guard Session",
    scale_id = "1",
    n_texts = 2L,
    created_by = u_admin$id
  )
  item_tid <- DBI::dbGetQuery(
    con,
    "SELECT text_id FROM reliability_session_items WHERE session_id = ? LIMIT 1",
    params = list(sid)
  )$text_id[1]

  # Unauthorized non-admin without scale permission or participation gets NULL detail
  expect_null(get_reliability_session_detail_db(con, sid, u_locked$id, is_admin = FALSE))
  expect_false(is.null(get_reliability_session_detail_db(con, sid, u_user1$id, is_admin = FALSE)))
  expect_false(is.null(get_reliability_session_detail_db(con, sid, u_admin$id, is_admin = TRUE)))

  # Unauthorized non-admin cannot save ratings into locked session
  expect_error(
    save_reliability_session_rating_db(con, sid, item_tid, u_locked$id, 1L, is_admin = FALSE),
    "Access denied"
  )

  # Out-of-bounds ratings (< 0 or > max_value) are rejected
  expect_error(
    save_reliability_session_rating_db(con, sid, item_tid, u_user1$id, -1L, is_admin = FALSE),
    "out of allowed scale bounds"
  )
  expect_error(
    save_reliability_session_rating_db(con, sid, item_tid, u_user1$id, 99L, is_admin = FALSE),
    "out of allowed scale bounds"
  )
})

