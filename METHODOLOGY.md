# Methodology

## 1. Geography: linking census tracts to municipalities

### 1.1 What counts as a municipality
DOE LEAD 2022 reports by 2020 census tract. Wayne County has 43 municipalities: 34 cities and 9 townships
(6 charter, 3 general law). In Census geography:
- **Cities** are Census places, and each is also its own county subdivision, with the same 5-digit code.
- **Townships** are county subdivisions only. Michigan townships are not Census places.

So the municipality key is the **2020 county subdivision** (`municipality_geoid`, 10 characters). Cities also
carry their `place_geoid`. Wayne County has no villages or CDPs. Boundaries are as of 1 January 2020, the same
vintage as LEAD's tracts and the blocks behind the weights.

| | Municipalities | Tracts | 2020 housing units | Share |
|---|---|---|---|---|
| Cities | 34 | 524 (1 split between Detroit and Hamtramck) | 664,070 | 84.0% |
| Townships | 9 | 78 (none split) | 126,121 | 16.0% |
| Wayne County | 43 | 602 | 790,191 | 100% |

### 1.2 Crosswalk weights
Weights come from one Geocorr 2022 (Missouri Census Data Center) query: source = 2020 tract, targets = place
and county subdivision, weight = 2020 Census housing units. Each 2020 block nests in one tract, one county
subdivision and at most one place, so Geocorr sums block housing units into each tract × place × county subdivision
piece. `R/01` sums the pieces to tract × county subdivision. The weight for tract *t* and municipality *m* is

$$w_{t,m} = \frac{\text{HU}_{t \cap m}}{\text{HU}_t}$$

This is the share of the tract's housing units that lie in the municipality. It plays the role that HUD TRACT-ZIP
`res_ratio` plays when tracts are allocated to postal cities, with two differences. It lands on municipalities rather than postal cities, and it counts housing units rather than USPS
residential addresses. `R/01` recomputes $w$ from `hus20` instead of using Geocorr's 4-decimal `afact`, so
weights sum to exactly 1 per tract.

A tract-level quantity $X_t$ (households, cost × units, income × units) is allocated as
$X_m = \sum_t w_{t,m} X_t$. Rates and averages are recomputed from the allocated numerators and denominators,
never averaged across tracts.

### 1.3 Why not the HUD postal city
HUD TRACT-ZIP's `city` is the ZIP's USPS preferred city. For Wayne its top postal city differs from the
municipality for 57 of 602 tracts (`temp/hud_postal_city_vs_municipality.csv`):

| Municipality | HUD postal city | Tracts |
|---|---|---|
| Detroit city | Highland Park / Hamtramck / Redford | 15 |
| Grosse Pointe Woods / Farms / Park / Shores cities | Grosse Pointe | 11 |
| Woodhaven city | Trenton | 5 |
| Gibraltar city, Romulus city | Rockwood, Detroit | 2 |
| Van Buren charter township, Sumpter township | Belleville | 12 |
| Brownstown charter township | Trenton, Flat Rock, Riverview, Rockwood, Romulus | 7 |
| Huron charter township | New Boston, Flat Rock, Romulus | 5 |

Postal cities merge the five Grosse Pointes and split townships across neighbouring cities' mailing names.

### 1.4 Checks in `R/01_tract_municipality_crosswalk.R`
Wayne County's state + county code is never typed: it is taken from the tract GEOIDs found by name (§2.1), and both
the Geocorr rows and the TIGER/Line county subdivisions are filtered on it. The script stops if any check fails:
- Tract GEOIDs have 11 characters, place GEOIDs 7 and county subdivision GEOIDs 10.
- Each Wayne city place pairs one to one with a county subdivision. No housing unit outside a place falls in a
  city's county subdivision.
- Every Wayne county subdivision in Geocorr is in TIGER/Line 2020 county subdivisions, and the reverse.
- All 43 municipalities come through by name. Every city is a place, and no township is.
- All 34 city places are in TIGER/Line 2020 places.
- The recomputed weights sum to exactly 1 per tract.
- Every Wayne LEAD tract (583) is in the crosswalk.
- Allocated housing units, and the municipal housing units, sum to the county total (790,191).
- The boundary layer has all 43 municipalities.

The script also reports, without stopping, the crosswalk tracts that have no LEAD data: 19 tracts holding 118
housing units in total, all Census special land-use tracts (codes 98xx, such as airports, parks and industrial land).

