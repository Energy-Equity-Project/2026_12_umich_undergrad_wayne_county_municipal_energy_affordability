# Build DOE LEAD 2022 energy costs, energy burden and electric burden for every Wayne County,
# MI census tract x FPL band.
#
# Method, per tract x FPL band (grouping the LEAD FPL cohort rows):
#   1. weighted means of electric, gas and other fuel cost and of income, each weighted by its
#      own valid-units column (e.g. electric cost by elep_valid_units)
#   2. housing_units = sum of the cohort `units` column
#   3. after ungroup():
#        total_energy_cost = mean electric + mean gas + mean other fuel cost
#        energy_burden_pct   = 100 * total_energy_cost / mean_income
#        electric_burden_pct = 100 * mean_electric_cost / mean_income
#   A fuel with zero valid units in a group has no mean (left NA) and adds 0 to total_energy_cost,
#   as in LEAD's own tract rollup.
#   4. unaffordable household counts. Assumption: every household in a tract x FPL group has
#      the group's energy costs and burdens. So if the group's energy burden is above 6%, all of
#      its housing units count as households with an unaffordable energy burden; if its electric
#      burden is above 4%, all of them count as households with an unaffordable electric burden.
#
# Writes:
#   outputs/dd-mm-yyyy-wayne-tract-fpl-energy-burden.csv  one row per tract x FPL band
#
# Run from the repo root, after R/01: Rscript R/02_tract_fpl_energy_burden.R

# Load required packages; arrow is namespace-qualified because it masks dplyr verbs
library(tidyverse)
source("R/functions.R")

paths <- get_paths(c("LEAD_NATIONAL_FILE", "LEAD_ROLLUP_FILE", "TRACT_SHP_FILE", "OUTPUT_DIR"))
output_dir <- paths$OUTPUT_DIR
run_date <- format(Sys.Date(), "%d-%m-%Y")

# Group incomes at or below this get no burden, the same floor as LEAD's shared tract rollup
income_floor <- 1e-9

# Unaffordability thresholds: a group counts when its burden is strictly above these
energy_burden_threshold <- 6
electric_burden_threshold <- 4

# LEAD's FPL band labels, lowest to highest income
fpl_levels <- c("0-100%", "100-150%", "150-200%", "200-400%", "400%+")

# Counts for the current inputs; a changed input fails the checks
expected <- list(census_tracts = 625, lead_tracts = 583, tract_fpl_groups = 2910)

# ---- Wayne County tracts ------------------------------------------------------------------

# Look up Wayne County's 2020 tract GEOIDs by name in the Census tract file
wayne_tract_geoids <- get_county_tract_geoids(paths$TRACT_SHP_FILE, "Michigan", "Wayne County")

assert_that(
  length(wayne_tract_geoids) == expected$census_tracts,
  paste("the Census tract file has", expected$census_tracts, "Wayne tracts; found", length(wayne_tract_geoids))
)

# LEAD stores fip as a double, so match on the numeric GEOIDs; build the vector outside the
# arrow call, which can't cast inside %in%
wayne_fip <- as.numeric(wayne_tract_geoids)

# ---- LEAD FPL cohorts ---------------------------------------------------------------------

lead_cohorts <- arrow::open_dataset(paths$LEAD_NATIONAL_FILE) %>%
  filter(fip %in% wayne_fip) %>%
  select(
    fip, fpl150, units,
    avg_income, avg_electricity_cost, avg_gas_cost, avg_other_fuel_cost,
    hincp_x_units, elep_x_units, gasp_x_units, fulp_x_units,
    hincp_valid_units, elep_valid_units, gasp_valid_units, fulp_valid_units
  ) %>%
  collect() %>%
  mutate(tract_geoid = sprintf("%011.0f", fip))   # fip is a double; restore leading zeros

lead_tracts <- unique(lead_cohorts$tract_geoid)

assert_that(
  length(lead_tracts) == expected$lead_tracts,
  paste("LEAD has", expected$lead_tracts, "Wayne tracts; found", length(lead_tracts))
)
assert_that(all(lead_cohorts$fpl150 %in% fpl_levels), "every cohort has a known FPL band")

# Census tracts without LEAD data should all be special land-use (98xx) or water (99xx) tracts
tracts_without_lead <- setdiff(wayne_tract_geoids, lead_tracts)
assert_that(
  all(str_sub(tracts_without_lead, 6, 7) %in% c("98", "99")),
  paste(
    "every Wayne tract without LEAD data is a 98xx/99xx tract; others:",
    paste(tracts_without_lead[!str_sub(tracts_without_lead, 6, 7) %in% c("98", "99")], collapse = ", ")
  )
)

# Every LEAD tract must be in R/01's crosswalk, or it can't reach a municipality later
crosswalk_files <- list.files(output_dir, "-wayne-tract-municipality-crosswalk\\.csv$", full.names = TRUE)
assert_that(length(crosswalk_files) > 0, "R/01's crosswalk is in outputs/; run R/01 first")

crosswalk_tracts <- read.csv(crosswalk_files[which.max(file.mtime(crosswalk_files))], colClasses = "character") %>%
  distinct(tract_geoid) %>%
  pull()

