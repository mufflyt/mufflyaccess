# Adversarial suite for canon_npi(), centred on the float-export fix
# ("1003038688.0") and the decimal rejection ("1003.038688").

npi <- function(...) canon_npi(c(...), verbose = FALSE)
V <- "1003038688"

test_that("every all-zero fraction width is a float artifact, not a new digit", {
  for (k in 1:12) {
    expect_identical(npi(paste0(V, ".", strrep("0", k))), V, info = k)
  }
  expect_identical(npi("0123456789.0"), "0123456789")
  expect_identical(npi("123.0"), "0000000123")
  expect_identical(npi("5.00"), "0000000005")
})

test_that("surrounding whitespace around a float export is tolerated", {
  for (pad in c(" ", "  ", "\t", "\n", "\r\n", " \t ")) {
    expect_identical(npi(paste0(pad, V, ".0", pad)), V, info = encodeString(pad))
    expect_identical(npi(paste0(pad, V, ".0")), V, info = encodeString(pad))
    expect_identical(npi(paste0(V, ".0", pad)), V, info = encodeString(pad))
  }
})

test_that("any non-zero fraction is rejected, wherever the dot sits", {
  for (i in 1:9) {
    dotted <- paste0(substr(V, 1, i), ".", substr(V, i + 1, 10))
    expect_true(is.na(npi(dotted)), info = dotted)
  }
  expect_true(is.na(npi("1003.038688")))
  expect_true(is.na(npi(" 1003.038688 ")))
  expect_true(is.na(npi("1003038688.5")))
  expect_true(is.na(npi("1003038688.01")))
  expect_true(is.na(npi("1003038688.10")))
  expect_true(is.na(npi("1003038688.0000001")))
  expect_true(is.na(npi("100302876.25")))
})

test_that("rejections carry the right reason", {
  expect_message(canon_npi("1003.038688"), "fractional number \\(1\\)")
  expect_message(canon_npi("10030386880"), "too many digits")
  expect_message(canon_npi("1e9"), "scientific notation")
  expect_message(canon_npi("1003038688.0x"), "contains letters")
  expect_silent(canon_npi(c("1003038688.0", NA, "")))
})

test_that("11+ digit garbage and malformed floats stay rejected", {
  expect_true(is.na(npi("10030386880")))
  expect_true(is.na(npi("10030386880.0")))
  expect_true(is.na(npi("1003038688.0.0")))
  expect_true(is.na(npi("1003038688.0e0")))
  expect_true(is.na(npi("1.003038688E9")))
  expect_true(is.na(npi(strrep("9", 50))))
  expect_true(is.na(npi("１００３０３８６８８"))) # full-width digits
  expect_true(is.na(npi("1003038688,0")))
})

test_that("NA, empty and zero-length inputs", {
  expect_identical(npi(NA), NA_character_)
  expect_identical(npi(NA_character_), NA_character_)
  expect_identical(canon_npi(NA_real_, verbose = FALSE), NA_character_)
  expect_identical(npi(""), NA_character_)
  expect_identical(npi(" "), NA_character_)
  expect_identical(canon_npi(character(0), verbose = FALSE), character(0))
  expect_identical(canon_npi(numeric(0), verbose = FALSE), character(0))
  expect_identical(canon_npi(NULL), character(0))
})

test_that("numeric, integer, factor and logical inputs", {
  expect_identical(canon_npi(1003038688, verbose = FALSE), V)
  expect_identical(canon_npi(1003038688.0, verbose = FALSE), V)
  expect_identical(canon_npi(5L, verbose = FALSE), "0000000005")
  expect_true(is.na(canon_npi(1003038688.5, verbose = FALSE)))
  expect_true(is.na(canon_npi(NaN, verbose = FALSE)))
  expect_true(is.na(canon_npi(Inf, verbose = FALSE)))
  expect_identical(canon_npi(factor("1003038688.0"), verbose = FALSE), V)
  expect_identical(canon_npi(factor(c("1003.038688", "1003038688.00")), verbose = FALSE), c(NA, V))
  expect_true(is.na(canon_npi(TRUE, verbose = FALSE)))
  expect_error(canon_npi(list("1003038688.0")), "atomic")
  expect_error(canon_npi(data.frame(x = 1)), "atomic")
})

test_that("vectorised: mixed vector keeps order and length", {
  x <- c("1003038688.0", "1003.038688", NA, " 1003038688.0 ", "10030386880",
         "1003038688.00", "abc", "12-3456 7890")
  expect_identical(npi(x), c(V, NA, NA, V, NA, V, NA, "1234567890"))
})

test_that("duplicates are each normalised", {
  x <- rep(c("1003038688.0", "1003038688"), 5)
  expect_identical(npi(x), rep(V, 10))
})

test_that("idempotent: canon_npi(canon_npi(x)) == canon_npi(x)", {
  x <- c("1003038688.0", " 1003038688.00 ", "1003.038688", NA, "5", "123.456.7890", "abc")
  once <- npi(x)
  expect_identical(npi(once), once)
})

test_that("round trip through a float export recovers every NPI", {
  ids <- sprintf("%010d", c(1003038688L, 1234567893L, 123L, 1992998967L))
  exported <- format(as.numeric(ids), nsmall = 1, scientific = FALSE, trim = TRUE)
  expect_true(all(grepl("\\.0$", exported)))
  expect_identical(npi(exported), ids)
})

test_that("very long vectors stay exact and fast", {
  n <- 2e5
  x <- rep(c("1003038688.0", "1003.038688", NA, "1234567893"), length.out = n)
  t <- system.time(out <- npi(x))[["elapsed"]]
  expect_length(out, n)
  expect_identical(sum(out == V, na.rm = TRUE), as.integer(n / 4))
  expect_identical(sum(is.na(out)), as.integer(n / 2))
  expect_lt(t, 30)
})
