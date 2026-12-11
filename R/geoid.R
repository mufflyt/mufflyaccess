#' Census GEOID lengths by summary level
#'
#' @noRd
GEOID_LENGTHS <- c(state = 2L, county = 5L, tract = 11L, block_group = 12L,
                   block = 15L, zcta = 5L)

# 50 states + DC (01-56 minus the unused 03, 07, 14, 43, 52) and the five
# inhabited territories, matching standardize_state_name().
STATE_FIPS <- sprintf("%02d", c(setdiff(1:56, c(3L, 7L, 14L, 43L, 52L)),
                                60L, 66L, 69L, 72L, 78L))

#' Canonicalise Census GEOIDs to zero-padded character
#'
#' A GEOID that passed through a numeric type (a CSV read by `fread()` or
#' `read.csv()`, an Excel sheet, `as.numeric()`) loses its leading zero, so
#' Alabama through Connecticut (state FIPS 01-09) stop matching a character
#' GEOID in a join. The join still succeeds; those states just vanish, and an
#' `NA -> 0` fill afterwards turns them into "no population" or "no access".
#' `canon_geoid()` restores the zero, cleans the usual artifacts, and refuses
#' to guess.
#'
#' Rules:
#' * Numeric, `integer64`, factor, and character input are accepted.
#' * Surrounding whitespace and a trailing float artifact (`".0"`) are removed.
#' * A value exactly one digit short (two or one for `"zcta"`, whose codes
#'   start at `00601`) is left-padded with zeros.
#' * Anything else becomes `NA`: wrong length (longer values are never
#'   truncated), non-digits, scientific notation (`"1.0e+10"`, which has
#'   already lost digits), negative or fractional numbers, or, for every level
#'   except `"zcta"`, a first two digits that are not a state, DC, or
#'   territory FIPS code.
#' * One warning lists the values that became `NA`.
#'
#' @param x Atomic vector of GEOIDs.
#' @param level Summary level: `"state"` (2 digits), `"county"` (5),
#'   `"tract"` (11), `"block_group"` (12), `"block"` (15), or `"zcta"` (5).
#' @return Unnamed character vector the length of `x`.
#' @family geoid guards
#' @seealso [read_geoid_csv()] to read a CSV without losing the zeros;
#'   [assert_no_na_after_join()].
#' @examples
#' canon_geoid(c(1001, 6037, 56045), "county")
#' canon_geoid(c("1073000100", " 06037101110 ", "6037101110.0"), "tract")
#' canon_geoid(601, "zcta")
#' @export
canon_geoid <- function(x, level = c("state", "county", "tract", "block_group",
                                     "block", "zcta")) {
  level <- match.arg(level)
  if (!is.null(x) && !is.atomic(x)) {
    stop("canon_geoid(): `x` must be an atomic vector, not a ", class(x)[1], ".",
         call. = FALSE)
  }
  len <- GEOID_LENGTHS[[level]]

  if (inherits(x, "integer64")) {
    if (!requireNamespace("bit64", quietly = TRUE)) {
      stop("canon_geoid(): `x` is integer64; install bit64 to convert it.",
           call. = FALSE)
    }
    s <- as.character(x) # dispatches to bit64's method now its namespace is loaded
  } else if (is.numeric(x)) {
    s <- rep(NA_character_, length(x))
    ok <- is.finite(x) & x >= 0 & x == round(x)
    s[ok] <- sprintf("%.0f", x[ok])
    # Keep non-whole/negative/non-finite values visible to the warning below.
    s[!ok & !is.na(x)] <- as.character(x[!ok & !is.na(x)])
  } else {
    s <- as.character(x)
  }

  s <- gsub("^[[:space:]]+|[[:space:]]+$", "", s)
  s <- sub("\\.0+$", "", s)
  n <- nchar(s)
  min_len <- if (level == "zcta") 3L else len - 1L
  ok <- !is.na(s) & grepl("^[0-9]+$", s) & n >= min_len & n <= len
  out <- rep(NA_character_, length(s))
  out[ok] <- paste0(strrep("0", len - n[ok]), s[ok])
  if (level != "zcta") {
    out[!is.na(out) & !substr(out, 1L, 2L) %in% STATE_FIPS] <- NA_character_
  }

  lost <- is.na(out) & !is.na(s) & nzchar(s)
  if (any(lost)) {
    ex <- unique(s[lost])
    warning(sprintf("canon_geoid(): %d value(s) are not valid %s GEOIDs (%d digits) and became NA: %s",
                    sum(lost), level, len,
                    paste(utils::head(ex, 10L), collapse = ", ")),
            if (length(ex) > 10L) ", ...",
            call. = FALSE)
  }
  out
}

