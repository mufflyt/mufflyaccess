# Adversarial tests for canon_geoid(), read_geoid_csv(),
# assert_no_na_after_join(), the GEOID type/length guard in
# assert_tract_geoid_coverage(), and standardize_state_name()'s unknown-value
# handling. All GEOIDs are synthetic.

quiet <- function(expr) suppressWarnings(expr)

# ---- canon_geoid: padding per level ---------------------------------------

test_that("numeric input regains the leading zero at every level", {
  expect_identical(canon_geoid(1, "state"), "01")
  expect_identical(canon_geoid(1001, "county"), "01001")
  expect_identical(canon_geoid(1073000100, "tract"), "01073000100")
  expect_identical(canon_geoid(10730001001, "block_group"), "010730001001")
  expect_identical(canon_geoid(10730001001000, "block"), "010730001001000")
  expect_identical(canon_geoid(601, "zcta"), "00601")
  expect_identical(canon_geoid(2134, "zcta"), "02134")
  expect_identical(canon_geoid(80220, "zcta"), "80220")
})

test_that("integer, integer64, factor, and character agree", {
  expect_identical(canon_geoid(c(1001L, 56045L), "county"), c("01001", "56045"))
  skip_if_not_installed("bit64")
  i64 <- bit64::as.integer64(c("1073000100", "6037101110", NA))
  expect_identical(canon_geoid(i64, "tract"), c("01073000100", "06037101110", NA))
  expect_identical(canon_geoid(factor(c("1001", "08031")), "county"), c("01001", "08031"))
  expect_identical(canon_geoid(c("1001", "01001", " 1001 ", "1001.0", "1001.00"), "county"),
                   rep("01001", 5))
})

test_that("already-correct GEOIDs pass through unchanged", {
  g <- c("01073000100", "09190010101", "72127000100", "78010970000", "56045951300")
  expect_identical(canon_geoid(g, "tract"), g)
})

test_that("wrong length, junk, and scientific notation become NA with a warning", {
  bad <- c("123", "123456789012", "06O37", "6.037e+03", "1.0e+10", "abc", "-1001",
           "10 01", "1001.5", "0x3E9")
  expect_warning(out <- canon_geoid(bad, "county"), "not valid county GEOIDs")
  expect_true(all(is.na(out)))
  expect_warning(out <- canon_geoid(c(1.5, -1, Inf, -Inf, NaN), "county"), "became NA")
  expect_true(all(is.na(out)))
})

test_that("longer values are never truncated", {
  expect_warning(out <- canon_geoid("060371011101", "tract"), "became NA")
  expect_identical(out, NA_character_)
  expect_warning(out <- canon_geoid(123456, "county"), "became NA")
  expect_identical(out, NA_character_)
})

test_that("a value two digits short is not padded outside zcta", {
  expect_warning(out <- canon_geoid(101, "county"), "became NA")
  expect_identical(out, NA_character_)
  expect_warning(out <- canon_geoid("12", "zcta"), "became NA")
  expect_identical(out, NA_character_)
})

test_that("state prefix must be a real state, DC, or territory", {
  ok <- c("01001", "11001", "60010", "66010", "69110", "72001", "78010")
  expect_identical(canon_geoid(ok, "county"), ok)
  for (bad in c("03001", "07001", "14001", "43001", "52001", "57001", "99001", "00001",
                "64002", "68001", "70001", "74001")) {
    expect_warning(out <- canon_geoid(bad, "county"), "became NA", info = bad)
    expect_identical(out, NA_character_, info = bad)
  }
  expect_warning(canon_geoid(3, "state"), "became NA")
  # zcta has no state prefix
  expect_identical(canon_geoid("99501", "zcta"), "99501")
})

test_that("NA, empty, and whitespace are NA without a warning", {
  expect_silent(out <- canon_geoid(c(NA, "", "  ", NA), "tract"))
  expect_identical(out, rep(NA_character_, 4))
  expect_silent(out <- canon_geoid(NA, "county"))
  expect_identical(out, NA_character_)
  expect_identical(canon_geoid(character(), "tract"), character())
  expect_identical(canon_geoid(NULL, "tract"), character())
})

test_that("bad arguments are refused", {
  expect_error(canon_geoid(list("01001"), "county"), "atomic")
  expect_error(canon_geoid(data.frame(g = "01001"), "county"), "atomic")
  expect_error(canon_geoid("01001", "msa"), "should be one of")
})

test_that("invariants: output is character, same length, unnamed, fixed width", {
  set.seed(1)
  x <- c(sample(1001:56045, 200), NA, 0, 99999)
  out <- quiet(canon_geoid(x, "county"))
  expect_type(out, "character")
  expect_length(out, length(x))
  expect_null(names(out))
  expect_true(all(nchar(out[!is.na(out)]) == 5L))
  expect_true(all(substr(out[!is.na(out)], 1, 2) %in% mufflyaccess:::STATE_FIPS))
  # idempotent
  expect_identical(quiet(canon_geoid(out, "county")), out)
  # numeric round trip of a canonical GEOID is lossless
  keep <- out[!is.na(out)]
  expect_identical(canon_geoid(as.numeric(keep), "county"), keep)
})

