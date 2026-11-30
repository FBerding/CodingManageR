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
# LICENSE VIEW MODULE (INTERNAL)
# ==============================================================================
# Displays the verbatim, untranslated English GNU General Public License v3
# text bundled in inst/license/LICENSE_GPL3.md inside a clean, readable card
# with a localized GPL-3 header bar and Continue-to-Dashboard controls.
# ==============================================================================

.license_html_cache <- new.env(parent = emptyenv())

#' Locate the Bundled English GPL-3 License Markdown File
#'
#' Resolves the installed package asset `inst/license/LICENSE_GPL3.md` via
#' `system.file()`, falling back to local source/development paths when running
#' directly from a source checkout.
#'
#' @return Character scalar path to the GPL-3 Markdown file, or `""` if not found.
#' @keywords internal
#' @noRd
find_gpl3_license_file <- function() {
  pkg_path <- system.file("license", "LICENSE_GPL3.md", package = "CodingManageR")
  if (nzchar(pkg_path) && file.exists(pkg_path)) {
    return(pkg_path)
  }

  candidates <- c(
    file.path("inst", "license", "LICENSE_GPL3.md"),
    file.path("public", "assets", "aistudio", "LICENSE_GPL3_4682d36f.md"),
    file.path("..", "..", "inst", "license", "LICENSE_GPL3.md")
  )
  for (cand in candidates) {
    if (file.exists(cand)) {
      return(normalizePath(cand, winslash = "/", mustWork = FALSE))
    }
  }

  ""
}

#' Escape and Format Inline Markdown Constructs for Verbatim License Rendering
#'
#' Preserves verbatim English wording while safely escaping HTML special
#' characters and formatting the exact inline Markdown constructs present in the
#' official GPL-3 Markdown document (`**bold**`, `_italic_`, and autolinks such
#' as `&lt;<http://fsf.org/>&gt;`).
#'
#' @param text Character scalar line or paragraph text.
#' @return Character scalar HTML fragment.
#' @keywords internal
#' @noRd
format_license_inline_html <- function(text) {
  if (is.null(text) || !length(text)) return("")
  s <- as.character(text[1])

  # Preserve literal HTML angle-bracket entities already present in the source
  # (e.g., "&lt;<http://fsf.org/>&gt;") using underscore-free ASCII tokens.
  s <- gsub("&lt;", "@@CMLT@@", s, fixed = TRUE)
  s <- gsub("&gt;", "@@CMGT@@", s, fixed = TRUE)

  # Protect autolinks like <http://fsf.org/> before escaping raw angle brackets
  s <- gsub(
    "<(https?://[^>\\s]+)>",
    "@@CMLINKOPEN@@\\1@@CMLINKCLOSE@@",
    s,
    perl = TRUE
  )

  # Escape raw HTML special characters
  s <- gsub("&", "&amp;", s, fixed = TRUE)
  s <- gsub("<", "&lt;", s, fixed = TRUE)
  s <- gsub(">", "&gt;", s, fixed = TRUE)

  # Convert **bold** and _italic_ spans before restoring <a target="_blank">
  s <- gsub("\\*\\*([^*]+)\\*\\*", "<strong>\\1</strong>", s, perl = TRUE)
  s <- gsub("(^|[^A-Za-z0-9])_([^_]+)_(?=[^A-Za-z0-9]|$)", "\\1<em>\\2</em>", s, perl = TRUE)

  # Restore preserved entities and autolinks
  s <- gsub("@@CMLT@@", "&lt;", s, fixed = TRUE)
  s <- gsub("@@CMGT@@", "&gt;", s, fixed = TRUE)
  s <- gsub(
    "@@CMLINKOPEN@@([^@]+)@@CMLINKCLOSE@@",
    '<a href="\\1" target="_blank" rel="noopener noreferrer">\\1</a>',
    s,
    perl = TRUE
  )

  s
}

