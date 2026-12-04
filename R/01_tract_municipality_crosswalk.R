# Build the Wayne County, MI census tract -> municipality crosswalk and the municipal GIS layer
# for this request.
#
# Wayne County has 43 municipalities: 34 cities and 9 townships. Cities are Census places;
# Michigan townships are not places, only county subdivisions. Every Michigan city is also its
# own county subdivision, so all 43 municipalities are county subdivisions, and each city's
# place code equals its county subdivision code.
#
# Weights come from one Geocorr 2022 (MCDC) query: 2020 tract -> place x county subdivision,
# weighted by 2020 Census housing units. Geocorr sums 2020 block housing units, and blocks nest
# in tracts, places and county subdivisions, so afact = share of the tract's housing units in
# each municipality. Housing units outside every place land in their township. afact plays the
# role HUD TRACT-ZIP res_ratio played in earlier work, but lands on municipalities, not postal cities.
#
# Writes:
#   outputs/dd-mm-yyyy-wayne-tract-municipality-crosswalk.csv  one row per tract x municipality
#   outputs/dd-mm-yyyy-wayne-municipalities.csv               one row per municipality (43)
#   outputs/dd-mm-yyyy-wayne-municipalities.gpkg              boundaries: cities from 2020 places,
#                                                             townships from 2020 county subdivisions
#   temp/hud_postal_city_vs_municipality.csv                  diagnostic, not delivered
#   temp/wayne_municipalities_over_tracts.png                 visual check, not delivered
#
# Run from the repo root: Rscript R/01_tract_municipality_crosswalk.R

# Load required packages; arrow is namespace-qualified because it masks dplyr verbs
library(tidyverse)
library(sf)
library(readxl)
source("R/functions.R")

paths <- get_paths(c(
  "GEOCORR_TRACT_PLACE_COUSUB_FILE", "PLACE_SHP_FILE", "COUSUB_SHP_FILE", "LEAD_ROLLUP_FILE",
  "HUD_TRACT_ZIP_FILE", "TRACT_SHP_FILE", "OUTPUT_DIR"
))
output_dir <- paths$OUTPUT_DIR
temp_dir <- "temp"
dir.create(temp_dir, showWarnings = FALSE)   # temp/ is gitignored, so a fresh clone lacks it
run_date <- format(Sys.Date(), "%d-%m-%Y")

# Wayne County's 2020 tracts, looked up by name in the Census tract file; the county FIPS
# code used below comes from those GEOIDs (state + county = first 5 characters)
wayne_tract_geoids <- get_county_tract_geoids(paths$TRACT_SHP_FILE, "Michigan", "Wayne County")
wayne_fips <- unique(str_sub(wayne_tract_geoids, 1, 5))

# Wayne County's 43 municipalities (Census full names). Every one must come through.
wayne_cities <- c(
  "Allen Park", "Belleville", "Dearborn", "Dearborn Heights", "Detroit", "Ecorse",
  "Flat Rock", "Garden City", "Gibraltar", "Grosse Pointe", "Grosse Pointe Farms",
  "Grosse Pointe Park", "Village of Grosse Pointe Shores", "Grosse Pointe Woods",
  "Hamtramck", "Harper Woods", "Highland Park", "Inkster", "Lincoln Park", "Livonia",
  "Melvindale", "Northville", "Plymouth", "River Rouge", "Riverview", "Rockwood",
  "Romulus", "Southgate", "Taylor", "Trenton", "Wayne", "Westland", "Woodhaven", "Wyandotte"
)
wayne_townships <- c(
  "Brownstown charter township", "Canton charter township", "Grosse Ile township",
  "Huron charter township", "Northville township", "Plymouth charter township",
  "Redford charter township", "Sumpter township", "Van Buren charter township"
)
wayne_municipalities <- c(paste(wayne_cities, "city"), wayne_townships)

# ---- Geocorr tract -> place x county subdivision weights ----------------------------------

geocorr_mi <- read_geocorr_tract_place_cousub(paths$GEOCORR_TRACT_PLACE_COUSUB_FILE)

