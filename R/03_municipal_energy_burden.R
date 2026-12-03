# Summarize DOE LEAD 2022 energy burden and cost estimates for Wayne County municipalities.
#
# NOT YET IMPLEMENTED. The municipal methodology is still to be outlined (METHODOLOGY.md section 2.2).
#
# Inputs:
#   - R/02's tract x FPL table (outputs/dd-mm-yyyy-wayne-tract-fpl-energy-burden.csv): weighted means
#     plus the valid-unit totals behind them
#   - R/01's tract -> municipality crosswalk (afact)
#
# Planned approach, following External/rate_cases/va-PUR-2026-00044-appalachian-power-co/R/04
# (L262-430) and External/rate_cases/u22070-consumers-electric-rate-case/R/04 (L191-260):
#   1. Rebuild each tract x FPL numerator as mean x valid units (e.g. mean_electric_cost x electric_units).
#   2. Allocate numerators, valid units and housing units to municipalities with afact: sum(.x * afact).
#   3. Recompute means and burdens from the allocated sums, never by averaging tract rates.
#
# Metrics requested, per municipality:
#   energy burden; estimated energy, electric, gas and other-fuel costs; mean and median income;
#   households and % of households with energy burden > 6%; households and % with electric burden > 4%.
#
# Open questions (METHODOLOGY.md section 2.2):
#   - median income cannot be allocated from LEAD means (LEAD cohort distribution vs ACS B19013 by county subdivision)
#   - unaffordable counts assume every unit in a tract x FPL group shares the group's average burden
#   - afact weights are 2020 housing units (incl. vacant); LEAD counts occupied households
#   - Wayne-portion vs whole-city figures for Northville and Grosse Pointe Shores
