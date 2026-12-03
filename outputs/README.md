# Energy Affordability in Wayne County, MI Municipalities

Prepared by the Energy Equity Project (EEP) for a University of Michigan student, [delivery date].

## Contents

| File | Description |
|---|---|
| `dd-mm-yyyy-wayne-tract-place-crosswalk.csv` | One row per census tract × municipality, with the share of the tract's housing units in that municipality |
| `dd-mm-yyyy-wayne-places.csv` | One row per municipality, plus one row for housing units outside every municipality |
| `dd-mm-yyyy-wayne-places.gpkg` | Municipal boundary polygons (GeoPackage, NAD83) |
| [municipal energy affordability table] | To come |

## Data dictionary

### `dd-mm-yyyy-wayne-tract-place-crosswalk.csv`

| Column | Type | Description | Units |
|---|---|---|---|
| `tract_geoid` | text | 2020 census tract GEOID (state + county + tract) | — |
| `place_geoid` | text | 2020 Census place GEOID (state + place); `2699999` = outside any Census place | — |
| `place_name` | text | Municipality name | — |
| `place_type` | text | `city`, or `outside any place` | — |
| `crosses_county_line` | logical | TRUE if the municipality extends beyond Wayne County | — |
| `hus20_intersection` | integer | 2020 Census housing units in this tract and municipality | housing units |
| `tract_hus20` | integer | 2020 Census housing units in the whole tract | housing units |
| `afact` | decimal | `hus20_intersection / tract_hus20`; sums to 1 within each tract | share (0–1) |

### `dd-mm-yyyy-wayne-places.csv`

| Column | Type | Description | Units |
|---|---|---|---|
| `place_geoid` | text | 2020 Census place GEOID; `2699999` = outside any Census place | — |
| `place_name` | text | Municipality name | — |
| `place_name_full` | text | Name with legal description, e.g. `Detroit city` | — |
| `place_type` | text | `city`, or `outside any place` | — |
| `n_tracts` | integer | Census tracts with housing units in the municipality | tracts |
| `n_tracts_whole` | integer | Of those, tracts lying entirely in the municipality | tracts |
| `place_hus20_wayne` | integer | 2020 housing units in the Wayne County portion | housing units |
| `place_hus20_statewide` | integer | 2020 housing units in the whole municipality | housing units |
| `crosses_county_line` | logical | TRUE if the municipality extends beyond Wayne County | — |
| `share_of_wayne_hus20` | decimal | Share of all Wayne County housing units | share (0–1) |

### `dd-mm-yyyy-wayne-places.gpkg`
One polygon per municipality, with `place_geoid`, `place_name`, `place_name_full`, `place_type`,
`place_hus20_wayne`, `place_hus20_statewide` and `crosses_county_line`. Polygons are whole municipalities,
including any part outside Wayne County.

## Sources

- U.S. Department of Energy, Low-Income Energy Affordability Data (LEAD) Tool, 2022 (ACS 2018–2022), https://www.energy.gov/scep/low-income-energy-affordability-data-lead-tool
- Missouri Census Data Center, Geocorr 2022: 2020 census tract to 2020 place, weighted by 2020 Census housing units, https://mcdc.missouri.edu/applications/geocorr2022.html (retrieved 2026-12-03)
- U.S. Census Bureau, TIGER/Line Shapefiles 2020, Places, Michigan, https://www2.census.gov/geo/tiger/TIGER2020/PLACE/

## Methods and caveats

- Municipalities are 2020 Census places. Wayne County's 34 cities are all Census places.
- **Townships are not Census places in Michigan.** Brownstown, Canton, Grosse Ile, Huron, Northville, Plymouth,
  Redford, Sumpter and Van Buren townships hold 16% of Wayne County's housing units. They are reported together
  as "Wayne County, outside any Census place".
- Tract figures are split among municipalities by the share of each tract's 2020 housing units in each one.
  In Wayne County almost every tract lies wholly in one municipality.
- Northville and Grosse Pointe Shores extend into Oakland and Macomb counties. Figures cover the Wayne County
  portion only.

## Contact

[EEP contact name and email]

## Suggested citation

Energy Equity Project. (2026). Energy Affordability in Wayne County, MI Municipalities. Prepared for a University of Michigan student.
