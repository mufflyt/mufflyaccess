# Two-proportion test with a small-sample guard

Refuses to test (returning `method = "descriptive_only"`) when either
group is below `min_sample_size`, so a workforce comparison can never
report a significant p-value off a handful of physicians. The refusal is
a value in the result rather than a warning, so a caller that ignores it
still cannot read a p-value that does not exist.

## Usage

``` r
calculate_two_prop_test(x1, n1, x2, n2, min_sample_size = 30)
```

## Arguments

- x1, n1:

  Successes and total in group 1.

- x2, n2:

  Successes and total in group 2.

- min_sample_size:

  Minimum per-group n for an inferential test.

## Value

List with `method`, `p_value`, `p_value_formatted`, `significant`,
`note`, and (on a real test) `test_statistic` (`NA` for Fisher exact).

## Details

Above the guard the test is chosen from the 2 x 2 table's expected cell
counts, not from n alone: when every expected count is at least 5 it
runs [`stats::prop.test()`](https://rdrr.io/r/stats/prop.test.html)
(Pearson chi-squared with Yates' continuity correction,
`method = "chi-squared with continuity correction"`); otherwise the
chi-squared approximation is unreliable and it runs
[`stats::fisher.test()`](https://rdrr.io/r/stats/fisher.test.html)
(`method = "Fisher exact"`). Groups with zero total return
`method = "insufficient_data"`.

## See also

Other workforce statistics:
[`calculate_proportion_ci()`](https://mufflyt.github.io/mufflyaccess/reference/calculate_proportion_ci.md),
[`calculate_replacement_gap()`](https://mufflyt.github.io/mufflyaccess/reference/calculate_replacement_gap.md),
[`calculate_rural_metro_comparison()`](https://mufflyt.github.io/mufflyaccess/reference/calculate_rural_metro_comparison.md),
[`calculate_state_vulnerability()`](https://mufflyt.github.io/mufflyaccess/reference/calculate_state_vulnerability.md)

## Examples

``` r
calculate_two_prop_test(12, 40, 20, 60)$method # chi-squared
#> [1] "chi-squared with continuity correction"
calculate_two_prop_test(0, 30, 4, 30)$method # "Fisher exact"
#> [1] "Fisher exact"
calculate_two_prop_test(2, 5, 3, 6)$method # "descriptive_only"
#> [1] "descriptive_only"
```
