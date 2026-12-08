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
# DETERMINISTIC UNIVERSITY PLATFORM THEME & STYLESHEET HELPERS
# ==============================================================================
# Explicit Bootstrap 5 Sass theme and bundled CSS tokens guaranteeing identical
# appearance across local desktop runs, RStudio Viewer, and hosted Shiny Server
# web deployments without any external font or CDN dependencies.
# ==============================================================================

#' Resolve and Register Bundled Shiny Static Assets
#'
#' Registers the package `inst/www` directory under the `"cm-assets"` Shiny
#' resource prefix so the bundled hex logo and favicon load deterministically
#' offline in both installed package and development (`pkgload::load_all()`)
#' sessions.
#'
#' @return Character string resource prefix (`"cm-assets"`), invisibly.
#' @keywords internal
#' @noRd
coding_manager_register_assets <- function() {
  asset_dir <- system.file("www", package = "CodingManageR")
  if (!nzchar(asset_dir) || !dir.exists(asset_dir)) {
    dev_dir <- file.path("inst", "www")
    if (dir.exists(dev_dir)) {
      asset_dir <- normalizePath(dev_dir, winslash = "/", mustWork = FALSE)
    }
  }
  if (nzchar(asset_dir) && dir.exists(asset_dir)) {
    shiny::addResourcePath("cm-assets", asset_dir)
  }
  invisible("cm-assets")
}

#' Return Native Cross-Platform OS System Font Stacks
#'
#' Defines the single source of truth for zero-download operating-system font
#' stacks covering Windows (Segoe UI / Consolas), macOS (San Francisco / SF
#' Mono / Menlo), and Linux (Ubuntu / Noto Sans / Liberation Sans / DejaVu Sans
#' and matching monospace families), plus the built-in R device family (`"sans"`)
#' for `ggplot2` charts.
#'
#' @return Named list with elements `sans`, `mono`, `sans_css`, `mono_css`, and
#'   `plot_family`.
#' @keywords internal
#' @noRd
coding_manager_font_stacks <- function() {
  sans <- c(
    "system-ui",
    "-apple-system",
    "BlinkMacSystemFont",
    "Segoe UI",
    "Ubuntu",
    "Noto Sans",
    "Liberation Sans",
    "DejaVu Sans",
    "Helvetica Neue",
    "Arial",
    "sans-serif"
  )
  mono <- c(
    "ui-monospace",
    "SFMono-Regular",
    "SF Mono",
    "Menlo",
    "Consolas",
    "Ubuntu Mono",
    "Liberation Mono",
    "DejaVu Sans Mono",
    "monospace"
  )

  format_css_stack <- function(families) {
    quoted <- vapply(families, function(f) {
      if (grepl("\\s", f)) paste0("'", f, "'") else f
    }, character(1))
    paste(quoted, collapse = ", ")
  }

  list(
    sans = sans,
    mono = mono,
    sans_css = format_css_stack(sans),
    mono_css = format_css_stack(mono),
    plot_family = "sans"
  )
}

#' Build Explicit Offline ggplot2 Theme Using Native OS Device Fonts
#'
#' Wraps `ggplot2::theme_minimal()` with `base_family = "sans"` so all plots
#' render directly with the operating system's native sans-serif device font
#' across Windows, macOS, and Linux without downloading any external fonts.
#'
#' @param base_size Base font size in points. Defaults to `12`.
#'
#' @return A `ggplot2` theme object.
#' @keywords internal
#' @noRd
coding_manager_plot_theme <- function(base_size = 12) {
  ggplot2::theme_minimal(
    base_size = base_size,
    base_family = coding_manager_font_stacks()$plot_family
  )
}

