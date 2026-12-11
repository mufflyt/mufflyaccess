# Connecticut tract GEOIDs and tract-join coverage.
#
# In 2022 Connecticut's eight counties (09001-09015) were replaced by nine
# planning regions (09110-09190) as county equivalents. Tract codes did not
# change, but the county part of every CT tract GEOID did, so a Census 2020
# geocode (old county) joined to ACS 2022+ tables (planning region) drops every
# CT row without an error.

#' Connecticut 2020 to 2022 census tract GEOID crosswalk
#'
#' One row per Connecticut 2020 census tract, pairing its county-based GEOID
#' (`09001`-`09015` county part) with the planning-region GEOID (`09110`-`09190`)
#' that ACS 2022 and later use. Tract boundaries and the 6-digit tract code are
#' unchanged; only the 5-digit state+county prefix differs.
#'
#' Built by `data-raw/build_ct_tract_crosswalk.R` by joining the two Census
#' relationship files below on the TIGER tract object ID, then cross-checked
#' against the official county-to-county-subdivision crosswalk. The one 2022
#' tract with no 2020 counterpart is the Long Island Sound water tract
#' `09120990000`.
#'
#' @return A data frame with 883 rows and character columns `tract_geoid_2020`
#'   and `tract_geoid_2022`.
#' @source U.S. Census Bureau, downloaded 2026-12-09:
#'   <https://www2.census.gov/geo/docs/maps-data/data/rel2020/tract/tab20_tract20_tract10_st09.txt>,
#'   <https://www2.census.gov/geo/docs/maps-data/data/rel2022/acs22_cousub22_tract22_st09.txt>,
#'   <https://www2.census.gov/geo/docs/reference/ct_change/ct_cou_to_cousub_crosswalk.txt>.
#' @seealso [ct_tract_to_planning_region()], [ct_tract_vintage_of()]
#' @family connecticut tracts
#' @examples
#' head(ct_tract_crosswalk())
#' @export
ct_tract_crosswalk <- function() {
  p <- system.file("extdata", "geo", "ct_tract_crosswalk_2020_2022.csv",
                   package = "mufflyaccess")
  if (!nzchar(p)) p <- file.path("inst", "extdata", "geo", "ct_tract_crosswalk_2020_2022.csv")
  utils::read.csv(p, colClasses = "character")
}

#' Convert Connecticut 2020 tract GEOIDs to 2022 planning-region GEOIDs
#'
#' Maps county-based CT tract GEOIDs (as returned by Census 2020 geocoding) to
#' the planning-region GEOIDs used by ACS 2022 and later. Every other value,
#' including non-CT GEOIDs and CT GEOIDs already on planning regions, is
#' returned unchanged; `NA` stays `NA`.
#'
#' @param geoid Character vector of 11-digit tract GEOIDs.
#' @return Character vector the same length as `geoid`.
#' @family connecticut tracts
#' @examples
#' ct_tract_to_planning_region(c("09001010101", "08031000102", NA))
#' # "09190010101" "08031000102" NA
#' @export
ct_tract_to_planning_region <- function(geoid) {
  if (!is.null(geoid) && !is.atomic(geoid)) {
    stop("ct_tract_to_planning_region(): `geoid` must be an atomic vector, not a ", class(geoid)[1], call. = FALSE)
  }
  geoid <- as.character(geoid)
  cw <- ct_tract_crosswalk()
  i <- match(geoid, cw$tract_geoid_2020)
  geoid[!is.na(i)] <- cw$tract_geoid_2022[i[!is.na(i)]]
  geoid
}

#' Which Connecticut GEOID scheme a tract GEOID uses
#'
#' Sibling of [tract_vintage_of()] for the 2022 Connecticut relabel: says
#' whether an 11-digit CT tract GEOID is on the pre-2022 county scheme
#' (odd codes `09001`-`09015`) or the planning-region scheme (`09110`-`09190`).
#'
#' @param geoid Character vector of 11-digit tract GEOIDs.
#' @return Integer vector: `2020L` for a county-based CT GEOID, `2022L` for a
#'   planning-region CT GEOID, `NA` for anything else (non-CT, malformed, `NA`).
#' @family connecticut tracts
#' @seealso [ct_tract_to_planning_region()]
#' @examples
#' ct_tract_vintage_of(c("09001010101", "09190010101", "08031000102"))
#' # 2020 2022 NA
#' @export
ct_tract_vintage_of <- function(geoid) {
  if (!is.null(geoid) && !is.atomic(geoid)) {
    stop("ct_tract_vintage_of(): `geoid` must be an atomic vector, not a ", class(geoid)[1], call. = FALSE)
  }
  geoid <- as.character(geoid)
  out <- rep(NA_integer_, length(geoid))
  out[grepl("^090(0[13579]|1[135])[0-9]{6}$", geoid)] <- 2020L
  out[grepl("^091[1-9]0[0-9]{6}$", geoid)] <- 2022L
  out
}

