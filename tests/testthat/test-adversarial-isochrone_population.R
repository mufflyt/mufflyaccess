# Adversarial suite for isochrone_population(). Synthetic squares in
# EPSG:5070 (metres); no real geography.
skip_if_not_installed("sf")

sq <- function(x0, y0, s) {
  sf::st_polygon(list(rbind(c(x0, y0), c(x0 + s, y0), c(x0 + s, y0 + s), c(x0, y0 + s), c(x0, y0))))
}
mk_tracts <- function(crs = 5070) {
  sf::st_sf(GEOID = c("08031000101", "08031000102"), pop = c(1000, 400), moe = c(100, 40),
            year = c(2021, 2022),
            geometry = sf::st_sfc(sq(0, 0, 1000), sq(1000, 0, 1000), crs = crs))
}
iso <- sf::st_sf(site = c("A", "B"),
                 geometry = sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1250, 0), c(1250, 1000),
                                                                  c(0, 1000), c(0, 0)))),
                                       sq(5000, 5000, 10), crs = 5070))

test_that("area-weighted allocation: full tract plus a quarter", {
  r <- isochrone_population(iso, mk_tracts(), "pop", "moe")
  expect_equal(r$population, c(1000 + 0.25 * 400, 0))
  expect_equal(r$population_moe, c(sqrt(100^2 + (0.25 * 40)^2), 0))
  expect_identical(r$site, c("A", "B"))
  expect_identical(r$isochrone, 1:2)
})

test_that("areal, not vertex-based: a sliver containing no tract vertex still gets its share", {
  sliver <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(400, -10), c(600, -10), c(600, 1010), c(400, 1010), c(400, -10)))), crs = 5070))
  r <- isochrone_population(sliver, mk_tracts(), "pop")
  expect_equal(r$population, 0.2 * 1000)
})

test_that("a tract whose vertices all lie inside a non-convex isochrone is not over-counted", {
  # isochrone enclosing all 4 tract-1 corners but with a notch cut from its bottom edge
  u <- sf::st_difference(sq(-10, -10, 1020), sq(300, -20, 400))
  r <- isochrone_population(sf::st_sf(id = 1, geometry = sf::st_sfc(u, crs = 5070)),
                            mk_tracts()[1, ], "pop")
  expect_equal(r$population, (1 - 0.4 * 0.38) * 1000) # notch 400 x 380 m
})

test_that("population is conserved when isochrone covers everything", {
  big <- sf::st_sf(id = 1, geometry = sf::st_sfc(sq(-100, -100, 5000), crs = 5070))
  expect_equal(isochrone_population(big, mk_tracts(), "pop")$population, 1400)
})

test_that("water is excluded: people sit on the land part only", {
  water <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(c(1500, 0), c(2000, 0), c(2000, 1000), c(1500, 1000), c(1500, 0)))), crs = 5070)) # right half of tract 2
  r <- isochrone_population(iso[1, ], mk_tracts(), "pop", water = water)
  expect_equal(r$population, 1000 + 0.5 * 400) # left quarter of tract 2 = half its land
})

test_that("geographic target CRS and CRS mixing error", {
  expect_error(isochrone_population(iso, mk_tracts(), "pop", crs = 4326), "projected")
  tr_ll <- sf::st_transform(mk_tracts(), 4326)
  expect_error(isochrone_population(iso, tr_ll, "pop"), "different CRSs")
  tr_na <- mk_tracts(); sf::st_crs(tr_na) <- NA
  expect_error(isochrone_population(iso, tr_na, "pop"), "must have a CRS")
})

test_that("geographic inputs in the same CRS are projected before measuring area", {
  ll_iso <- sf::st_transform(iso, 4326)
  ll_tr <- sf::st_transform(mk_tracts(), 4326)
  r <- isochrone_population(ll_iso, ll_tr, "pop")
  expect_equal(r$population[1], 1100, tolerance = 1e-3)
})

test_that("tract vintage mixing errors (data years and CT GEOID schemes)", {
  tr <- mk_tracts(); tr$year <- c(2019, 2021)
  expect_error(isochrone_population(iso, tr, "pop", year_col = "year"), "vintages")
  expect_silent(isochrone_population(iso, mk_tracts(), "pop", year_col = "year"))
  tr <- mk_tracts(); tr$GEOID <- c("09001010101", "09190010102")
  expect_error(isochrone_population(iso, tr, "pop"), "Connecticut")
})

test_that("duplicate GEOIDs, malformed GEOIDs, and bad population error", {
  tr <- mk_tracts(); tr$GEOID[2] <- tr$GEOID[1]
  expect_error(isochrone_population(iso, tr, "pop"), "duplicate")
  tr <- mk_tracts(); tr$GEOID[2] <- "8031000102"
  expect_error(isochrone_population(iso, tr, "pop"), "11-digit")
  tr <- mk_tracts(); tr$pop[1] <- NA
  expect_error(isochrone_population(iso, tr, "pop"), "non-missing")
  tr <- mk_tracts(); tr$moe[1] <- -1
  expect_error(isochrone_population(iso, tr, "pop", "moe"), "non-negative")
  expect_error(isochrone_population(iso, mk_tracts(), "nope"), "missing tract column")
})

test_that("invalid geometry is rejected rather than silently mis-measured", {
  bowtie <- sf::st_polygon(list(rbind(c(0, 0), c(1000, 1000), c(1000, 0), c(0, 1000), c(0, 0))))
  bad <- sf::st_sf(id = 1, geometry = sf::st_sfc(bowtie, crs = 5070))
  expect_error(isochrone_population(bad, mk_tracts(), "pop"), "invalid geometry")
})
