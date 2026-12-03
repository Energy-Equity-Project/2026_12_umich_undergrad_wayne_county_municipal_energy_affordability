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

# Write a CSV the way every deliverable in this repo is written
write_output <- function(df, output_dir, file_name) {
  write.csv(
    df %>% mutate(across(where(is.factor), as.character)),
    file.path(output_dir, file_name),
    row.names = FALSE,
    na = ""
  )
}
