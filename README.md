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

| Dataset | Version / vintage | Used for |
|---|---|---|
| DOE LEAD Tool | 2024 release: 2022 data (ACS 2018–2022), 2020 tracts | Tract × FPL band households, income and energy costs (583 Wayne tracts); tract coverage check |
| Geocorr 2022, tract → place × county subdivision | 2020 Census housing-unit weights | Crosswalk weights from tracts to municipalities |
| TIGER/Line places and county subdivisions, MI | 2020 | Municipality key; city and township boundaries |
| Cartographic boundary census tracts | 2022 release, 2020 tracts | Identifying Wayne County's tracts; visual check map |
| HUD USPS TRACT-ZIP crosswalk | 2026 Q1 | Comparison with postal cities only |

### Works cited

- *Cartographic Boundary Files: Census Tracts, 1:500,000, 2022*. U.S. Census Bureau,
  www.census.gov/geographies/mapping-files/time-series/geo/cartographic-boundary.html.
- *Geocorr 2022: Geographic Correspondence Engine*. Version 1.9, Missouri Census Data Center, 31 Aug. 2026,
  mcdc.missouri.edu/applications/geocorr2022.html. Accessed 3 Dec. 2026.
- *HUD USPS ZIP Code Crosswalk Files: TRACT-ZIP, 1st Quarter 2026*. U.S. Department of Housing and Urban
  Development, Office of Policy Development and Research, www.huduser.gov/portal/datasets/usps_crosswalk.html.
  Accessed 12 Aug. 2026.
- *2020 TIGER/Line Shapefiles: Places and County Subdivisions, Michigan*. U.S. Census Bureau,
  www2.census.gov/geo/tiger/TIGER2020/. Accessed 3 Dec. 2026.
- U.S. Department of Energy. *Low-Income Energy Affordability Data (LEAD) Tool*. 2024 release, Open Energy Data
  Initiative, data.openei.org/submissions/6219. Accessed 6 Aug. 2025.

## Method

Census tracts are linked to Wayne County's 43 municipalities (34 cities and 9 townships, keyed by 2020
county subdivision) with Geocorr 2022 weights: the share of each tract's 2020 housing units in each
municipality. Tract values are allocated with these weights and rates recomputed from the allocated sums
(methodology §1).

Energy costs, income and burdens are first computed per tract × FPL band from the DOE LEAD cohorts: weighted
means by valid units, then energy burden = 100 × (electric + gas + other fuel cost) / income and electric burden =
100 × electric cost / income. Assuming every household in a tract × FPL group has the group's burden, a group above
6% energy burden counts all its households as unaffordable, and likewise for electric burden above 4%
(methodology §2.1). Municipal figures join those groups to the crosswalk, multiply every unit count by the
crosswalk weight before grouping, and recompute weighted means and burdens per municipality. The unaffordable
household counts are shared out and summed the same way, and divided by households for the percentages (§2.2).
The same weighted means and burdens are also given per municipality × FPL band (§2.3).

## How to rebuild

1. Fill in the project's environment file with the location of each data source above and of the output folder,
   then open the R project. Run every script from the project's top folder.
2. Run step 1, the tract-to-municipality crosswalk script. It writes the crosswalk, the municipalities table and
   the municipal boundaries, plus two internal checks.
3. Run step 2, the tract × FPL energy burden script. It needs step 1's crosswalk.
4. Run step 3, the municipal energy burden script. It writes the municipal and municipality × FPL tables and needs
   the outputs of steps 1 and 2.
5. Run step 4, the workbook builder. It builds the final Excel workbook from the outputs of steps 2 and 3.

## Files created

| Output | Step | Description |
|---|---|---|
| Tract-to-municipality crosswalk (CSV) | 1 | One row per tract × municipality, with housing-unit weights |
| Municipalities table (CSV) | 1 | One row per municipality (43) |
| Municipal boundaries (GeoPackage) | 1 | Municipal polygons for mapping |
| Postal city comparison (CSV) | 1 | Internal check, not delivered: HUD postal city vs municipality per tract |
| Check map (PNG) | 1 | Internal check, not delivered: municipal boundaries over tracts |
| Tract × FPL energy burden (CSV) | 2 | One row per tract × FPL band: costs, income, energy and electric burden, unaffordable household counts |
| Municipal energy burden (CSV) | 3 | One row per municipality (43): energy and electric burden, utility costs by fuel, income, households, and counts and % of households above 6% energy / 4% electric burden |
| Municipality × FPL energy burden (CSV) | 3 | One row per municipality × FPL band (215): energy and electric burden, households, income, utility costs by fuel |
| Energy affordability workbook (Excel) | 4 | Final deliverable: Documentation, Data Dictionary, Municipal Summary and Municipal by FPL sheets |

## Caveats

- Northville city and Grosse Pointe Shores extend beyond Wayne County; figures cover the Wayne portion only.
- Crosswalk weights are 2020 Census housing units (occupied and vacant), fixed at 2020.