#' Convert Verbatim GPL-3 Markdown Lines to Semantic HTML
#'
#' Pure base-R renderer handling setext level-1 headings (`===`), ATX headings
#' (`##`, `###`), bulleted lists (`* ...`), multi-line paragraphs, and trailing
#' two-space hard line breaks without requiring external Markdown dependencies.
#'
#' @param lines Character vector of raw Markdown lines.
#' @return Character scalar containing clean semantic HTML.
#' @keywords internal
#' @noRd
render_gpl3_markdown_html <- function(lines) {
  if (is.null(lines) || length(lines) == 0L) {
    return("")
  }

  # Strip trailing CR from CRLF line endings while preserving trailing spaces
  lines <- sub("\r$", "", as.character(lines))
  n <- length(lines)
  out <- character(0)
  i <- 1L

  format_paragraph_block <- function(block_lines) {
    parts <- character(length(block_lines))
    for (idx in seq_along(block_lines)) {
      raw_line <- block_lines[idx]
      has_hard_break <- grepl("  $", raw_line)
      cleaned <- trimws(raw_line)
      formatted <- format_license_inline_html(cleaned)
      if (idx < length(block_lines)) {
        parts[idx] <- paste0(formatted, if (has_hard_break) "<br/>" else " ")
      } else {
        parts[idx] <- formatted
      }
    }
    paste0("<p>", paste(parts, collapse = ""), "</p>")
  }

  while (i <= n) {
    cur <- lines[i]
    trimmed <- trimws(cur)

    if (!nzchar(trimmed)) {
      i <- i + 1L
      next
    }

    # Setext H1 heading (text followed by === underline)
    if (i < n && grepl("^={3,}\\s*$", lines[i + 1L])) {
      out <- c(out, paste0('<h2 class="cm-license-h1">', format_license_inline_html(trimmed), "</h2>"))
      i <- i + 2L
      next
    }

    # ATX H2 (## ...)
    if (grepl("^##\\s+", trimmed)) {
      heading_txt <- sub("^##\\s+", "", trimmed)
      out <- c(out, paste0('<h3 class="cm-license-h2">', format_license_inline_html(heading_txt), "</h3>"))
      i <- i + 1L
      next
    }

    # ATX H3 (### ...)
    if (grepl("^###\\s+", trimmed)) {
      heading_txt <- sub("^###\\s+", "", trimmed)
      out <- c(out, paste0('<h4 class="cm-license-h3">', format_license_inline_html(heading_txt), "</h4>"))
      i <- i + 1L
      next
    }

    # Unordered list block (* item with optional wrapped continuation lines)
    if (grepl("^\\*\\s+", trimmed)) {
      items <- character(0)
      while (i <= n && grepl("^\\*\\s+", trimws(lines[i]))) {
        item_lines <- sub("^\\*\\s+", "", trimws(lines[i]))
        i <- i + 1L
        while (i <= n) {
          nxt <- trimws(lines[i])
          if (!nzchar(nxt) || grepl("^(\\*\\s+|##+\\s+)", nxt)) {
            break
          }
          item_lines <- c(item_lines, nxt)
          i <- i + 1L
        }
        items <- c(
          items,
          paste0("<li>", format_license_inline_html(paste(item_lines, collapse = " ")), "</li>")
        )
      }
      out <- c(out, paste0('<ul class="cm-license-list">', paste(items, collapse = ""), "</ul>"))
      next
    }

    # Standard paragraph block
    para_lines <- character(0)
    while (i <= n) {
      ln <- lines[i]
      ln_trim <- trimws(ln)
      if (!nzchar(ln_trim) ||
          grepl("^(##+\\s+|\\*\\s+)", ln_trim) ||
          (i < n && grepl("^={3,}\\s*$", lines[i + 1L]))) {
        break
      }
      para_lines <- c(para_lines, ln)
      i <- i + 1L
    }
    if (length(para_lines) > 0L) {
      out <- c(out, format_paragraph_block(para_lines))
    }
  }

  paste(out, collapse = "\n")
}

