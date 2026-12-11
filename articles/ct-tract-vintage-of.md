# Which Connecticut GEOID scheme? ct_tract_vintage_of()

``` r

library(mufflyaccess)
```

## The problem

Before converting or joining you often need to know which scheme a CT
GEOID uses: the pre-2022 county codes or the 2022 planning regions. The
two look alike (11 digits starting with `09`).
[`ct_tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_vintage_of.md)
is a sibling of
[`tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/tract_vintage_of.md):
that one maps a study year to a tract boundary vintage, this one reads
the scheme from a GEOID.

## Example

``` r

x <- c("09001010101", "09015800300", "09190010101", "09110526101",
       "08031000102", "09002010101", NA)
data.frame(geoid = x, ct_scheme = ct_tract_vintage_of(x))
#>         geoid ct_scheme
#> 1 09001010101      2020
#> 2 09015800300      2020
#> 3 09190010101      2022
#> 4 09110526101      2022
#> 5 08031000102        NA
#> 6 09002010101        NA
#> 7        <NA>        NA
```

Use it to audit a column before a join:

``` r

table(ct_tract_vintage_of(x), useNA = "ifany")
#> 
#> 2020 2022 <NA> 
#>    2    2    3
```

## Reading the output

- `2020`: a CT GEOID on the old county scheme (counties 001 to 015, odd
  codes). Convert it with
  [`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md)
  before joining to ACS 2022+.
- `2022`: a CT GEOID on the planning-region scheme (110 to 190).
- `NA`: not a CT tract GEOID at all (another state, a malformed value,
  an even county code that never existed, or `NA`).

## Pitfalls

- `NA` means “not a CT tract”, not “unknown CT”. Non-CT GEOIDs are `NA`
  by design.
- Only 11-character tract GEOIDs are recognised; block group or county
  GEOIDs return `NA`.
- A column with both 2020 and 2022 CT values is a mixed-vintage column;
  convert it so every value is 2022 before joining.
