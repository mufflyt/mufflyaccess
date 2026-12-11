# Connecticut 2020 to 2022 census tract GEOID crosswalk

One row per Connecticut 2020 census tract, pairing its county-based
GEOID (`09001`-`09015` county part) with the planning-region GEOID
(`09110`-`09190`) that ACS 2022 and later use. Tract boundaries and the
6-digit tract code are unchanged; only the 5-digit state+county prefix
differs.

## Usage

``` r
ct_tract_crosswalk()
```

## Source

U.S. Census Bureau, downloaded 2026-12-09:
<https://www2.census.gov/geo/docs/maps-data/data/rel2020/tract/tab20_tract20_tract10_st09.txt>,
<https://www2.census.gov/geo/docs/maps-data/data/rel2022/acs22_cousub22_tract22_st09.txt>,
<https://www2.census.gov/geo/docs/reference/ct_change/ct_cou_to_cousub_crosswalk.txt>.

## Value

A data frame with 883 rows and character columns `tract_geoid_2020` and
`tract_geoid_2022`.

## Details

Built by `data-raw/build_ct_tract_crosswalk.R` by joining the two Census
relationship files below on the TIGER tract object ID, then
cross-checked against the official county-to-county-subdivision
crosswalk. The one 2022 tract with no 2020 counterpart is the Long
Island Sound water tract `09120990000`.

## See also

[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md),
[`ct_tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_vintage_of.md)

Other connecticut tracts:
[`assert_tract_geoid_coverage()`](https://mufflyt.github.io/mufflyaccess/reference/assert_tract_geoid_coverage.md),
[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md),
[`ct_tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_vintage_of.md)

## Examples

``` r
head(ct_tract_crosswalk())
#>   tract_geoid_2020 tract_geoid_2022
#> 1      09001010101      09190010101
#> 2      09001010102      09190010102
#> 3      09001010201      09190010201
#> 4      09001010202      09190010202
#> 5      09001010300      09190010300
#> 6      09001010400      09190010400
```
