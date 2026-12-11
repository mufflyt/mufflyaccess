# Adversarial suite for the Connecticut tract converter, the CT GEOID vintage
# check, and the per-state tract coverage gate.

cw <- ct_tract_crosswalk()
old_counties <- sprintf("09%03d", seq(1, 15, 2))
regions <- sprintf("09%03d", seq(110, 190, 10))

# ---- crosswalk ---------------------------------------------------------------

test_that("crosswalk shape and types", {
  expect_s3_class(cw, "data.frame")
  expect_identical(names(cw), c("tract_geoid_2020", "tract_geoid_2022"))
  expect_type(cw$tract_geoid_2020, "character")
  expect_type(cw$tract_geoid_2022, "character")
  expect_false(anyNA(cw))
  expect_true(all(nchar(cw$tract_geoid_2020) == 11L))
  expect_true(all(nchar(cw$tract_geoid_2022) == 11L))
  expect_false(any(cw$tract_geoid_2020 %in% cw$tract_geoid_2022))
  expect_false("09120990000" %in% cw$tract_geoid_2022) # 2022-only water tract
})

test_that("known county -> region tract counts (Census relationship file)", {
  tab <- table(substr(cw$tract_geoid_2020, 1, 5))
  expect_identical(as.vector(tab[old_counties]), c(227L, 235L, 52L, 41L, 199L, 67L, 32L, 30L))
  tab2 <- table(substr(cw$tract_geoid_2022, 1, 5))
  expect_identical(sum(tab2), 883L)
  expect_setequal(names(tab2), regions)
})

# ---- ct_tract_to_planning_region --------------------------------------------

test_that("first tract of every old CT county converts to its documented region", {
  first <- cw[!duplicated(substr(cw$tract_geoid_2020, 1, 5)), ]
  expect_identical(first$tract_geoid_2020,
                   c("09001010101", "09003330100", "09005250100", "09007541100",
                     "09009120100", "09011650100", "09013526101", "09015800300"))
  expect_identical(ct_tract_to_planning_region(first$tract_geoid_2020),
                   c("09190010101", "09160330100", "09190250100", "09130541100",
                     "09140120100", "09130650100", "09110526101", "09180800300"))
})

test_that("every one of the 883 CT 2020 tracts converts, keeping its tract code", {
  out <- ct_tract_to_planning_region(cw$tract_geoid_2020)
  expect_identical(out, cw$tract_geoid_2022)
  expect_identical(substr(out, 6, 11), substr(cw$tract_geoid_2020, 6, 11))
  expect_true(all(ct_tract_vintage_of(out) == 2022L))
})

test_that("non-CT states pass through unchanged", {
  st <- setdiff(sprintf("%02d", c(1:2, 4:6, 8:13, 15:42, 44:51, 53:56, 72)), "09")
  x <- paste0(st, "001", "010101")
  expect_identical(ct_tract_to_planning_region(x), x)
  expect_identical(ct_tract_to_planning_region("90010101010"), "90010101010") # not 09
})

test_that("CT GEOIDs not in the crosswalk pass through unchanged", {
  x <- c("09120990000", "09001999999", "09017010101", "09190010101", "09002010101")
  expect_identical(ct_tract_to_planning_region(x), x)
})

test_that("malformed and whitespace values pass through unchanged (no guessing)", {
  x <- c(" 09001010101", "09001010101 ", "9001010101", "0900101010", "090010101011",
         "09001-010101", "abc", "", "09001010101\n")
  expect_identical(ct_tract_to_planning_region(x), x)
})

test_that("NA in -> NA out; zero length and NULL", {
  expect_identical(ct_tract_to_planning_region(NA), NA_character_)
  expect_identical(ct_tract_to_planning_region(NA_character_), NA_character_)
  expect_identical(ct_tract_to_planning_region(c(NA, "09001010101", NA)),
                   c(NA, "09190010101", NA))
  expect_identical(ct_tract_to_planning_region(character(0)), character(0))
  expect_identical(ct_tract_to_planning_region(NULL), character(0))
})

test_that("types: factor and numeric are handled as their character form", {
  expect_identical(ct_tract_to_planning_region(factor(c("09001010101", "08031000102"))),
                   c("09190010101", "08031000102"))
  # numeric drops the leading zero, so a CT numeric GEOID is NOT recognised
  expect_identical(ct_tract_to_planning_region(9001010101), "9001010101")
  expect_identical(ct_tract_to_planning_region(36061000100), "36061000100")
  expect_type(ct_tract_to_planning_region(9001010101), "character")
  expect_error(ct_tract_to_planning_region(list("09001010101")), "atomic")
  expect_error(ct_tract_to_planning_region(data.frame(g = "09001010101")), "atomic")
})

test_that("idempotent, duplicate-safe, order- and length-preserving", {
  x <- c("09003330100", "08031000102", NA, "09003330100", "09190010101", "09001010101")
  once <- ct_tract_to_planning_region(x)
  expect_identical(ct_tract_to_planning_region(once), once)
  expect_identical(once, c("09160330100", "08031000102", NA, "09160330100",
                           "09190010101", "09190010101"))
  expect_identical(ct_tract_to_planning_region(rev(x)), rev(once))
})

