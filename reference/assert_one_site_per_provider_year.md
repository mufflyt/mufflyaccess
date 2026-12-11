# Assert that each provider is counted at one site per year

Two-step floating catchment supply counts assume a provider contributes
capacity at exactly one site in a given year. A provider listed at two
practice addresses would otherwise be counted twice and double their
supply. This stops, naming the offenders, when any provider has more
than one distinct site within a year.

## Usage

``` r
assert_one_site_per_provider_year(data, provider_col, year_col, site_col)
```

## Arguments

- data:

  A data frame.

- provider_col, year_col, site_col:

  Names of the provider id, year and site id columns.

## Value

`data`, invisibly, when every provider-year has one site.

## See also

Other spatial access:
[`e2sfca()`](https://mufflyt.github.io/mufflyaccess/reference/e2sfca.md),
[`isochrone_population()`](https://mufflyt.github.io/mufflyaccess/reference/isochrone_population.md)

## Examples

``` r
d <- data.frame(npi = c("A", "A", "B"), year = c(2020, 2021, 2020),
                site = c("s1", "s2", "s1"))
assert_one_site_per_provider_year(d, "npi", "year", "site")
```
