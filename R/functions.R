# Shared helpers for the build scripts in R/.
# Sourced from the repo root: source("R/functions.R")

# Outputs are ungrouped explicitly, so dplyr's regrouping notice is noise
options(dplyr.summarise.inform = FALSE)

# Read file paths from .Renviron and stop with a clear message if any are blank
get_paths <- function(path_vars) {
  # names = TRUE keeps names even when only one variable is asked for
  paths <- Sys.getenv(path_vars, names = TRUE)

  if (any(paths == "")) {
    stop(
      "Missing in .Renviron: ", paste(path_vars[paths == ""], collapse = ", "),
      ". Copy .Renviron.example to .Renviron, fill it in and restart R."
    )
  }

  as.list(paths)
}

# Stop with a message when a check fails, so a changed input never yields a quiet wrong answer
assert_that <- function(condition, message) {
  if (!isTRUE(condition)) stop("Check failed: ", message, call. = FALSE)
  invisible(TRUE)
}

# Find a county's 2020 census tract GEOIDs by name in the Census cartographic boundary tract
# file (cb_2022_us_tract_500k), so no FIPS code or range is hard-coded. The file omits a few
# water-only tracts, which hold no households. Returns 11-character GEOIDs as text.
get_county_tract_geoids <- function(tract_shp_file, state_name, county_name) {
  county_tracts <- sf::st_read(tract_shp_file, quiet = TRUE) %>%
    sf::st_drop_geometry() %>%
    filter(STATE_NAME == state_name, NAMELSADCO == county_name)

  county_fips <- unique(paste0(county_tracts$STATEFP, county_tracts$COUNTYFP))
  assert_that(
    length(county_fips) == 1,
    paste0("'", county_name, ", ", state_name, "' matches exactly one county; found ", length(county_fips))
  )

  sort(county_tracts$GEOID)
}

# Geocorr 2022 CSVs carry a second header row of labels; drop it and keep codes as text.
# Reads the tract x place x county subdivision file and builds the 11-character tract GEOID
# (tract is written "1234.56"), the 7-character place GEOID and the 10-character county subdivision GEOID.
read_geocorr_tract_place_cousub <- function(file) {
  read.csv(file, colClasses = "character") %>%
    slice(-1) %>%
    mutate(
      hus20 = as.numeric(hus20),
      tract_geoid = paste0(county, str_pad(str_remove(tract, "\\."), 6, pad = "0")),
      place_geoid = paste0(state, place),
      cousub_geoid = paste0(county, cousub23)
    ) %>%
    select(county, tract_geoid, place, place_geoid, cousub_geoid, hus20)
}

# Path to the newest outputs/ file ending in `suffix` (e.g. "-wayne-tract-municipality-crosswalk.csv").
# Picks by modification time, since dd-mm-yyyy names don't sort by date.
latest_output_file <- function(output_dir, suffix, made_by) {
  files <- list.files(output_dir, paste0(gsub("\\.", "\\\\.", suffix), "$"), full.names = TRUE)
  assert_that(length(files) > 0, paste0("no *", suffix, " in ", output_dir, "; run ", made_by, " first"))
  files[which.max(file.mtime(files))]
}

# Weighted mean costs, income and burdens for grouped, crosswalk-allocated tract x FPL rows.
# Each mean is weighted by its own allocated valid units (already multiplied by afact); the
# allocated valid-unit totals are returned too, for roll-up checks. Used for both the municipal
# and the municipality x FPL tables, so they share one set of formulas.
summarize_allocated_burden <- function(grouped_rows) {
  grouped_rows %>%
    summarize(
      mean_electric_cost = weighted.mean(mean_electric_cost, alloc_electric_units, na.rm = TRUE),
      mean_gas_cost = weighted.mean(mean_gas_cost, alloc_gas_units, na.rm = TRUE),
      mean_other_fuel_cost = weighted.mean(mean_other_fuel_cost, alloc_other_fuel_units, na.rm = TRUE),
      mean_income = weighted.mean(mean_income, alloc_income_units, na.rm = TRUE),
      households = sum(alloc_households),
      n_tracts = n_distinct(tract_geoid),
      income_units = sum(alloc_income_units),
      electric_units = sum(alloc_electric_units),
      gas_units = sum(alloc_gas_units),
      other_fuel_units = sum(alloc_other_fuel_units)
    ) %>%
    ungroup() %>%
    mutate(
      # A fuel with no valid units has no mean and adds 0 to the total
      mean_utility_cost =
        case_when(is.na(mean_electric_cost) ~ 0, TRUE ~ mean_electric_cost) +
        case_when(is.na(mean_gas_cost) ~ 0, TRUE ~ mean_gas_cost) +
        case_when(is.na(mean_other_fuel_cost) ~ 0, TRUE ~ mean_other_fuel_cost),
      energy_burden_pct = 100 * mean_utility_cost / mean_income,
      electric_burden_pct = 100 * mean_electric_cost / mean_income
    )
}

