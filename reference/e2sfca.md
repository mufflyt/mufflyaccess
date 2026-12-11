# Enhanced two-step floating catchment accessibility (E2SFCA)

Luo and Qi (2009) E2SFCA with zonal distance decay. A demand location
`i` and a supply site `j` interact with weight `decay[k]`, where `k` is
the first catchment band whose upper bound is at least the travel time;
pairs beyond the last band have weight 0. Step 1:
`R_j = S_j / sum_i(P_i w_ij)`. Step 2: `A_i = sum_j(R_j w_ij)`. A site
with no weighted demand has an undefined ratio (`NA`), which contributes
nothing to Step 2.

## Usage

``` r
e2sfca(demand, supply, travel_time, catchment, decay)
```

## Arguments

- demand:

  Data frame with columns `id` and `population`.

- supply:

  Data frame with columns `id` and `capacity`.

- travel_time:

  Long data frame with columns `demand_id`, `supply_id` and `minutes`
  (travel time in minutes; one row per pair).

- catchment:

  Strictly increasing band upper bounds, in minutes.

- decay:

  Weights for each band, in `[0, 1]` and non-increasing.

## Value

A list: `access` (data frame `id`, `access`) and `supply_ratio` (data
frame `id`, `ratio`).

## References

Luo W, Qi Y (2009)
[doi:10.1016/j.healthplace.2009.06.002](https://doi.org/10.1016/j.healthplace.2009.06.002)
.

## See also

Other spatial access:
[`assert_one_site_per_provider_year()`](https://mufflyt.github.io/mufflyaccess/reference/assert_one_site_per_provider_year.md),
[`isochrone_population()`](https://mufflyt.github.io/mufflyaccess/reference/isochrone_population.md)

## Examples

``` r
demand <- data.frame(id = c("d1", "d2"), population = c(100, 200))
supply <- data.frame(id = c("s1", "s2"), capacity = c(1, 2))
tt <- data.frame(demand_id = c("d1", "d1", "d2"), supply_id = c("s1", "s2", "s1"),
                 minutes = c(5, 15, 15))
e2sfca(demand, supply, tt, catchment = c(10, 20), decay = c(1, 0.5))$access
#>   id access
#> 1 d1 0.0250
#> 2 d2 0.0025
```
