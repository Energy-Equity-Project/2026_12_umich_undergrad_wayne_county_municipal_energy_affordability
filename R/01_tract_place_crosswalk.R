# Build the Wayne County, MI census tract -> municipality (Census place) crosswalk and the
# municipal GIS layer for this request.
#
# Weights come from Geocorr 2022 (MCDC): 2020 tract -> 2020 place, weighted by 2020 Census
# housing units. Geocorr sums 2020 block housing units, and blocks nest in both tracts and
# places, so afact = share of the tract's housing units in each place. It plays the role
# HUD TRACT-ZIP res_ratio played in earlier work, but lands on municipalities, not postal cities.
#
# Michigan townships are not Census places. Housing units outside every place (Geocorr
# place 99999) are kept as one "outside any Census place" row so county totals are conserved.
#
# Writes:
#   outputs/dd-mm-yyyy-wayne-tract-place-crosswalk.csv  one row per tract x place (Wayne portion)
#   outputs/dd-mm-yyyy-wayne-places.csv                one row per place, plus the outside-place row
#   outputs/dd-mm-yyyy-wayne-places.gpkg               place polygons (TIGER/Line 2020)
#   temp/hud_postal_city_vs_place.csv                  diagnostic, not delivered
#   temp/wayne_places_over_tracts.png                  visual check, not delivered
#
# Run from the repo root: Rscript R/01_tract_place_crosswalk.R

# Load required packages; arrow is namespace-qualified because it masks dplyr verbs
library(tidyverse)
library(sf)
library(readxl)
source("R/functions.R")

paths <- get_paths(c(
  "GEOCORR_TRACT_PLACE_FILE", "PLACE_SHP_FILE", "LEAD_ROLLUP_FILE",
  "HUD_TRACT_ZIP_FILE", "TRACT_SHP_FILE", "OUTPUT_DIR"
))
output_dir <- paths$OUTPUT_DIR
temp_dir <- "temp"
run_date <- format(Sys.Date(), "%d-%m-%Y")

wayne_fips <- "26163"
outside_place_geoid <- "2699999"
outside_place_name <- "Wayne County, outside any Census place"

# Wayne County's 34 cities (Census place names). Every one must come through as a place.
wayne_cities <- c(
  "Allen Park", "Belleville", "Dearborn", "Dearborn Heights", "Detroit", "Ecorse",
  "Flat Rock", "Garden City", "Gibraltar", "Grosse Pointe", "Grosse Pointe Farms",
  "Grosse Pointe Park", "Village of Grosse Pointe Shores", "Grosse Pointe Woods",
  "Hamtramck", "Harper Woods", "Highland Park", "Inkster", "Lincoln Park", "Livonia",
  "Melvindale", "Northville", "Plymouth", "River Rouge", "Riverview", "Rockwood",
  "Romulus", "Southgate", "Taylor", "Trenton", "Wayne", "Westland", "Woodhaven", "Wyandotte"
)

# ---- Geocorr tract -> place weights -------------------------------------------------------

geocorr_mi <- read_geocorr_tract_place(paths$GEOCORR_TRACT_PLACE_FILE)

assert_that(all(nchar(geocorr_mi$tract_geoid) == 11), "every tract GEOID has 11 characters")
assert_that(all(nchar(geocorr_mi$place_geoid) == 7), "every place GEOID has 7 characters")

# Statewide housing units per place, to flag places that cross the Wayne County line
place_hus_statewide <- geocorr_mi %>%
  filter(place != "99999") %>%
  group_by(place_geoid) %>%
  summarize(place_hus20_statewide = sum(hus20)) %>%
  ungroup()

# Recompute afact from hus20 instead of using Geocorr's 4-decimal rounding, so weights sum to exactly 1
wayne_crosswalk <- geocorr_mi %>%
  filter(county == wayne_fips) %>%
  group_by(tract_geoid) %>%
  mutate(
    tract_hus20 = sum(hus20),
    afact = hus20 / tract_hus20
  ) %>%
  ungroup()

afact_check <- wayne_crosswalk %>%
  group_by(tract_geoid) %>%
  summarize(geocorr_sum = sum(afact_geocorr), afact_sum = sum(afact)) %>%
  ungroup()

assert_that(all(abs(afact_check$geocorr_sum - 1) < 1e-3), "Geocorr afact sums to 1 per tract within rounding")
assert_that(all(abs(afact_check$afact_sum - 1) < 1e-12), "recomputed afact sums to exactly 1 per tract")
assert_that(
  max(abs(wayne_crosswalk$afact - wayne_crosswalk$afact_geocorr)) < 1e-3,
  "recomputed afact matches Geocorr's rounded afact"
)

# ---- TIGER/Line 2020 places ---------------------------------------------------------------

