# Summarize DOE LEAD 2022 energy burden, electric burden and energy costs for Wayne County's
# 43 municipalities (34 cities and 9 townships).
#
# Method:
#   1. join R/02's tract x FPL table to R/01's tract -> municipality crosswalk
#   2. multiply every unit count by the crosswalk weight (afact) BEFORE grouping, so each row holds
#      only the share of the tract x FPL group that lies in that municipality
#   3. group by municipality: weighted means of electric, gas and other fuel cost and of income,
#      each weighted by its own allocated valid units; households = sum of allocated housing units
#   4. after ungroup():
#        mean_utility_cost   = mean electric + mean gas + mean other fuel cost (a missing fuel adds 0)
#        energy_burden_pct   = 100 * mean_utility_cost / mean_income
#        electric_burden_pct = 100 * mean_electric_cost / mean_income
#   5. unaffordable households: R/02's counts (a whole tract x FPL group counts when its energy burden
#      is above 6% or its electric burden above 4%) are multiplied by afact before grouping, summed per
#      municipality, attached to the table above, and divided by households for the percentages
#
# Writes:
#   outputs/dd-mm-yyyy-wayne-municipal-energy-burden.csv  one row per municipality
#
# Run from the repo root, after R/01 and R/02: Rscript R/03_municipal_energy_burden.R

# Load required packages
library(tidyverse)
source("R/functions.R")

paths <- get_paths("OUTPUT_DIR")
output_dir <- paths$OUTPUT_DIR
run_date <- format(Sys.Date(), "%d-%m-%Y")

expected_municipalities <- 43

# ---- Inputs -------------------------------------------------------------------------------

tract_fpl <- read.csv(
  latest_output_file(output_dir, "-wayne-tract-fpl-energy-burden.csv", "R/02"),
  colClasses = c(tract_geoid = "character")
)

crosswalk <- read.csv(
  latest_output_file(output_dir, "-wayne-tract-municipality-crosswalk.csv", "R/01"),
  colClasses = c(tract_geoid = "character", municipality_geoid = "character", place_geoid = "character")
) %>%
  select(tract_geoid, municipality_geoid, municipality_name, municipality_type, crosses_county_line, afact)

assert_that(
  all(tract_fpl$tract_geoid %in% crosswalk$tract_geoid),
  "every R/02 tract is in R/01's crosswalk"
)
assert_that(
  all(abs(tapply(crosswalk$afact, crosswalk$tract_geoid, sum) - 1) < 1e-9),
  "crosswalk weights sum to 1 per tract"
)

# ---- Join and apply the crosswalk weights -------------------------------------------------

# A tract split between municipalities joins to each of them; afact shares its units out
tract_fpl_municipal <- tract_fpl %>%
  inner_join(crosswalk, by = "tract_geoid", relationship = "many-to-many") %>%
  mutate(
    alloc_households = housing_units * afact,
    alloc_income_units = income_units * afact,
    alloc_electric_units = electric_units * afact,
    alloc_gas_units = gas_units * afact,
    alloc_other_fuel_units = other_fuel_units * afact,
    alloc_unaffordable_energy_households = unaffordable_energy_households * afact,
    alloc_unaffordable_electric_households = unaffordable_electric_households * afact
  )

# Allocation check: for each tract x FPL group, the shares add back to the group's units
allocation_gap <- tract_fpl_municipal %>%
  group_by(tract_geoid, fpl) %>%
  summarize(
    households_gap = abs(sum(alloc_households) - first(housing_units)),
    income_gap = abs(sum(alloc_income_units) - first(income_units)),
    electric_gap = abs(sum(alloc_electric_units) - first(electric_units)),
    gas_gap = abs(sum(alloc_gas_units) - first(gas_units)),
    other_fuel_gap = abs(sum(alloc_other_fuel_units) - first(other_fuel_units)),
    unaffordable_energy_gap = abs(sum(alloc_unaffordable_energy_households) - first(unaffordable_energy_households)),
    unaffordable_electric_gap = abs(sum(alloc_unaffordable_electric_households) - first(unaffordable_electric_households))
  ) %>%
  ungroup()

assert_that(nrow(allocation_gap) == nrow(tract_fpl), "every tract x FPL group is allocated")
assert_that(
  max(select(allocation_gap, ends_with("_gap"))) < 1e-9,
  "allocated units add back to each tract x FPL group's units"
)

# ---- Municipal weighted means -------------------------------------------------------------