# ---- Workbook helpers (openxlsx) ----------------------------------------------------------
# Adapted from Internal/eep_energy_data_books/R/00_workbook_helpers.R. Numbers are written as
# numbers and formatted by Excel, never pre-rounded or written as text.

WB_STYLES <- list(
  title = openxlsx::createStyle(fontSize = 16, textDecoration = "bold"),
  subtitle = openxlsx::createStyle(fontColour = "#595959", textDecoration = "italic"),
  section = openxlsx::createStyle(textDecoration = "bold", fontSize = 12, fgFill = "#BDD7EE"),
  header = openxlsx::createStyle(
    textDecoration = "bold", fgFill = "#D9E1F2", border = "TopBottom",
    halign = "center", valign = "center", wrapText = TRUE
  ),
  text = openxlsx::createStyle(wrapText = TRUE, valign = "top"),
  bold = openxlsx::createStyle(textDecoration = "bold", valign = "top"),
  link = openxlsx::createStyle(fontColour = "#0563C1", textDecoration = "underline")
)

# A shaded section heading across `width` columns; returns the next row
write_section <- function(wb, sheet, row, heading, width = 2) {
  openxlsx::writeData(wb, sheet, heading, startRow = row, startCol = 1)
  openxlsx::addStyle(wb, sheet, WB_STYLES$section, rows = row, cols = seq_len(width), gridExpand = TRUE)
  row + 1
}

# Label / value pairs: bold labels in column 1, wrapped values in column 2, one pair per row.
#   formats: optional number format per value, for numeric values
# Returns the row after a blank line.
write_pairs <- function(wb, sheet, row, labels, values, formats = NULL) {
  rows <- row + seq_along(labels) - 1
  openxlsx::writeData(wb, sheet, labels, startRow = row, startCol = 1)
  openxlsx::addStyle(wb, sheet, WB_STYLES$bold, rows = rows, cols = 1)
  openxlsx::writeData(wb, sheet, values, startRow = row, startCol = 2)
  if (is.null(formats)) {
    openxlsx::addStyle(wb, sheet, WB_STYLES$text, rows = rows, cols = 2)
  } else {
    for (i in seq_along(values)) {
      openxlsx::addStyle(wb, sheet, openxlsx::createStyle(numFmt = formats[i], halign = "left"), rows = rows[i], cols = 2)
    }
  }
  row + length(labels) + 1
}

# A clickable link with display text (a URL or a mailto: address)
write_link <- function(wb, sheet, row, col, url, text) {
  openxlsx::writeFormula(
    wb, sheet,
    x = sprintf('HYPERLINK("%s", "%s")', url, text),
    startRow = row, startCol = col
  )
  openxlsx::addStyle(wb, sheet, WB_STYLES$link, rows = row, cols = col)
}

# A data table starting at row 1 with a styled, filterable, frozen header row.
#   formats: one Excel number format per column (NA for text columns)
#   widths:  one column width per column
write_data_sheet <- function(wb, sheet, tbl, formats, widths, freeze_col = 2) {
  stopifnot(length(formats) == ncol(tbl), length(widths) == ncol(tbl))
  openxlsx::writeData(wb, sheet, tbl, startRow = 1, startCol = 1, headerStyle = WB_STYLES$header, keepNA = FALSE)
  for (j in which(!is.na(formats))) {
    openxlsx::addStyle(
      wb, sheet, openxlsx::createStyle(numFmt = formats[j]),
      rows = seq_len(nrow(tbl)) + 1, cols = j, stack = TRUE
    )
  }
  openxlsx::setColWidths(wb, sheet, cols = seq_len(ncol(tbl)), widths = widths)
  openxlsx::setRowHeights(wb, sheet, rows = 1, heights = 45)
  openxlsx::freezePane(wb, sheet, firstActiveRow = 2, firstActiveCol = freeze_col)
  openxlsx::addFilter(wb, sheet, rows = 1, cols = seq_len(ncol(tbl)))
}

# Write a CSV the way every deliverable in this repo is written
write_output <- function(df, output_dir, file_name) {
  write.csv(
    df %>% mutate(across(where(is.factor), as.character)),
    file.path(output_dir, file_name),
    row.names = FALSE,
    na = ""
  )
}
