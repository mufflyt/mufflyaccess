# The Connecticut tract crosswalk: ct_tract_crosswalk()

``` r

library(mufflyaccess)
```

## The problem

In 2022 the Census Bureau replaced Connecticut’s eight counties with
nine planning regions as county equivalents. Tract boundaries did not
move and the 6-digit tract code did not change, but the county part of
every CT tract GEOID did. Census 2020 geocoding returns the old GEOIDs;
ACS 2022 and later use the new ones.
[`ct_tract_crosswalk()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_crosswalk.md)
is the official pairing, shipped with the package so no network access
is needed.

## Example

``` r

cw <- ct_tract_crosswalk()
nrow(cw)
#> [1] 883
head(cw)
#>   tract_geoid_2020 tract_geoid_2022
#> 1      09001010101      09190010101
#> 2      09001010102      09190010102
#> 3      09001010201      09190010201
#> 4      09001010202      09190010202
#> 5      09001010300      09190010300
#> 6      09001010400      09190010400
```

How the eight old counties spread across the nine planning regions:

``` r

table(old = substr(cw$tract_geoid_2020, 1, 5),
      region = substr(cw$tract_geoid_2022, 1, 5))
#>        region
#> old     09110 09120 09130 09140 09150 09160 09170 09180 09190
#>   09001     0    78     0     9     0     0     0     0   140
#>   09003   218     0     0    14     0     3     0     0     0
#>   09005     0     0     0    12     0    34     0     0     6
#>   09007     0     0    41     0     0     0     0     0     0
#>   09009     0     0     0    63     0     0   136     0     0
#>   09011     0     0     4     0     1     0     0    62     0
#>   09013    31     0     0     0     1     0     0     0     0
#>   09015     0     0     0     0    24     0     0     6     0
```

## Reading the output

One row per 2020 Connecticut tract (883). `tract_geoid_2020` uses the
old county codes (09001 to 09015, odd numbers); `tract_geoid_2022` uses
the planning-region codes (09110 to 09190). The last six digits are
identical in both columns.

## Pitfalls

- An old county does not map to a single planning region (the table
  above shows most counties split), so you cannot convert by rewriting
  the county code. Look up each tract.
- The 2022 water tract `09120990000` (Long Island Sound) has no 2020
  counterpart, so it is not in the table.
- The table was built by `data-raw/build_ct_tract_crosswalk.R` from
  Census relationship files; its provenance is in
  [`?ct_tract_crosswalk`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_crosswalk.md).