# ---- the real bug: fread-style integer GEOIDs drop AL..CT ------------------

tract_fixture <- function() {
  # One synthetic tract per state FIPS 01-13 (03, 07 unused).
  st <- sprintf("%02d", c(1, 2, 4, 5, 6, 8, 9, 10, 11, 12, 13))
  data.frame(GEOID = paste0(st, "001000100"), pop = seq_along(st) * 100,
             stringsAsFactors = FALSE)
}

test_that("numeric GEOIDs from a CSV lose AL..CT in a join; read_geoid_csv does not", {
  geo <- tract_fixture()
  f <- withr::local_tempfile(fileext = ".csv")
  utils::write.csv(geo, f, row.names = FALSE)
  # A plain reader parses GEOID as a number, as fread() does.
  naive <- utils::read.csv(f)
  expect_true(is.numeric(naive$GEOID))
  j <- merge(geo["GEOID"], naive, by = "GEOID", all.x = TRUE)
  lost <- substr(j$GEOID[is.na(j$pop)], 1, 2)
  expect_identical(sort(lost), c("01", "02", "04", "05", "06", "08", "09"))
  # ...and NA -> 0 then reports those states as empty, which the guard stops.
  expect_error(assert_no_na_after_join(j, "pop", "tract pop"), "pop \\(7 of 11 rows\\)")

  good <- read_geoid_csv(f)
  expect_type(good$GEOID, "character")
  j2 <- merge(geo["GEOID"], good, by = "GEOID", all.x = TRUE)
  expect_false(anyNA(j2$pop))
  expect_identical(assert_no_na_after_join(j2, "pop"), j2)
  # canon_geoid on the naive read repairs it too
  naive$GEOID <- canon_geoid(naive$GEOID, "tract")
  expect_identical(naive, good)
})

test_that("assert_tract_geoid_coverage refuses numeric and short keys", {
  geo <- tract_fixture()
  num <- geo
  num$GEOID <- as.numeric(num$GEOID)
  expect_error(assert_tract_geoid_coverage(num, geo, "GEOID", "GEOID"),
               "`left` GEOID column is numeric.*canon_geoid")
  expect_error(assert_tract_geoid_coverage(geo, num, "GEOID", "GEOID"),
               "`right` GEOID column is numeric.*canon_geoid")
  int <- geo[geo$GEOID > "1", ]
  int$GEOID <- as.integer(substr(int$GEOID, 1, 9))
  expect_error(assert_tract_geoid_coverage(int, geo, "GEOID", "GEOID"), "is integer")
  skip_if_not_installed("bit64")
  i64 <- geo
  i64$GEOID <- bit64::as.integer64(geo$GEOID)
  expect_error(assert_tract_geoid_coverage(i64, geo, "GEOID", "GEOID"), "integer64")
  # short GEOIDs as character, on either side
  short <- geo
  short$GEOID <- sub("^0", "", short$GEOID)
  expect_error(assert_tract_geoid_coverage(short, geo, "GEOID", "GEOID"),
               "left GEOID.*lengths 10.*canon_geoid")
  expect_error(assert_tract_geoid_coverage(geo, short, "GEOID", "GEOID"),
               "right GEOID.*lengths 10.*canon_geoid")
  # repaired keys pass
  num$GEOID <- canon_geoid(num$GEOID, "tract")
  expect_silent(assert_tract_geoid_coverage(num, geo, "GEOID", "GEOID"))
})

# ---- read_geoid_csv --------------------------------------------------------

test_that("read_geoid_csv detects columns, infers levels, and leaves others alone", {
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(c(
    "GEOID,state_fips,county_fips,ZCTA5,TRACTCE,zip_note,pop",
    "1073000100,1,1073,601,100,00601,5",
    "06037101110,6,6037,80220,101110,80220,7"
  ), f)
  expect_warning(d <- read_geoid_csv(f), "TRACTCE")
  expect_identical(d$GEOID, c("01073000100", "06037101110"))
  expect_identical(d$state_fips, c("01", "06"))
  expect_identical(d$county_fips, c("01073", "06037"))
  expect_identical(d$ZCTA5, c("00601", "80220"))
  expect_identical(d$TRACTCE, c("100", "101110"))
  expect_true(is.numeric(d$zip_note)) # not a GEOID-like name: untouched
  expect_true(is.numeric(d$pop))
})

