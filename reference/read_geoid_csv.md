# Read a CSV without losing GEOID leading zeros

Reads `path` with
[`utils::read.csv()`](https://rdrr.io/r/utils/read.table.html), forcing
GEOID-like columns to character so the reader never parses them as
numbers, then passes each through
[`canon_geoid()`](https://mufflyt.github.io/mufflyaccess/reference/canon_geoid.md).

## Usage

``` r
read_geoid_csv(path, geoid_cols = NULL, level = NULL, ...)
```

## Arguments

- path:

  Path to a CSV file.

- geoid_cols:

  Character vector of column names to treat as GEOIDs. The default
  `NULL` takes every column whose name contains `geoid`, `fips`,
  `tract`, or `zcta` (any case).

- level:

  `NULL` (infer), or a level accepted by
  [`canon_geoid()`](https://mufflyt.github.io/mufflyaccess/reference/canon_geoid.md),
  either one for all columns or a vector named by column (`NA` entries
  are inferred). Inference uses the longest value: a column name
  containing `zcta`, `block_group`/`bg`, `block`, `tract`, `county`, or
  `state` picks that level when the length fits it (full length or one
  leading zero short); otherwise the length alone decides (2 or 1 state,
  5 or 4 county, 11 or 10 tract, 12 block group, 15 or 14 block). An
  11-digit column is a tract unless its name says block group, so pass
  `level` for block groups whose names do not. A column whose level
  cannot be inferred (for example a 6-digit `TRACTCE`) is kept as
  character, unchanged, with a warning.

- ...:

  Passed to
  [`utils::read.csv()`](https://rdrr.io/r/utils/read.table.html).
  `colClasses` for GEOID columns is always overridden.

## Value

A data frame, with column names kept as written in the file.

## See also

Other geoid guards:
[`assert_no_na_after_join()`](https://mufflyt.github.io/mufflyaccess/reference/assert_no_na_after_join.md),
[`canon_geoid()`](https://mufflyt.github.io/mufflyaccess/reference/canon_geoid.md)

## Examples

``` r
f <- tempfile(fileext = ".csv")
writeLines(c("GEOID,pop", "1001020100,10", "08031000102,20"), f)
read_geoid_csv(f)
#>         GEOID pop
#> 1 01001020100  10
#> 2 08031000102  20
```
