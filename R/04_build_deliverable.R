# Build the final deliverable workbook for this data request.
#
# Sheets:
#   1. Documentation      what the workbook is, who made it and when, contact, key Wayne County
#                         figures, data sources and citations, methods, caveats, suggested citation
#   2. Data Dictionary    every column on sheets 3 and 4
#   3. Municipal Summary  one row per municipality (R/03's municipal table)
#   4. Municipal by FPL   one row per municipality x FPL band (R/03's municipality x FPL table)
#
# Every figure quoted on the Documentation sheet is computed from the data here, never typed.
# The column spec below supplies both the readable headers and the data dictionary, so the two
# cannot drift apart.
#
# Writes:
#   outputs/dd-mm-yyyy-wayne-county-municipal-energy-affordability.xlsx
#
# Run from the repo root, after R/01-R/03: Rscript R/04_build_deliverable.R

# Load required packages
library(tidyverse)
library(openxlsx)
source("R/functions.R")

paths <- get_paths("OUTPUT_DIR")
output_dir <- paths$OUTPUT_DIR
run_date <- Sys.Date()

workbook_title <- "Energy Affordability in Wayne County, MI Municipalities"
repo_name <- "2026_12_umich_undergrad_wayne_county_municipal_energy_affordability"
repo_url <- paste0("https://github.com/Energy-Equity-Project/", repo_name)
sheet_names <- c("Documentation", "Data Dictionary", "Municipal Summary", "Municipal by FPL")
small_group_threshold <- 50

# ---- Inputs -------------------------------------------------------------------------------

geoid_classes <- c(municipality_geoid = "character")

municipal <- read.csv(
  latest_output_file(output_dir, "-wayne-municipal-energy-burden.csv", "R/03"),
  colClasses = geoid_classes
)
municipal_fpl <- read.csv(
  latest_output_file(output_dir, "-wayne-municipal-fpl-energy-burden.csv", "R/03"),
  colClasses = geoid_classes
)
# Tract x FPL table, used only for the county-wide weighted means on the Documentation sheet
tract_fpl <- read.csv(
  latest_output_file(output_dir, "-wayne-tract-fpl-energy-burden.csv", "R/02"),
  colClasses = c(tract_geoid = "character")
)

assert_that(nrow(municipal) == 43, paste("the municipal table has 43 rows; found", nrow(municipal)))
assert_that(nrow(municipal_fpl) == 215, paste("the municipality x FPL table has 215 rows; found", nrow(municipal_fpl)))

# ---- Column spec: headers, dictionary and number formats ----------------------------------