#' Read a CSV without losing GEOID leading zeros
#'
#' Reads `path` with [utils::read.csv()], forcing GEOID-like columns to
#' character so the reader never parses them as numbers, then passes each
#' through [canon_geoid()].
#'
#' @param path Path to a CSV file.
#' @param geoid_cols Character vector of column names to treat as GEOIDs. The
#'   default `NULL` takes every column whose name contains `geoid`, `fips`,
#'   `tract`, or `zcta` (any case).
#' @param level `NULL` (infer), or a level accepted by [canon_geoid()], either
#'   one for all columns or a vector named by column (`NA` entries are
#'   inferred). Inference uses the longest value: a column name containing
#'   `zcta`, `block_group`/`bg`, `block`, `tract`, `county`, or `state` picks
#'   that level when the length fits it (full length or one leading zero
#'   short); otherwise the length alone decides (2 or 1 state, 5 or 4 county,
#'   11 or 10 tract, 12 block group, 15 or 14 block). An 11-digit column is a
#'   tract unless its name says block group, so pass `level` for block groups
#'   whose names do not. A column whose level cannot be inferred (for example
#'   a 6-digit `TRACTCE`) is kept as character, unchanged, with a warning.
#' @param ... Passed to [utils::read.csv()]. `colClasses` for GEOID columns
#'   is always overridden.
#' @return A data frame, with column names kept as written in the file.
#' @family geoid guards
#' @examples
#' f <- tempfile(fileext = ".csv")
#' writeLines(c("GEOID,pop", "1001020100,10", "08031000102,20"), f)
#' read_geoid_csv(f)
#' @export
read_geoid_csv <- function(path, geoid_cols = NULL, level = NULL, ...) {
  hdr <- names(utils::read.csv(path, nrows = 1L, check.names = FALSE))
  if (is.null(geoid_cols)) {
    geoid_cols <- grep("geoid|fips|tract|zcta", hdr, ignore.case = TRUE, value = TRUE)
  }
  missing <- setdiff(geoid_cols, hdr)
  if (length(missing)) {
    stop("read_geoid_csv(): column(s) not in ", path, ": ",
         paste(missing, collapse = ", "), call. = FALSE)
  }
  args <- list(...)
  cc <- args$colClasses
  if (is.null(cc)) cc <- character()
  cc[geoid_cols] <- "character"
  args$colClasses <- cc
  args$check.names <- FALSE
  d <- do.call(utils::read.csv, c(list(path), args))

  for (col in geoid_cols) {
    lv <- if (is.null(level)) NULL else if (is.null(names(level))) level[[1L]] else level[col]
    if (length(lv) != 1L || is.na(lv)) {
      lv <- infer_geoid_level(col, d[[col]])
    }
    if (is.na(lv)) {
      warning("read_geoid_csv(): cannot infer the GEOID level of column '", col,
              "'; kept as character. Pass `level` to canonicalise it.", call. = FALSE)
      next
    }
    d[[col]] <- canon_geoid(d[[col]], lv)
  }
  d
}

infer_geoid_level <- function(col, x) {
  s <- sub("\\.0+$", "", trimws(x[!is.na(x) & nzchar(trimws(x))]))
  if (!length(s)) {
    return(NA_character_)
  }
  n <- max(nchar(s))
  fits <- function(lv) {
    len <- GEOID_LENGTHS[[lv]]
    n <= len && n >= (if (lv == "zcta") 3L else len - 1L)
  }
  # A name hint wins when the lengths fit it; otherwise fall back to length.
  hints <- c(zcta = "zcta", block_group = "block.?group|bg", block = "block",
             tract = "tract", county = "county|cnty", state = "state|st")
  for (lv in names(hints)) {
    if (grepl(hints[[lv]], col, ignore.case = TRUE) && fits(lv)) {
      return(lv)
    }
  }
  by_len <- c(state = 2L, county = 5L, tract = 11L, block_group = 12L, block = 15L,
              state = 1L, county = 4L, tract = 10L, block = 14L)
  lv <- names(by_len)[by_len == n]
  if (length(lv)) lv[[1L]] else NA_character_
}

#' Stop when a join left NA in value columns
#'
#' The rule: **never fill `NA` with 0 after a join without first proving the
#' `NA` is a genuine zero.** A left join leaves `NA` both for "this area truly
#' has none" and for "this key failed to match" (a dropped GEOID leading zero,
#' a tract vintage mismatch). A blanket `x[is.na(x)] <- 0` turns the second
#' into the first and silently reports whole states as having no population or
#' no access. Call this right after the join, before any fill; if NAs are
#' expected, fix the keys (see [canon_geoid()]) or fill only the rows you can
#' justify.
#'
#' @param data Data frame produced by a join.
#' @param cols Character vector of value columns that must be complete.
#' @param context Label for the error message.
#' @return `data`, invisibly, when no `cols` contain `NA`. Stops otherwise.
#' @family geoid guards
#' @examples
#' cty <- data.frame(GEOID = c("01001", "08031"))
#' pop <- data.frame(GEOID = canon_geoid(c(1001, 8031), "county"), pop = c(5, 7))
#' assert_no_na_after_join(merge(cty, pop, all.x = TRUE), "pop")
#' @export
assert_no_na_after_join <- function(data, cols, context = "join") {
  if (!is.data.frame(data)) {
    stop(context, ": `data` must be a data frame.", call. = FALSE)
  }
  if (!is.character(cols) || !length(cols) || anyNA(cols)) {
    stop(context, ": `cols` must be a non-empty character vector.", call. = FALSE)
  }
  absent <- setdiff(cols, names(data))
  if (length(absent)) {
    stop(context, ": column(s) not in `data`: ", paste(absent, collapse = ", "),
         call. = FALSE)
  }
  n_na <- vapply(cols, function(cl) sum(is.na(data[[cl]])), integer(1))
  if (any(n_na > 0L)) {
    stop(context, ": the join left NA in ",
         paste(sprintf("%s (%d of %d rows)", cols[n_na > 0L], n_na[n_na > 0L], nrow(data)),
               collapse = ", "),
         ". Do not fill these with 0: unmatched keys are not zeros. ",
         "Check the join keys first (numeric GEOIDs lose leading zeros; see canon_geoid()).",
         call. = FALSE)
  }
  invisible(data)
}
