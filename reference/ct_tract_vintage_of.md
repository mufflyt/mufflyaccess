# Which Connecticut GEOID scheme a tract GEOID uses

Sibling of
[`tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/tract_vintage_of.md)
for the 2022 Connecticut relabel: says whether an 11-digit CT tract
GEOID is on the pre-2022 county scheme (odd codes `09001`-`09015`) or
the planning-region scheme (`09110`-`09190`).

## Usage

``` r
ct_tract_vintage_of(geoid)
```

## Arguments

- geoid:

  Character vector of 11-digit tract GEOIDs.

## Value

Integer vector: `2020L` for a county-based CT GEOID, `2022L` for a
planning-region CT GEOID, `NA` for anything else (non-CT, malformed,
`NA`).

## See also

[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md)

Other connecticut tracts:
[`assert_tract_geoid_coverage()`](https://mufflyt.github.io/mufflyaccess/reference/assert_tract_geoid_coverage.md),
[`ct_tract_crosswalk()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_crosswalk.md),
[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md)

## Examples

``` r
ct_tract_vintage_of(c("09001010101", "09190010101", "08031000102"))
#> [1] 2020 2022   NA
# 2020 2022 NA
```
