# Normalizing NPIs with canon_npi()

``` r

library(mufflyaccess)
```

## The problem

National Provider Identifiers are 10-digit strings, but they rarely
arrive that way. A file saved by pandas or Excel with a numeric NPI
column writes `1003038688.0`; a hand-typed sheet has `12-3456 7890`. If
each project cleans these its own way, the same physician gets two keys
and a join drops them without an error.
[`canon_npi()`](https://mufflyt.github.io/mufflyaccess/reference/canon_npi.md)
is the one normalizer every project should call before a join.

## Example

``` r

raw <- c("1003038688", "1003038688.0", " 1003038688.00 ", "12-3456 7890",
         "123", "1003.038688", "10030386880", "1.2e9", "abc", NA)
data.frame(raw = raw, npi = canon_npi(raw, verbose = FALSE))
#>                raw        npi
#> 1       1003038688 1003038688
#> 2     1003038688.0 1003038688
#> 3   1003038688.00  1003038688
#> 4     12-3456 7890 1234567890
#> 5              123       <NA>
#> 6      1003.038688       <NA>
#> 7      10030386880       <NA>
#> 8            1.2e9       <NA>
#> 9              abc       <NA>
#> 10            <NA>       <NA>
```

## Reading the output

Each value is either a 10-digit character NPI or `NA`. With
`verbose = TRUE` (the default) you also get a summary of what was
rejected and why, which is the part worth reading in a pipeline log:

``` r

invisible(canon_npi(raw))
#> canon_npi: 5 of 10 values (50.0%) rejected as invalid NPI
#>   - too few digits (1): 123
#>   - fractional number (1): 1003.038688
#>   - too many digits (1): 10030386880
#>   - scientific notation (1): 1.2e9
#>   - contains letters (1): abc
```

- A trailing all-zero fraction (`.0`, `.00`, with or without surrounding
  spaces) is a float export, so it is dropped and the NPI kept.
- A decimal with a non-zero fraction (`1003.038688`) is a number, not an
  NPI, and is rejected as “fractional number”.
- Values with fewer than 10 digits (`123`) are rejected as “too few
  digits”, not zero-padded. Every NPI is 10 digits starting with 1 or 2,
  so padding a short value would only manufacture a wrong identifier.

## Pitfalls

- Do not convert NPIs with
  [`as.integer()`](https://rdrr.io/r/base/integer.html) or
  `sprintf("%.0f")` first. Pass the raw column;
  [`canon_npi()`](https://mufflyt.github.io/mufflyaccess/reference/canon_npi.md)
  handles numeric input.
- Scientific notation (`1.2e9`) is rejected, not guessed: precision has
  already been lost by the time a value looks like that. Re-export the
  source with the column typed as text.
- [`canon_npi()`](https://mufflyt.github.io/mufflyaccess/reference/canon_npi.md)
  checks shape only. It does not run the NPI Luhn check digit, so a
  well-formed but unissued number passes.
- Check the rejection count. A jump in rejected values usually means an
  upstream export changed format.
