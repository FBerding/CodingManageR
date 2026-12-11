# Changelog

## CodingManageR 1.0.1

### Security

- Upgraded password storage to Argon2id hashing via `sodium` with
  automatic migration of legacy plaintext passwords on first login.
- Required double-entry password confirmation and rejected
  leading/trailing whitespace or control characters when setting,
  changing, or bulk-importing plaintext passwords.
- Added self-service password changes for signed-in users and a
  prominent warning banner whenever the default administrator password
  is still active.
- Added per-user login rate-limiting and a configurable inactivity
  session timeout with advance warning before automatic logout.
- Enforced server-side object-level authorization and `0..max_value`
  rating bounds on reliability session details and rating saves, as well
  as scale and source access checks when starting live coding or viewing
  live coding examples.
- Added explicit table, role (`admin`/`user`), and active-status
  allowlists to user management and CSV bulk imports, and routed
  unexpected runtime errors through safe localized UI error messages.
- Added spreadsheet formula neutralization for CSV exports, blocked
  direct CSV export of `user_tokens`, and logged security audit events.

### Dashboard

- Restricted the personal dashboard for non-admin coders to unlocked
  scales across the top KPI cards, scale selector, reliability chart,
  training history, scale progress breakdown, scale overview cards, and
  scale detail modal (administrators retain full access; the training
  module intentionally remains open for all scales and sources).
- Added consistent accessible pagination (maximum 25 entries per page
  with first, previous, direct page jump, next, and last controls) to
  the training history table, scale progress breakdown table, and scale
  overview cards.

### Accessibility

- Improved WCAG 2.1 AA / BITV 2.0 compliance with higher contrast
  ratios, visible focus indicators, skip-to-content navigation, semantic
  landmarks, ARIA live regions, and OS display preference support
  (`prefers-contrast: more`, `forced-colors: active`,
  `prefers-reduced-motion: reduce`).
- Added keyboard shortcuts for coding, training, and development
  sessions (`0`-`5` to select rating levels; `Alt+S` or `Ctrl+Enter` to
  save and advance) with automatic focus and screen-reader
  announcements.
- Updated reliability charts to use colorblind-safe Okabe-Ito palettes
  with distinct shapes and linetypes plus dynamic localized alternative
  text.
- Hardened keyboard focus trapping inside the Getting Started tutorial
  overlay and added semantic headers and navigation labels to tables and
  pagination bars.

### Documentation and CI

- Added a total CRAN downloads badge to `README.md` and streamlined the
  documentation overview table.
- Chained GitHub Actions workflows so coverage, end-to-end, and
  `pkgdown` jobs run only after `R CMD check` passes.

## CodingManageR 1.0.0

- Initial CRAN release of `CodingManageR` with local SQLite
  ([`run_app_local()`](https://fberding.github.io/CodingManageR/reference/run_app_local.md))
  and pooled MySQL/MariaDB
  ([`run_app_server()`](https://fberding.github.io/CodingManageR/reference/run_app_server.md))
  backends.
- Included blind multi-rater category development sessions with
  unanimous gold-standard promotion, 16 inter-rater reliability metrics,
  stratified gold-standard training pools, schema-validated CSV imports,
  consolidated CSV exports, bilingual (German/English) localization, and
  an interactive role-aware Getting Started tutorial overlay.
