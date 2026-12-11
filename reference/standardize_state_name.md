# Standardize US state values to canonical names or 2-letter codes (SSOT)

The single canonical state-name normalizer for the OB/GYN subspecialty
projects. Promoted from isochrones (`R/utils_standardized.R`) so
consumers stop re-rolling `setNames(state.abb, state.name)` lookups.
Handles the 50 states, DC, and the five territories (PR, GU, VI, AS, MP)
in either direction.

## Usage

``` r
standardize_state_name(x, output = c("name", "abbr"))
```

## Arguments

- x:

  Character vector of raw state values (full names, codes, or
  underscored names, any case, surrounding whitespace ignored).

- output:

  `"name"` (default) for the full name, or `"abbr"` for the 2-letter
  USPS code.

## Value

Unnamed character vector the length of `x`: canonical name or code;
`NA_character_` for `NA`, empty, or unrecognised input.

## Details

The logic matches the isochrones original (checked by
`test-promoted-origin-parity.R`); only two isochrones-specific SIDE
EFFECTS were dropped (an unconditional `[INFO]` print and an audible
`beep`).

Unknown values (military codes AA/AE/AP, freely associated states
FM/MH/PW, typos) return `NA_character_` with one warning listing them,
never a title-cased guess. "Washington DC", "Washington, D.C." and
"D.C." map to DC.

## Examples

``` r
standardize_state_name(c("colorado", "TX", "Puerto Rico"), output = "abbr")
#> [1] "CO" "TX" "PR"
standardize_state_name(c("co", "tx"), output = "name")
#> [1] "Colorado" "Texas"   
```
