# Stop when a join left NA in value columns

The rule: **never fill `NA` with 0 after a join without first proving
the `NA` is a genuine zero.** A left join leaves `NA` both for "this
area truly has none" and for "this key failed to match" (a dropped GEOID
leading zero, a tract vintage mismatch). A blanket `x[is.na(x)] <- 0`
turns the second into the first and silently reports whole states as
having no population or no access. Call this right after the join,
before any fill; if NAs are expected, fix the keys (see
[`canon_geoid()`](https://mufflyt.github.io/mufflyaccess/reference/canon_geoid.md))
or fill only the rows you can justify.

## Usage

``` r
assert_no_na_after_join(data, cols, context = "join")
```

## Arguments

- data:

  Data frame produced by a join.

- cols:

  Character vector of value columns that must be complete.

- context:

  Label for the error message.

## Value

`data`, invisibly, when no `cols` contain `NA`. Stops otherwise.

## See also

Other geoid guards:
[`canon_geoid()`](https://mufflyt.github.io/mufflyaccess/reference/canon_geoid.md),
[`read_geoid_csv()`](https://mufflyt.github.io/mufflyaccess/reference/read_geoid_csv.md)

## Examples

``` r
cty <- data.frame(GEOID = c("01001", "08031"))
pop <- data.frame(GEOID = canon_geoid(c(1001, 8031), "county"), pop = c(5, 7))
assert_no_na_after_join(merge(cty, pop, all.x = TRUE), "pop")
```
