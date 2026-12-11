# Monte-Carlo CI for a population-weighted accessibility statistic. Redraws each weight B times from a lognormal with mean `est` and standard deviation `se` (moment-matched: `sdlog = sqrt(log(1 + (se/est)^2))`, `meanlog = log(est) - sdlog^2 / 2`). A population cannot be negative; the former Normal(est, se) draw gave small tracts with large ACS margins of error negative weights and a zero-access share interval below 0%. The log scale was chosen over truncating a normal at 0 because it keeps each weight's mean at `est` (truncation biases noisy tracts upward) and treats an estimate of exactly 0 as 0 (the ACS reports a positive MOE for zero estimates), so a boundary point such as a 100% zero-access share stays inside its interval. For `stat = "zero"` the interval is asserted to lie within `[0, 100]`.

Monte-Carlo CI for a population-weighted accessibility statistic.
Redraws each weight B times from a lognormal with mean `est` and
standard deviation `se` (moment-matched:
`sdlog = sqrt(log(1 + (se/est)^2))`,
`meanlog = log(est) - sdlog^2 / 2`). A population cannot be negative;
the former Normal(est, se) draw gave small tracts with large ACS margins
of error negative weights and a zero-access share interval below 0%. The
log scale was chosen over truncating a normal at 0 because it keeps each
weight's mean at `est` (truncation biases noisy tracts upward) and
treats an estimate of exactly 0 as 0 (the ACS reports a positive MOE for
zero estimates), so a boundary point such as a 100% zero-access share
stays inside its interval. For `stat = "zero"` the interval is asserted
to lie within `[0, 100]`.

## Usage

``` r
mc_weighted_ci(
  access,
  est,
  se,
  stat = c("mean", "zero"),
  B = 2000L,
  probs = c(0.025, 0.975),
  seed = 1L
)
```

## Arguments

- access:

  numeric accessibility values.

- est:

  numeric weight estimates.

- se:

  numeric weight standard errors (ACS MOE / z90).

- stat:

  "mean"/"zero".

- B:

  draws.

- probs:

  interval quantiles.

- seed:

  RNG seed.

## Value

named numeric c(point, lo, hi).

## See also

[`weighted_mean_all()`](https://mufflyt.github.io/mufflyaccess/reference/weighted_mean_all.md),
[`zero_access_share()`](https://mufflyt.github.io/mufflyaccess/reference/zero_access_share.md)

Other accessibility-disparity statistics:
[`acs_year_of()`](https://mufflyt.github.io/mufflyaccess/reference/acs_year_of.md),
[`annual_trend()`](https://mufflyt.github.io/mufflyaccess/reference/annual_trend.md),
[`rurality_from_ruca()`](https://mufflyt.github.io/mufflyaccess/reference/rurality_from_ruca.md),
[`tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/tract_vintage_of.md),
[`weighted_mean_all()`](https://mufflyt.github.io/mufflyaccess/reference/weighted_mean_all.md),
[`zero_access_share()`](https://mufflyt.github.io/mufflyaccess/reference/zero_access_share.md)

## Examples

``` r
# with zero standard errors the interval collapses to the point estimate
mc_weighted_ci(c(1, 3), est = c(1, 3), se = c(0, 0), B = 100)
#> point    lo    hi 
#>   2.5   2.5   2.5 
# -> c(point = 2.5, lo = 2.5, hi = 2.5)
if (FALSE) { # \dontrun{
# real use: ACS estimates with their MOE-derived standard errors
mc_weighted_ci(access, est = pop_est, se = pop_moe / ACS_MOE_Z90)
} # }
```
