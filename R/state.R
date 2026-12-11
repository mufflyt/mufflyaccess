#' Standardize US state values to canonical names or 2-letter codes (SSOT)
#'
#' The single canonical state-name normalizer for the OB/GYN subspecialty
#' projects. Promoted from isochrones (`R/utils_standardized.R`) so consumers stop
#' re-rolling `setNames(state.abb, state.name)` lookups. Handles the 50 states, DC,
#' and the five territories (PR, GU, VI, AS, MP) in either direction.
#'
#' The logic matches the isochrones original (checked by
#' `test-promoted-origin-parity.R`); only two isochrones-specific SIDE EFFECTS
#' were dropped (an unconditional `[INFO]` print and an audible `beep`).
#'
#' Unknown values (military codes AA/AE/AP, freely associated states FM/MH/PW,
#' typos) return `NA_character_` with one warning listing them, never a
#' title-cased guess. "Washington DC", "Washington, D.C." and "D.C." map to DC.
#'
#' @param x Character vector of raw state values (full names, codes, or
#'   underscored names, any case, surrounding whitespace ignored).
#' @param output `"name"` (default) for the full name, or `"abbr"` for the
#'   2-letter USPS code.
#' @return Unnamed character vector the length of `x`: canonical name or code;
#'   `NA_character_` for `NA`, empty, or unrecognised input.
#' @examples
#' standardize_state_name(c("colorado", "TX", "Puerto Rico"), output = "abbr")
#' standardize_state_name(c("co", "tx"), output = "name")
#' @export
standardize_state_name <- function(x, output = c("name", "abbr")) {
  output <- base::match.arg(output)

  # Build maps, include DC and territories. Use explicit is.null() checks (%||%
  # is not guaranteed in callr subprocesses).
  states_raw <- get0("state.name", envir = asNamespace("datasets"))
  if (is.null(states_raw)) {
    states_raw <- get0("state.name", envir = baseenv())
  }
  abbrs_raw <- get0("state.abb", envir = asNamespace("datasets"))
  if (is.null(abbrs_raw)) {
    abbrs_raw <- get0("state.abb", envir = baseenv())
  }

  if (is.null(states_raw) || is.null(abbrs_raw)) {
    stop("standardize_state_name: state lists not available")
  }

  states <- c(states_raw, "District of Columbia")
  abbrs <- c(abbrs_raw, "DC")

  terr_names <- c(
    "Puerto Rico", "Guam", "U.S. Virgin Islands",
    "American Samoa", "Northern Mariana Islands"
  )
  terr_abbrs <- c("PR", "GU", "VI", "AS", "MP")

  names_all <- c(states, terr_names)
  abbr_all <- c(abbrs, terr_abbrs)

  to_name <- stats::setNames(names_all, abbr_all)
  to_abbr <- stats::setNames(
    abbr_all,
    toupper(gsub("[.]", "", names_all))
  )
  # Aliases are keyed after clean(): dots and commas dropped, runs of spaces
  # and underscores collapsed to one space, upper case.
  to_abbr <- c(to_abbr,
               "VIRGIN ISLANDS" = "VI",
               "U S VIRGIN ISLANDS" = "VI",
               "WASHINGTON DC" = "DC",
               "WASHINGTON D C" = "DC",
               "D C" = "DC")

  clean <- function(s) {
    s <- as.character(s)
    s <- gsub("[.,]", "", s)
    s <- gsub("[_[:space:]]+", " ", s)
    s <- toupper(trimws(s))
    s
  }

  x2 <- unname(vapply(as.character(x), clean, character(1)))

  # Unknown values (military AA/AE/AP, freely associated states, typos) map to
  # NA, never to a title-cased guess that looks like a real state downstream.
  abbr_out <- ifelse(x2 %in% abbr_all, x2, unname(to_abbr[x2]))
  abbr_out[is.na(x2) | !nzchar(x2)] <- NA_character_

  bad <- !is.na(x2) & nzchar(x2) & is.na(abbr_out)
  if (any(bad)) {
    warning("standardize_state_name: unrecognised state value(s) returned as NA: ",
            paste(unique(trimws(as.character(x)[bad])), collapse = ", "),
            call. = FALSE)
  }

  out_vec <- if (output == "name") unname(to_name[abbr_out]) else abbr_out
  return(unname(out_vec))
}
