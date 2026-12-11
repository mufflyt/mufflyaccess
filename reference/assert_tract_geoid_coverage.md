# Assert that a tract GEOID join covers every state

A tract join whose two sides were fetched on different Census vintages
still succeeds: GEOIDs have the same shape, so rows simply fail to
match. This stops when too few distinct `left` GEOIDs are found in
`right`, both overall and **per state** (the first two GEOID digits).
The per-state check matters because one lost state can hide under a
healthy overall rate: Connecticut's 2022 relabel (see
[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md))
drops every CT row, about 1.5% of a national sample, which a 90% overall
threshold never sees.

## Usage

``` r
assert_tract_geoid_coverage(
  left,
  right,
  left_col = "tract_geoid",
  right_col = "tract_geoid",
  min_overlap = 0.9,
  min_state_overlap = min_overlap,
  context = "tract_geoid join"
)
```

## Arguments

- left, right:

  Data frames to be joined.

- left_col, right_col:

  Names of the GEOID columns.

- min_overlap:

  Required fraction of distinct `left` GEOIDs found in `right`, overall.

- min_state_overlap:

  Required fraction within each state present in `left`. Defaults to
  `min_overlap`.

- context:

  Label for error messages. Both GEOID columns must be character (or
  factor) and exactly 11 characters. A numeric or `integer64` column, or
  a GEOID of any other length on either side, is an error pointing to
  [`canon_geoid()`](https://mufflyt.github.io/mufflyaccess/reference/canon_geoid.md):
  a numeric GEOID has already lost the leading zero of states 01-09.

## Value

Invisibly, a data frame with one row per state: `state_fips`, `n_geoid`
(distinct left GEOIDs), `n_matched`, `overlap`. Stops otherwise.

## Details

Promoted from `gate_tract_geoid_vintage()` in the private_equity study
(`R/analysis_gates.R`), with the per-state check added.

## See also

Other connecticut tracts:
[`ct_tract_crosswalk()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_crosswalk.md),
[`ct_tract_to_planning_region()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_to_planning_region.md),
[`ct_tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/ct_tract_vintage_of.md)

## Examples

``` r
l <- data.frame(tract_geoid = c("08031000102", "09001010101"))
r <- data.frame(tract_geoid = c("08031000102", "09190010101"))
try(assert_tract_geoid_coverage(l, r, min_overlap = 0.4)) # CT lost
#> Error : tract_geoid join: overall overlap 50.0% passes, but 1 state(s) fall below 40%:
#>   state 09: 0 of 1 GEOIDs matched (0.0%)
#> Connecticut GEOIDs changed county codes in 2022 (counties -> planning regions); convert with ct_tract_to_planning_region().
l$tract_geoid <- ct_tract_to_planning_region(l$tract_geoid)
assert_tract_geoid_coverage(l, r)
```
