# Energy Affordability in Wayne County, MI Municipalities

Prepared by the Energy Equity Project (EEP) for a University of Michigan student, [delivery date].

## Contents

| File | Description |
|---|---|
| `dd-mm-yyyy-wayne-tract-municipality-crosswalk.csv` | One row per census tract × municipality, with the share of the tract's housing units in that municipality |
| `dd-mm-yyyy-wayne-municipalities.csv` | One row per municipality: Wayne County's 34 cities and 9 townships |
| `dd-mm-yyyy-wayne-municipalities.gpkg` | Municipal boundary polygons (GeoPackage, NAD83) |
| [municipal energy affordability table] | To come |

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

## Sources

- U.S. Department of Energy, Low-Income Energy Affordability Data (LEAD) Tool, 2022 (ACS 2018–2022), https://www.energy.gov/scep/low-income-energy-affordability-data-lead-tool
- Missouri Census Data Center, Geocorr 2022: 2020 census tract to 2020 place and county subdivision, weighted by 2020 Census housing units, https://mcdc.missouri.edu/applications/geocorr2022.html (retrieved 2026-12-03)
- U.S. Census Bureau, TIGER/Line Shapefiles 2020, Places and County Subdivisions, Michigan, https://www2.census.gov/geo/tiger/TIGER2020/

## Methods and caveats

- Municipalities are Wayne County's 34 cities and 9 townships, identified by their 2020 Census county
  subdivision codes. Cities are also Census places. Michigan townships are not.
- Tract figures are split among municipalities by the share of each tract's 2020 housing units in each one.
  In Wayne County almost every tract lies wholly in one municipality (one tract is shared by Detroit and Hamtramck).
- Northville city and Grosse Pointe Shores extend into Oakland and Macomb counties. Figures cover the Wayne County
  portion only.
- Northville and Plymouth are each the name of both a city and a township. Use `municipality_name` or
  `municipality_geoid` to tell them apart.

## Contact

[EEP contact name and email]

## Suggested citation

Energy Equity Project. (2026). Energy Affordability in Wayne County, MI Municipalities. Prepared for a University of Michigan student.