test_that("read_geoid_csv honours explicit columns and levels", {
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(c("loc,TRACTCE,v", "601,100,1", "80220,101110,2"), f)
  d <- read_geoid_csv(f, geoid_cols = "loc", level = "zcta")
  expect_identical(d$loc, c("00601", "80220"))
  expect_true(is.numeric(d$TRACTCE))
  expect_warning(d <- read_geoid_csv(f, geoid_cols = c("loc", "TRACTCE"),
                                     level = c(loc = "zcta", TRACTCE = NA)), "TRACTCE")
  expect_identical(d$TRACTCE, c("100", "101110"))
  expect_error(read_geoid_csv(f, geoid_cols = "nope"), "not in")
  expect_error(read_geoid_csv(f, geoid_cols = "loc", level = "msa"), "should be one of")
})

test_that("read_geoid_csv infers block groups by name, tracts by length", {
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(c("bg_geoid,geoid_x", "10730001001,1073000100"), f)
  d <- read_geoid_csv(f)
  expect_identical(d$bg_geoid, "010730001001")
  expect_identical(d$geoid_x, "01073000100")
})

test_that("read_geoid_csv warns on bad values and keeps float artifacts out", {
  f <- withr::local_tempfile(fileext = ".csv")
  writeLines(c("fips,v", "1001.0,1", "1.0e+10,2", ",3", "  8031 ,4"), f)
  expect_warning(d <- read_geoid_csv(f, level = "county"), "1.0e\\+10")
  expect_identical(d$fips, c("01001", NA, NA, "08031"))
})

# ---- assert_no_na_after_join ----------------------------------------------

test_that("assert_no_na_after_join passes complete data and reports NA counts", {
  d <- data.frame(g = c("01001", "08031", "09001"), a = c(1, NA, NA), b = c(1, 2, NA))
  expect_error(assert_no_na_after_join(d, c("a", "b"), "pop join"),
               "^pop join: the join left NA in a \\(2 of 3 rows\\), b \\(1 of 3 rows\\)")
  expect_error(assert_no_na_after_join(d, "a"), "Do not fill these with 0")
  expect_invisible(assert_no_na_after_join(d, "g"))
  expect_identical(assert_no_na_after_join(d[1, ], c("a", "b")), d[1, ])
  # zero-row data has nothing missing
  expect_identical(assert_no_na_after_join(d[0, ], "a"), d[0, ])
  # NaN counts as missing
  expect_error(assert_no_na_after_join(data.frame(a = NaN), "a"), "a \\(1 of 1")
})

test_that("assert_no_na_after_join refuses bad arguments", {
  d <- data.frame(a = 1)
  expect_error(assert_no_na_after_join(list(a = 1), "a"), "must be a data frame")
  expect_error(assert_no_na_after_join(d, character()), "non-empty character")
  expect_error(assert_no_na_after_join(d, 1), "non-empty character")
  expect_error(assert_no_na_after_join(d, NA_character_), "non-empty character")
  expect_error(assert_no_na_after_join(d, "zz"), "not in `data`: zz")
})

# ---- standardize_state_name: unknowns and DC aliases ----------------------

test_that("unknown codes return NA with one warning listing them", {
  for (out in c("name", "abbr")) {
    expect_warning(res <- standardize_state_name(c("AE", "CO", "AA", "AP", "FM", "MH", "PW", "XX", "AE"),
                                                 output = out),
                   "unrecognised state value\\(s\\) returned as NA: AE, AA, AP, FM, MH, PW, XX$")
    expect_true(all(is.na(res[-2])))
    expect_false(is.na(res[2]))
  }
  expect_warning(res <- standardize_state_name("Atlantis"), "Atlantis")
  expect_identical(res, NA_character_)
  expect_warning(standardize_state_name(1:3), "1, 2, 3")
})

test_that("DC aliases map to DC", {
  dc <- c("Washington DC", "Washington, D.C.", "D.C.", "d.c.", "WASHINGTON D.C.",
          " washington  dc ", "District of Columbia", "DC", "dc")
  expect_identical(standardize_state_name(dc, "abbr"), rep("DC", length(dc)))
  expect_identical(standardize_state_name(dc, "name"), rep("District of Columbia", length(dc)))
  # "Washington" alone is the state
  expect_identical(standardize_state_name("Washington", "abbr"), "WA")
})

test_that("valid input stays silent and round-trips", {
  codes <- c(state.abb, "DC", "PR", "GU", "VI", "AS", "MP")
  expect_silent(nm <- standardize_state_name(codes, "name"))
  expect_silent(back <- standardize_state_name(nm, "abbr"))
  expect_identical(back, codes)
  expect_identical(standardize_state_name(c("new_york", "NEW  YORK", "north_carolina"), "abbr"),
                   c("NY", "NY", "NC"))
  expect_silent(res <- standardize_state_name(c(NA, "", "  "), "name"))
  expect_identical(res, rep(NA_character_, 3))
  expect_identical(standardize_state_name(factor("co"), "abbr"), "CO")
  expect_identical(standardize_state_name(character(), "abbr"), character())
})
