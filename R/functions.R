# Shared helpers for the build scripts in R/.
# Sourced from the repo root: source("R/functions.R")

# Outputs are ungrouped explicitly, so dplyr's regrouping notice is noise
options(dplyr.summarise.inform = FALSE)

# Read file paths from .Renviron and stop with a clear message if any are blank
get_paths <- function(path_vars) {
  paths <- Sys.getenv(path_vars)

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

# Write a CSV the way every deliverable in this repo is written
write_output <- function(df, output_dir, file_name) {
  write.csv(
    df %>% mutate(across(where(is.factor), as.character)),
    file.path(output_dir, file_name),
    row.names = FALSE,
    na = ""
  )
}
