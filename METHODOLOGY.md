# Methodology

## 1. Geography: linking census tracts to municipalities

### 1.1 What counts as a municipality
DOE LEAD 2022 reports by 2020 census tract. Municipalities here are **Census places** as of 1 January 2020
(TIGER/Line `tl_2020_26_place`). Places share the 2020 vintage of LEAD's tracts and the blocks behind the weights.

Wayne County has 43 municipalities: 34 cities and 9 townships. All 34 cities are Census places, and the
county has no villages or CDPs. **Michigan townships are not Census places**. They are county subdivisions,
so Brownstown, Canton, Grosse Ile, Huron, Northville, Plymouth, Redford, Sumpter and Van Buren townships
fall outside every place. Their housing units go into a single row, "Wayne County, outside any Census place"
(`place_geoid` 2699999). They are kept, not dropped, so municipal figures add back to the county.

| | Tracts | 2020 housing units | Share |
|---|---|---|---|
| 34 cities | 524 (1 split between Detroit and Hamtramck) | 664,070 | 84.0% |
| Outside any place (townships) | 78 | 126,121 | 16.0% |
| Wayne County | 602 | 790,191 | 100% |

### 1.2 Crosswalk weights
Weights come from Geocorr 2022 (Missouri Census Data Center), with source = 2020 tract, target = place,
weight = 2020 Census housing units. Each 2020 block nests in one tract and in at most one place, so Geocorr sums block
housing units into each tract × place intersection. The weight for tract *t* and place *p* is

$$w_{t,p} = \frac{\text{HU}_{t \cap p}}{\text{HU}_t}$$

This is the share of the tract's housing units that lie in the place. It plays the role that HUD TRACT-ZIP `res_ratio`
played in `External/rate_cases/u22070-consumers-electric-rate-case/R/04` (METHODOLOGY § 6), with two
differences. It lands on municipalities rather than postal cities, and it counts housing units rather than USPS
residential addresses. `R/01` recomputes $w$ from `hus20` instead of using Geocorr's 4-decimal `afact`, so
weights sum to exactly 1 per tract.

A tract-level quantity $X_t$ (households, cost × units, income × units) is allocated as
$X_p = \sum_t w_{t,p} X_t$. Rates and averages are recomputed from the allocated numerators and denominators,
never averaged across tracts.

### 1.3 Why not the HUD postal city
HUD TRACT-ZIP's `city` is the ZIP's USPS preferred city. For Wayne it disagrees with the Census place for 33 tracts:

| Census place | HUD postal city | Tracts |
|---|---|---|
| Detroit | Highland Park | 7 |
| Detroit | Hamtramck | 5 |
| Detroit | Redford | 3 |
| Woodhaven | Trenton | 5 |
| Grosse Pointe Woods / Farms / Park / Shores | Grosse Pointe | 11 |
| Gibraltar | Rockwood | 1 |
| Romulus | Detroit | 1 |

Postal cities also merge the five Grosse Pointes into one and give the townships no municipality of their own.
(`temp/hud_postal_city_vs_place.csv`)

### 1.4 Checks in `R/01_tract_place_crosswalk.R`
The script stops if any check fails:
- Tract GEOIDs have 11 characters and place GEOIDs 7.
- Geocorr `afact` sums to 1 per tract within ±0.001, and the recomputed weights sum to exactly 1.
- Every Wayne place in Geocorr is in TIGER/Line 2020 places, and the reverse.
- All 34 Wayne cities come through as places.
- All 583 Wayne LEAD tracts are in the crosswalk. The 19 crosswalk tracts missing from LEAD hold 118 housing units
  in total. All are Census special land-use tracts (codes 98xx, such as airports, parks and industrial land).
- Allocated housing units sum to the county total, 790,191.

### 1.5 Caveats
- Weights are 2020 Census housing units, including vacant units. LEAD describes occupied households in
  2018–2022, so the weights are fixed at 2020 and assume vacancy is spread evenly within a tract.
- Allocation assumes a tract's households are alike across the parts that fall in different places. This
  matters little here, since only one tract is split.
- Northville (1,394 of 2,783 housing units in Wayne) and Grosse Pointe Shores (1,061 of 1,103) cross the county
  line. The crosswalk covers the Wayne portion only and flags them with `crosses_county_line`.
- Place boundaries are as of 1 January 2020.

## 2. Energy burden and cost metrics

To be written. Open questions:
- How to estimate median income, which can't be allocated from LEAD means. Options are the LEAD cohort
  income distribution or ACS B19013 published for places.
- How to count households above 6% energy burden and 4% electric burden. Which LEAD cohort grouping to use,
  and the cohort-average assumption it brings (see VA PUR-2026-00044 METHODOLOGY § 15).
- Whether Northville and Grosse Pointe Shores are reported for the Wayne portion or the whole place.
- How to present the township remainder, including whether a county subdivision crosswalk should supplement it.
