# Adjust p-values within declared families of tests

Applies [`stats::p.adjust()`](https://rdrr.io/r/stats/p.adjust.html)
separately within each family of hypotheses, so a correction is sized to
the family the analysis plan declared rather than to every p-value in a
table. `family_size` is the number of non-`NA` p-values in the row's
family, which is the `n` the adjustment used.

## Usage

``` r
p_adjust_family(p, family, method = "holm")
```

## Arguments

- p:

  Numeric p-values in `[0, 1]` (`NA` allowed; it stays `NA` and is not
  counted in its family).

- family:

  Family label for each p-value (same length as `p`); `NA` labels are an
  error, because an unlabeled test would silently escape correction.

- method:

  Any method accepted by
  [`stats::p.adjust()`](https://rdrr.io/r/stats/p.adjust.html). Default
  `"holm"`.

## Value

A data.frame with columns `p`, `family`, `p_adjusted`, `family_size`, in
the input order.

## Examples

``` r
p_adjust_family(c(0.01, 0.04, 0.03), c("primary", "primary", "secondary"))
#>      p    family p_adjusted family_size
#> 1 0.01   primary       0.02           2
#> 2 0.04   primary       0.04           2
#> 3 0.03 secondary       0.03           1
# primary: holm over 2 tests -> 0.02, 0.04; secondary alone -> 0.03
```