assert_that(all(nchar(geocorr_mi$tract_geoid) == 11), "every tract GEOID has 11 characters")
assert_that(all(nchar(geocorr_mi$place_geoid) == 7), "every place GEOID has 7 characters")
assert_that(all(nchar(geocorr_mi$cousub_geoid) == 10), "every county subdivision GEOID has 10 characters")

# Statewide housing units per place, to flag cities that cross the Wayne County line
place_hus_statewide <- geocorr_mi %>%
  filter(place != "99999") %>%
  group_by(place_geoid) %>%
  summarize(place_hus20_statewide = sum(hus20)) %>%
  ungroup()

geocorr_wayne <- geocorr_mi %>%
  filter(county == wayne_fips)

# Each Wayne city place sits in exactly one county subdivision and vice versa, and every
# housing unit outside a place is in a township (checked below against TIGER names)
place_cousub_pairs <- geocorr_wayne %>%
  filter(place != "99999") %>%
  distinct(place_geoid, cousub_geoid)

assert_that(
  !any(duplicated(place_cousub_pairs$place_geoid)) && !any(duplicated(place_cousub_pairs$cousub_geoid)),
  "Wayne city places and their county subdivisions pair one to one"
)
assert_that(
  !any(geocorr_wayne$cousub_geoid[geocorr_wayne$place == "99999"] %in% place_cousub_pairs$cousub_geoid),
  "no housing units outside a place fall in a city's county subdivision"
)

# Municipality = county subdivision. Recompute afact from hus20 instead of using Geocorr's
# 4-decimal rounding, so weights sum to exactly 1 per tract
wayne_crosswalk <- geocorr_wayne %>%
  group_by(tract_geoid, municipality_geoid = cousub_geoid) %>%
  summarize(hus20 = sum(hus20)) %>%
  ungroup() %>%
  group_by(tract_geoid) %>%
  mutate(
    tract_hus20 = sum(hus20),
    afact = hus20 / tract_hus20
  ) %>%
  ungroup()

assert_that(
  all(abs(tapply(wayne_crosswalk$afact, wayne_crosswalk$tract_geoid, sum) - 1) < 1e-12),
  "afact sums to exactly 1 per tract"
)

# ---- TIGER/Line 2020 county subdivisions and places ---------------------------------------

cousubs_wayne <- st_read(paths$COUSUB_SHP_FILE, quiet = TRUE) %>%
  filter(paste0(STATEFP, COUNTYFP) == wayne_fips)

assert_that(
  setequal(cousubs_wayne$GEOID, unique(wayne_crosswalk$municipality_geoid)),
  "every Wayne county subdivision in Geocorr is in TIGER/Line 2020, and the reverse"
)

municipality_attributes <- cousubs_wayne %>%
  st_drop_geometry() %>%
  left_join(place_cousub_pairs, by = c("GEOID" = "cousub_geoid")) %>%
  transmute(
    municipality_geoid = GEOID,
    municipality_name = NAMELSAD,
    municipality_type = case_when(
      LSAD == "25" ~ "city",
      LSAD == "49" ~ "charter township",
      LSAD == "44" ~ "township",
      TRUE ~ paste("other LSAD", LSAD)
    ),
    place_geoid
  )

missing_municipalities <- setdiff(wayne_municipalities, municipality_attributes$municipality_name)
assert_that(
  length(missing_municipalities) == 0 && nrow(municipality_attributes) == 43,
  paste("all 43 Wayne municipalities come through; missing:", paste(missing_municipalities, collapse = ", "))
)
assert_that(
  all(!is.na(municipality_attributes$place_geoid) == (municipality_attributes$municipality_type == "city")),
  "every city is a Census place and no township is"
)

places_wayne <- st_read(paths$PLACE_SHP_FILE, quiet = TRUE) %>%
  filter(GEOID %in% place_cousub_pairs$place_geoid)

assert_that(nrow(places_wayne) == 34, "all 34 Wayne city places are in TIGER/Line 2020 places")

