# Summarize DOE LEAD 2022 energy burden and cost estimates for Wayne County municipalities.
#
# NOT YET IMPLEMENTED. The methodology is being outlined (see METHODOLOGY.md section 2).
#
# Planned approach, following External/rate_cases/va-PUR-2026-00044-appalachian-power-co/R/04
# (L228-430) and External/rate_cases/u22070-consumers-electric-rate-case/R/04 (L191-260):
#   1. Read Wayne County cohorts from LEAD_NATIONAL_FILE (tract x FPL band x tenure / building /
#      heating fuel), with tract = sprintf("%011.0f", fip).
#   2. Roll cohorts up to tract (and tract x band) as sums of numerators and denominators:
#      units, hincp/elep/gasp/fulp _x_units and _valid_units.
#   3. Allocate the tract sums to places with afact from R/01's crosswalk: sum(.x * afact).
#   4. Recompute means and burdens from the allocated sums, never by averaging tract rates.
#
# Metrics requested, per municipality:
#   energy burden; estimated energy, electric, gas and other-fuel costs; mean and median income;
#   households and % of households with energy burden > 6%; households and % with electric burden > 4%.
#
# Open questions (METHODOLOGY.md section 2):
#   - median income cannot be allocated from LEAD means (LEAD cohort distribution vs ACS B19013 by place)
#   - unaffordable counts assume every unit in a cohort shares the cohort's average burden
#   - afact weights are 2020 housing units (incl. vacant); LEAD counts occupied households
#   - Wayne-portion vs whole-place figures for Northville and Grosse Pointe Shores
#   - presenting the 16% of housing units outside any Census place (the townships)