#' Build Explicit Bootstrap 5 University Platform Theme
#'
#' Constructs a deterministic `bslib::bs_theme()` pinned to Scholarly Indigo
#' (`#33418F`) and Cool Indigo Slate (`#F6F7FB` / `#FFFFFF`) tokens using pure
#' cross-platform operating-system font collections (`bslib::font_collection()`,
#' strictly without `font_google()` or remote font downloads) and the bare
#' Bootstrap 5 preset (`preset = "bootstrap"`, avoiding `bslib`'s default
#' `"shiny"` preset web fonts) so local and server deployments render
#' identically offline.
#'
#' @return A `bslib` theme object passed to `shiny::fluidPage(theme = ...)`.
#' @keywords internal
#' @noRd
coding_manager_theme <- function() {
  fonts <- coding_manager_font_stacks()
  sans_collection <- do.call(bslib::font_collection, as.list(fonts$sans))
  mono_collection <- do.call(bslib::font_collection, as.list(fonts$mono))

  theme_args <- list(
    version = 5,
    bg = "#F6F7FB",
    fg = "#1F2937",
    primary = "#33418F",
    secondary = "#475066",
    success = "#166534",
    info = "#3730A3",
    warning = "#92400E",
    danger = "#991B1B",
    light = "#EEF0F6",
    dark = "#33418F",
    base_font = sans_collection,
    heading_font = sans_collection,
    code_font = mono_collection,
    "font-family-sans-serif" = fonts$sans_css,
    "font-size-base" = "0.9375rem",
    "line-height-base" = "1.55",
    "border-radius" = "0.375rem",
    "border-radius-sm" = "0.25rem",
    "border-radius-lg" = "0.5rem",
    "card-bg" = "#FFFFFF",
    "card-border-color" = "#D9DDEA",
    "input-bg" = "#FFFFFF",
    "input-border-color" = "#6B7280",
    "input-focus-border-color" = "#33418F",
    "table-border-color" = "#D9DDEA",
    "link-color" = "#33418F",
    "link-hover-color" = "#26316E",
    "headings-font-weight" = "600",
    "headings-color" = "#1C234A"
  )

  if ("preset" %in% names(formals(bslib::bs_theme))) {
    theme_args$preset <- "bootstrap"
  } else {
    theme_args$bootswatch <- NULL
  }

  do.call(bslib::bs_theme, theme_args)
}

