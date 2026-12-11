# Converting Connecticut tracts: ct_tract_to_planning_region()

``` r

library(mufflyaccess)
```

## The problem

A study that geocodes clinicians with the Census 2020 geocoder and then
joins ACS 2022 tract covariates loses every Connecticut row: the GEOIDs
have the same shape, so the join does not fail, it just matches nothing
in state 09.
[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md)
rewrites CT 2020 GEOIDs to the 2022 scheme and leaves everything else
alone, so it is safe to apply to a national column.

## Example

``` r

geo <- data.frame(
  npi = c("1003038688", "1234567893", "1992998967", "1326161225"),
  tract_geoid = c("09001010101", "08031000102", "09009120100", NA)
)
geo$tract_geoid_acs <- ct_tract_to_planning_region(geo$tract_geoid)
geo
#>          npi tract_geoid tract_geoid_acs
#> 1 1003038688 09001010101     09190010101
#> 2 1234567893 08031000102     08031000102
#> 3 1992998967 09009120100     09140120100
#> 4 1326161225        <NA>            <NA>
```

Applying it twice changes nothing, so it is safe in a pipeline that
might run it more than once:

``` r

identical(ct_tract_to_planning_region(geo$tract_geoid_acs), geo$tract_geoid_acs)
#> [1] TRUE
```

## Reading the output

The result is a character vector the same length as the input. CT 2020
GEOIDs are replaced; non-CT GEOIDs, CT GEOIDs already on planning
regions, values not in the crosswalk, and `NA` come back exactly as they
went in.

## Pitfalls

- A numeric GEOID column has lost its leading zero (`9001010101`), so it
  will not be recognised and passes through unchanged. Read GEOIDs as
  character, or pad with `sprintf("%011.0f", x)` first.
- Whitespace is not trimmed: `" 09001010101"` passes through. Clean
  first.
- Only convert the side of the join that is on the 2020 scheme. Run
  [`assert_tract_geoid_coverage()`](https://mufflyt.github.io/mufflyaccess/reference/assert_tract_geoid_coverage.md)
  after converting to confirm the join covers every state.