### 1.5 Boundaries delivered
`dd-mm-yyyy-wayne-municipalities.gpkg` takes city polygons from TIGER/Line 2020 places and township polygons from
TIGER/Line 2020 county subdivisions (`boundary_source` says which). City polygons are whole cities, so Northville
and Grosse Pointe Shores extend past the county line.

### 1.6 Caveats
- Weights are 2020 Census housing units, including vacant units. LEAD describes occupied households in
  2018–2022, so the weights are fixed at 2020 and assume vacancy is spread evenly within a tract.
- Allocation assumes a tract's households are alike across the parts that fall in different municipalities. This
  matters little here, since only one tract is split.
- Northville city (1,394 of 2,783 housing units in Wayne) and Grosse Pointe Shores (1,061 of 1,103) cross the county
  line. The crosswalk covers the Wayne portion only and flags them with `crosses_county_line`.
- Boundaries are as of 1 January 2020.

## 2. Energy burden and cost metrics

### 2.1 Tract × FPL band (`R/02_tract_fpl_energy_burden.R`)

**Which tracts.** Wayne County's tracts are found by name, not by a hard-coded FIPS range. The script filters
the Census cartographic boundary tract file (`cb_2022_us_tract_500k`) to `STATE_NAME == "Michigan"` and
`NAMELSADCO == "Wayne County"`, which gives 625 tracts with one county code, 26163
(`get_county_tract_geoids()` in `R/functions.R`; `R/01` uses the same lookup). LEAD stores `fip` as a number,
so cohorts are selected with `fip %in% as.numeric(GEOID)`. 583 tracts have LEAD data. The other 42 are all
special land-use (98xx) or water (99xx) tracts.

**Grouping.** The LEAD 2022 FPL cohort file has one row per tract × FPL band × tenure × building age ×
building type × heating fuel. Rows are grouped by tract × FPL band (`0-100%`, `100-150%`, `150-200%`, `200-400%`,
`400%+`), which gives 2,910 groups. Five tract × band combinations have no cohorts.

**Per group:**

| Measure | Formula |
|---|---|
| `mean_electric_cost` | `weighted.mean(avg_electricity_cost, elep_valid_units)` |
| `mean_gas_cost` | `weighted.mean(avg_gas_cost, gasp_valid_units)` |
| `mean_other_fuel_cost` | `weighted.mean(avg_other_fuel_cost, fulp_valid_units)` |
| `mean_income` | `weighted.mean(avg_income, hincp_valid_units)` |
| `housing_units` | `sum(units)` |

Then, after `ungroup()`:

$$\text{total energy cost} = \text{electric} + \text{gas} + \text{other fuel}$$
$$\text{energy burden (\%)} = 100 \times \frac{\text{total energy cost}}{\text{mean income}} \qquad \text{electric burden (\%)} = 100 \times \frac{\text{mean electric cost}}{\text{mean income}}$$

Because each cohort's `avg_*` is its `x_units / valid_units`, each weighted mean equals LEAD's ratio of sums
(`Σ x_units / Σ valid_units`). The script checks this, and the largest gap is 6e-11. The valid-unit totals
(`income_units`, `electric_units`, `gas_units`, `other_fuel_units`) are kept so the municipal step can rebuild the sums.

**Missing fuel.** A fuel with zero valid units in a group has no mean. It is left NA and adds 0 to total
energy cost, as in LEAD's shared tract rollup. In Wayne this affects one group: the gas mean of tract 26163524500,
200-400% band, a 2.4-unit group. Burdens are left NA when mean income is at or below 1e-9, the same floor as the
shared rollup. That never happens in Wayne: the lowest group income is $1,836.

**Unaffordable households.** *Assumption: every household in a tract × FPL group has that group's energy costs
and burdens.* Each group is therefore wholly affordable or wholly unaffordable:

| Column | Rule |
|---|---|
| `unaffordable_energy_households` | `housing_units` if `energy_burden_pct > 6`, otherwise 0 |
| `unaffordable_electric_households` | `housing_units` if `electric_burden_pct > 4`, otherwise 0 |

The thresholds are strict ("above" 6% and 4%). Across Wayne County this gives 256,379 of 688,461 households (37.2%)
with an unaffordable energy burden and 215,054 (31.2%) with an unaffordable electric burden.

| FPL band | Households | Above 6% energy burden | Above 4% electric burden |
|---|---|---|---|
| 0-100% | 112,698 | 112,678 | 112,698 |
| 100-150% | 60,924 | 57,740 | 57,408 |
| 150-200% | 57,546 | 45,836 | 34,932 |
| 200-400% | 195,486 | 40,125 | 10,015 |
| 400%+ | 261,806 | 0 | 0 |

