# Convert Connecticut 2020 tract GEOIDs to 2022 planning-region GEOIDs

Maps county-based CT tract GEOIDs (as returned by Census 2020 geocoding)
to the planning-region GEOIDs used by ACS 2022 and later. Every other
value, including non-CT GEOIDs and CT GEOIDs already on planning
regions, is returned unchanged; `NA` stays `NA`.

## Usage

``` r
ct_tract_to_planning_region(geoid)
```

## Arguments

- geoid:

  Character vector of 11-digit tract GEOIDs.

## Value

Character vector the same length as `geoid`.

## See also

Other connecticut tracts:
[`assert_tract_geoid_coverage()`](https://mufflyt.github.io/mufflyaccess/reference/assert_tract_geoid_coverage.md),
[`ct_tract_crosswalk()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_crosswalk.md),
[`ct_tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_vintage_of.md)

## Examples

``` r
ct_tract_to_planning_region(c("09001010101", "08031000102", NA))
#> [1] "09190010101" "08031000102" NA           
# "09190010101" "08031000102" NA
```
