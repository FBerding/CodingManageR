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

#' CodingManageR: Multi-User Qualitative Coding Portal and Training Manager
#'
#' Provides a multi-user R Shiny web application and coder training portal for
#' qualitative text coding across ordinal scales. Supports local SQLite
#' databases for single-user desktop sessions as well as pooled MySQL/MariaDB
#' connections for Open Source Shiny Server deployments.
#'
#' Key capabilities include:
#' - Blind multi-rater category development sessions (no prior gold standards
#'   required) with multi-rater/pairwise reliability metrics and admin
#'   promotion of unanimous cases to gold standards
#' - Sixteen inter-rater reliability and agreement metrics computed via `aifeducation`
#' - Stratified gold-standard training pools across all ordinal scale levels
#' - Live field coding with per-user source and scale permissions
#' - Consolidated master CSV exports and schema-validated CSV imports
#' - On-demand interactive Getting Started spotlight tutorial with role-aware
#'   4-part (admin) and 2-part (coder) tracks
#' - Bilingual (German/English) localization with automatic browser detection
#'
#' @import DBI
#' @import ggplot2
#' @import shiny
#' @importFrom stats setNames
#' @importFrom utils globalVariables head packageName read.csv write.csv2 write.table
#' @keywords internal
"_PACKAGE"

# Suppress R CMD check NSE notes for ggplot2::aes() column symbols
utils::globalVariables(c(
  "username",
  "plot_val",
  "tier",
  "val",
  "sitzung_nr",
  "value",
  "metric_name",
  "val_labels"
))