**Checks** (the script stops on failure):
- 625 Census tracts, 583 LEAD tracts and 2,910 groups.
- Every tract without LEAD data is 98xx/99xx, and every LEAD tract is in `R/01`'s crosswalk.
- A mean is NA exactly where its valid units are zero. Every group has an energy and an electric burden.
- The weighted means match the ratios of sums to within 1e-6.
- Each unaffordable count is the group's whole `housing_units` exactly where its burden is above the threshold,
  and 0 elsewhere.
- Rolling the groups back up to tract reproduces `avg_energy_burden` in `census_tract-lead-2022-energy-burden.parquet`
  to within 1e-9 (largest gap 1.3e-16). Housing units also match its `total_households`.

**Caveats:**
- These are modelled figures (ACS 2018–2022 microdata calibrated to utility data), not metered bills.
- A group's burden is average cost over average income, not the average of household burdens. Within a band,
  households above and below the average are not distinguished.
- The all-or-nothing assumption cuts both ways. Households in a group above the threshold whose own burden is lower
  are counted as unaffordable. Households in a group below it whose own burden is higher are missed. The count
  can therefore move sharply when a group's average sits near 6% or 4%, which is most common in the 150-200% and
  200-400% bands.
- Some groups are very small (the smallest is 2.4 housing units, the 5th percentile 31). Their averages rest on few
  modelled households.

### 2.2 Municipal energy burden and costs (`R/03_municipal_energy_burden.R`)

**Join and allocate.** `R/02`'s tract × FPL rows are joined to `R/01`'s crosswalk on `tract_geoid`. A tract split
between municipalities joins to each of them. **Before grouping**, every unit count is multiplied by the crosswalk
weight `afact`, the share of the tract's 2020 housing units in that municipality. Each joined row then holds only
the municipality's share of the group:

| Allocated column | Formula |
|---|---|
| `alloc_households` | `housing_units × afact` |
| `alloc_income_units` | `income_units × afact` |
| `alloc_electric_units` | `electric_units × afact` |
| `alloc_gas_units` | `gas_units × afact` |
| `alloc_other_fuel_units` | `other_fuel_units × afact` |

Only one tract is split: `26163985100`, a 127-unit special land-use tract, 99.2% Detroit and 0.8% Hamtramck. The
other 41 municipalities are made of whole tracts.

**Per municipality:**

| Measure | Formula |
|---|---|
| `mean_electric_cost` | `weighted.mean(mean_electric_cost, alloc_electric_units)` |
| `mean_gas_cost` | `weighted.mean(mean_gas_cost, alloc_gas_units)` |
| `mean_other_fuel_cost` | `weighted.mean(mean_other_fuel_cost, alloc_other_fuel_units)` |
| `mean_income` | `weighted.mean(mean_income, alloc_income_units)` |
| `households` | `sum(alloc_households)` |

Then, after `ungroup()`:
- `mean_utility_cost` = electric + gas + other fuel. A missing fuel adds 0, as in §2.1.
- `energy_burden_pct` = 100 × `mean_utility_cost` / `mean_income`.
- `electric_burden_pct` = 100 × `mean_electric_cost` / `mean_income`.

Weighting each group's mean by its valid units is the same as dividing summed LEAD cost totals by summed valid units.
The municipal figures therefore equal LEAD's own aggregation run on the municipality's cohorts.

**Checks** (the script stops on failure):
- Every `R/02` tract is in the crosswalk, and `afact` sums to 1 per tract.
- For each tract × FPL group, the allocated units add back to the group's units.
- All 43 municipalities come through with every mean and burden.
- Conservation: county totals of households, valid units and cost totals (mean × valid units) are the same before
  and after allocation (largest relative gap 2e-16). Households total 688,461.
- The 41 whole-tract municipalities match their tracts' figures computed straight from `R/02` without allocation.

Checked once by hand, not re-run by the script: a recomputation of Detroit matches the output exactly.

Wayne County overall, computed the same way: energy burden 3.45%, electric burden 1.99%, mean utility cost $2,836,
mean income $82,303.

**Unaffordable households.** The §2.1 counts carry the whole-group assumption: every household in a tract × FPL group
has the group's burden, so a group above 6% energy burden (or 4% electric burden) counts all of its households. They
are allocated exactly like the unit counts above. Before grouping, each joined row gets
`alloc_unaffordable_energy_households = unaffordable_energy_households × afact`, and the same for electric. A tract's
`afact` repeats on all its FPL rows, so every band is shared out the same way. Then, per municipality:

| Column | Formula |
|---|---|
| `unaffordable_energy_households` | `sum(alloc_unaffordable_energy_households)` |
| `unaffordable_electric_households` | `sum(alloc_unaffordable_electric_households)` |
| `pct_unaffordable_energy` | `100 × unaffordable_energy_households / households` |
| `pct_unaffordable_electric` | `100 × unaffordable_electric_households / households` |

These are summed in a separate table and attached to the municipal table by `municipality_geoid`. `households` is the
same allocated total, and each count is a subset of it, so the shares lie between 0 and 100%.

Checks for these columns (the script stops on failure):
- The allocated counts add back to each tract × FPL group's count.
- Every municipality has both counts and percentages, each count between 0 and its households.
- County totals are unchanged by allocation: 256,379 households (37.2%) above 6% energy burden and 215,054 (31.2%)
  above 4% electric burden.
- The 41 whole-tract municipalities equal the plain sum of their tracts' counts.

Checked once by hand, not re-run by the script: Detroit has 158,894 households (63.7%) above 6% energy burden and
129,335 (51.8%) above 4% electric burden.

**Caveats:**
- These burdens are a municipality's average cost over its average income, not the average of its households' burdens.
  Because income is spread widely and costs much less so, the municipal average burden is well below the burden
  of low-income households (see §2.1: the 0–100% FPL median is 25.7%).
- Five municipalities rest on a single tract: Belleville, Gibraltar, Northville city, Rockwood and Grosse Pointe
  Shores. Their figures come from one tract's modelled cohorts.
- Northville city and Grosse Pointe Shores cover the Wayne County portion only.
- The unaffordable counts inherit the all-or-nothing group assumption from §2.1. A municipality's share can move
  noticeably if a large group sits just above or below a threshold.

### 2.3 Municipality × FPL band (`R/03_municipal_energy_burden.R`)

The same allocated rows as §2.2 are grouped by municipality × FPL band instead of by municipality. These are R/02's
tract × FPL rows joined to the crosswalk, with every unit count multiplied by `afact` before grouping. Each group gets the
§2.2 formulas: weighted mean electric, gas and other-fuel cost and income, each weighted by its own allocated valid
units; households; total utility cost; energy burden; and electric burden. Both tables call one helper,
`summarize_allocated_burden()` in `R/functions.R`, so their formulas cannot drift apart.

All 215 groups (43 municipalities × 5 bands) exist, and none has zero valid units for any measure. The one tract group
with no gas data (Detroit, 200–400%) is absorbed by the rest of Detroit's band.

**Checks** (the script stops on failure):
- 215 rows, all 5 bands for every municipality, and no NA means or burdens.
- Each band's households are conserved across municipalities.
- Recombining a municipality's bands with valid-unit weights reproduces its §2.2 row (largest gap 9e-15).
- A single-tract municipality's bands equal its tract's R/02 rows.

Checked once by hand, not re-run by the script: Detroit 0–100% has 65,667 households, mean income $9,777, utility cost
$2,941, energy burden 30.1% and electric burden 17.9%.

**Caveat: small groups.** 8 groups have fewer than 50 households and 17 have fewer than 100, so their averages rest on
few modelled households. The groups under 50:

| Municipality | FPL band | Households |
|---|---|---|
| Grosse Pointe Shores | 100-150% | 18.7 |
| Grosse Pointe Shores | 0-100% | 22.2 |
| Northville city | 100-150% | 27.2 |
| Grosse Pointe Shores | 150-200% | 29.6 |
| Rockwood | 100-150% | 41.6 |
| Northville city | 150-200% | 44.1 |
| Gibraltar | 100-150% | 46.1 |
| Grosse Pointe | 100-150% | 48.3 |

## 3. Deliverable (`R/04_build_deliverable.R`)