#' Load and Cache Verbatim English GPL-3 License HTML
#'
#' Reads the bundled English GPL-3 Markdown document verbatim without any
#' translation and caches the rendered HTML string per resolved file path.
#'
#' @param path Optional explicit path to a GPL-3 Markdown file. Defaults to
#'   `find_gpl3_license_file()`.
#' @return A `shiny::HTML` object containing the verbatim English license text.
#' @keywords internal
#' @noRd
load_gpl3_license_html <- function(path = find_gpl3_license_file()) {
  if (is.null(path) || !nzchar(path) || !file.exists(path)) {
    return(shiny::HTML(
      '<p class="text-danger mb-0">GNU General Public License v3 text file could not be located.</p>'
    ))
  }

  cache_key <- normalizePath(path, winslash = "/", mustWork = FALSE)
  if (exists(cache_key, envir = .license_html_cache, inherits = FALSE)) {
    return(shiny::HTML(get(cache_key, envir = .license_html_cache, inherits = FALSE)))
  }

  raw_lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  rendered <- render_gpl3_markdown_html(raw_lines)
  assign(cache_key, rendered, envir = .license_html_cache)
  shiny::HTML(rendered)
}

#' License View Module UI
#'
#' Renders a readable university-styled card with a localized GPL-3 header bar,
#' top and bottom Continue-to-Dashboard action buttons, and the strictly
#' untranslated English GNU General Public License Version 3 text.
#'
#' @param id Module namespace ID.
#' @param lang Active UI language code (`"de"` or `"en"`). Controls only the
#'   header notice and navigation button labels; the GPL-3 license text is
#'   always rendered verbatim in English.
#'
#' @return A Shiny UI tag structure.
#' @keywords internal
#' @noRd
licenseUI <- function(id, lang = "de") {
  ns <- shiny::NS(id)

  shiny::div(
    id = ns("license_workspace"),
    class = "cm-license-wrap",
    shiny::div(
      id = ns("license_card"),
      class = "cm-card cm-license-card",
      shiny::div(
        class = "cm-license-header",
        shiny::div(
          class = "cm-license-header-info",
          shiny::div(
            class = "cm-license-title-row",
            shiny::span(class = "cm-license-badge font-monospace", "GPL-3.0"),
            shiny::h4(class = "cm-license-title mb-0", tr("license.card_title", lang))
          ),
          shiny::p(
            class = "cm-license-notice mb-0",
            tr("license.notice_untranslated", lang)
          )
        ),
        shiny::div(
          class = "cm-license-header-actions",
          shiny::actionButton(
            ns("btn_continue_dashboard_top"),
            label = tr("license.continue_dashboard_btn", lang),
            icon = shiny::icon("arrow-right"),
            class = "btn btn-primary"
          )
        )
      ),
      shiny::div(
        id = ns("license_text_body"),
        class = "cm-license-body",
        shiny::div(
          class = "cm-license-prose",
          lang = "en",
          load_gpl3_license_html()
        )
      ),
      shiny::div(
        class = "cm-license-footer",
        shiny::span(
          class = "text-muted small",
          tr("license.footer_hint", lang)
        ),
        shiny::actionButton(
          ns("btn_continue_dashboard_bottom"),
          label = tr("license.continue_dashboard_btn", lang),
          icon = shiny::icon("arrow-right"),
          class = "btn btn-primary"
        )
      )
    )
  )
}

#' License View Module Server
#'
#' Handles the top and bottom Continue-to-Dashboard buttons by switching the
#' parent application's `main_nav_tabs` directly to `"tab_dashboard"`.
#'
#' @param id Module namespace ID.
#' @param parent_session Parent Shiny `session` owning `main_nav_tabs`.
#' @return Invisibly returns `NULL`.
#' @keywords internal
#' @noRd
licenseServer <- function(id, parent_session) {
  shiny::moduleServer(id, function(input, output, session) {
    go_to_dashboard <- function() {
      if (!is.null(parent_session)) {
        shiny::updateTabsetPanel(parent_session, "main_nav_tabs", selected = "tab_dashboard")
      }
    }

    shiny::observeEvent(input$btn_continue_dashboard_top, {
      go_to_dashboard()
    }, ignoreInit = TRUE)

    shiny::observeEvent(input$btn_continue_dashboard_bottom, {
      go_to_dashboard()
    }, ignoreInit = TRUE)

    invisible(NULL)
  })
}