#' Build Self-Contained University Platform CSS Stylesheet Tag
#'
#' Emits an inline `<style>` tag defining explicit CSS custom properties, fixed
#' centered `1280px` container geometry, institutional top bar, horizontal
#' underlined navigation tabs, single-elevation flat surfaces, tabular numeric
#' formatting, high-legibility case reading panes, and accessible focus states.
#'
#' @return A `shiny.tag` (`tags$style`) embedded in the document `<head>`.
#' @keywords internal
#' @noRd
coding_manager_css <- function() {
  fonts <- coding_manager_font_stacks()
  css_text <- paste0("
    :root {
      --cm-bg-canvas: #F6F7FB;
      --cm-bg-surface: #FFFFFF;
      --cm-bg-subtle: #EEF0F6;
      --cm-bg-reading: #F8F9FC;
      --cm-border: #D9DDEA;
      --cm-border-strong: #6B7280;
      --cm-ink: #1F2937;
      --cm-ink-heading: #1C234A;
      --cm-ink-muted: #475066;
      --cm-indigo: #33418F;
      --cm-indigo-hover: #26316E;
      --cm-indigo-soft: #EEF0FA;
      --cm-navy: #33418F;
      --cm-navy-hover: #26316E;
      --cm-navy-soft: #EEF0FA;
      --cm-success: #166534;
      --cm-success-bg: #ECFDF3;
      --cm-success-border: #BBF7D0;
      --cm-warning: #92400E;
      --cm-warning-bg: #FFFBEB;
      --cm-warning-border: #FDE68A;
      --cm-danger: #991B1B;
      --cm-danger-bg: #FEF2F2;
      --cm-danger-border: #FECACA;
      --cm-info: #3730A3;
      --cm-info-bg: #EEF2FF;
      --cm-info-border: #C7D2FE;
      --cm-radius: 6px;
      --cm-radius-sm: 4px;
      --cm-shadow-xs: 0 1px 2px rgba(28, 35, 74, 0.04);
      --cm-max-width: 1280px;
      --cm-font-sans: ", fonts$sans_css, ";
      --cm-font-mono: ", fonts$mono_css, ";
    }

    *, *::before, *::after {
      box-sizing: border-box;
    }

    html {
      overflow-y: scroll;
      -webkit-text-size-adjust: 100%;
    }

    body {
      margin: 0;
      padding: 0;
      background-color: var(--cm-bg-canvas);
      color: var(--cm-ink);
      font-family: var(--cm-font-sans);
      font-size: 0.9375rem;
      line-height: 1.55;
      -webkit-font-smoothing: antialiased;
      -moz-osx-font-smoothing: grayscale;
    }

    /* Accessibility utilities: skip link, screen-reader only text, keyboard badges */
    .cm-skip-link {
      position: absolute;
      left: -9999px;
      top: 8px;
      z-index: 10000;
      padding: 10px 16px;
      background-color: var(--cm-indigo);
      color: #FFFFFF !important;
      font-weight: 600;
      text-decoration: none;
      border-radius: var(--cm-radius-sm);
      box-shadow: 0 4px 12px rgba(28, 35, 74, 0.25);
    }

    .cm-skip-link:focus {
      left: 12px;
      outline: 3px solid #FDE68A;
      outline-offset: 2px;
    }

    .cm-sr-only {
      position: absolute;
      width: 1px;
      height: 1px;
      padding: 0;
      margin: -1px;
      overflow: hidden;
      clip: rect(0, 0, 0, 0);
      white-space: nowrap;
      border: 0;
    }

    .cm-kbd {
      display: inline-block;
      padding: 0.1rem 0.38rem;
      font-family: var(--cm-font-mono);
      font-size: 0.78rem;
      font-weight: 600;
      color: var(--cm-ink-heading);
      background-color: var(--cm-bg-surface);
      border: 1px solid var(--cm-border-strong);
      border-radius: var(--cm-radius-sm);
    }

    .cm-app .text-muted {
      color: var(--cm-ink-muted) !important;
    }

    .container-fluid.cm-root-container {
      padding: 0;
      margin: 0;
      width: 100%;
      max-width: none;
    }

    .cm-app {
      min-height: 100vh;
      background-color: var(--cm-bg-canvas);
      color: var(--cm-ink);
    }

    .cm-shell {
      max-width: var(--cm-max-width);
      width: 100%;
      margin: 0 auto;
      padding: 20px 24px 48px 24px;
    }

    @media (max-width: 767.98px) {
      .cm-shell {
        padding: 14px 16px 32px 16px;
      }
    }

    /* Typography & tabular numeric discipline */
    .cm-app h1, .cm-app h2, .cm-app h3, .cm-app h4, .cm-app h5, .cm-app h6 {
      color: var(--cm-ink-heading);
      font-weight: 600;
      letter-spacing: -0.01em;
      text-wrap: balance;
    }

    .cm-app h2 { font-size: 1.45rem; line-height: 1.3; margin-bottom: 0.35rem; }
    .cm-app h3 { font-size: 1.2rem;  line-height: 1.35; margin-bottom: 0.35rem; }
    .cm-app h4 { font-size: 1.05rem; line-height: 1.4; margin-bottom: 0.25rem; }
    .cm-app h5 { font-size: 0.95rem; line-height: 1.4; margin-bottom: 0.25rem; }

    .cm-app .font-monospace {
      font-family: var(--cm-font-mono) !important;
    }

    .cm-app .font-monospace,
    .cm-app code,
    .cm-app .cm-kpi-value,
    .cm-app .table td,
    .cm-app .table th {
      font-variant-numeric: tabular-nums;
    }

    .cm-app code {
      font-family: var(--cm-font-mono);
      font-size: 0.85em;
      color: var(--cm-navy);
      background-color: var(--cm-bg-subtle);
      padding: 0.12rem 0.35rem;
      border-radius: var(--cm-radius-sm);
    }

    .cm-app hr {
      border-color: var(--cm-border);
      opacity: 1;
      margin: 1rem 0;
    }

    /* Authentication Screen */
    .cm-login-wrap {
      max-width: 440px;
      margin: 56px auto 32px auto;
    }

    .cm-login-card {
      background-color: var(--cm-bg-surface);
      border: 1px solid var(--cm-border);
      border-top: 3px solid var(--cm-navy);
      border-radius: var(--cm-radius);
      box-shadow: var(--cm-shadow-xs);
      overflow: hidden;
    }

    .cm-login-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      gap: 12px;
      padding: 16px 24px;
      background-color: var(--cm-bg-surface);
      border-bottom: 1px solid var(--cm-border);
    }

    .cm-login-body {
      padding: 24px;
    }

    .cm-login-version {
      display: inline-block;
      font-size: 0.78rem;
      color: var(--cm-ink-muted);
      background-color: var(--cm-bg-subtle);
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius-sm);
      padding: 0.15rem 0.5rem;
      margin-top: 0.35rem;
      margin-bottom: 1.25rem;
    }

    /* Institutional Top Header */
    .cm-header {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: center;
      gap: 16px;
      padding: 14px 20px;
      margin-bottom: 18px;
      background-color: var(--cm-bg-surface);
      border: 1px solid var(--cm-border);
      border-top: 3px solid var(--cm-navy);
      border-radius: var(--cm-radius);
      box-shadow: var(--cm-shadow-xs);
    }

    .cm-header-left {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 12px;
      min-width: 0;
    }

    .cm-brand-wrap {
      display: inline-flex;
      align-items: center;
      gap: 10px;
      flex-shrink: 0;
    }

    .cm-brand-logo {
      height: 34px;
      width: auto;
      display: block;
      flex-shrink: 0;
    }

    .cm-brand-logo--login {
      height: 38px;
    }

    .cm-brand {
      font-size: 1.125rem;
      font-weight: 700;
      color: var(--cm-indigo);
      letter-spacing: -0.015em;
      white-space: nowrap;
      flex-shrink: 0;
    }

    .cm-header-meta {
      display: inline-flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
      font-size: 0.85rem;
      color: var(--cm-ink-muted);
    }

    .cm-header-meta-sep {
      color: var(--cm-border-strong);
      user-select: none;
    }

    .cm-header-actions {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
      flex-shrink: 0;
    }

    .cm-header-actions .btn,
    .cm-header-actions select {
      white-space: nowrap;
      font-size: 0.85rem;
    }

    /* Language Selector Normalization (fluid height for 200% zoom) */
    .cm-app select[data-lang-selector] {
      width: auto;
      min-width: 112px;
      min-height: 32px;
      height: auto;
      padding: 0.2rem 1.75rem 0.2rem 0.6rem;
      font-size: 0.85rem;
      color: var(--cm-ink);
      background-color: var(--cm-bg-surface);
      border: 1px solid var(--cm-border-strong);
      border-radius: var(--cm-radius-sm);
    }

    /* Horizontal Underlined Primary & Secondary Navigation Tabs */
    .cm-main-nav > .tabbable > .nav-tabs,
    .cm-module-section .nav-tabs {
      border-bottom: 1px solid var(--cm-border);
      gap: 4px;
      margin-bottom: 20px;
      flex-wrap: wrap;
    }

    .cm-main-nav > .tabbable > .nav-tabs > .nav-item > .nav-link,
    .cm-module-section .nav-tabs > .nav-item > .nav-link {
      border: none;
      border-bottom: 2px solid transparent;
      border-radius: 0;
      background-color: transparent;
      color: var(--cm-ink-muted);
      font-size: 0.9rem;
      font-weight: 500;
      padding: 10px 16px;
      margin-bottom: -1px;
      white-space: nowrap;
      transition: color 150ms ease, border-color 150ms ease, background-color 150ms ease;
    }

    .cm-main-nav > .tabbable > .nav-tabs > .nav-item > .nav-link:hover,
    .cm-module-section .nav-tabs > .nav-item > .nav-link:hover {
      color: var(--cm-indigo);
      border-bottom-color: var(--cm-border-strong);
      background-color: rgba(51, 65, 143, 0.04);
    }

    .cm-main-nav > .tabbable > .nav-tabs > .nav-item > .nav-link.active,
    .cm-module-section .nav-tabs > .nav-item > .nav-link.active {
      color: var(--cm-navy);
      font-weight: 600;
      background-color: transparent;
      border-bottom: 2px solid var(--cm-navy);
    }

    .cm-module-section .nav-tabs > .nav-item > .nav-link {
      font-size: 0.86rem;
      padding: 8px 13px;
    }

    .cm-module-section {
      width: 100%;
    }

    /* Unified Single-Elevation Academic Surfaces */
    .cm-surface,
    .cm-app .well {
      background-color: var(--cm-bg-surface);
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius);
      padding: 20px 24px;
      margin-bottom: 20px;
      box-shadow: var(--cm-shadow-xs);
    }

    .cm-surface-subtle {
      background-color: var(--cm-bg-subtle);
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius);
      padding: 16px 18px;
    }

    .cm-page-intro {
      margin-bottom: 18px;
    }

    .cm-page-intro p {
      color: var(--cm-ink-muted);
      margin-bottom: 0;
      font-size: 0.92rem;
    }

    /* Restrained Academic KPI Cards (preserving bg-* semantic classes) */
    .cm-kpi-card {
      background-color: var(--cm-bg-surface) !important;
      color: var(--cm-ink) !important;
      border: 1px solid var(--cm-border) !important;
      border-top: 3px solid var(--cm-navy) !important;
      border-radius: var(--cm-radius) !important;
      box-shadow: var(--cm-shadow-xs) !important;
    }

    .cm-kpi-card.bg-success { border-top-color: var(--cm-success) !important; }
    .cm-kpi-card.bg-info    { border-top-color: var(--cm-info) !important; }
    .cm-kpi-card.bg-warning { border-top-color: var(--cm-warning) !important; }
    .cm-kpi-card.bg-danger  { border-top-color: var(--cm-danger) !important; }
    .cm-kpi-card.bg-dark,
    .cm-kpi-card.bg-primary { border-top-color: var(--cm-navy) !important; }

    .cm-kpi-card .cm-kpi-value {
      font-family: var(--cm-font-mono);
      font-size: 1.65rem;
      font-weight: 700;
      color: var(--cm-ink-heading);
      line-height: 1.2;
      margin-bottom: 4px;
    }

    .cm-kpi-card .cm-kpi-title {
      font-size: 0.85rem;
      font-weight: 500;
      color: var(--cm-ink-muted);
      margin-bottom: 0;
    }

    .cm-kpi-card .cm-kpi-subtitle {
      font-size: 0.78rem;
      color: var(--cm-ink-muted);
      margin-top: 4px;
    }

    /* Active Session Context Banner (Training & Live Coding) */
    .cm-session-banner {
      background-color: var(--cm-bg-surface);
      border: 1px solid var(--cm-border);
      border-top: 3px solid var(--cm-navy);
      border-radius: var(--cm-radius);
      padding: 16px 20px;
      margin-bottom: 18px;
      box-shadow: var(--cm-shadow-xs);
    }

    .cm-session-meta {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px 14px;
      font-size: 0.84rem;
      color: var(--cm-ink-muted);
      margin-top: 6px;
    }

    .cm-session-counter {
      font-family: var(--cm-font-mono);
      font-variant-numeric: tabular-nums;
      font-size: 1.35rem;
      font-weight: 700;
      color: var(--cm-navy);
      margin: 0;
    }

    /* High-Legibility Qualitative Case Text Reading Pane */
    .cm-case-text {
      max-height: 320px;
      overflow-y: auto;
      background-color: var(--cm-bg-reading);
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius-sm);
      padding: 18px 20px;
      font-family: var(--cm-font-sans);
      font-size: 0.95rem;
      line-height: 1.65;
      color: #111827;
      white-space: pre-wrap;
    }

    /* Stage Example Blocks inside Modals */
    .cm-example-item {
      padding: 12px 16px;
      margin-bottom: 10px;
      background-color: var(--cm-bg-reading);
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius-sm);
    }

    .cm-example-item--active {
      background-color: var(--cm-success-bg);
      border-color: var(--cm-success-border);
    }

    /* High-Density Academic Tables */
    .cm-app .table {
      font-size: 0.88rem;
      color: var(--cm-ink);
      border-color: var(--cm-border);
      margin-bottom: 0;
    }

    .cm-app .table thead th {
      background-color: var(--cm-bg-subtle);
      color: var(--cm-ink-heading);
      font-size: 0.8rem;
      font-weight: 600;
      border-bottom: 1px solid var(--cm-border-strong);
      padding: 10px 12px;
      white-space: nowrap;
    }

    .cm-app .table tbody td {
      padding: 10px 12px;
      vertical-align: middle;
      border-color: var(--cm-border);
    }

    .cm-app .table-hover > tbody > tr:hover > * {
      background-color: #F8F9FC;
    }

    /* Restrained Badges & Semantic Alerts */
    .cm-app .badge {
      font-weight: 500;
      border-radius: var(--cm-radius-sm);
      padding: 0.28em 0.55em;
      letter-spacing: 0.01em;
    }

    .cm-app .badge.bg-primary,
    .cm-app .badge.bg-dark {
      background-color: var(--cm-indigo-soft) !important;
      color: var(--cm-indigo) !important;
      border: 1px solid #C7CEE8;
    }

    .cm-app .badge.bg-secondary {
      background-color: var(--cm-bg-subtle) !important;
      color: var(--cm-ink-muted) !important;
      border: 1px solid var(--cm-border);
    }

    .cm-app .badge.bg-success {
      background-color: var(--cm-success-bg) !important;
      color: var(--cm-success) !important;
      border: 1px solid var(--cm-success-border);
    }

    .cm-app .badge.bg-warning {
      background-color: var(--cm-warning-bg) !important;
      color: var(--cm-warning) !important;
      border: 1px solid var(--cm-warning-border);
    }

    .cm-app .badge.bg-danger {
      background-color: var(--cm-danger-bg) !important;
      color: var(--cm-danger) !important;
      border: 1px solid var(--cm-danger-border);
    }

    .cm-app .badge.bg-info {
      background-color: var(--cm-info-bg) !important;
      color: var(--cm-info) !important;
      border: 1px solid var(--cm-info-border);
    }

    .cm-app .alert {
      border-radius: var(--cm-radius);
      font-size: 0.9rem;
      padding: 12px 16px;
    }

    .cm-app .alert-info {
      background-color: var(--cm-info-bg);
      border-color: var(--cm-info-border);
      color: var(--cm-info);
    }

    .cm-app .alert-success {
      background-color: var(--cm-success-bg);
      border-color: var(--cm-success-border);
      color: var(--cm-success);
    }

    .cm-app .alert-warning {
      background-color: var(--cm-warning-bg);
      border-color: var(--cm-warning-border);
      color: var(--cm-warning);
    }

    .cm-app .alert-danger {
      background-color: var(--cm-danger-bg);
      border-color: var(--cm-danger-border);
      color: var(--cm-danger);
    }

    /* Buttons, Inputs & Focus Accessibility */
    .cm-app .btn {
      font-weight: 500;
      border-radius: var(--cm-radius-sm);
      transition: background-color 150ms ease, border-color 150ms ease, color 150ms ease;
    }

    .cm-app .btn-primary {
      background-color: var(--cm-navy);
      border-color: var(--cm-navy);
      color: #FFFFFF;
    }

    .cm-app .btn-primary:hover,
    .cm-app .btn-primary:focus {
      background-color: var(--cm-navy-hover);
      border-color: var(--cm-navy-hover);
      color: #FFFFFF;
    }

    .cm-app .btn-outline-primary {
      color: var(--cm-navy);
      border-color: var(--cm-navy);
    }

    .cm-app .btn-outline-primary:hover {
      background-color: var(--cm-navy);
      border-color: var(--cm-navy);
      color: #FFFFFF;
    }

    .cm-app .form-control,
    .cm-app .form-select,
    .cm-app .selectize-input {
      border-color: var(--cm-border-strong);
      border-radius: var(--cm-radius-sm);
      font-size: 0.9rem;
    }

    .cm-app .btn:focus-visible,
    .cm-app .nav-link:focus-visible,
    .cm-app a:focus-visible,
    .cm-app .form-control:focus,
    .cm-app .form-select:focus,
    .cm-app select:focus-visible,
    .cm-app input:focus-visible,
    .cm-app .irs-handle:focus-visible,
    .cm-app .cm-case-text:focus,
    #cm-main-content:focus {
      outline: 3px solid var(--cm-indigo);
      outline-offset: 2px;
      box-shadow: 0 0 0 4px rgba(51, 65, 143, 0.22);
    }

    .cm-pagination-bar {
      background-color: var(--cm-bg-subtle);
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius-sm);
      padding: 10px 14px;
    }

    /* Clean Modal Dialogs */
    .modal-content {
      border: 1px solid var(--cm-border);
      border-radius: var(--cm-radius);
      box-shadow: 0 12px 32px rgba(28, 35, 74, 0.14);
    }

    .modal-header {
      background-color: var(--cm-bg-subtle);
      border-bottom: 1px solid var(--cm-border);
      padding: 14px 20px;
    }

    .modal-title {
      font-size: 1.05rem;
      font-weight: 600;
      color: var(--cm-ink-heading);
    }

    .modal-footer {
      background-color: var(--cm-bg-canvas);
      border-top: 1px solid var(--cm-border);
      padding: 12px 20px;
    }

    /* =======================================================================
       License View (Verbatim English GPL-3 Document Card)
       ======================================================================= */
    .cm-license-wrap {
      padding: 4px 0 18px 0;
    }

    .cm-license-card {
      padding: 0;
      overflow: hidden;
    }

    .cm-license-header {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 14px 20px;
      padding: 18px 24px;
      background-color: var(--cm-bg-subtle);
      border-bottom: 1px solid var(--cm-border);
    }

    .cm-license-header-info {
      display: flex;
      flex-direction: column;
      gap: 5px;
      min-width: 0;
      flex: 1 1 320px;
    }

    .cm-license-title-row {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 10px;
    }

    .cm-license-badge {
      display: inline-block;
      padding: 2px 8px;
      border-radius: var(--cm-radius-sm);
      background-color: var(--cm-indigo);
      color: #FFFFFF;
      font-size: 0.76rem;
      font-weight: 600;
      letter-spacing: 0.03em;
    }

    .cm-license-title {
      font-size: 1.08rem;
      font-weight: 600;
      color: var(--cm-ink-heading);
    }

    .cm-license-notice {
      font-size: 0.86rem;
      color: var(--cm-ink-muted);
      line-height: 1.45;
    }

    .cm-license-header-actions {
      flex-shrink: 0;
    }

    .cm-license-body {
      padding: 26px 28px;
      background-color: var(--cm-bg-surface);
    }

    .cm-license-prose {
      max-width: 78ch;
      margin: 0 auto;
      color: var(--cm-ink);
      font-size: 0.94rem;
      line-height: 1.68;
    }

    .cm-license-prose .cm-license-h1 {
      font-size: 1.45rem;
      font-weight: 700;
      color: var(--cm-ink-heading);
      margin: 0 0 12px 0;
      padding-bottom: 10px;
      border-bottom: 2px solid var(--cm-indigo-soft);
    }

    .cm-license-prose .cm-license-h2 {
      font-size: 1.15rem;
      font-weight: 700;
      color: var(--cm-indigo);
      margin: 26px 0 12px 0;
      padding-top: 14px;
      border-top: 1px solid var(--cm-border);
      letter-spacing: 0.01em;
    }

    .cm-license-prose .cm-license-h3 {
      font-size: 1.0rem;
      font-weight: 600;
      color: var(--cm-ink-heading);
      margin: 20px 0 8px 0;
    }

    .cm-license-prose p {
      margin: 0 0 12px 0;
    }

    .cm-license-prose .cm-license-list {
      margin: 0 0 14px 0;
      padding-left: 1.5rem;
    }

    .cm-license-prose .cm-license-list li {
      margin-bottom: 8px;
    }

    .cm-license-prose a {
      color: var(--cm-indigo);
      text-decoration: underline;
    }

    .cm-license-footer {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px 20px;
      padding: 14px 24px;
      background-color: var(--cm-bg-canvas);
      border-top: 1px solid var(--cm-border);
    }

    @media (max-width: 768px) {
      .cm-license-header,
      .cm-license-body,
      .cm-license-footer {
        padding-left: 16px;
        padding-right: 16px;
      }
    }

    @media (prefers-reduced-motion: reduce) {
      *, *::before, *::after {
        transition: none !important;
        animation: none !important;
        scroll-behavior: auto !important;
      }
    }

    /* Automatic OS high-contrast support (WCAG 2.1 AA / BITV 2.0) */
    @media (prefers-contrast: more) {
      :root {
        --cm-bg-canvas: #FFFFFF;
        --cm-bg-surface: #FFFFFF;
        --cm-bg-subtle: #F3F4F6;
        --cm-bg-reading: #FFFFFF;
        --cm-border: #374151;
        --cm-border-strong: #111827;
        --cm-ink: #000000;
        --cm-ink-heading: #000000;
        --cm-ink-muted: #1F2937;
        --cm-indigo: #1D2A73;
        --cm-navy: #1D2A73;
      }
      .cm-app .btn,
      .cm-app .form-control,
      .cm-app .form-select,
      .cm-app .cm-surface,
      .cm-app .badge,
      .cm-app .alert {
        border-width: 2px !important;
      }
      .cm-app *:focus-visible {
        outline: 3px solid #000000 !important;
        outline-offset: 2px !important;
      }
    }

    /* Windows High Contrast / Forced Colors compatibility */
    @media (forced-colors: active) {
      .cm-header,
      .cm-surface,
      .cm-surface-subtle,
      .cm-case-text,
      .cm-kpi-card,
      .cm-login-card,
      .cm-skip-link {
        border: 1px solid CanvasText !important;
      }
      .cm-app .nav-link.active {
        border-bottom: 3px solid Highlight !important;
      }
      .cm-app *:focus-visible {
        outline: 3px solid Highlight !important;
        outline-offset: 2px !important;
      }
    }
  ")
  shiny::tags$style(shiny::HTML(css_text))
}