column_spec <- tribble(
  ~col, ~label, ~description, ~units, ~format, ~width,
  "municipality_name", "Municipality",
  "Municipality name. Northville and Plymouth are each both a city and a township; the type tells them apart.",
  "—", NA, 34,
  "municipality_type", "Municipality type",
  "City, charter township or township.",
  "—", NA, 16,
  "municipality_geoid", "County subdivision GEOID",
  "2020 Census county subdivision code (state + county + county subdivision). Every Michigan city and township is a county subdivision.",
  "—", NA, 14,
  "crosses_county_line", "Crosses county line",
  "Yes if the municipality extends beyond Wayne County (Northville city, Grosse Pointe Shores). Figures cover only the Wayne County portion.",
  "Yes / No", NA, 11,
  "fpl", "Income band (% of FPL)",
  "Household income as a percentage of the federal poverty level: 0-100%, 100-150%, 150-200%, 200-400% or 400%+.",
  "—", NA, 13,
  "energy_burden_pct", "Energy burden (%)",
  "Weighted mean energy burden: 100 × mean utility cost / mean income. This is average cost over average income, not the average of individual households' burdens.",
  "% of income", "0.00", 11,
  "electric_burden_pct", "Electric burden (%)",
  "Weighted mean electric burden: 100 × mean electric cost / mean income.",
  "% of income", "0.00", 11,
  "mean_utility_cost", "Mean utility cost ($/yr)",
  "Mean household energy (utility) cost: mean electric + mean gas + mean other fuel cost.",
  "$ per year", "$#,##0", 12,
  "mean_income", "Mean income ($/yr)",
  "Mean household income, weighted by households with valid income data.",
  "$ per year", "$#,##0", 12,
  "mean_electric_cost", "Mean electric cost ($/yr)",
  "Mean household electricity cost, weighted by households with valid electricity data.",
  "$ per year", "$#,##0", 12,
  "mean_gas_cost", "Mean gas cost ($/yr)",
  "Mean household utility gas cost, weighted by households with valid gas data.",
  "$ per year", "$#,##0", 12,
  "mean_other_fuel_cost", "Mean other fuel cost ($/yr)",
  "Mean household cost of other fuels (fuel oil, propane, wood, etc.), weighted by households with valid other-fuel data.",
  "$ per year", "$#,##0", 12,
  "households", "Households",
  "Estimated number of households (occupied housing units) in the municipality, or in the municipality's income band.",
  "households", "#,##0", 12,
  "unaffordable_energy_households", "Households above 6% energy burden",
  "Estimated households with an energy burden above 6% of income. Assumes every household in a census tract × income band has that group's average burden.",
  "households", "#,##0", 14,
  "pct_unaffordable_energy", "% of households above 6% energy burden",
  "100 × households above 6% energy burden / households.",
  "% of households", "0.0", 14,
  "unaffordable_electric_households", "Households above 4% electric burden",
  "Estimated households with an electric burden above 4% of income, under the same assumption.",
  "households", "#,##0", 14,
  "pct_unaffordable_electric", "% of households above 4% electric burden",
  "100 × households above 4% electric burden / households.",
  "% of households", "0.0", 14,
  "n_tracts", "Census tracts",
  "Number of 2020 census tracts contributing data.",
  "tracts", "0", 9
)

municipal_cols <- c(
  "municipality_name", "municipality_type", "municipality_geoid", "crosses_county_line",
  "energy_burden_pct", "electric_burden_pct",
  "mean_utility_cost", "mean_income", "mean_electric_cost", "mean_gas_cost", "mean_other_fuel_cost",
  "households",
  "unaffordable_energy_households", "pct_unaffordable_energy",
  "unaffordable_electric_households", "pct_unaffordable_electric",
  "n_tracts"
)
municipal_fpl_cols <- c(
  "municipality_name", "municipality_type", "municipality_geoid", "crosses_county_line", "fpl",
  "energy_burden_pct", "electric_burden_pct",
  "households", "mean_income",
  "mean_utility_cost", "mean_electric_cost", "mean_gas_cost", "mean_other_fuel_cost",
  "n_tracts"
)

assert_that(
  setequal(column_spec$col, union(municipal_cols, municipal_fpl_cols)) && !any(duplicated(column_spec$col)),
  "every data column has exactly one entry in the column spec, and every entry is used"
)
assert_that(all(municipal_cols %in% names(municipal)), "the municipal CSV has every column the sheet needs")
assert_that(all(municipal_fpl_cols %in% names(municipal_fpl)), "the municipality x FPL CSV has every column the sheet needs")

# Select a sheet's columns in order, make text columns readable and apply the readable headers
prepare_sheet <- function(df, cols) {
  spec <- column_spec[match(cols, column_spec$col), ]
  df %>%
    select(all_of(cols)) %>%
    mutate(
      municipality_type = str_to_sentence(municipality_type),
      crosses_county_line = case_when(as.logical(crosses_county_line) ~ "Yes", TRUE ~ "No")
    ) %>%
    set_names(spec$label)
}

municipal_sheet <- prepare_sheet(municipal, municipal_cols)
municipal_fpl_sheet <- prepare_sheet(municipal_fpl, municipal_fpl_cols)

