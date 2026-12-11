# Checking tract join coverage: assert_tract_geoid_coverage()

``` r

library(mufflyaccess)
```

## The problem

A tract join between data fetched on different Census vintages does not
error. Rows just fail to match. An overall match-rate check catches a
full vintage mismatch, but not a single lost state: Connecticut is about
1.5% of a national clinician sample, so losing all of it still leaves a
98.5% overall match.
[`assert_tract_geoid_coverage()`](https://mufflyt.github.io/mufflyaccess/reference/assert_tract_geoid_coverage.md)
checks the overall rate and the rate within every state, and stops if
either is too low.

## Example

``` r

clinicians <- data.frame(tract_geoid = c(
  sprintf("06001%06d", 1:60), sprintf("36061%06d", 1:30),
  ct_tract_crosswalk()$tract_geoid_2020[1:2]
))
acs <- data.frame(tract_geoid = c(
  sprintf("06001%06d", 1:60), sprintf("36061%06d", 1:30),
  ct_tract_crosswalk()$tract_geoid_2022
))
```

Overall overlap is 97.8%, above the 90% default, but Connecticut matches
nothing:

``` r

assert_tract_geoid_coverage(clinicians, acs)
#> Error:
#> ! tract_geoid join: overall overlap 97.8% passes, but 1 state(s) fall below 90%:
#>   state 09: 0 of 2 GEOIDs matched (0.0%)
#> Connecticut GEOIDs changed county codes in 2022 (counties -> planning regions); convert with ct_tract_to_planning_region().
```

After converting, the gate passes and returns the per-state report:

``` r

clinicians$tract_geoid <- ct_tract_to_planning_region(clinicians$tract_geoid)
assert_tract_geoid_coverage(clinicians, acs)
```

## Reading the output

On success the function returns, invisibly, one row per state found on
the left: `state_fips`, `n_geoid` (distinct left GEOIDs), `n_matched`
and `overlap`. On failure the error names each state under
`min_state_overlap` with its matched count, and adds a hint when the
state is Connecticut.

## Pitfalls

- Coverage is counted over distinct GEOIDs on the left; duplicate rows,
  `NA` and empty strings are ignored.
- All left GEOIDs must be 11 characters. A 10-character value is almost
  always a dropped leading zero from a numeric column.
- `min_state_overlap` defaults to `min_overlap`. Lower it only for a
  state you know is genuinely sparse, and say so in the analysis log.
- The gate checks coverage, not correctness: two vintages that happen to
  share a GEOID string will still match. Convert to one vintage first.