The partner receives `dd-mm-yyyy-wayne-county-municipal-energy-affordability.xlsx` with four sheets:
- **Documentation:** what the summary is, prepared by the Energy Equity Project with the build date, and the contact
  (data@energyequityproject.org, https://energyequityproject.org/). It also holds the Wayne County key figures, the data
  sources with citations and links, the methods (§1–2 in plain language), the caveats, and suggested citations for the workbook and for this public GitHub repository.
- **Data Dictionary:** every column on the two data sheets, with its description and units.
- **Municipal Summary:** §2.2, one row per municipality.
- **Municipal by FPL:** §2.3, one row per municipality × FPL band.

The readable column headers and the dictionary come from one column spec in the script, so they always agree. The
Documentation sheet's key figures and its small-group count are computed from the data, never typed. Values are stored
at full precision, and Excel number formats only control how they display. After saving, the script reads the workbook
back. The script stops unless:
- the municipal and municipality × FPL tables have 43 and 215 rows
- every data column has exactly one entry in the column spec, and every entry is used
- county households from the tract × FPL table equal the sum of municipal households
- the saved sheet order is right
- on each data sheet and the dictionary, headers and row counts match, every number equals the CSVs to within 1e-9,
  and text columns read back unchanged
- the key figures on the Documentation sheet match the computed values

The supporting CSVs and the municipal GeoPackage ship in the same delivery zip.

**Not included.** Median household income, one of the requested metrics, is not delivered. A median can't be
rebuilt from LEAD's tract × FPL group means the way the means are, so the workbook gives mean income only and
says so in its caveats. Northville city and Grosse Pointe Shores are reported for their Wayne County portion only
(§1.6).

## 4. Running the build

**Requirements.** R with the tidyverse, sf, readxl, arrow and openxlsx packages.

**Setup.**
1. Copy `.Renviron.example` to `.Renviron` and fill in every variable:

   | Variable | Input |
   |---|---|
   | `GEOCORR_TRACT_PLACE_COUSUB_FILE` | Geocorr 2022 Michigan tract → place × county subdivision CSV (§1.2) |
   | `PLACE_SHP_FILE` | TIGER/Line 2020 Michigan places shapefile |
   | `COUSUB_SHP_FILE` | TIGER/Line 2020 Michigan county subdivisions shapefile |
   | `TRACT_SHP_FILE` | Census 2022 cartographic boundary tracts shapefile (1:500,000) |
   | `LEAD_NATIONAL_FILE` | DOE LEAD 2022 cohort-level FPL file (parquet) |
   | `LEAD_ROLLUP_FILE` | DOE LEAD 2022 FPL tract energy burden rollup (parquet) |
   | `HUD_TRACT_ZIP_FILE` | HUD USPS TRACT-ZIP crosswalk, 2026 Q1 (xlsx), postal-city comparison only |
   | `OUTPUT_DIR` | Folder the build writes to (`outputs`) |

2. Start R, or run `Rscript`, from the repo root. R reads `.Renviron` from the working directory, and every script
   sources `R/functions.R` by a relative path. A blank variable stops the script with a message naming it.
3. Before a build that will be delivered, delete the old dated files in the output folder (keep `README.md`).
   Each run writes files named with that day's date and never removes older ones, and the delivery ships the whole
   folder.

**Run order.** From the repo root:

```
Rscript R/01_tract_municipality_crosswalk.R
Rscript R/02_tract_fpl_energy_burden.R
Rscript R/03_municipal_energy_burden.R
Rscript R/04_build_deliverable.R
```

| Script | Reads from `.Renviron` | Needs output of | Writes |
|---|---|---|---|
| `R/01` | all except `LEAD_NATIONAL_FILE` | — | crosswalk CSV, municipalities CSV, municipalities GeoPackage; `temp/` postal-city comparison and check map |
| `R/02` | `LEAD_NATIONAL_FILE`, `LEAD_ROLLUP_FILE`, `TRACT_SHP_FILE`, `OUTPUT_DIR` | `R/01` | tract × FPL CSV |
| `R/03` | `OUTPUT_DIR` | `R/01`, `R/02` | municipal CSV, municipality × FPL CSV |
| `R/04` | `OUTPUT_DIR` | `R/02`, `R/03` | Excel workbook |

Each script reads the newest matching file in the output folder by modification time (`latest_output_file()`),
since `dd-mm-yyyy` names don't sort by date. A skipped step stops the next script with "run R/0x first".
`temp/` is created by `R/01` if missing; nothing in it is delivered.

**What success looks like.** Each script ends with a console summary, e.g. `R/01` reports 602 tracts, 43
municipalities and 1 split tract; `R/02` and `R/03` report 688,461 households, 256,379 (37.2%) above 6% energy
burden and 215,054 (31.2%) above 4% electric burden; `R/04` prints the workbook path. Any failed check stops the
script with `Check failed: …`. `R/02`'s expected counts (625 Census tracts, 583 LEAD tracts, 2,910 groups) are fixed
on purpose, so a changed tract or LEAD file stops the build rather than changing results quietly.