data_dictionary <- bind_rows(
  column_spec[match(municipal_cols, column_spec$col), ] %>% mutate(sheet = sheet_names[3]),
  column_spec[match(municipal_fpl_cols, column_spec$col), ] %>% mutate(sheet = sheet_names[4])
) %>%
  select(Sheet = sheet, Column = label, Description = description, Units = units)

# ---- Key figures for the Documentation sheet (computed, never typed) ----------------------

# County-wide weighted means from the tract x FPL table, the same formulas as the municipal table
county <- tract_fpl %>%
  summarize(
    mean_electric_cost = weighted.mean(mean_electric_cost, electric_units, na.rm = TRUE),
    mean_gas_cost = weighted.mean(mean_gas_cost, gas_units, na.rm = TRUE),
    mean_other_fuel_cost = weighted.mean(mean_other_fuel_cost, other_fuel_units, na.rm = TRUE),
    mean_income = weighted.mean(mean_income, income_units, na.rm = TRUE),
    households = sum(housing_units)
  ) %>%
  mutate(
    mean_utility_cost = mean_electric_cost + mean_gas_cost + mean_other_fuel_cost,
    energy_burden_pct = 100 * mean_utility_cost / mean_income,
    electric_burden_pct = 100 * mean_electric_cost / mean_income
  )

assert_that(
  abs(county$households - sum(municipal$households)) < 1e-6,
  "county households from the tract table equal the sum of municipal households"
)

unaffordable_energy_total <- sum(municipal$unaffordable_energy_households)
unaffordable_electric_total <- sum(municipal$unaffordable_electric_households)
n_small_groups <- sum(municipal_fpl$households < small_group_threshold)
highest <- municipal %>% slice_max(energy_burden_pct, n = 1)
highest_share <- municipal %>% slice_max(pct_unaffordable_energy, n = 1)

key_figures <- tribble(
  ~label, ~value, ~format,
  "Households", county$households, "#,##0",
  "Energy burden (%)", county$energy_burden_pct, "0.00",
  "Electric burden (%)", county$electric_burden_pct, "0.00",
  "Mean utility cost ($/yr)", county$mean_utility_cost, "$#,##0",
  "Mean income ($/yr)", county$mean_income, "$#,##0",
  "Households above 6% energy burden", unaffordable_energy_total, "#,##0",
  "% of households above 6% energy burden", 100 * unaffordable_energy_total / county$households, "0.0",
  "Households above 4% electric burden", unaffordable_electric_total, "#,##0",
  "% of households above 4% electric burden", 100 * unaffordable_electric_total / county$households, "0.0"
)

# ---- Documentation text -------------------------------------------------------------------

date_prepared <- paste0(format(run_date, "%B "), as.integer(format(run_date, "%d")), format(run_date, ", %Y"))

about <- tribble(
  ~label, ~value,
  "Prepared by", "Energy Equity Project",
  "Prepared for", "A University of Michigan undergraduate student",
  "Date prepared", date_prepared,
  "Geography", "Wayne County, Michigan: 43 municipalities (34 cities and 9 townships)",
  "Request", paste(
    "Energy burden, energy costs by fuel, mean income, and the number and share of households with",
    "unaffordable energy (above 6%) and electric (above 4%) burdens, for each municipality in Wayne County."
  )
)

sheet_guide <- tribble(
  ~label, ~value,
  sheet_names[1], "This sheet: sources, citations, methods, caveats and contact.",
  sheet_names[2], "Definition and units of every column on the two data sheets.",
  sheet_names[3], "One row per municipality (43), sorted from highest to lowest energy burden.",
  sheet_names[4], "One row per municipality × household income band (215): 5 bands as % of the federal poverty level (FPL)."
)