#' Assert that a tract GEOID join covers every state
#'
#' A tract join whose two sides were fetched on different Census vintages
#' still succeeds: GEOIDs have the same shape, so rows simply fail to match.
#' This stops when too few distinct `left` GEOIDs are found in `right`, both
#' overall and **per state** (the first two GEOID digits). The per-state check
#' matters because one lost state can hide under a healthy overall rate:
#' Connecticut's 2022 relabel (see [ct_tract_to_planning_region()]) drops every
#' CT row, about 1.5% of a national sample, which a 90% overall threshold never
#' sees.
#'
#' Promoted from `gate_tract_geoid_vintage()` in the private_equity study
#' (`R/analysis_gates.R`), with the per-state check added.
#'
#' @param left,right Data frames to be joined.
#' @param left_col,right_col Names of the GEOID columns.
#' @param min_overlap Required fraction of distinct `left` GEOIDs found in
#'   `right`, overall.
#' @param min_state_overlap Required fraction within each state present in
#'   `left`. Defaults to `min_overlap`.
#' @param context Label for error messages.
#' Both GEOID columns must be character (or factor) and exactly 11
#' characters. A numeric or `integer64` column, or a GEOID of any other length
#' on either side, is an error pointing to [canon_geoid()]: a numeric GEOID has
#' already lost the leading zero of states 01-09.
#'
#' @return Invisibly, a data frame with one row per state: `state_fips`,
#'   `n_geoid` (distinct left GEOIDs), `n_matched`, `overlap`. Stops otherwise.
#' @family connecticut tracts
#' @examples
#' l <- data.frame(tract_geoid = c("08031000102", "09001010101"))
#' r <- data.frame(tract_geoid = c("08031000102", "09190010101"))
#' try(assert_tract_geoid_coverage(l, r, min_overlap = 0.4)) # CT lost
#' l$tract_geoid <- ct_tract_to_planning_region(l$tract_geoid)
#' assert_tract_geoid_coverage(l, r)
#' @export
assert_tract_geoid_coverage <- function(left, right, left_col = "tract_geoid",
                                        right_col = "tract_geoid", min_overlap = 0.90,
                                        min_state_overlap = min_overlap,
                                        context = "tract_geoid join") {
  for (nm in c("left", "right")) {
    d <- get(nm)
    col <- if (nm == "left") left_col else right_col
    if (!is.data.frame(d) || !col %in% names(d)) {
      stop(context, ": `", nm, "` must be a data frame with column '", col, "'.",
           call. = FALSE)
    }
  }
  for (v in list(min_overlap, min_state_overlap)) {
    if (!is.numeric(v) || length(v) != 1L || is.na(v) || v < 0 || v > 1) {
      stop(context, ": `min_overlap` and `min_state_overlap` must each be one number in [0, 1].",
           call. = FALSE)
    }
  }
  for (nm in c("left", "right")) {
    v <- get(nm)[[if (nm == "left") left_col else right_col]]
    if (is.numeric(v) || inherits(v, "integer64")) {
      stop(context, ": `", nm, "` GEOID column is ", class(v)[1],
           "; numeric GEOIDs lose the leading zero of states 01-09 (AL-CT). ",
           "Convert with canon_geoid(x, \"tract\") or read with read_geoid_csv().",
           call. = FALSE)
    }
  }
  l <- as.character(left[[left_col]])
  l <- unique(l[!is.na(l) & nzchar(l)])
  r <- as.character(right[[right_col]])
  r <- r[!is.na(r) & nzchar(r)]
  if (!length(l)) stop(context, ": left side has no non-empty ", left_col, " values.", call. = FALSE)

  for (side in list(list("left", l), list("right", r))) {
    bad_len <- setdiff(unique(nchar(side[[2]])), 11L)
    if (length(bad_len)) {
      stop(context, ": ", side[[1]], " GEOID(s) not 11 characters (state+county+tract): lengths ",
           paste(sort(bad_len), collapse = ", "),
           ". A short GEOID is usually a dropped leading zero; fix with canon_geoid(x, \"tract\").",
           call. = FALSE)
    }
  }

  hit <- l %in% r
  overlap <- mean(hit)
  if (overlap < min_overlap) {
    stop(context, sprintf(": only %.1f%% of %d distinct GEOIDs on the left are found on the right (need >= %.0f%%). ",
                          100 * overlap, length(l), 100 * min_overlap),
         "A collapse like this is the signature of joining across a tract vintage ",
         "boundary, not ordinary missing data. Check which vintage each side was fetched on.",
         call. = FALSE)
  }

  st <- substr(l, 1, 2)
  by_state <- data.frame(
    state_fips = sort(unique(st)),
    n_geoid = as.integer(table(st)),
    n_matched = as.integer(tapply(hit, st, sum)),
    stringsAsFactors = FALSE
  )
  by_state$overlap <- by_state$n_matched / by_state$n_geoid
  low <- by_state[by_state$overlap < min_state_overlap, , drop = FALSE]
  if (nrow(low)) {
    stop(context, sprintf(": overall overlap %.1f%% passes, but %d state(s) fall below %.0f%%:\n  ",
                          100 * overlap, nrow(low), 100 * min_state_overlap),
         paste(sprintf("state %s: %d of %d GEOIDs matched (%.1f%%)", low$state_fips,
                       low$n_matched, low$n_geoid, 100 * low$overlap), collapse = "\n  "),
         if ("09" %in% low$state_fips) {
           paste0("\nConnecticut GEOIDs changed county codes in 2022 (counties -> planning ",
                  "regions); convert with ct_tract_to_planning_region().")
         },
         call. = FALSE)
  }
  invisible(by_state)
}