municipal <- tract_fpl_municipal %>%
  group_by(municipality_geoid, municipality_name, municipality_type, crosses_county_line) %>%
  summarize(
    mean_electric_cost = weighted.mean(mean_electric_cost, alloc_electric_units, na.rm = TRUE),
    mean_gas_cost = weighted.mean(mean_gas_cost, alloc_gas_units, na.rm = TRUE),
    mean_other_fuel_cost = weighted.mean(mean_other_fuel_cost, alloc_other_fuel_units, na.rm = TRUE),
    mean_income = weighted.mean(mean_income, alloc_income_units, na.rm = TRUE),
    households = sum(alloc_households),
    n_tracts = n_distinct(tract_geoid)
  ) %>%
  ungroup() %>%
  mutate(
    mean_utility_cost =
      case_when(is.na(mean_electric_cost) ~ 0, TRUE ~ mean_electric_cost) +
      case_when(is.na(mean_gas_cost) ~ 0, TRUE ~ mean_gas_cost) +
      case_when(is.na(mean_other_fuel_cost) ~ 0, TRUE ~ mean_other_fuel_cost),
    energy_burden_pct = 100 * mean_utility_cost / mean_income,
    electric_burden_pct = 100 * mean_electric_cost / mean_income
  ) %>%
  arrange(desc(energy_burden_pct))

# ---- Municipal unaffordable households ----------------------------------------------------

# Sum the allocated counts per municipality, then attach them to the municipal table
municipal_unaffordable <- tract_fpl_municipal %>%
  group_by(municipality_geoid) %>%
  summarize(
    unaffordable_energy_households = sum(alloc_unaffordable_energy_households),
    unaffordable_electric_households = sum(alloc_unaffordable_electric_households)
  ) %>%
  ungroup()

municipal <- municipal %>%
  left_join(municipal_unaffordable, by = "municipality_geoid") %>%
  mutate(
    pct_unaffordable_energy = 100 * unaffordable_energy_households / households,
    pct_unaffordable_electric = 100 * unaffordable_electric_households / households
  )

# ---- Checks -------------------------------------------------------------------------------

assert_that(
  nrow(municipal) == expected_municipalities && setequal(municipal$municipality_geoid, crosswalk$municipality_geoid),
  paste("all", expected_municipalities, "municipalities from R/01 are summarized; found", nrow(municipal))
)
assert_that(
  !anyNA(select(municipal, starts_with("mean_"), ends_with("_pct"))),
  "every municipality has every mean and burden"
)

# Conservation: allocation moves units and cost totals between municipalities without losing any.
# Cost totals are mean x valid units; a missing mean has zero valid units, so it contributes 0.
cost_total <- function(mean_cost, units) sum(case_when(units > 0 ~ mean_cost * units, TRUE ~ 0))

conservation <- tibble(
  measure = c("households", "income_units", "electric_units", "gas_units", "other_fuel_units",
              "income_total", "electric_total", "gas_total", "other_fuel_total"),
  tract_fpl = c(
    sum(tract_fpl$housing_units), sum(tract_fpl$income_units), sum(tract_fpl$electric_units),
    sum(tract_fpl$gas_units), sum(tract_fpl$other_fuel_units),
    cost_total(tract_fpl$mean_income, tract_fpl$income_units),
    cost_total(tract_fpl$mean_electric_cost, tract_fpl$electric_units),
    cost_total(tract_fpl$mean_gas_cost, tract_fpl$gas_units),
    cost_total(tract_fpl$mean_other_fuel_cost, tract_fpl$other_fuel_units)
  ),
  municipal = with(tract_fpl_municipal, c(
    sum(alloc_households), sum(alloc_income_units), sum(alloc_electric_units),
    sum(alloc_gas_units), sum(alloc_other_fuel_units),
    cost_total(mean_income, alloc_income_units),
    cost_total(mean_electric_cost, alloc_electric_units),
    cost_total(mean_gas_cost, alloc_gas_units),
    cost_total(mean_other_fuel_cost, alloc_other_fuel_units)
  ))
) %>%
  mutate(relative_gap = abs(municipal - tract_fpl) / tract_fpl)

assert_that(
  max(conservation$relative_gap) < 1e-9,
  paste("county unit and cost totals are conserved; max relative gap", max(conservation$relative_gap))
)
assert_that(
  abs(sum(municipal$households) - sum(tract_fpl$housing_units)) < 1e-6,
  "municipal households sum to R/02's county total"
)

# Unaffordable counts: present for every municipality, never more than its households
assert_that(
  !anyNA(select(municipal, starts_with("unaffordable_"), starts_with("pct_unaffordable_"))),
  "every municipality has unaffordable counts and percentages"
)
assert_that(
  all(municipal$unaffordable_energy_households >= 0 & municipal$unaffordable_energy_households <= municipal$households + 1e-9) &&
    all(municipal$unaffordable_electric_households >= 0 & municipal$unaffordable_electric_households <= municipal$households + 1e-9),
  "unaffordable counts lie between 0 and the municipality's households"
)