assert_that(
  all(lead_tracts %in% crosswalk_tracts),
  paste("every LEAD tract is in R/01's crosswalk; missing:", paste(setdiff(lead_tracts, crosswalk_tracts), collapse = ", "))
)

# ---- Tract x FPL weighted means -----------------------------------------------------------

tract_fpl <- lead_cohorts %>%
  group_by(tract_geoid, fpl150) %>%
  summarize(
    housing_units = sum(units),
    income_units = sum(hincp_valid_units),
    electric_units = sum(elep_valid_units),
    gas_units = sum(gasp_valid_units),
    other_fuel_units = sum(fulp_valid_units),
    mean_income = weighted.mean(avg_income, hincp_valid_units, na.rm = TRUE),
    mean_electric_cost = weighted.mean(avg_electricity_cost, elep_valid_units, na.rm = TRUE),
    mean_gas_cost = weighted.mean(avg_gas_cost, gasp_valid_units, na.rm = TRUE),
    mean_other_fuel_cost = weighted.mean(avg_other_fuel_cost, fulp_valid_units, na.rm = TRUE),
    # Ratio-of-sums versions, used only to check the weighted means
    check_income = sum(hincp_x_units) / sum(hincp_valid_units),
    check_electric = sum(elep_x_units) / sum(elep_valid_units),
    check_gas = sum(gasp_x_units) / sum(gasp_valid_units),
    check_other_fuel = sum(fulp_x_units) / sum(fulp_valid_units)
  ) %>%
  ungroup() %>%
  # A mean over zero valid units is NaN; store it as NA
  mutate(across(starts_with(c("mean_", "check_")), ~ case_when(is.nan(.x) ~ NA_real_, TRUE ~ .x))) %>%
  mutate(
    total_energy_cost =
      case_when(is.na(mean_electric_cost) ~ 0, TRUE ~ mean_electric_cost) +
      case_when(is.na(mean_gas_cost) ~ 0, TRUE ~ mean_gas_cost) +
      case_when(is.na(mean_other_fuel_cost) ~ 0, TRUE ~ mean_other_fuel_cost),
    energy_burden_pct = case_when(
      !is.na(mean_income) & mean_income > income_floor ~ 100 * total_energy_cost / mean_income,
      TRUE ~ NA_real_
    ),
    electric_burden_pct = case_when(
      !is.na(mean_income) & mean_income > income_floor ~ 100 * mean_electric_cost / mean_income,
      TRUE ~ NA_real_
    ),
    fpl = factor(fpl150, levels = fpl_levels)
  ) %>%
  # Every household in a group shares the group's burden, so a group above a threshold
  # contributes all of its housing units to that unaffordable count, and otherwise none
  mutate(
    unaffordable_energy_households = case_when(
      energy_burden_pct > energy_burden_threshold ~ housing_units,
      TRUE ~ 0
    ),
    unaffordable_electric_households = case_when(
      electric_burden_pct > electric_burden_threshold ~ housing_units,
      TRUE ~ 0
    )
  ) %>%
  arrange(tract_geoid, fpl)

# ---- Checks -------------------------------------------------------------------------------

assert_that(
  nrow(tract_fpl) == expected$tract_fpl_groups,
  paste("there are", expected$tract_fpl_groups, "tract x FPL groups; found", nrow(tract_fpl))
)

# A mean is missing only where its valid units are zero
assert_that(
  all(is.na(tract_fpl$mean_income) == (tract_fpl$income_units <= 0)) &&
    all(is.na(tract_fpl$mean_electric_cost) == (tract_fpl$electric_units <= 0)) &&
    all(is.na(tract_fpl$mean_gas_cost) == (tract_fpl$gas_units <= 0)) &&
    all(is.na(tract_fpl$mean_other_fuel_cost) == (tract_fpl$other_fuel_units <= 0)),
  "a weighted mean is NA exactly where its valid units are zero"
)
assert_that(!any(is.na(tract_fpl$energy_burden_pct)), "every group has an energy burden")
assert_that(!any(is.na(tract_fpl$electric_burden_pct)), "every group has an electric burden")

# Each unaffordable count is all of the group's households or none of them
assert_that(
  all(tract_fpl$unaffordable_energy_households %in% c(0, tract_fpl$housing_units)) &&
    all((tract_fpl$unaffordable_energy_households > 0) == (tract_fpl$energy_burden_pct > energy_burden_threshold)),
  "unaffordable energy households are the whole group exactly where energy burden is above 6%"
)
assert_that(
  all(tract_fpl$unaffordable_electric_households %in% c(0, tract_fpl$housing_units)) &&
    all((tract_fpl$unaffordable_electric_households > 0) == (tract_fpl$electric_burden_pct > electric_burden_threshold)),
  "unaffordable electric households are the whole group exactly where electric burden is above 4%"
)

