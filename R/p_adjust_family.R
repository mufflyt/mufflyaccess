#' Adjust p-values within declared families of tests
#'
#' Applies [stats::p.adjust()] separately within each family of hypotheses,
#' so a correction is sized to the family the analysis plan declared rather
#' than to every p-value in a table. `family_size` is the number of non-`NA`
#' p-values in the row's family, which is the `n` the adjustment used.
#'
#' @param p Numeric p-values in `[0, 1]` (`NA` allowed; it stays `NA` and is
#'   not counted in its family).
#' @param family Family label for each p-value (same length as `p`); `NA`
#'   labels are an error, because an unlabeled test would silently escape
#'   correction.
#' @param method Any method accepted by [stats::p.adjust()]. Default `"holm"`.
#' @return A data.frame with columns `p`, `family`, `p_adjusted`,
#'   `family_size`, in the input order.
#' @examples
#' p_adjust_family(c(0.01, 0.04, 0.03), c("primary", "primary", "secondary"))
#' # primary: holm over 2 tests -> 0.02, 0.04; secondary alone -> 0.03
#' @export
p_adjust_family <- function(p, family, method = "holm") {
  method <- match.arg(method, stats::p.adjust.methods)
  stopifnot(
    "[p_adjust_family] p must be numeric in [0, 1]" =
      is.numeric(p) && all(p >= 0 & p <= 1, na.rm = TRUE),
    "[p_adjust_family] family must be the same length as p" =
      length(family) == length(p),
    "[p_adjust_family] family has NA labels; every test needs a declared family" =
      !anyNA(family)
  )
  key <- as.character(family)
  p_adj <- stats::ave(p, key, FUN = function(x) stats::p.adjust(x, method = method))
  size <- stats::ave(as.numeric(!is.na(p)), key, FUN = sum)
  data.frame(
    p = p, family = family, p_adjusted = p_adj,
    family_size = as.integer(size), stringsAsFactors = FALSE
  )
}
