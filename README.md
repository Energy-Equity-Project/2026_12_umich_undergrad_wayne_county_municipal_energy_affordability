# 2026_12_umich_undergrad_wayne_county_municipal_energy_affordability

## The request

| | |
|---|---|
| Partner | University of Michigan (undergraduate student) |
| Contact | [name, role, email] |
| Received | [yyyy-mm-dd] |
| Due | [yyyy-mm-dd] |
| Ask | Energy affordability for every municipality in Wayne County, MI (see the metric list below) |

Metrics requested, per municipality:
1. Energy burden
2. Estimated energy costs
3. Estimated electric costs
4. Estimated gas costs
5. Estimated other fuel costs
6. Estimated mean and median income
7. Number of households with an unaffordable energy burden (above 6%)
8. Number of households with an unaffordable electric burden (above 4%)
9. % of households with an unaffordable energy burden (above 6%)
10. % of households with an unaffordable electric burden (above 4%)

## Data sources

| Dataset | Path | Version / vintage | Notes |
|---|---|---|---|
| DOE LEAD 2022, FPL cohorts | `../../Cleaned_Data/doe/lead/census_tract-lead-2022-national.parquet` | 2022 (ACS 2018–2022), 2020 tracts | 583 Wayne tracts |
| DOE LEAD 2022, tract rollup | `../../Cleaned_Data/doe/lead/census_tract-lead-2022-energy-burden.parquet` | 2022 | Coverage check |
| Geocorr 2022 tract → place × county subdivision | `../../Data/us_census/geo/crosswalks/geocorr2022_mi_tract20_place20_cousub_hus20.csv` | 2020 Census housing units; downloaded 2026-12-03 | Crosswalk weights |
| TIGER/Line places, MI | `../../Data/gis/census/tl_2020_26_place/` | 2020 | City boundaries |
| TIGER/Line county subdivisions, MI | `../../Data/gis/census/tl_2020_26_cousub/` | 2020 | Municipality key, township boundaries |
| HUD USPS TRACT-ZIP | `../../Data/hud/usps_crosswalk/TRACT-ZIP_032026.xlsx` | 2026 Q1 | Comparison only |

## Method

Census tracts are linked to Wayne County's 43 municipalities (34 cities and 9 townships, keyed by 2020
county subdivision) with Geocorr 2022 weights: the share of each tract's 2020 housing units in each
municipality. Tract values will be allocated with these weights and rates recomputed from the allocated sums.
See `METHODOLOGY.md` §1.

Energy costs, income and burdens are first computed per tract × FPL band from the DOE LEAD cohorts: weighted
means by valid units, then energy burden = 100 × (electric + gas + other fuel cost) / income and electric burden =
100 × electric cost / income. Assuming every household in a tract × FPL group has the group's burden, a group above
6% energy burden counts all its households as unaffordable, and likewise for electric burden above 4%
(`METHODOLOGY.md` §2.1). Municipal figures join those groups to the crosswalk, multiply every unit count by the
crosswalk weight before grouping, and recompute weighted means and burdens per municipality. The unaffordable
household counts are shared out and summed the same way, and divided by households for the percentages (§2.2).
The same weighted means and burdens are also given per municipality × FPL band (§2.3).

## How to rebuild

1. Copy `.Renviron.example` to `.Renviron`, fill in the paths, and open `2026_12_umich_undergrad_wayne_county_municipal_energy_affordability.Rproj`.
2. Run `Rscript R/01_tract_municipality_crosswalk.R` from the repo root. It writes the crosswalk, the municipalities
   table and the municipalities GeoPackage to `outputs/`, and two diagnostics to `temp/`.
3. Run `Rscript R/02_tract_fpl_energy_burden.R`. It writes the tract × FPL energy burden table to `outputs/`
   and needs R/01's crosswalk there.
4. Run `Rscript R/03_municipal_energy_burden.R`. It writes the municipal and municipality × FPL energy burden tables to `outputs/` and
   needs R/01's and R/02's outputs there.
5. Run `Rscript R/04_build_deliverable.R`. It builds the final Excel workbook from R/02's and R/03's outputs.

## Files created

| File | Written by | Description |
|---|---|---|
| `outputs/dd-mm-yyyy-wayne-tract-municipality-crosswalk.csv` | `R/01` | One row per tract × municipality, with housing-unit weights |
| `outputs/dd-mm-yyyy-wayne-municipalities.csv` | `R/01` | One row per municipality (43) |
| `outputs/dd-mm-yyyy-wayne-municipalities.gpkg` | `R/01` | Municipal polygons for mapping |
| `outputs/dd-mm-yyyy-wayne-tract-fpl-energy-burden.csv` | `R/02` | One row per tract × FPL band: costs, income, energy and electric burden, unaffordable household counts |
| `outputs/dd-mm-yyyy-wayne-municipal-energy-burden.csv` | `R/03` | One row per municipality (43): energy and electric burden, utility costs by fuel, income, households, and counts and % of households above 6% energy / 4% electric burden |
| `outputs/dd-mm-yyyy-wayne-county-municipal-energy-affordability.xlsx` | `R/04` | Final deliverable: Documentation, Data Dictionary, Municipal Summary and Municipal by FPL sheets |
| `outputs/dd-mm-yyyy-wayne-municipal-fpl-energy-burden.csv` | `R/03` | One row per municipality × FPL band (215): energy and electric burden, households, income, utility costs by fuel |
| `temp/hud_postal_city_vs_municipality.csv` | `R/01` | Diagnostic: HUD postal city vs municipality per tract |
| `temp/wayne_municipalities_over_tracts.png` | `R/01` | Visual check map |

## Deliveries

| Delivery | Sent to | Notes |
|---|---|---|
| — | — | Not yet delivered |

Archived at `s3://eep-data-requests/2026_12_umich_undergrad_wayne_county_municipal_energy_affordability/`. Get a new download link with
`../eep_data_request_tools/scripts/deliver.sh --relink 2026_12_umich_undergrad_wayne_county_municipal_energy_affordability/[delivery]`.

## Caveats

- Northville city and Grosse Pointe Shores extend beyond Wayne County; figures cover the Wayne portion only.
- Crosswalk weights are 2020 Census housing units (occupied and vacant), fixed at 2020.
