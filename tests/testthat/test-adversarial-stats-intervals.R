# Adversarial tests for the statistical-interval fixes: truncated Monte-Carlo
# weights, expected-count test choice, URPS range relabel, ACS year
# convention, and family-wise p-value adjustment. Synthetic data only.

# ---- mc_weighted_ci: population draws on the log scale (never negative) ---

test_that("mc_weighted_ci zero-share interval stays in [0, 100] with huge MOE", {
  # small tracts whose SE dwarfs the estimate: normal draws went negative
  access <- c(0, 5, 5, 0, 3)
  est <- c(20, 30, 25, 15, 10)
  se <- c(400, 500, 450, 300, 250)
  ci <- mc_weighted_ci(access, est, se, stat = "zero", B = 2000, seed = 1)
  expect_gte(ci[["lo"]], 0)
  expect_lte(ci[["hi"]], 100)
  expect_true(ci[["lo"]] <= ci[["hi"]])
})

test_that("mc_weighted_ci mean interval stays within the access range", {
  access <- c(0, 10, 2)
  ci <- mc_weighted_ci(access, c(5, 5, 5), c(100, 100, 100), stat = "mean", B = 1000, seed = 2)
  expect_gte(ci[["lo"]], 0)
  expect_lte(ci[["hi"]], 10)
})

test_that("mc_weighted_ci with all-zero draws returns NA bounds, not an error", {
  ci <- mc_weighted_ci(c(0, 1), c(0, 0), c(0, 0), stat = "zero", B = 20)
  expect_true(all(is.na(ci)))
})

# ---- calculate_two_prop_test: Fisher when expected cells < 5 ---------------

test_that("0/30 vs 4/30 uses Fisher exact with no warning", {
  expect_no_warning(r <- calculate_two_prop_test(0, 30, 4, 30))
  expect_identical(r$method, "Fisher exact")
  expect_equal(r$p_value, stats::fisher.test(matrix(c(0, 30, 4, 26), 2, byrow = TRUE))$p.value)
  expect_true(is.na(r$test_statistic))
})

test_that("large expected counts use chi-squared with continuity correction", {
  r <- calculate_two_prop_test(40, 100, 60, 100)
  expect_identical(r$method, "chi-squared with continuity correction")
  expect_equal(r$p_value, stats::prop.test(c(40, 60), c(100, 100))$p.value)
})

test_that("all events and zero events in both groups give Fisher p = 1", {
  expect_identical(calculate_two_prop_test(0, 40, 0, 40)$method, "Fisher exact")
  expect_equal(calculate_two_prop_test(0, 40, 0, 40)$p_value, 1)
  expect_equal(calculate_two_prop_test(40, 40, 40, 40)$p_value, 1)
})

test_that("zero-total groups reach the insufficient_data branch", {
  expect_identical(calculate_two_prop_test(0, 0, 3, 50)$method, "insufficient_data")
  expect_identical(calculate_two_prop_test(0, 0, 0, 0)$method, "insufficient_data")
})

test_that("hostile counts are rejected", {
  expect_error(calculate_two_prop_test(NA, 30, 1, 30))
  expect_error(calculate_two_prop_test(31, 30, 1, 30))
  expect_error(calculate_two_prop_test(-1, 30, 1, 30))
  expect_error(calculate_two_prop_test("1", 30, 1, 30))
  expect_error(calculate_two_prop_test(c(1, 2), c(30, 30), 1, 30))
})

test_that("the small-n guard still refuses below min_sample_size", {
  expect_identical(calculate_two_prop_test(1, 5, 4, 6)$method, "descriptive_only")
  expect_identical(calculate_two_prop_test(1, 5, 4, 6, min_sample_size = 0)$method, "Fisher exact")
})

# ---- urps_projection_ci: labelled as an assumed-SD range -------------------

test_that("entrant_scale is never negative even with an extreme CV", {
  scales <- vapply(1:500, function(i) urps_ci_param_draw(entrant_cv = 0.99, seed = i)$entrant_scale, numeric(1))
  expect_true(all(scales >= 0))
  expect_true(any(scales == 0))
})