wayne_place_geoids <- wayne_crosswalk %>%
  filter(place != "99999") %>%
  distinct(place_geoid) %>%
  pull()

places_mi <- st_read(paths$PLACE_SHP_FILE, quiet = TRUE)

wayne_places_sf <- places_mi %>%
  filter(GEOID %in% wayne_place_geoids) %>%
  transmute(
    place_geoid = GEOID,
    place_name = NAME,
    place_name_full = NAMELSAD,
    place_type = case_when(
      LSAD == "25" ~ "city",
      LSAD == "47" ~ "village",
      LSAD == "57" ~ "CDP",
      TRUE ~ paste("other LSAD", LSAD)
    )
  )

assert_that(
  setequal(wayne_places_sf$place_geoid, wayne_place_geoids),
  "every Wayne place in Geocorr is in TIGER/Line 2020 places, and the reverse"
)

missing_cities <- setdiff(wayne_cities, wayne_places_sf$place_name[wayne_places_sf$place_type == "city"])
assert_that(
  length(missing_cities) == 0,
  paste("all 34 Wayne cities are places; missing:", paste(missing_cities, collapse = ", "))
)

# ---- Crosswalk with place attributes ------------------------------------------------------

place_attributes <- wayne_places_sf %>%
  st_drop_geometry() %>%
  bind_rows(tibble(
    place_geoid = outside_place_geoid,
    place_name = outside_place_name,
    place_name_full = outside_place_name,
    place_type = "outside any place"
  ))

wayne_crosswalk <- wayne_crosswalk %>%
  mutate(place_geoid = case_when(place == "99999" ~ outside_place_geoid, TRUE ~ place_geoid)) %>%
  left_join(place_attributes, by = "place_geoid") %>%
  left_join(place_hus_statewide, by = "place_geoid")

assert_that(!any(is.na(wayne_crosswalk$place_name)), "every crosswalk row has a place name")

# Places summary: Wayne-portion housing units and the county-line flag
wayne_places <- wayne_crosswalk %>%
  group_by(place_geoid, place_name, place_name_full, place_type) %>%
  summarize(
    n_tracts = n_distinct(tract_geoid),
    n_tracts_whole = sum(afact == 1),
    place_hus20_wayne = sum(hus20),
    place_hus20_statewide = first(place_hus20_statewide)
  ) %>%
  ungroup() %>%
  mutate(
    crosses_county_line = case_when(
      place_type == "outside any place" ~ FALSE,
      place_hus20_wayne < place_hus20_statewide ~ TRUE,
      TRUE ~ FALSE
    ),
    share_of_wayne_hus20 = place_hus20_wayne / sum(place_hus20_wayne)
  ) %>%
  arrange(place_type == "outside any place", desc(place_hus20_wayne))

wayne_crosswalk <- wayne_crosswalk %>%
  left_join(wayne_places %>% select(place_geoid, crosses_county_line), by = "place_geoid")

# Conservation: allocating each tract's housing units by afact reproduces the county total
wayne_hus20 <- wayne_crosswalk %>% distinct(tract_geoid, tract_hus20) %>% pull(tract_hus20) %>% sum()
assert_that(
  abs(sum(wayne_crosswalk$afact * wayne_crosswalk$tract_hus20) - wayne_hus20) < 1e-6,
  "allocated housing units sum to the Wayne County total"
)
assert_that(
  abs(sum(wayne_places$place_hus20_wayne) - wayne_hus20) < 1e-6,
  "place housing units, including outside any place, sum to the Wayne County total"
)

# ---- Coverage against DOE LEAD 2022 tracts ------------------------------------------------

lead_wayne <- arrow::open_dataset(paths$LEAD_ROLLUP_FILE) %>%
  filter(fip >= 26163000000, fip < 26164000000) %>%
  select(fip, total_households) %>%
  collect() %>%
  mutate(tract_geoid = sprintf("%011.0f", fip))   # fip is a double; restore leading zeros

lead_not_in_crosswalk <- setdiff(lead_wayne$tract_geoid, wayne_crosswalk$tract_geoid)

assert_that(
  length(lead_not_in_crosswalk) == 0,
  paste("every Wayne LEAD tract is in the crosswalk; missing:", paste(lead_not_in_crosswalk, collapse = ", "))
)

crosswalk_not_in_lead <- wayne_crosswalk %>%
  filter(!tract_geoid %in% lead_wayne$tract_geoid) %>%
  group_by(tract_geoid) %>%
  summarize(tract_hus20 = first(tract_hus20), places = paste(place_name, collapse = "; ")) %>%
  ungroup()

# ---- Diagnostic: HUD postal city vs Census place ------------------------------------------