test_that("round trip: inverse lookup through the crosswalk returns the input", {
  x <- sample(cw$tract_geoid_2020, 200)
  back <- cw$tract_geoid_2020[match(ct_tract_to_planning_region(x), cw$tract_geoid_2022)]
  expect_identical(back, x)
})

test_that("very long mixed vector", {
  n <- 2e5
  x <- rep(c("09001010101", "08031000102", NA, "09190010101"), length.out = n)
  out <- ct_tract_to_planning_region(x)
  expect_length(out, n)
  expect_identical(sum(out == "09190010101", na.rm = TRUE), as.integer(n / 2))
  expect_identical(sum(out == "08031000102", na.rm = TRUE), as.integer(n / 4))
  expect_identical(sum(is.na(out)), as.integer(n / 4))
})

# ---- ct_tract_vintage_of -----------------------------------------------------

test_that("every old CT county code is 2020, every planning region is 2022", {
  expect_identical(ct_tract_vintage_of(paste0(old_counties, "010101")), rep(2020L, 8))
  expect_identical(ct_tract_vintage_of(paste0(regions, "010101")), rep(2022L, 9))
  expect_identical(ct_tract_vintage_of(cw$tract_geoid_2020), rep(2020L, 883))
  expect_identical(ct_tract_vintage_of(cw$tract_geoid_2022), rep(2022L, 883))
})

test_that("codes that are neither scheme are NA", {
  bad <- c("09000010101", "09002010101", "09017010101", "09100010101", "09111010101",
           "09200010101", "09105010101", "08001010101", "36061000100")
  expect_identical(ct_tract_vintage_of(bad), rep(NA_integer_, length(bad)))
})

test_that("malformed, whitespace, NA, empty and zero-length", {
  x <- c(" 09001010101", "09001010101 ", "0900101010", "090010101011", "", NA, "abc")
  expect_identical(ct_tract_vintage_of(x), rep(NA_integer_, length(x)))
  expect_identical(ct_tract_vintage_of(character(0)), integer(0))
  expect_identical(ct_tract_vintage_of(NULL), integer(0))
})

test_that("types", {
  expect_identical(ct_tract_vintage_of(factor("09001010101")), 2020L)
  expect_identical(ct_tract_vintage_of(9001010101), NA_integer_) # leading zero gone
  expect_type(ct_tract_vintage_of("09001010101"), "integer")
  expect_error(ct_tract_vintage_of(list("09001010101")), "atomic")
})

test_that("mixed vintages are told apart element by element; conversion moves 2020 -> 2022", {
  x <- c("09001010101", "09190010101", "08031000102", NA)
  expect_identical(ct_tract_vintage_of(x), c(2020L, 2022L, NA, NA))
  expect_identical(ct_tract_vintage_of(ct_tract_to_planning_region(x)), c(2022L, 2022L, NA, NA))
})

# ---- assert_tract_geoid_coverage --------------------------------------------

mk <- function(n_by_state) {
  data.frame(tract_geoid = unlist(lapply(names(n_by_state), function(s) {
    sprintf("%s001%06d", s, seq_len(n_by_state[[s]]))
  })), stringsAsFactors = FALSE)
}
nat <- c("06" = 500, "36" = 300, "48" = 200, "09" = 15)

test_that("full coverage passes with an exact per-state report", {
  l <- mk(nat)
  res <- assert_tract_geoid_coverage(l, l)
  expect_identical(res$state_fips, c("06", "09", "36", "48"))
  expect_identical(res$n_geoid, c(500L, 15L, 300L, 200L))
  expect_identical(res$n_matched, res$n_geoid)
  expect_identical(res$overlap, rep(1, 4))
  expect_invisible(assert_tract_geoid_coverage(l, l))
})

test_that("losing any single state fails even though overall overlap passes", {
  l <- mk(nat)
  for (s in names(nat)) {
    r <- l[substr(l$tract_geoid, 1, 2) != s, , drop = FALSE]
    if (mean(l$tract_geoid %in% r$tract_geoid) < 0.9) next
    expect_error(assert_tract_geoid_coverage(l, r),
                 sprintf("state %s: 0 of %d", s, nat[[s]]), info = s)
  }
  r <- l[substr(l$tract_geoid, 1, 2) != "09", , drop = FALSE]
  expect_error(assert_tract_geoid_coverage(l, r), "overall overlap 98.5% passes")
  expect_error(assert_tract_geoid_coverage(l, r), "1 state\\(s\\) fall below 90%")
})

test_that("CT hint only appears when CT is the state that failed", {
  l <- mk(nat)
  r <- l[substr(l$tract_geoid, 1, 2) != "48", , drop = FALSE]
  err <- tryCatch(assert_tract_geoid_coverage(l, r, min_overlap = 0.5), error = conditionMessage)
  expect_match(err, "state 48: 0 of 200")
  expect_false(grepl("ct_tract_to_planning_region", err))
})