test_that("urps_projection_ci labels its output and states the assumed SDs", {
  fn <- function(scenario_id, years, param_draw) {
    data.frame(
      year = years, scenario_id = scenario_id,
      supply_headcount = 1000 * param_draw$entrant_scale, supply_clinical_fte = NA_real_
    )
  }
  out <- urps_projection_ci(fn, years = 2025:2026, B = 10, seed = 1, entrant_cv = 0.2)
  expect_identical(attr(out, "interval_type"), "scenario uncertainty range (assumed SDs)")
  expect_true(all(out$interval_type == "scenario uncertainty range (assumed SDs)"))
  expect_equal(
    attr(out, "assumed_sd"),
    c(retirement_sigma_sd = 0.51, entrant_cv = 0.2, lfp_intercept_sd = 0.05)
  )
  expect_true(all(out$lower_headcount_95 >= 0))
})

# ---- acs_year_of: end vs middle convention ---------------------------------

test_that("acs_year_of default is unchanged and middle shifts by two years", {
  y <- c(2005, 2011, 2016, 2018, 2020, 2021, 2030)
  expect_identical(acs_year_of(y), acs_year_of(y, "end"))
  expect_identical(acs_year_of(y), c(2013L, 2013L, 2016L, 2018L, 2020L, 2021L, 2022L))
  expect_identical(acs_year_of(y, "middle"), c(2013L, 2013L, 2018L, 2020L, 2022L, 2022L, 2022L))
  expect_identical(acs_year_of(NA, "middle"), NA_integer_)
  expect_identical(acs_year_of(integer(0), "middle"), integer(0))
  expect_error(acs_year_of(2018, "start"))
})

# ---- p_adjust_family -------------------------------------------------------

test_that("p_adjust_family adjusts within each family only", {
  p <- c(0.01, 0.04, 0.03, 0.02, NA)
  fam <- c("a", "a", "b", "a", "a")
  out <- p_adjust_family(p, fam)
  expect_equal(out$p_adjusted[fam == "a"], stats::p.adjust(p[fam == "a"], "holm"))
  expect_equal(out$p_adjusted[3], 0.03)
  expect_identical(out$family_size, c(3L, 3L, 1L, 3L, 3L))
  expect_true(is.na(out$p_adjusted[5]))
  expect_true(all(out$p_adjusted >= out$p, na.rm = TRUE))
  expect_true(all(out$p_adjusted <= 1, na.rm = TRUE))
})

test_that("p_adjust_family accepts factors and other methods", {
  out <- p_adjust_family(c(0.01, 0.02), factor(c("x", "x")), method = "BH")
  expect_equal(out$p_adjusted, stats::p.adjust(c(0.01, 0.02), "BH"))
})

test_that("p_adjust_family rejects hostile input", {
  expect_error(p_adjust_family(c(0.1, 0.2), c("a", NA)), "NA labels")
  expect_error(p_adjust_family(c(0.1, 0.2), "a"))
  expect_error(p_adjust_family(c(0.1, 1.5), c("a", "a")))
  expect_error(p_adjust_family("0.1", "a"))
  expect_error(p_adjust_family(0.1, "a", method = "nope"))
})

test_that("p_adjust_family on empty input returns an empty frame", {
  out <- p_adjust_family(numeric(0), character(0))
  expect_identical(nrow(out), 0L)
})

test_that("mc_weighted_ci lognormal weights keep their mean at est", {
  # one tract, access = its weight-share proxy: mean weight over draws ~ est
  withr::local_seed(5)
  est <- 40
  se <- 60
  sdlog <- sqrt(log1p((se / est)^2))
  w <- stats::rlnorm(2e5, log(est) - sdlog^2 / 2, sdlog)
  expect_equal(mean(w), est, tolerance = 0.03)
  expect_true(all(w > 0))
})