hud_top_city <- read_excel(paths$HUD_TRACT_ZIP_FILE) %>%
  select(tract_geoid = tract, zip_code = geoid, hud_city = city, res_ratio) %>%
  mutate(tract_geoid = as.character(tract_geoid)) %>%
  filter(str_starts(tract_geoid, wayne_fips)) %>%
  group_by(tract_geoid, hud_city) %>%
  summarize(res_ratio = sum(res_ratio)) %>%
  ungroup() %>%
  group_by(tract_geoid) %>%
  slice_max(res_ratio, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  mutate(hud_city = str_to_title(hud_city))

place_top <- wayne_crosswalk %>%
  group_by(tract_geoid) %>%
  slice_max(afact, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  select(tract_geoid, top_place = place_name, top_place_afact = afact)

postal_vs_place <- place_top %>%
  left_join(hud_top_city, by = "tract_geoid") %>%
  mutate(
    match = case_when(
      is.na(hud_city) ~ "no HUD match",
      top_place == outside_place_name ~ "outside any place",
      str_to_lower(hud_city) == str_to_lower(str_remove(top_place, "^Village of ")) ~ "same name",
      TRUE ~ "different name"
    )
  )

write.csv(postal_vs_place, file.path(temp_dir, "hud_postal_city_vs_place.csv"), row.names = FALSE)

# ---- Visual check map ---------------------------------------------------------------------

wayne_tracts_sf <- st_read(paths$TRACT_SHP_FILE, quiet = TRUE) %>%
  filter(STATEFP == "26", COUNTYFP == "163") %>%
  st_transform(st_crs(wayne_places_sf))

check_map <- ggplot() +
  geom_sf(data = wayne_tracts_sf, fill = "grey95", color = "grey70", linewidth = 0.1) +
  geom_sf(data = wayne_places_sf, aes(fill = place_type), alpha = 0.4, color = "black", linewidth = 0.3) +
  labs(
    title = "Wayne County census places over 2020 census tracts",
    subtitle = "Unshaded tracts are outside every Census place (mostly townships)",
    fill = "Place type"
  ) +
  theme_void()

ggsave(file.path(temp_dir, "wayne_places_over_tracts.png"), check_map, width = 9, height = 8, dpi = 150)

# ---- Write outputs ------------------------------------------------------------------------

crosswalk_out <- wayne_crosswalk %>%
  select(
    tract_geoid, place_geoid, place_name, place_type, crosses_county_line,
    hus20_intersection = hus20, tract_hus20, afact
  ) %>%
  arrange(tract_geoid, desc(afact))

write_output(crosswalk_out, output_dir, paste0(run_date, "-wayne-tract-place-crosswalk.csv"))
write_output(wayne_places, output_dir, paste0(run_date, "-wayne-places.csv"))

wayne_places_sf %>%
  left_join(
    wayne_places %>% select(place_geoid, place_hus20_wayne, place_hus20_statewide, crosses_county_line),
    by = "place_geoid"
  ) %>%
  st_write(file.path(output_dir, paste0(run_date, "-wayne-places.gpkg")), delete_dsn = TRUE, quiet = TRUE)

# ---- Summary ------------------------------------------------------------------------------

split_tracts <- wayne_crosswalk %>% count(tract_geoid) %>% filter(n > 1)
outside <- wayne_places %>% filter(place_type == "outside any place")

cat("\nWayne County tract -> place crosswalk\n")
cat("  Tracts with housing units (Geocorr):", n_distinct(wayne_crosswalk$tract_geoid), "\n")
cat("  DOE LEAD tracts, all matched:       ", nrow(lead_wayne), "\n")
cat("  Crosswalk tracts not in LEAD:       ", nrow(crosswalk_not_in_lead),
    "(", sum(crosswalk_not_in_lead$tract_hus20), "housing units )\n")
cat("  Places:", nrow(wayne_places_sf), "-", paste(names(table(wayne_places_sf$place_type)), table(wayne_places_sf$place_type), collapse = ", "), "\n")
cat("  Tracts split across places:         ", nrow(split_tracts), "\n")
cat("  Places crossing the county line:    ",
    paste(wayne_places$place_name[wayne_places$crosses_county_line], collapse = ", "), "\n")
cat("  Housing units outside any place:    ", outside$place_hus20_wayne, "of", wayne_hus20,
    sprintf("(%.1f%%)", 100 * outside$share_of_wayne_hus20), "in", outside$n_tracts, "tracts\n")
cat("  HUD top postal city vs top place:   ",
    paste(names(table(postal_vs_place$match)), table(postal_vs_place$match), collapse = ", "), "\n")
if (nrow(crosswalk_not_in_lead) > 0) print(crosswalk_not_in_lead, n = Inf)
