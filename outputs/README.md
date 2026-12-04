# Energy Affordability in Wayne County, MI Municipalities

Prepared by the Energy Equity Project (EEP) for a University of Michigan student, December 4, 2026.

## Contents

**Start with the workbook.** It holds the results with full documentation. The other files support mapping and
rebuilding the figures.

| File | Description |
|---|---|
| `dd-mm-yyyy-wayne-county-municipal-energy-affordability.xlsx` | **Main deliverable.** Four sheets: *Documentation* (sources, citations, methods, caveats, contact), *Data Dictionary*, *Municipal Summary* (one row per municipality) and *Municipal by FPL* (one row per municipality × income band) |
| `dd-mm-yyyy-wayne-tract-municipality-crosswalk.csv` | One row per census tract × municipality, with the share of the tract's housing units in that municipality |
| `dd-mm-yyyy-wayne-municipalities.csv` | One row per municipality: Wayne County's 34 cities and 9 townships |
| `dd-mm-yyyy-wayne-municipalities.gpkg` | Municipal boundary polygons (GeoPackage, NAD83) |
| `dd-mm-yyyy-wayne-municipal-fpl-energy-burden.csv` | One row per municipality × federal poverty level band: energy and electric burden, households, income and utility costs by fuel |
| `dd-mm-yyyy-wayne-tract-fpl-energy-burden.csv` | One row per census tract × federal poverty level band: energy costs, income, energy burden and electric burden |
| `dd-mm-yyyy-wayne-municipal-energy-burden.csv` | One row per municipality: energy and electric burden, utility costs by fuel, income, households, and households above 6% energy / 4% electric burden (the workbook's Municipal Summary sheet) |

## Data dictionary

### `dd-mm-yyyy-wayne-tract-municipality-crosswalk.csv`

| Column | Type | Description | Units |
|---|---|---|---|
| `tract_geoid` | text | 2020 census tract GEOID (state + county + tract) | — |
| `municipality_geoid` | text | 2020 county subdivision GEOID (state + county + county subdivision) | — |
| `municipality_name` | text | Municipality name, e.g. `Detroit city`, `Canton charter township` | — |
| `municipality_type` | text | `city`, `charter township` or `township` | — |
| `place_geoid` | text | 2020 Census place GEOID (state + place) for cities; blank for townships, which are not Census places | — |
| `crosses_county_line` | logical | TRUE if the municipality extends beyond Wayne County | — |
| `hus20_intersection` | integer | 2020 Census housing units in this tract and municipality | housing units |
| `tract_hus20` | integer | 2020 Census housing units in the whole tract | housing units |
| `afact` | decimal | `hus20_intersection / tract_hus20`; sums to 1 within each tract | share (0–1) |

### `dd-mm-yyyy-wayne-municipalities.csv`

| Column | Type | Description | Units |
|---|---|---|---|
| `municipality_geoid` | text | 2020 county subdivision GEOID | — |
| `municipality_name` | text | Municipality name | — |
| `municipality_type` | text | `city`, `charter township` or `township` | — |
| `place_geoid` | text | 2020 Census place GEOID for cities; blank for townships | — |
| `n_tracts` | integer | Census tracts with housing units in the municipality | tracts |
| `n_tracts_whole` | integer | Of those, tracts lying entirely in the municipality | tracts |
| `hus20_wayne` | integer | 2020 housing units in the Wayne County portion | housing units |
| `place_hus20_statewide` | integer | 2020 housing units in the whole city (blank for townships) | housing units |
| `crosses_county_line` | logical | TRUE if the municipality extends beyond Wayne County | — |
| `share_of_wayne_hus20` | decimal | Share of all Wayne County housing units | share (0–1) |

### `dd-mm-yyyy-wayne-municipalities.gpkg`
One polygon per municipality (43), with `municipality_geoid`, `municipality_name`, `municipality_type`,
`place_geoid`, `hus20_wayne`, `place_hus20_statewide`, `crosses_county_line` and `boundary_source`. City
polygons are 2020 Census places and cover the whole city, including any part outside Wayne County. Township
polygons are 2020 Census county subdivisions.

### `dd-mm-yyyy-wayne-municipal-energy-burden.csv`

One row per municipality (43), sorted from highest to lowest energy burden.

| Column | Type | Description | Units |
|---|---|---|---|
| `municipality_geoid` | text | 2020 county subdivision GEOID | — |
| `municipality_name` | text | Municipality name | — |
| `municipality_type` | text | `city`, `charter township` or `township` | — |
| `crosses_county_line` | logical | TRUE if the municipality extends beyond Wayne County (figures cover the Wayne portion) | — |
| `energy_burden_pct` | decimal | Weighted mean energy burden: `100 × mean_utility_cost / mean_income` | % of income |
| `electric_burden_pct` | decimal | Weighted mean electric burden: `100 × mean_electric_cost / mean_income` | % of income |
| `mean_utility_cost` | decimal | Mean household utility cost: `mean_electric_cost + mean_gas_cost + mean_other_fuel_cost` | $/year |
| `mean_income` | decimal | Mean household income | $/year |
| `mean_electric_cost` | decimal | Mean household electricity cost | $/year |
| `mean_gas_cost` | decimal | Mean household gas cost | $/year |
| `mean_other_fuel_cost` | decimal | Mean household other-fuel cost (fuel oil, propane, wood, etc.) | $/year |
| `households` | decimal | Estimated number of households | households |
| `unaffordable_energy_households` | decimal | Estimated households with an energy burden above 6% | households |
| `pct_unaffordable_energy` | decimal | `100 × unaffordable_energy_households / households` | % of households |
| `unaffordable_electric_households` | decimal | Estimated households with an electric burden above 4% | households |
| `pct_unaffordable_electric` | decimal | `100 × unaffordable_electric_households / households` | % of households |
| `n_tracts` | integer | Census tracts contributing to the municipality | tracts |

Each tract × income band's households are shared out to municipalities by the share of the tract's 2020 housing
units in each one (only one tract in the county is shared, between Detroit and Hamtramck). Each mean is then
weighted by the shared-out households with valid data for that measure. The burdens are the municipality's
average cost divided by its average income, not the average of individual households' burdens, so they are
lower than the burdens low-income households face. Five municipalities (Belleville, Gibraltar, Northville city,
Rockwood, Grosse Pointe Shores) are each covered by a single census tract.

The unaffordable household counts assume every household in a tract × income band has that band's average
burden. A band above the threshold counts all of its households, and a band below it counts none. The counts are
then shared out to municipalities the same way as `households`.

### `dd-mm-yyyy-wayne-municipal-fpl-energy-burden.csv`

One row per municipality × household income band (as % of the federal poverty level, FPL): 43 municipalities × 5
bands = 215 rows. Municipalities appear in the same order as the municipal table, highest overall energy burden first,
and bands run from lowest to highest income.

| Column | Type | Description | Units |
|---|---|---|---|
| `municipality_geoid` | text | 2020 county subdivision GEOID | — |
| `municipality_name` | text | Municipality name | — |
| `municipality_type` | text | `city`, `charter township` or `township` | — |
| `crosses_county_line` | logical | TRUE if the municipality extends beyond Wayne County (figures cover the Wayne portion) | — |
| `fpl` | text | Household income band: `0-100%`, `100-150%`, `150-200%`, `200-400%` or `400%+` of FPL | — |
| `energy_burden_pct` | decimal | Weighted mean energy burden: `100 × mean_utility_cost / mean_income` | % of income |
| `electric_burden_pct` | decimal | Weighted mean electric burden: `100 × mean_electric_cost / mean_income` | % of income |
| `households` | decimal | Estimated number of households in the band | households |
| `mean_income` | decimal | Mean household income | $/year |
| `mean_utility_cost` | decimal | Mean household utility (total energy) cost: electric + gas + other fuel | $/year |
| `mean_electric_cost` | decimal | Mean household electricity cost | $/year |
| `mean_gas_cost` | decimal | Mean household gas cost | $/year |
| `mean_other_fuel_cost` | decimal | Mean household other-fuel cost (fuel oil, propane, wood, etc.) | $/year |
| `n_tracts` | integer | Census tracts contributing | tracts |

Figures are built the same way as the municipal table, separately for each income band. Eight bands have fewer than
50 households, mostly the 0–200% FPL bands of Grosse Pointe Shores, Northville city, Rockwood, Gibraltar and Grosse
Pointe. Treat their figures with caution.

### `dd-mm-yyyy-wayne-tract-fpl-energy-burden.csv`

One row per 2020 census tract × household income band (as % of the federal poverty level, FPL). Wayne County
has 583 tracts with DOE LEAD data; a few tracts lack one band.

| Column | Type | Description | Units |
|---|---|---|---|
| `tract_geoid` | text | 2020 census tract GEOID | — |
| `fpl` | text | Household income band: `0-100%`, `100-150%`, `150-200%`, `200-400%` or `400%+` of FPL | — |
| `housing_units` | decimal | Estimated occupied housing units (households) in the band | housing units |
| `income_units` | decimal | Housing units with valid income data (the weight for `mean_income`) | housing units |
| `electric_units` | decimal | Housing units with valid electricity cost data | housing units |
| `gas_units` | decimal | Housing units with valid gas cost data | housing units |
| `other_fuel_units` | decimal | Housing units with valid other-fuel cost data | housing units |
| `mean_income` | decimal | Mean household income | $/year |
| `mean_electric_cost` | decimal | Mean electricity cost per household | $/year |
| `mean_gas_cost` | decimal | Mean gas cost per household; blank where no household in the band has gas data | $/year |
| `mean_other_fuel_cost` | decimal | Mean other-fuel cost (fuel oil, propane, wood, etc.) per household | $/year |
| `total_energy_cost` | decimal | `mean_electric_cost + mean_gas_cost + mean_other_fuel_cost`; a blank fuel counts as 0 | $/year |
| `energy_burden_pct` | decimal | `100 × total_energy_cost / mean_income` | % of income |
| `electric_burden_pct` | decimal | `100 × mean_electric_cost / mean_income` | % of income |
| `unaffordable_energy_households` | decimal | `housing_units` if `energy_burden_pct` is above 6, otherwise 0 | households |
| `unaffordable_electric_households` | decimal | `housing_units` if `electric_burden_pct` is above 4, otherwise 0 | households |

Each mean is weighted by the housing units with valid data for that measure. Burdens are the band's average
cost divided by its average income, not the average of individual households' burdens.

The unaffordable household counts assume every household in a tract × income band has that band's average
energy costs and burdens. A band is therefore counted as entirely unaffordable (all its households) or entirely
affordable (0). Unaffordable means an energy burden above 6% of income, or an electric burden above 4%.

## Sources

Works cited (MLA 9):

- *Cartographic Boundary Files: Census Tracts, 1:500,000, 2022*. U.S. Census Bureau,
  www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html.
- *Geocorr 2022: Geographic Correspondence Engine*. Version 1.9, Missouri Census Data Center, 31 Aug. 2026,
  mcdc.missouri.edu/applications/geocorr2022.html. Accessed 3 Dec. 2026.
- *2020 TIGER/Line Shapefiles: Places and County Subdivisions, Michigan*. U.S. Census Bureau,
  www2.census.gov/geo/tiger/TIGER2020/. Accessed 3 Dec. 2026.
- U.S. Department of Energy. *Low-Income Energy Affordability Data (LEAD) Tool*. 2024 release, Open Energy Data
  Initiative, data.openei.org/submissions/6219. Accessed 6 Aug. 2025.

DOE LEAD provides household counts, incomes and energy costs (2022 data, modelled from ACS 2018–2022). Geocorr
provides the share of each tract's 2020 housing units in each municipality. TIGER/Line defines the municipalities
and their boundaries, and the cartographic boundary file identifies Wayne County's census tracts.

## Methods and caveats

- Municipalities are Wayne County's 34 cities and 9 townships, identified by their 2020 Census county
  subdivision codes. Cities are also Census places. Michigan townships are not.
- Tract figures are split among municipalities by the share of each tract's 2020 housing units in each one.
  In Wayne County almost every tract lies wholly in one municipality (one tract is shared by Detroit and Hamtramck).
- Northville city and Grosse Pointe Shores extend into Oakland and Macomb counties. Figures cover the Wayne County
  portion only.
- Energy costs and incomes are DOE LEAD 2022 modelled estimates (ACS 2018–2022), not metered utility bills.
- Northville and Plymouth are each the name of both a city and a township. Use `municipality_name` or
  `municipality_geoid` to tell them apart.

## Contact

Energy Equity Project. Email: data@energyequityproject.org. Website: https://energyequityproject.org/

## Suggested citation (MLA)

This workbook:

*Energy Affordability in Wayne County, MI Municipalities*. Energy Equity Project, 4 Dec. 2026. Prepared for a
University of Michigan undergraduate student.

The code that builds it:

Energy Equity Project. *2026_12_umich_undergrad_wayne_county_municipal_energy_affordability*. GitHub, 4 Dec. 2026,
github.com/Energy-Equity-Project/2026_12_umich_undergrad_wayne_county_municipal_energy_affordability.
