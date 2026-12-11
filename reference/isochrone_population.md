# Area-weighted tract population inside isochrones

Allocates each tract's population to each isochrone polygon in
proportion to the share of the tract's area that the isochrone covers,
computed by areal intersection in an equal-area projection (default
EPSG:5070, CONUS Albers). Population is assumed uniform over a tract's
(land) area. This replaces vertex-in-polygon rules, which count a tract
as inside when some fraction of its boundary vertices are, and so depend
on how finely the boundary happens to be digitized.

## Usage

``` r
isochrone_population(
  isochrones,
  tracts,
  pop_col,
  moe_col = NULL,
  crs = 5070,
  geoid_col = "GEOID",
  year_col = NULL,
  water = NULL
)
```

## Arguments

- isochrones:

  An `sf` polygon object, one row per isochrone.

- tracts:

  An `sf` polygon object, one row per tract.

- pop_col:

  Name of the tract population column.

- moe_col:

  Optional name of the tract population MOE column.

- crs:

  Equal-area projected CRS used for area computations.

- geoid_col:

  Name of the 11-digit tract GEOID column.

- year_col:

  Optional name of a tract data-year column; when given, all tracts must
  map to one Census tract vintage via
  [`tract_vintage_of()`](https://mufflyt.github.io/mufflyaccess/reference/tract_vintage_of.md).

- water:

  Optional `sf` polygons of water area (for example TIGER AREAWATER).
  Water is erased from tracts before weighting so population is spread
  over land only. It must share the CRS of the other inputs.

## Value

A data frame with one row per isochrone: an `isochrone` index, the
attribute columns of the isochrone, `population`, and, with `moe_col`,
`population_moe`.

## Details

Each isochrone is allocated independently, so overlapping isochrones may
both receive the same people.

**Margin of error.** When `moe_col` is given, the allocated MOE for an
isochrone is `sqrt(sum((w_i * moe_i)^2))`, the Census Bureau's
approximation for a sum of ACS estimates scaled by the fixed weights
`w_i`. It ignores covariance between tracts and treats the areal weights
as known without error, so it understates the true uncertainty somewhat.

## See also

Other spatial access:
[`assert_one_site_per_provider_year()`](https://mufflyt.github.io/mufflyaccess/reference/assert_one_site_per_provider_year.md),
[`e2sfca()`](https://mufflyt.github.io/mufflyaccess/reference/e2sfca.md)
