# Adversarial suite for assert_one_site_per_provider_year(). Synthetic ids only.

d_ok <- data.frame(npi = c("P1", "P1", "P2", "P2"), year = c(2020, 2021, 2020, 2020),
                   site = c("S1", "S2", "S3", "S3"))

test_that("one site per provider-year passes and returns data invisibly", {
  expect_invisible(assert_one_site_per_provider_year(d_ok, "npi", "year", "site"))
  expect_identical(assert_one_site_per_provider_year(d_ok, "npi", "year", "site"), d_ok)
})

test_that("moving sites between years is allowed; repeated identical rows are allowed", {
  expect_silent(assert_one_site_per_provider_year(d_ok, "npi", "year", "site"))
})

test_that("two sites in one year errors and names the provider, year and count", {
  bad <- rbind(d_ok, data.frame(npi = "P2", year = 2020, site = "S9"))
  expect_error(assert_one_site_per_provider_year(bad, "npi", "year", "site"),
               "1 provider-year.*P2 \\(2020: 2 sites\\)")
})

test_that("every offender is reported, not just the first", {
  bad <- data.frame(npi = c("A", "A", "B", "B"), year = 2020, site = c("x", "y", "x", "z"))
  expect_error(assert_one_site_per_provider_year(bad, "npi", "year", "site"),
               "2 provider-year.*A \\(2020.*B \\(2020")
})

test_that("same provider in different years with one site each does not collide", {
  d <- data.frame(npi = c("A", "A"), year = c(2020, 2021), site = c("x", "y"))
  expect_silent(assert_one_site_per_provider_year(d, "npi", "year", "site"))
})

test_that("NA in provider, year or site is an error, not silently skipped", {
  d <- d_ok
  d$site[2] <- NA
  expect_error(assert_one_site_per_provider_year(d, "npi", "year", "site"), "NA")
})

test_that("missing columns and non-data-frame input error", {
  expect_error(assert_one_site_per_provider_year(d_ok, "npi", "yr", "site"), "missing column.*yr")
  expect_error(assert_one_site_per_provider_year(as.list(d_ok), "npi", "year", "site"), "data frame")
})