# ---- Crosswalk with municipality attributes -----------------------------------------------

wayne_crosswalk <- wayne_crosswalk %>%
  left_join(municipality_attributes, by = "municipality_geoid") %>%
  left_join(place_hus_statewide, by = "place_geoid")

# Municipality summary: Wayne housing units and the county-line flag. Townships are county
# subdivisions, which never cross a county line
wayne_municipality_summary <- wayne_crosswalk %>%
  group_by(municipality_geoid, municipality_name, municipality_type, place_geoid) %>%
  summarize(
    n_tracts = n_distinct(tract_geoid),
    n_tracts_whole = sum(afact == 1),
    hus20_wayne = sum(hus20),
    place_hus20_statewide = first(place_hus20_statewide)
  ) %>%
  ungroup() %>%
  mutate(
    crosses_county_line = case_when(
      is.na(place_hus20_statewide) ~ FALSE,
      hus20_wayne < place_hus20_statewide ~ TRUE,
      TRUE ~ FALSE
    ),
    share_of_wayne_hus20 = hus20_wayne / sum(hus20_wayne)
  ) %>%
  arrange(desc(hus20_wayne))

wayne_crosswalk <- wayne_crosswalk %>%
  left_join(wayne_municipality_summary %>% select(municipality_geoid, crosses_county_line), by = "municipality_geoid")

# Conservation: allocating each tract's housing units by afact reproduces the county total
wayne_hus20 <- wayne_crosswalk %>% distinct(tract_geoid, tract_hus20) %>% pull(tract_hus20) %>% sum()
assert_that(
  abs(sum(wayne_crosswalk$afact * wayne_crosswalk$tract_hus20) - wayne_hus20) < 1e-6,
  "allocated housing units sum to the Wayne County total"
)
assert_that(
  abs(sum(wayne_municipality_summary$hus20_wayne) - wayne_hus20) < 1e-6,
  "municipal housing units sum to the Wayne County total"
)

# ---- Coverage against DOE LEAD 2022 tracts ------------------------------------------------

# LEAD stores fip as a double, so match on the numeric GEOIDs; build the vector outside the
# arrow call, which can't cast inside %in%
wayne_fip <- as.numeric(wayne_tract_geoids)

lead_wayne <- arrow::open_dataset(paths$LEAD_ROLLUP_FILE) %>%
  filter(fip %in% wayne_fip) %>%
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
  summarize(tract_hus20 = first(tract_hus20), municipalities = paste(municipality_name, collapse = "; ")) %>%
  ungroup()

# ---- Diagnostic: HUD postal city vs municipality ------------------------------------------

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

