# Adversarial suite for e2sfca(). Hand-computed example:
# catchment (0,10] w=1, (10,20] w=0.5, beyond 20 excluded.
# R1 = 1 / (100*1 + 200*0.5) = 0.005; R2 = 2 / (100*0.5) = 0.04
# A1 = 0.005*1 + 0.04*0.5 = 0.025; A2 = 0.005*0.5 = 0.0025

demand <- data.frame(id = c("d1", "d2"), population = c(100, 200))
supply <- data.frame(id = c("s1", "s2"), capacity = c(1, 2))
tt <- data.frame(demand_id = c("d1", "d1", "d2", "d2"), supply_id = c("s1", "s2", "s1", "s2"),
                 minutes = c(5, 15, 15, 25))
run <- function(...) {
  a <- list(demand = demand, supply = supply, travel_time = tt, catchment = c(10, 20), decay = c(1, 0.5))
  a[names(list(...))] <- list(...)
  do.call(e2sfca, a)
}

test_that("matches the hand-computed example", {
  r <- run()
  expect_equal(r$supply_ratio$ratio, c(0.005, 0.04))
  expect_equal(r$access$access, c(0.025, 0.0025))
  expect_identical(r$access$id, demand$id)
})

test_that("conservation: population-weighted access equals supply reached", {
  r <- run()
  expect_equal(sum(demand$population * r$access$access), sum(supply$capacity))
})

test_that("band edges: exactly on a bound belongs to the inner band; 0 minutes is band 1", {
  t2 <- tt
  t2$minutes <- c(10, 20, 0, 20.0001)
  r <- run(travel_time = t2)
  # s1 demand: 100*1 + 200*1 = 300; s2 demand: 100*0.5
  expect_equal(r$supply_ratio$ratio, c(1 / 300, 2 / 50))
})

test_that("a site with no weighted demand gets NA ratio and contributes nothing", {
  t2 <- tt
  t2$minutes[c(2, 4)] <- 30
  r <- run(travel_time = t2)
  expect_true(is.na(r$supply_ratio$ratio[2]))
  expect_false(anyNA(r$access$access))
})

test_that("invalid decay is rejected", {
  expect_error(run(decay = c(0.5, 1)), "non-increasing")
  expect_error(run(decay = c(1.2, 0.5)), "\\[0, 1\\]")
  expect_error(run(decay = c(1, -0.1)), "\\[0, 1\\]")
  expect_error(run(decay = 1), "one weight per band")
})

test_that("invalid catchment is rejected", {
  expect_error(run(catchment = c(20, 10)), "strictly increasing")
  expect_error(run(catchment = c(10, 10)), "strictly increasing")
  expect_error(run(catchment = c(0, 10)), "positive")
})

test_that("negative, missing, or seconds-scale times are rejected", {
  t2 <- tt; t2$minutes[1] <- -1
  expect_error(run(travel_time = t2), "non-negative")
  t2 <- tt; t2$minutes[1] <- NA
  expect_error(run(travel_time = t2), "non-missing")
  t2 <- tt; t2$minutes <- tt$minutes * 60 * 60
  expect_error(run(travel_time = t2), "seconds")
  names(t2)[3] <- "seconds"
  expect_error(run(travel_time = t2), "minutes")
})

test_that("difftime minutes are converted by unit", {
  t2 <- tt; t2$minutes <- as.difftime(tt$minutes * 60, units = "secs")
  expect_equal(run(travel_time = t2)$access$access, c(0.025, 0.0025))
})

test_that("duplicate supply ids, demand ids, and pairs are rejected", {
  expect_error(run(supply = rbind(supply, supply[1, ])), "duplicate.*supply.*s1")
  expect_error(run(demand = rbind(demand, demand[1, ])), "duplicate.*demand")
  expect_error(run(travel_time = rbind(tt, tt[1, ])), "duplicate demand-supply pairs")
})

test_that("unknown ids and bad populations are rejected", {
  t2 <- tt; t2$supply_id[1] <- "s9"
  expect_error(run(travel_time = t2), "absent")
  d2 <- demand; d2$population[1] <- NA
  expect_error(run(demand = d2), "population")
  s2 <- supply; s2$capacity[1] <- -1
  expect_error(run(supply = s2), "capacity")
})