# MLA 9 works cited, alphabetical by first word. Entries whose author is also the publisher start with the
# title. Excel cells can't italicize part of a cell, so titles are plain text here.
sources <- tribble(
  ~label, ~citation, ~use, ~url,
  "Census cartographic boundary tracts",
  paste(
    "Cartographic Boundary Files: Census Tracts, 1:500,000, 2022. U.S. Census Bureau,",
    "www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html."
  ),
  "Identifies Wayne County's 2020 census tracts by name.",
  "https://www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html",
  "Geocorr 2022",
  paste(
    "Geocorr 2022: Geographic Correspondence Engine. Version 1.9, Missouri Census Data Center, 31 Aug. 2026,",
    "mcdc.missouri.edu/applications/geocorr2022.html. Accessed 3 Dec. 2026."
  ),
  paste(
    "2020 census tract to 2020 place and county subdivision, Michigan, weighted by 2020 Census housing units.",
    "Provides the share of each tract's housing units in each municipality."
  ),
  "https://mcdc.missouri.edu/applications/geocorr2022.html",
  "Census TIGER/Line 2020",
  paste(
    "2020 TIGER/Line Shapefiles: Places and County Subdivisions, Michigan. U.S. Census Bureau,",
    "www2.census.gov/geo/tiger/TIGER2020/. Accessed 3 Dec. 2026."
  ),
  "Defines the municipalities and their codes, and the boundaries in the accompanying GeoPackage.",
  "https://www2.census.gov/geo/tiger/TIGER2020/",
  "DOE LEAD Tool",
  paste(
    "U.S. Department of Energy. Low-Income Energy Affordability Data (LEAD) Tool. 2024 release, Open Energy Data",
    "Initiative, data.openei.org/submissions/6219. Accessed 6 Aug. 2025."
  ),
  paste(
    "2022 data, modelled from American Community Survey 2018–2022 5-year microdata. Census tract × income band",
    "cohort files for Michigan provide household counts, incomes and electricity, gas and other-fuel costs."
  ),
  "https://data.openei.org/submissions/6219"
) %>%
  mutate(value = paste0(citation, "\n", use))

methods <- c(
  "Municipalities are Wayne County's 34 cities and 9 townships, identified by their 2020 Census county subdivision codes.",
  paste(
    "For each census tract × income band, DOE LEAD cohorts give weighted mean electric, gas and other-fuel costs and",
    "mean income, each weighted by the households with valid data for that measure, and the number of households."
  ),
  paste(
    "Tracts are shared out to municipalities by the share of each tract's 2020 housing units in each municipality",
    "(Geocorr 2022). Household counts are multiplied by that share before summing. Only one tract in the county is",
    "split, between Detroit and Hamtramck."
  ),
  paste(
    "Municipal (and municipal × income band) means are recomputed from the shared-out households, never by averaging",
    "tract figures. Mean utility cost = electric + gas + other fuel cost. Energy burden = 100 × mean utility cost /",
    "mean income. Electric burden = 100 × mean electric cost / mean income."
  ),
  paste(
    "Unaffordable households: every household in a census tract × income band is assumed to have that group's",
    "average burden. A group with an energy burden above 6% counts all of its households as having an unaffordable",
    "energy burden; a group with an electric burden above 4% counts all of its households as having an unaffordable",
    "electric burden. Counts are shared out to municipalities the same way, and the percentages divide them by",
    "the municipality's households."
  )
)

caveats <- c(
  "Costs and incomes are DOE LEAD modelled estimates for 2018–2022, not metered utility bills.",
  paste(
    "Burdens are a group's average cost divided by its average income, not the average of individual households'",
    "burdens. Because incomes vary much more than energy costs, municipal averages sit far below the burdens of",
    "low-income households: compare the Municipal by FPL sheet."
  ),
  paste(
    "The unaffordable counts are all-or-nothing by tract × income band: households in a group above the threshold",
    "whose own burden is lower are counted, and households in a group below it whose own burden is higher are not."
  ),
  paste0(
    n_small_groups, " municipality × income band rows have fewer than ", small_group_threshold,
    " households; their figures rest on few modelled households and should be used with caution."
  ),
  "Northville city and Grosse Pointe Shores extend beyond Wayne County. Their figures cover the Wayne County portion only.",
  "Weights that share tracts out to municipalities are fixed at 2020 Census housing units.",
  "Median household income is not included in this workbook."
)

