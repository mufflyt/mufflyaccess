# ACS 5-year data year for a study year (clamped to the 2013-2022 window).

An ACS 5-year release labelled with end year `E` pools the survey years
`E - 4` to `E`. Two conventions decide which release a study year uses:

- `"end"` (default):

  the study year is the release END year, so study year `Y` uses the
  release ending in `Y` (2014-2018 for 2018).

- `"middle"`:

  the study year is the MIDDLE year of the 5-year window (the convention
  used in Kyle Walker's tidycensus guidance), so study year `Y` uses the
  release ending in `Y + 2` (2016-2020 for 2018).

Either way the result is clamped to the available `[2013, 2022]`
releases.

## Usage

``` r
acs_year_of(year, convention = c("end", "middle"))
```

## Arguments

- year:

  integer-coercible study year(s).

- convention:

  `"end"` (default, unchanged behaviour) or `"middle"`.

## Value

integer ACS data end-year(s), clamped to `[2013, 2022]`.

## See also

[`tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/tract_vintage_of.md)

Other accessibility-disparity statistics:
[`annual_trend()`](https://mufflyt.github.io/mufflyaccess/reference/annual_trend.md),
[`mc_weighted_ci()`](https://mufflyt.github.io/mufflyaccess/reference/mc_weighted_ci.md),
[`rurality_from_ruca()`](https://mufflyt.github.io/mufflyaccess/reference/rurality_from_ruca.md),
[`tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/tract_vintage_of.md),
[`weighted_mean_all()`](https://mufflyt.github.io/mufflyaccess/reference/weighted_mean_all.md),
[`zero_access_share()`](https://mufflyt.github.io/mufflyaccess/reference/zero_access_share.md)

## Examples

``` r
acs_year_of(c(2011, 2018, 2025)) # 2013, 2018, 2022  (clamped to the window)
#> [1] 2013 2018 2022
acs_year_of(c(2011, 2018, 2025), "middle") # 2013, 2020, 2022
#> [1] 2013 2020 2022
```