municipality_top <- wayne_crosswalk %>%
  group_by(tract_geoid) %>%
  slice_max(afact, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  select(tract_geoid, top_municipality = municipality_name, top_municipality_afact = afact)

# Compare on the bare name: "Canton charter township" -> "canton", "Village of Grosse Pointe Shores city" -> "grosse pointe shores"
bare_name <- function(x) {
  x %>%
    str_remove("^Village of ") %>%
    str_remove(" (city|charter township|township)$") %>%
    str_to_lower()
}

postal_vs_municipality <- municipality_top %>%
  left_join(hud_top_city, by = "tract_geoid") %>%
  mutate(
    match = case_when(
      is.na(hud_city) ~ "no HUD match",
      bare_name(top_municipality) == str_to_lower(hud_city) ~ "same name",
      TRUE ~ "different name"
    )
  )

write.csv(postal_vs_municipality, file.path(temp_dir, "hud_postal_city_vs_municipality.csv"), row.names = FALSE)

# ---- Municipal boundaries: cities from 2020 places, townships from 2020 county subdivisions ----

city_boundaries <- places_wayne %>%
  select(place_geoid = GEOID) %>%
  inner_join(municipality_attributes, by = "place_geoid") %>%
  mutate(boundary_source = "TIGER/Line 2020 place")

township_boundaries <- cousubs_wayne %>%
  select(municipality_geoid = GEOID) %>%
  inner_join(municipality_attributes %>% filter(municipality_type != "city"), by = "municipality_geoid") %>%
  mutate(boundary_source = "TIGER/Line 2020 county subdivision")

municipalities_sf <- bind_rows(city_boundaries, township_boundaries) %>%
  left_join(
    wayne_municipality_summary %>%
      select(municipality_geoid, hus20_wayne, place_hus20_statewide, crosses_county_line),
    by = "municipality_geoid"
  ) %>%
  select(
    municipality_geoid, municipality_name, municipality_type, place_geoid,
    hus20_wayne, place_hus20_statewide, crosses_county_line, boundary_source
  )

assert_that(nrow(municipalities_sf) == 43, "the boundary layer has all 43 municipalities")

# ---- Visual check map ---------------------------------------------------------------------

wayne_tracts_sf <- st_read(paths$TRACT_SHP_FILE, quiet = TRUE) %>%
  filter(GEOID %in% wayne_tract_geoids) %>%
  st_transform(st_crs(municipalities_sf))

check_map <- ggplot() +
  geom_sf(data = wayne_tracts_sf, fill = "grey95", color = "grey70", linewidth = 0.1) +
  geom_sf(data = municipalities_sf, aes(fill = municipality_type), alpha = 0.4, color = "black", linewidth = 0.3) +
  labs(
    title = "Wayne County municipalities over 2020 census tracts",
    fill = "Municipality type"
  ) +
  theme_void()

ggsave(file.path(temp_dir, "wayne_municipalities_over_tracts.png"), check_map, width = 9, height = 8, dpi = 150)

# ---- Write outputs ------------------------------------------------------------------------

crosswalk_out <- wayne_crosswalk %>%
  select(
    tract_geoid, municipality_geoid, municipality_name, municipality_type, place_geoid,
    crosses_county_line, hus20_intersection = hus20, tract_hus20, afact
  ) %>%
  arrange(tract_geoid, desc(afact))

write_output(crosswalk_out, output_dir, paste0(run_date, "-wayne-tract-municipality-crosswalk.csv"))
write_output(wayne_municipality_summary, output_dir, paste0(run_date, "-wayne-municipalities.csv"))
st_write(
  municipalities_sf,
  file.path(output_dir, paste0(run_date, "-wayne-municipalities.gpkg")),
  delete_dsn = TRUE, quiet = TRUE
)

# ---- Summary ------------------------------------------------------------------------------

split_tracts <- wayne_crosswalk %>% count(tract_geoid) %>% filter(n > 1)
type_counts <- table(wayne_municipality_summary$municipality_type)
township_hus <- sum(wayne_municipality_summary$hus20_wayne[wayne_municipality_summary$municipality_type != "city"])

cat("\nWayne County tract -> municipality crosswalk\n")
cat("  Tracts with housing units (Geocorr):", n_distinct(wayne_crosswalk$tract_geoid), "\n")
cat("  DOE LEAD tracts, all matched:       ", nrow(lead_wayne), "\n")
cat("  Crosswalk tracts not in LEAD:       ", nrow(crosswalk_not_in_lead),
    "(", sum(crosswalk_not_in_lead$tract_hus20), "housing units )\n")
cat("  Municipalities:", nrow(wayne_municipality_summary), "-", paste(names(type_counts), type_counts, collapse = ", "), "\n")
cat("  Housing units in townships:         ", township_hus, "of", wayne_hus20,
    sprintf("(%.1f%%)", 100 * township_hus / wayne_hus20), "\n")
cat("  Tracts split across municipalities: ", nrow(split_tracts), "\n")
cat("  Cities crossing the county line:    ",
    paste(wayne_municipality_summary$municipality_name[wayne_municipality_summary$crosses_county_line], collapse = ", "), "\n")
cat("  HUD top postal city vs municipality:",
    paste(names(table(postal_vs_municipality$match)), table(postal_vs_municipality$match), collapse = ", "), "\n")
