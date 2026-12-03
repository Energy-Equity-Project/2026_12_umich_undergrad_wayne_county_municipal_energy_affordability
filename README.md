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
| Geocorr 2022 tract → place | `../../Data/us_census/geo/crosswalks/geocorr2022_mi_tract20_place20_hus20.csv` | 2020 Census housing units; downloaded 2026-12-03 | Crosswalk weights |
| TIGER/Line places, MI | `../../Data/gis/census/tl_2020_26_place/` | 2020 | Municipal boundaries |
| HUD USPS TRACT-ZIP | `../../Data/hud/usps_crosswalk/TRACT-ZIP_032026.xlsx` | 2026 Q1 | Comparison only |

## Method

Census tracts are linked to municipalities (Census places) with Geocorr 2022 weights: the share of each
tract's 2020 housing units in each place. Tract values will be allocated with these weights and rates
recomputed from the allocated sums. Housing units outside every place (Michigan townships) form one
"outside any Census place" row. See `METHODOLOGY.md` §1. The burden and cost metrics (§2) are not yet specified.

## How to rebuild

1. Copy `.Renviron.example` to `.Renviron`, fill in the paths, and open `2026_12_umich_undergrad_wayne_county_municipal_energy_affordability.Rproj`.
2. Run `Rscript R/01_tract_place_crosswalk.R` from the repo root. It writes the crosswalk, the places table and
   the places GeoPackage to `outputs/`, and two diagnostics to `temp/`.
3. `R/02_place_energy_burden.R` is a placeholder until the methodology is written.

## Files created

| File | Written by | Description |
|---|---|---|
| `outputs/dd-mm-yyyy-wayne-tract-place-crosswalk.csv` | `R/01` | One row per tract × place, with housing-unit weights |
| `outputs/dd-mm-yyyy-wayne-places.csv` | `R/01` | One row per place, plus the outside-any-place row |
| `outputs/dd-mm-yyyy-wayne-places.gpkg` | `R/01` | Place polygons for mapping |
| `temp/hud_postal_city_vs_place.csv` | `R/01` | Diagnostic: HUD postal city vs Census place per tract |
| `temp/wayne_places_over_tracts.png` | `R/01` | Visual check map |

## Deliveries

| Delivery | Sent to | Notes |
|---|---|---|
| — | — | Not yet delivered |

Archived at `s3://eep-data-requests/2026_12_umich_undergrad_wayne_county_municipal_energy_affordability/`. Get a new download link with
`../eep_data_request_tools/scripts/deliver.sh --relink 2026_12_umich_undergrad_wayne_county_municipal_energy_affordability/[delivery]`.

## Caveats

- Michigan townships are not Census places. Canton, Brownstown, Redford, Van Buren and the other townships
  (16% of Wayne's housing units) appear together as "Wayne County, outside any Census place".
- Northville and Grosse Pointe Shores extend beyond Wayne County; figures cover the Wayne portion only.
- Crosswalk weights are 2020 Census housing units (occupied and vacant), fixed at 2020.
