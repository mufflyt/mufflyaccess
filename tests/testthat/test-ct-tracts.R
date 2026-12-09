# Connecticut's 2022 county -> planning-region relabel, and the per-state
# coverage gate that catches a lost state hiding under a good overall rate.

test_that("crosswalk is complete, 1:1 and keeps the tract code", {
  cw <- ct_tract_crosswalk()
  expect_equal(nrow(cw), 883L)
  expect_false(anyDuplicated(cw$tract_geoid_2020) > 0)
  expect_false(anyDuplicated(cw$tract_geoid_2022) > 0)
  expect_equal(substr(cw$tract_geoid_2020, 6, 11), substr(cw$tract_geoid_2022, 6, 11))
  expect_setequal(unique(substr(cw$tract_geoid_2020, 1, 5)), sprintf("09%03d", seq(1, 15, 2)))
  expect_setequal(unique(substr(cw$tract_geoid_2022, 1, 5)), sprintf("09%03d", seq(110, 190, 10)))
})

test_that("CT 2020 GEOIDs from several old counties convert to planning regions", {
  old <- c("09001010101", "09003330100", "09007541100", "09009120100",
           "09011650100", "09013526101", "09015800300")
  new <- ct_tract_to_planning_region(old)
  expect_identical(new, c("09190010101", "09160330100", "09130541100", "09140120100",
                          "09130650100", "09110526101", "09180800300"))
  expect_equal(substr(new, 6, 11), substr(old, 6, 11))
  expect_true(all(ct_tract_vintage_of(new) == 2022L))
  expect_false(any(new == old))
  expect_equal(ct_tract_to_planning_region("09001010101"), "09190010101")
})

test_that("non-CT, already-converted and NA GEOIDs pass through unchanged", {
  x <- c("08031000102", "36061000100", "09190010101", NA, "09999999999", "")
  expect_identical(ct_tract_to_planning_region(x), x)
  expect_identical(ct_tract_to_planning_region(character(0)), character(0))
})

test_that("ct_tract_vintage_of tells the two CT schemes apart", {
  expect_identical(
    ct_tract_vintage_of(c("09001010101", "09015900100", "09190010101", "08031000102", NA, "0900101010")),
    c(2020L, 2020L, 2022L, NA, NA, NA)
  )
})

geo_frame <- function(n_by_state) {
  data.frame(tract_geoid = unlist(lapply(names(n_by_state), function(s) {
    sprintf("%s001%06d", s, seq_len(n_by_state[[s]]))
  })))
}

test_that("coverage gate fails on a one-state loss that overall overlap hides", {
  left <- geo_frame(c("06" = 400, "36" = 250, "09" = 10)) # CT ~1.5%
  right <- left[substr(left$tract_geoid, 1, 2) != "09", , drop = FALSE]
  expect_error(assert_tract_geoid_coverage(left, right), "state 09: 0 of 10")
  expect_error(assert_tract_geoid_coverage(left, right), "ct_tract_to_planning_region")
})

test_that("coverage gate passes on full coverage and reports per state", {
  left <- geo_frame(c("06" = 400, "36" = 250, "09" = 10))
  res <- assert_tract_geoid_coverage(left, left)
  expect_equal(res$state_fips, c("06", "09", "36"))
  expect_true(all(res$overlap == 1))
})

test_that("coverage gate still fails on an overall collapse and bad input", {
  left <- geo_frame(c("06" = 100))
  right <- left[1:10, , drop = FALSE]
  expect_error(assert_tract_geoid_coverage(left, right), "only 10.0%")
  expect_error(assert_tract_geoid_coverage(data.frame(tract_geoid = "9001010101"), left), "11 characters")
  expect_error(assert_tract_geoid_coverage(data.frame(x = 1), left), "column 'tract_geoid'")
})

test_that("real CT 2020 GEOIDs fail against 2022 keys until converted", {
  cw <- ct_tract_crosswalk()
  left <- rbind(geo_frame(c("06" = 900)), data.frame(tract_geoid = cw$tract_geoid_2020[1:14]))
  right <- rbind(geo_frame(c("06" = 900)), data.frame(tract_geoid = cw$tract_geoid_2022))
  expect_error(assert_tract_geoid_coverage(left, right), "state 09")
  left$tract_geoid <- ct_tract_to_planning_region(left$tract_geoid)
  expect_silent(assert_tract_geoid_coverage(left, right))
})