test_that("several failing states are all listed", {
  l <- mk(nat)
  r <- l[!substr(l$tract_geoid, 1, 2) %in% c("09", "48"), , drop = FALSE]
  err <- tryCatch(assert_tract_geoid_coverage(l, r, min_overlap = 0.5), error = conditionMessage)
  expect_match(err, "2 state\\(s\\)")
  expect_match(err, "state 09: 0 of 15")
  expect_match(err, "state 48: 0 of 200")
})

test_that("partial state loss: thresholds are inclusive at the boundary", {
  l <- mk(c("06" = 100, "09" = 10))
  r <- l[-c(101:102), , drop = FALSE] # CT 8/10 = 80%
  expect_error(assert_tract_geoid_coverage(l, r), "state 09: 8 of 10 GEOIDs matched \\(80.0%\\)")
  res <- assert_tract_geoid_coverage(l, r, min_state_overlap = 0.8)
  expect_identical(res$n_matched, c(100L, 8L))
  expect_silent(assert_tract_geoid_coverage(l, r, min_overlap = 0, min_state_overlap = 0))
})

test_that("mixed CT vintages (half converted) fail on CT", {
  l <- rbind(mk(c("06" = 900)), data.frame(tract_geoid = cw$tract_geoid_2020[1:20]))
  l$tract_geoid[901:910] <- ct_tract_to_planning_region(l$tract_geoid[901:910])
  r <- rbind(mk(c("06" = 900)), data.frame(tract_geoid = cw$tract_geoid_2022))
  expect_error(assert_tract_geoid_coverage(l, r), "state 09: 10 of 20")
})

test_that("overall collapse is still caught first", {
  l <- mk(c("06" = 100))
  expect_error(assert_tract_geoid_coverage(l, l[1:89, , drop = FALSE]), "only 89.0% of 100")
  expect_silent(assert_tract_geoid_coverage(l, l[1:90, , drop = FALSE]))
  expect_error(assert_tract_geoid_coverage(l, l[0, , drop = FALSE]), "only 0.0%")
})

test_that("duplicates, NA and empty values on the left are ignored, not counted", {
  l <- mk(c("06" = 10))
  l2 <- data.frame(tract_geoid = c(l$tract_geoid, l$tract_geoid, NA, ""))
  res <- assert_tract_geoid_coverage(l2, l)
  expect_identical(res$n_geoid, 10L)
  r_dup <- data.frame(tract_geoid = c(l$tract_geoid, l$tract_geoid, NA))
  expect_identical(assert_tract_geoid_coverage(l, r_dup)$n_matched, 10L)
})

test_that("factor and differently named columns work", {
  l <- mk(c("06" = 10, "09" = 5))
  lf <- data.frame(g = factor(l$tract_geoid))
  r <- data.frame(GEOID = l$tract_geoid)
  res <- assert_tract_geoid_coverage(lf, r, left_col = "g", right_col = "GEOID")
  expect_identical(res$n_geoid, c(10L, 5L))
})

test_that("bad input is refused with a specific message", {
  l <- mk(c("06" = 10))
  expect_error(assert_tract_geoid_coverage(l$tract_geoid, l), "`left` must be a data frame")
  expect_error(assert_tract_geoid_coverage(l, list(tract_geoid = "x")), "`right` must be a data frame")
  expect_error(assert_tract_geoid_coverage(l, l, right_col = "nope"), "column 'nope'")
  expect_error(assert_tract_geoid_coverage(data.frame(tract_geoid = c(NA, "")), l), "no non-empty")
  expect_error(assert_tract_geoid_coverage(data.frame(tract_geoid = "6001000001"), l),
               "lengths 10")
  expect_error(assert_tract_geoid_coverage(data.frame(tract_geoid = c("06001000001", "060010000011")), l),
               "lengths 12")
  expect_error(assert_tract_geoid_coverage(data.frame(tract_geoid = 6001000001), l), "numeric GEOIDs.*canon_geoid")
  expect_error(assert_tract_geoid_coverage(l, l, min_overlap = 1.5), "in \\[0, 1\\]")
  expect_error(assert_tract_geoid_coverage(l, l, min_state_overlap = NA), "in \\[0, 1\\]")
  expect_error(assert_tract_geoid_coverage(l, l, min_overlap = "0.9"), "in \\[0, 1\\]")
  expect_error(assert_tract_geoid_coverage(l, l, min_overlap = c(0.5, 0.9)), "in \\[0, 1\\]")
  expect_error(assert_tract_geoid_coverage(l, l[0, , drop = FALSE], context = "my join"), "^my join")
})

test_that("very long join", {
  l <- mk(c("06" = 60000, "36" = 30000, "09" = 1400))
  r <- l[substr(l$tract_geoid, 1, 2) != "09", , drop = FALSE]
  expect_error(assert_tract_geoid_coverage(l, r), "state 09: 0 of 1400")
  expect_identical(assert_tract_geoid_coverage(l, l)$n_geoid, c(60000L, 1400L, 30000L))
})