# The weighted means equal LEAD's ratio-of-sums definition
max_mean_gap <- max(
  abs(tract_fpl$mean_income - tract_fpl$check_income),
  abs(tract_fpl$mean_electric_cost - tract_fpl$check_electric),
  abs(tract_fpl$mean_gas_cost - tract_fpl$check_gas),
  abs(tract_fpl$mean_other_fuel_cost - tract_fpl$check_other_fuel),
  na.rm = TRUE
)
assert_that(max_mean_gap < 1e-6, paste("weighted means match ratios of sums; max gap", max_mean_gap))

# Regression: rolling the groups back up to tract reproduces the shared LEAD tract rollup
tract_rollup <- tract_fpl %>%
  mutate(
    income_sum = mean_income * income_units,
    electric_sum = case_when(electric_units > 0 ~ mean_electric_cost * electric_units, TRUE ~ 0),
    gas_sum = case_when(gas_units > 0 ~ mean_gas_cost * gas_units, TRUE ~ 0),
    other_fuel_sum = case_when(other_fuel_units > 0 ~ mean_other_fuel_cost * other_fuel_units, TRUE ~ 0)
  ) %>%
  group_by(tract_geoid) %>%
  summarize(
    housing_units = sum(housing_units),
    energy_burden = (sum(electric_sum) / sum(electric_units) +
      case_when(sum(gas_units) > 0 ~ sum(gas_sum) / sum(gas_units), TRUE ~ 0) +
      case_when(sum(other_fuel_units) > 0 ~ sum(other_fuel_sum) / sum(other_fuel_units), TRUE ~ 0)) /
      (sum(income_sum) / sum(income_units))
  ) %>%
  ungroup()

shared_rollup <- arrow::open_dataset(paths$LEAD_ROLLUP_FILE) %>%
  filter(fip %in% wayne_fip) %>%
  select(fip, total_households, avg_energy_burden) %>%
  collect() %>%
  mutate(tract_geoid = sprintf("%011.0f", fip))

regression <- tract_rollup %>%
  inner_join(shared_rollup, by = "tract_geoid")

assert_that(nrow(regression) == expected$lead_tracts, "every tract is in the shared LEAD rollup")
assert_that(
  max(abs(regression$energy_burden - regression$avg_energy_burden)) < 1e-9,
  paste("tract energy burden matches the shared rollup; max gap", max(abs(regression$energy_burden - regression$avg_energy_burden)))
)
assert_that(
  max(abs(regression$housing_units - regression$total_households)) < 1e-6,
  "tract housing units match the shared rollup's total_households"
)

# ---- Write output -------------------------------------------------------------------------

tract_fpl_out <- tract_fpl %>%
  select(
    tract_geoid, fpl,
    housing_units, income_units, electric_units, gas_units, other_fuel_units,
    mean_income, mean_electric_cost, mean_gas_cost, mean_other_fuel_cost, total_energy_cost,
    energy_burden_pct, electric_burden_pct,
    unaffordable_energy_households, unaffordable_electric_households
  )

write_output(tract_fpl_out, output_dir, paste0(run_date, "-wayne-tract-fpl-energy-burden.csv"))

# ---- Summary ------------------------------------------------------------------------------

band_summary <- tract_fpl_out %>%
  group_by(fpl) %>%
  summarize(
    groups = n(),
    housing_units = round(sum(housing_units)),
    median_energy_burden_pct = round(median(energy_burden_pct), 2),
    median_electric_burden_pct = round(median(electric_burden_pct), 2),
    groups_energy_burden_over_6 = sum(energy_burden_pct > energy_burden_threshold),
    groups_electric_burden_over_4 = sum(electric_burden_pct > electric_burden_threshold),
    unaffordable_energy_households = round(sum(unaffordable_energy_households)),
    unaffordable_electric_households = round(sum(unaffordable_electric_households))
  ) %>%
  ungroup()

total_households <- sum(tract_fpl_out$housing_units)
unaffordable_energy_total <- sum(tract_fpl_out$unaffordable_energy_households)
unaffordable_electric_total <- sum(tract_fpl_out$unaffordable_electric_households)

cat("\nWayne County tract x FPL energy burden\n")
cat("  Census tracts (by name):        ", length(wayne_tract_geoids), "\n")
cat("  Tracts with LEAD data:          ", length(lead_tracts), "\n")
cat("  Tracts without LEAD (98xx/99xx):", length(tracts_without_lead), "\n")
cat("  Tract x FPL groups:             ", nrow(tract_fpl_out), "\n")
cat("  Groups with no gas households:  ", sum(tract_fpl_out$gas_units <= 0), "\n")
cat("  Max weighted-mean vs ratio gap: ", signif(max_mean_gap, 3), "\n")
cat("  Max gap to shared tract rollup: ", signif(max(abs(regression$energy_burden - regression$avg_energy_burden)), 3), "\n")
cat("  Households (housing units):     ", round(total_households), "\n")
cat("  Unaffordable energy burden >6%: ", round(unaffordable_energy_total),
    sprintf("(%.1f%%)", 100 * unaffordable_energy_total / total_households), "\n")
cat("  Unaffordable electric burden >4%:", round(unaffordable_electric_total),
    sprintf("(%.1f%%)", 100 * unaffordable_electric_total / total_households), "\n\n")
print(band_summary, width = Inf)