# MLA 9 date: day, abbreviated month (May, June and July in full), year
mla_months <- c("Jan.", "Feb.", "Mar.", "Apr.", "May", "June", "July", "Aug.", "Sept.", "Oct.", "Nov.", "Dec.")
date_mla <- paste(as.integer(format(run_date, "%d")), mla_months[as.integer(format(run_date, "%m"))], format(run_date, "%Y"))

citation <- paste0(
  workbook_title, ". Energy Equity Project, ", date_mla,
  ". Prepared for a University of Michigan undergraduate student."
)

# The public GitHub repository holding the code that builds this workbook (MLA: author, title, platform, date, URL)
citation_code <- paste0(
  "Energy Equity Project. ", repo_name, ". GitHub, ", date_mla, ", ", str_remove(repo_url, "^https://"), "."
)

# ---- Build workbook -----------------------------------------------------------------------

wb <- createWorkbook(creator = "Energy Equity Project", title = workbook_title)
for (s in sheet_names) addWorksheet(wb, s, gridLines = s %in% sheet_names[3:4])

# Sheet 1: Documentation (labels in column A, text in column B, links in column C)
doc <- sheet_names[1]
setColWidths(wb, doc, cols = 1:3, widths = c(30, 110, 16))

writeData(wb, doc, workbook_title, startRow = 1, startCol = 1)
addStyle(wb, doc, WB_STYLES$title, rows = 1, cols = 1)
writeData(wb, doc, paste("Prepared by the Energy Equity Project on", date_prepared), startRow = 2, startCol = 1)
addStyle(wb, doc, WB_STYLES$subtitle, rows = 2, cols = 1)
row <- 4

row <- write_section(wb, doc, row, "About this data summary", width = 3)
row <- write_pairs(wb, doc, row, about$label, about$value)

row <- write_section(wb, doc, row, "Contact", width = 3)
writeData(wb, doc, c("Organization", "Email", "Website"), startRow = row, startCol = 1)
addStyle(wb, doc, WB_STYLES$bold, rows = row + 0:2, cols = 1)
writeData(wb, doc, "Energy Equity Project", startRow = row, startCol = 2)
write_link(wb, doc, row + 1, 2, "mailto:data@energyequityproject.org", "data@energyequityproject.org")
write_link(wb, doc, row + 2, 2, "https://energyequityproject.org/", "https://energyequityproject.org/")
row <- row + 4

row <- write_section(wb, doc, row, "Sheets in this workbook", width = 3)
row <- write_pairs(wb, doc, row, sheet_guide$label, sheet_guide$value)

row <- write_section(wb, doc, row, "Key figures: Wayne County", width = 3)
key_figures_row <- row
row <- write_pairs(wb, doc, row, key_figures$label, key_figures$value, formats = key_figures$format)

row <- write_section(wb, doc, row, "Data sources and citations (MLA)", width = 3)
for (i in seq_len(nrow(sources))) {
  write_link(wb, doc, row + i - 1, 3, sources$url[i], "Link")
}
row <- write_pairs(wb, doc, row, sources$label, sources$value)

row <- write_section(wb, doc, row, "Methods", width = 3)
row <- write_pairs(wb, doc, row, paste0(seq_along(methods), "."), methods)

row <- write_section(wb, doc, row, "Caveats", width = 3)
row <- write_pairs(wb, doc, row, paste0(seq_along(caveats), "."), caveats)

row <- write_section(wb, doc, row, "Suggested citation (MLA)", width = 3)
write_link(wb, doc, row + 1, 3, repo_url, "Link")
row <- write_pairs(wb, doc, row, c("This workbook", "Code (GitHub)"), c(citation, citation_code))

