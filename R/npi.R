#' Canonicalize NPI identifiers to 10-digit strings (SSOT)
#'
#' The single canonical NPI normalizer for the OB/GYN subspecialty projects.
#' Promoted verbatim from isochrones (`R/join_standards.R`) so `twostep`, `cliff`,
#' `simulation`, `mysterycall`, and `mysterymaps` stop re-rolling weaker copies
#' (`sprintf("%.0f")`, `as.integer()`, `trimws()`), which silently corrupt NPIs
#' via leading-zero loss or 32-bit overflow.
#'
#' Drops a trailing all-zero float fraction (`"1003038688.0"`, as exported by
#' pandas/Excel); rejects a decimal with a non-zero fraction (`"1003.038688"`).
#' Strips whitespace/`-`/`.` separators; rejects scientific notation, embedded
#' letters, non-digit-only values, and values with more or fewer than 10
#' digits, then validates `^[0-9]{10}$`. Short values are rejected, not
#' zero-padded: every NPI is 10 digits starting with 1 or 2, so padding a
#' 9-digit value can only manufacture a wrong identifier. Rejected and NA/empty
#' inputs return `NA_character_`.
#'
#' @param x Atomic vector of raw NPI values (character or numeric).
#' @param verbose Logical; when `TRUE` (default) emit a per-reason summary of
#'   rejected values via [message()].
#' @return Character vector the same length as `x`: a 10-digit NPI or
#'   `NA_character_`.
#' @examples
#' canon_npi(c("1234567893", "12-3456 7890", "abc", NA), verbose = FALSE)
#' @export
canon_npi <- function(x, verbose = TRUE) {
  # Brace-free on purpose. tests/testthat/test-promoted-origin-parity.R compares
  # this body, deparsed, against the isochrones copy this function was promoted
  # from, and that comparison normalises whitespace but NOT brace style. A
  # styler::style_pkg() pass on 2026-08-15 added braces here and the parity gate
  # correctly reported divergence -- two implementations of an SSOT function is
  # exactly the drift this package exists to prevent. Reverted rather than
  # loosening the comparison: the gate was right.
  if (is.null(x)) return(character(0))
  if (!is.atomic(x)) {
    stop("canon_npi: input must be an atomic vector, not a ", class(x)[1], call. = FALSE)
  }

  original <- as.character(x)
  x <- original
  rejection_reasons <- rep(NA_character_, length(x))

  # Handle NA/empty
  empty_mask <- is.na(x) | x == ""
  x[empty_mask] <- NA_character_

  # Reject scientific notation
  is_sci <- grepl("[eE][+-]?[0-9]+", x, perl = TRUE) & !is.na(x)
  rejection_reasons[is_sci] <- "scientific notation"
  x[is_sci] <- NA_character_

  # Drop an all-zero float artifact (e.g. "1003028762.0" from a numeric-typed
  # CSV round-trip) BEFORE separator stripping. Otherwise the "." is removed
  # without its now-meaningless trailing "0", merging the value into an 11-digit
  # "10030287620" that is then wrongly rejected as "too many digits". An NPI has
  # no fractional part, so an all-zero fraction (".0"/".00"/...) is safe to drop
  # entirely; a genuine non-zero fraction ("100302876.25") is not an NPI and
  # still falls through to the existing rejection logic unchanged.
  # Surrounding whitespace is allowed (" 1003038688.0 " is still a float
  # export). A single "." with a NON-zero fraction ("1003.038688") is a decimal
  # number, not a dotted NPI, so it is rejected rather than having its "."
  # stripped into a plausible 10-digit value.
  is_fraction <- grepl("^\\s*[0-9]+\\.[0-9]*[1-9][0-9]*\\s*$", x, perl = TRUE) & !is.na(x)
  rejection_reasons[is_fraction & is.na(rejection_reasons)] <- "fractional number"
  x[is_fraction] <- NA_character_
  float_artifact <- grepl("^\\s*[0-9]+\\.0+\\s*$", x, perl = TRUE) & !is.na(x)
  x[float_artifact] <- stringr::str_replace(x[float_artifact], "\\.0+(?=\\s*$)", "")

  # Strip separators, then reject if letters remain
  cleaned <- stringr::str_replace_all(x, "[\\s\\-\\.]", "")
  has_letters <- grepl("[a-zA-Z]", cleaned) & !is.na(x)
  rejection_reasons[has_letters & is.na(rejection_reasons)] <- "contains letters"
  x[has_letters] <- NA_character_

  # Extract digits
  x <- stringr::str_replace_all(x, "[^0-9]", "")

  # Reject empty after extraction
  no_digits <- x == "" & is.na(rejection_reasons)
  rejection_reasons[no_digits] <- "no digits"
  x[x == ""] <- NA_character_

  # Reject if > 10 digits
  too_long <- !is.na(x) & nchar(x) > 10
  rejection_reasons[too_long & is.na(rejection_reasons)] <- "too many digits"
  x[too_long] <- NA_character_

  # Reject if < 10 digits. Every NPI is 10 digits starting with 1 or 2, so no
  # shorter value becomes a real NPI by zero-padding; padding manufactured a
  # wrong identifier ("5", ".0", "-1" all became "000000000x").
  too_short <- !is.na(x) & nchar(x) < 10
  rejection_reasons[too_short & is.na(rejection_reasons)] <- "too few digits"
  x[too_short] <- NA_character_

  # Validate final format
  bad_format <- !is.na(x) & !stringr::str_detect(x, "^[0-9]{10}$")
  rejection_reasons[bad_format & is.na(rejection_reasons)] <- "invalid format"
  x[bad_format] <- NA_character_

  if (verbose) {
    rejected <- !is.na(rejection_reasons) & !empty_mask
    if (any(rejected)) {
      n_total <- length(x)
      n_rejected <- sum(rejected)
      pct <- n_rejected / n_total * 100
      # One summary line, then per-reason breakdown
      message(sprintf(
        "canon_npi: %d of %d values (%.1f%%) rejected as invalid NPI",
        n_rejected, n_total, pct
      ))
      unique_reasons <- unique(rejection_reasons[rejected])
      for (reason in unique_reasons) {
        vals <- original[rejected & rejection_reasons == reason]
        message(sprintf(
          "  - %s (%d): %s",
          reason, length(vals), paste(utils::head(vals, 3), collapse = ", ")
        ))
      }
    }
  }

  x
}
