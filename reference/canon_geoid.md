# Canonicalise Census GEOIDs to zero-padded character

A GEOID that passed through a numeric type (a CSV read by `fread()` or
[`read.csv()`](https://rdrr.io/r/utils/read.table.html), an Excel sheet,
[`as.numeric()`](https://rdrr.io/r/base/numeric.html)) loses its leading
zero, so Alabama through Connecticut (state FIPS 01-09) stop matching a
character GEOID in a join. The join still succeeds; those states just
vanish, and an `NA -> 0` fill afterwards turns them into "no population"
or "no access". `canon_geoid()` restores the zero, cleans the usual
artifacts, and refuses to guess.

## Usage

``` r
canon_geoid(
  x,
  level = c("state", "county", "tract", "block_group", "block", "zcta")
)
```

## Arguments

- x:

  Atomic vector of GEOIDs.

- level:

  Summary level: `"state"` (2 digits), `"county"` (5), `"tract"` (11),
  `"block_group"` (12), `"block"` (15), or `"zcta"` (5).

## Value

Unnamed character vector the length of `x`.

## Details

Rules:

- Numeric, `integer64`, factor, and character input are accepted.

- Surrounding whitespace and a trailing float artifact (`".0"`) are
  removed.

- A value exactly one digit short (two or one for `"zcta"`, whose codes
  start at `00601`) is left-padded with zeros.

- Anything else becomes `NA`: wrong length (longer values are never
  truncated), non-digits, scientific notation (`"1.0e+10"`, which has
  already lost digits), negative or fractional numbers, or, for every
  level except `"zcta"`, a first two digits that are not a state, DC, or
  territory FIPS code.

- One warning lists the values that became `NA`.

## See also

[`read_geoid_csv()`](https://mufflyt.github.io/mufflyaccess/reference/read_geoid_csv.md)
to read a CSV without losing the zeros;
[`assert_no_na_after_join()`](https://mufflyt.github.io/mufflyaccess/reference/assert_no_na_after_join.md).

Other geoid guards:
[`assert_no_na_after_join()`](https://mufflyt.github.io/mufflyaccess/reference/assert_no_na_after_join.md),
[`read_geoid_csv()`](https://mufflyt.github.io/mufflyaccess/reference/read_geoid_csv.md)

## Examples

``` r
canon_geoid(c(1001, 6037, 56045), "county")
#> [1] "01001" "06037" "56045"
canon_geoid(c("1073000100", " 06037101110 ", "6037101110.0"), "tract")
#> [1] "01073000100" "06037101110" "06037101110"
canon_geoid(601, "zcta")
#> [1] "00601"
```