# Sheet 2: Data Dictionary
write_data_sheet(
  wb, sheet_names[2], data_dictionary,
  formats = rep(NA, 4), widths = c(20, 36, 90, 16), freeze_col = 1
)
addStyle(wb, sheet_names[2], WB_STYLES$text, rows = seq_len(nrow(data_dictionary)) + 1, cols = 1:4,
         gridExpand = TRUE, stack = TRUE)

# Sheets 3 and 4: data
for (sheet_index in 3:4) {
  cols <- list(municipal_cols, municipal_fpl_cols)[[sheet_index - 2]]
  tbl <- list(municipal_sheet, municipal_fpl_sheet)[[sheet_index - 2]]
  spec <- column_spec[match(cols, column_spec$col), ]
  write_data_sheet(wb, sheet_names[sheet_index], tbl, formats = spec$format, widths = spec$width)
}

output_file <- file.path(output_dir, paste0(format(run_date, "%d-%m-%Y"), "-wayne-county-municipal-energy-affordability.xlsx"))
saveWorkbook(wb, output_file, overwrite = TRUE)

# ---- Re-read checks -----------------------------------------------------------------------

assert_that(identical(getSheetNames(output_file), sheet_names), "the workbook's sheets are in the expected order")

# Numbers must be stored at full precision; Excel formats only change how they display
compare_sheet <- function(sheet, expected) {
  read_back <- read.xlsx(output_file, sheet = sheet, check.names = FALSE, sep.names = " ")
  assert_that(identical(names(read_back), names(expected)), paste(sheet, "headers match"))
  assert_that(nrow(read_back) == nrow(expected), paste(sheet, "row count matches"))
  numeric_cols <- names(expected)[map_lgl(expected, is.numeric)]
  gap <- max(map_dbl(numeric_cols, ~ max(abs(read_back[[.x]] - expected[[.x]]))))
  assert_that(gap < 1e-9, paste(sheet, "numbers match the CSVs; max gap", gap))
  text_cols <- setdiff(names(expected), numeric_cols)
  assert_that(
    all(map_lgl(text_cols, ~ identical(as.character(read_back[[.x]]), as.character(expected[[.x]])))),
    paste(sheet, "text columns match")
  )
}

compare_sheet(sheet_names[3], municipal_sheet)
compare_sheet(sheet_names[4], municipal_fpl_sheet)
compare_sheet(sheet_names[2], data_dictionary)

# Key figures written on the Documentation sheet equal the values computed from the data
key_read <- read.xlsx(
  output_file, sheet = doc, rows = key_figures_row + seq_len(nrow(key_figures)) - 1, cols = 1:2, colNames = FALSE
)
assert_that(
  identical(key_read[[1]], key_figures$label) && max(abs(as.numeric(key_read[[2]]) - key_figures$value)) < 1e-9,
  "the Documentation sheet's key figures match the data"
)

# ---- Summary ------------------------------------------------------------------------------

cat("\nDeliverable workbook\n")
cat("  File:            ", output_file, "\n")
cat("  Sheets:          ", paste(sheet_names, collapse = " | "), "\n")
cat("  Municipal rows:  ", nrow(municipal_sheet), "\n")
cat("  Municipal x FPL: ", nrow(municipal_fpl_sheet), "\n")
cat("  Dictionary rows: ", nrow(data_dictionary), "\n")
cat("  Date prepared:   ", date_prepared, "\n")
cat(sprintf("  Wayne County:     energy burden %.2f%%, %s households (%.1f%%) above 6%% energy burden\n",
            county$energy_burden_pct, format(round(unaffordable_energy_total), big.mark = ","),
            100 * unaffordable_energy_total / county$households))
cat("  Highest energy burden:", highest$municipality_name, sprintf("(%.2f%%)", highest$energy_burden_pct), "\n")
cat("  Highest share above 6%:", highest_share$municipality_name, sprintf("(%.1f%%)", highest_share$pct_unaffordable_energy), "\n")