# Conservation: county unaffordable totals are the same before and after allocation
unaffordable_gap <- max(
  abs(sum(municipal$unaffordable_energy_households) - sum(tract_fpl$unaffordable_energy_households)) /
    sum(tract_fpl$unaffordable_energy_households),
  abs(sum(municipal$unaffordable_electric_households) - sum(tract_fpl$unaffordable_electric_households)) /
    sum(tract_fpl$unaffordable_electric_households)
)
assert_that(unaffordable_gap < 1e-9, paste("county unaffordable totals are conserved; max relative gap", unaffordable_gap))

# Consistency: a municipality made only of whole tracts (afact = 1) must equal the same weighted
# means taken straight from R/02's rows for its tracts, without any allocation
whole_tract_municipalities <- tract_fpl_municipal %>%
  group_by(municipality_geoid) %>%
  filter(all(afact == 1)) %>%
  summarize(
    direct_income = weighted.mean(mean_income, income_units, na.rm = TRUE),
    direct_electric = weighted.mean(mean_electric_cost, electric_units, na.rm = TRUE),
    direct_households = sum(housing_units),
    direct_unaffordable_energy = sum(unaffordable_energy_households),
    direct_unaffordable_electric = sum(unaffordable_electric_households)
  ) %>%
  ungroup() %>%
  inner_join(municipal, by = "municipality_geoid")

assert_that(
  nrow(whole_tract_municipalities) == expected_municipalities - 2,
  "every municipality except Detroit and Hamtramck (which share one tract) is made of whole tracts"
)
assert_that(
  max(
    abs(whole_tract_municipalities$direct_income - whole_tract_municipalities$mean_income),
    abs(whole_tract_municipalities$direct_electric - whole_tract_municipalities$mean_electric_cost),
    abs(whole_tract_municipalities$direct_households - whole_tract_municipalities$households),
    abs(whole_tract_municipalities$direct_unaffordable_energy - whole_tract_municipalities$unaffordable_energy_households),
    abs(whole_tract_municipalities$direct_unaffordable_electric - whole_tract_municipalities$unaffordable_electric_households)
  ) < 1e-6,
  "whole-tract municipalities match their tracts' figures computed directly from R/02"
)

# ---- Write output -------------------------------------------------------------------------

municipal_out <- municipal %>%
  select(
    municipality_geoid, municipality_name, municipality_type, crosses_county_line,
    energy_burden_pct, electric_burden_pct,
    mean_utility_cost, mean_income, mean_electric_cost, mean_gas_cost, mean_other_fuel_cost,
    households,
    unaffordable_energy_households, pct_unaffordable_energy,
    unaffordable_electric_households, pct_unaffordable_electric,
    n_tracts
  )

write_output(municipal_out, output_dir, paste0(run_date, "-wayne-municipal-energy-burden.csv"))

# ---- Summary ------------------------------------------------------------------------------

# County-wide figures, computed the same way from all tract x FPL groups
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

cat("\nWayne County municipal energy burden\n")
cat("  Municipalities:             ", nrow(municipal_out), "\n")
cat("  Households:                 ", round(sum(municipal_out$households)), "\n")
cat("  Max conservation gap:       ", signif(max(conservation$relative_gap), 3), "\n")
cat(sprintf("  Wayne County overall:        energy burden %.2f%%, electric burden %.2f%%, utility cost $%.0f, income $%.0f\n",
            county$energy_burden_pct, county$electric_burden_pct, county$mean_utility_cost, county$mean_income))
cat(sprintf("  Unaffordable energy burden (>6%%):   %.0f households (%.1f%%)\n",
            sum(municipal_out$unaffordable_energy_households),
            100 * sum(municipal_out$unaffordable_energy_households) / sum(municipal_out$households)))
cat(sprintf("  Unaffordable electric burden (>4%%): %.0f households (%.1f%%)\n\n",
            sum(municipal_out$unaffordable_electric_households),
            100 * sum(municipal_out$unaffordable_electric_households) / sum(municipal_out$households)))

municipal_out %>%
  transmute(
    municipality_name,
    energy_burden_pct = round(energy_burden_pct, 2),
    electric_burden_pct = round(electric_burden_pct, 2),
    mean_utility_cost = round(mean_utility_cost),
    mean_income = round(mean_income),
    households = round(households),
    unaffordable_energy_households = round(unaffordable_energy_households),
    pct_unaffordable_energy = round(pct_unaffordable_energy, 1),
    unaffordable_electric_households = round(unaffordable_electric_households),
    pct_unaffordable_electric = round(pct_unaffordable_electric, 1)
  ) %>%
  print(n = Inf, width = Inf)
