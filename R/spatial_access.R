# Spatial-access methods: catchment-integrity guards, areal population
# allocation to isochrones, and the enhanced two-step floating catchment.

#' Assert that each provider is counted at one site per year
#'
#' Two-step floating catchment supply counts assume a provider contributes
#' capacity at exactly one site in a given year. A provider listed at two
#' practice addresses would otherwise be counted twice and double their supply.
#' This stops, naming the offenders, when any provider has more than one
#' distinct site within a year.
#'
#' @param data A data frame.
#' @param provider_col,year_col,site_col Names of the provider id, year and
#'   site id columns.
#' @return `data`, invisibly, when every provider-year has one site.
#' @family spatial access
#' @examples
#' d <- data.frame(npi = c("A", "A", "B"), year = c(2020, 2021, 2020),
#'                 site = c("s1", "s2", "s1"))
#' assert_one_site_per_provider_year(d, "npi", "year", "site")
#' @export
assert_one_site_per_provider_year <- function(data, provider_col, year_col, site_col) {
  if (!is.data.frame(data)) {
    stop("assert_one_site_per_provider_year(): `data` must be a data frame.", call. = FALSE)
  }
  cols <- c(provider_col, year_col, site_col)
  if (!is.character(cols) || length(cols) != 3L || anyNA(cols)) {
    stop("assert_one_site_per_provider_year(): column names must be single strings.", call. = FALSE)
  }
  missing_cols <- setdiff(cols, names(data))
  if (length(missing_cols)) {
    stop("assert_one_site_per_provider_year(): missing column(s): ",
         paste(missing_cols, collapse = ", "), call. = FALSE)
  }
  na_rows <- which(!stats::complete.cases(data[cols]))
  if (length(na_rows)) {
    stop("assert_one_site_per_provider_year(): ", length(na_rows),
         " row(s) have NA provider, year or site (first row ", na_rows[1],
         "); an unknown site cannot be checked.", call. = FALSE)
  }
  key <- paste(data[[provider_col]], data[[year_col]], sep = "\r")
  n_sites <- tapply(as.character(data[[site_col]]), key, function(s) length(unique(s)))
  bad <- names(n_sites)[n_sites > 1L]
  if (length(bad)) {
    parts <- do.call(rbind, strsplit(bad, "\r", fixed = TRUE))
    shown <- paste0(parts[, 1], " (", parts[, 2], ": ", n_sites[bad], " sites)")
    stop("assert_one_site_per_provider_year(): ", length(bad),
         " provider-year(s) counted at more than one site, which double-counts supply: ",
         paste(utils::head(shown, 10), collapse = ", "),
         if (length(bad) > 10) sprintf(" and %d more", length(bad) - 10L) else "",
         call. = FALSE)
  }
  invisible(data)
}

#' Area-weighted tract population inside isochrones
#'
#' Allocates each tract's population to each isochrone polygon in proportion
#' to the share of the tract's area that the isochrone covers, computed by
#' areal intersection in an equal-area projection (default EPSG:5070, CONUS
#' Albers). Population is assumed uniform over a tract's (land) area. This
#' replaces vertex-in-polygon rules, which count a tract as inside when some
#' fraction of its boundary vertices are, and so depend on how finely the
#' boundary happens to be digitized.
#'
#' Each isochrone is allocated independently, so overlapping isochrones may
#' both receive the same people.
#'
#' **Margin of error.** When `moe_col` is given, the allocated MOE for an
#' isochrone is `sqrt(sum((w_i * moe_i)^2))`, the Census Bureau's approximation
#' for a sum of ACS estimates scaled by the fixed weights `w_i`. It ignores
#' covariance between tracts and treats the areal weights as known without
#' error, so it understates the true uncertainty somewhat.
#'
#' @param isochrones An `sf` polygon object, one row per isochrone.
#' @param tracts An `sf` polygon object, one row per tract.
#' @param pop_col Name of the tract population column.
#' @param moe_col Optional name of the tract population MOE column.
#' @param crs Equal-area projected CRS used for area computations.
#' @param geoid_col Name of the 11-digit tract GEOID column.
#' @param year_col Optional name of a tract data-year column; when given, all
#'   tracts must map to one Census tract vintage via [tract_vintage_of()].
#' @param water Optional `sf` polygons of water area (for example TIGER
#'   AREAWATER). Water is erased from tracts before weighting so population is
#'   spread over land only. It must share the CRS of the other inputs.
#' @return A data frame with one row per isochrone: an `isochrone` index, the
#'   attribute columns of the isochrone, `population`, and, with `moe_col`,
#'   `population_moe`.
#' @family spatial access
#' @export
isochrone_population <- function(isochrones, tracts, pop_col, moe_col = NULL, crs = 5070,
                                 geoid_col = "GEOID", year_col = NULL, water = NULL) {
  fn <- "isochrone_population(): "
  if (!requireNamespace("sf", quietly = TRUE)) {
    stop(fn, "the 'sf' package is required.", call. = FALSE)
  }
  if (!inherits(isochrones, "sf") || !inherits(tracts, "sf")) {
    stop(fn, "`isochrones` and `tracts` must be sf objects.", call. = FALSE)
  }
  if (!is.null(water) && !inherits(water, "sf") && !inherits(water, "sfc")) {
    stop(fn, "`water` must be an sf or sfc object.", call. = FALSE)
  }
  need <- c(pop_col, moe_col, geoid_col, year_col)
  missing_cols <- setdiff(need, names(tracts))
  if (length(missing_cols)) {
    stop(fn, "missing tract column(s): ", paste(missing_cols, collapse = ", "), call. = FALSE)
  }
  pop <- tracts[[pop_col]]
  if (!is.numeric(pop) || anyNA(pop) || any(pop < 0)) {
    stop(fn, "`", pop_col, "` must be numeric, non-negative and non-missing.", call. = FALSE)
  }
  if (!is.null(moe_col)) {
    moe <- tracts[[moe_col]]
    if (!is.numeric(moe) || anyNA(moe) || any(moe < 0)) {
      stop(fn, "`", moe_col, "` must be numeric, non-negative and non-missing.", call. = FALSE)
    }
  }

  # CRS: every input must declare one, all must agree, and the target must be projected.
  crs_i <- sf::st_crs(isochrones)
  crs_t <- sf::st_crs(tracts)
  if (is.na(crs_i) || is.na(crs_t)) {
    stop(fn, "both inputs must have a CRS; refusing to guess the units of bare coordinates.", call. = FALSE)
  }
  if (crs_i != crs_t || (!is.null(water) && sf::st_crs(water) != crs_t)) {
    stop(fn, "inputs are in different CRSs (isochrones: ", crs_i$input, "; tracts: ", crs_t$input,
         "). Transform them to one CRS deliberately before calling.", call. = FALSE)
  }
  target <- sf::st_crs(crs)
  if (is.na(target) || isTRUE(target$IsGeographic)) {
    stop(fn, "`crs` must be a projected equal-area CRS (got a geographic or unknown one); ",
         "areas in degrees are not areas.", call. = FALSE)
  }

  # Tract identity: no duplicates, one GEOID vintage.
  geoid <- as.character(tracts[[geoid_col]])
  if (anyNA(geoid) || !all(grepl("^[0-9]{11}$", geoid))) {
    stop(fn, "`", geoid_col, "` must hold 11-digit tract GEOIDs.", call. = FALSE)
  }
  dup <- unique(geoid[duplicated(geoid)])
  if (length(dup)) {
    stop(fn, "duplicate tract GEOID(s) would double-count population: ",
         paste(utils::head(dup, 5), collapse = ", "), call. = FALSE)
  }
  if (length(unique(stats::na.omit(ct_tract_vintage_of(geoid)))) > 1L) { # nolint: object_usage_linter.
    stop(fn, "tracts mix pre-2022 Connecticut county GEOIDs with planning-region GEOIDs; ",
         "convert with ct_tract_to_planning_region() first.", call. = FALSE)
  }
  if (!is.null(year_col)) {
    vint <- unique(tract_vintage_of(tracts[[year_col]]))
    if (length(vint) > 1L || anyNA(vint)) {
      stop(fn, "tracts mix Census tract vintages (", paste(vint, collapse = ", "),
           "); boundaries of different vintages cannot be summed.", call. = FALSE)
    }
  }

  iso <- sf::st_transform(sf::st_geometry(isochrones), target)
  tr <- sf::st_transform(sf::st_geometry(tracts), target)
  if (!all(sf::st_is_valid(iso)) || !all(sf::st_is_valid(tr))) {
    stop(fn, "invalid geometry; repair with sf::st_make_valid() first.", call. = FALSE)
  }
  tr_sf <- sf::st_sf(.tract = seq_along(tr), geometry = tr)
  sf::st_agr(tr_sf) <- "constant"
  if (!is.null(water)) {
    wat <- sf::st_union(sf::st_transform(sf::st_geometry(water), target))
    tr_sf <- sf::st_difference(tr_sf, wat)
    sf::st_agr(tr_sf) <- "constant"
  }
  denom <- rep(0, length(tr))
  denom[tr_sf$.tract] <- as.numeric(sf::st_area(tr_sf))

  iso_sf <- sf::st_sf(.iso = seq_along(iso), geometry = iso)
  sf::st_agr(iso_sf) <- "constant"
  pieces <- sf::st_intersection(tr_sf, iso_sf)
  ti <- pieces$.tract
  w <- as.numeric(sf::st_area(pieces)) / denom[ti]
  w[!is.finite(w)] <- 0 # tract with no land area left after water removal
  w <- pmin(w, 1)
  grp <- factor(pieces$.iso, levels = seq_along(iso))

  out <- data.frame(isochrone = seq_along(iso), sf::st_drop_geometry(isochrones),
                    check.names = FALSE, row.names = NULL)
  out$population <- as.numeric(tapply(w * pop[ti], grp, sum, default = 0))
  if (!is.null(moe_col)) {
    out$population_moe <- sqrt(as.numeric(tapply((w * moe[ti])^2, grp, sum, default = 0)))
  }
  out
}

#' Enhanced two-step floating catchment accessibility (E2SFCA)
#'
#' Luo and Qi (2009) E2SFCA with zonal distance decay. A demand location `i`
#' and a supply site `j` interact with weight `decay[k]`, where `k` is the
#' first catchment band whose upper bound is at least the travel time; pairs
#' beyond the last band have weight 0. Step 1: `R_j = S_j / sum_i(P_i w_ij)`.
#' Step 2: `A_i = sum_j(R_j w_ij)`. A site with no weighted demand has an
#' undefined ratio (`NA`), which contributes nothing to Step 2.
#'
#' @param demand Data frame with columns `id` and `population`.
#' @param supply Data frame with columns `id` and `capacity`.
#' @param travel_time Long data frame with columns `demand_id`, `supply_id`
#'   and `minutes` (travel time in minutes; one row per pair).
#' @param catchment Strictly increasing band upper bounds, in minutes.
#' @param decay Weights for each band, in `[0, 1]` and non-increasing.
#' @return A list: `access` (data frame `id`, `access`) and `supply_ratio`
#'   (data frame `id`, `ratio`).
#' @references Luo W, Qi Y (2009) \doi{10.1016/j.healthplace.2009.06.002}.
#' @family spatial access
#' @examples
#' demand <- data.frame(id = c("d1", "d2"), population = c(100, 200))
#' supply <- data.frame(id = c("s1", "s2"), capacity = c(1, 2))
#' tt <- data.frame(demand_id = c("d1", "d1", "d2"), supply_id = c("s1", "s2", "s1"),
#'                  minutes = c(5, 15, 15))
#' e2sfca(demand, supply, tt, catchment = c(10, 20), decay = c(1, 0.5))$access
#' @export
e2sfca <- function(demand, supply, travel_time, catchment, decay) {
  fn <- "e2sfca(): "
  chk_cols <- function(x, cols, nm) {
    if (!is.data.frame(x) || length(setdiff(cols, names(x)))) {
      stop(fn, "`", nm, "` must be a data frame with columns ", paste(cols, collapse = ", "),
           if (nm == "travel_time") " (travel time in minutes)" else "", ".", call. = FALSE)
    }
  }
  chk_cols(demand, c("id", "population"), "demand")
  chk_cols(supply, c("id", "capacity"), "supply")
  chk_cols(travel_time, c("demand_id", "supply_id", "minutes"), "travel_time")
  for (nm in c("demand", "supply")) {
    ids <- as.character(get(nm)$id)
    if (anyNA(ids) || anyDuplicated(ids)) {
      stop(fn, "duplicate or missing `", nm, "` id(s): ",
           paste(utils::head(unique(ids[duplicated(ids)]), 5), collapse = ", "), call. = FALSE)
    }
  }
  if (!is.numeric(demand$population) || anyNA(demand$population) || any(demand$population < 0)) {
    stop(fn, "`demand$population` must be numeric, non-negative and non-missing.", call. = FALSE)
  }
  if (!is.numeric(supply$capacity) || anyNA(supply$capacity) || any(supply$capacity < 0)) {
    stop(fn, "`supply$capacity` must be numeric, non-negative and non-missing.", call. = FALSE)
  }
  tt <- travel_time$minutes
  if (inherits(tt, "difftime")) tt <- as.numeric(tt, units = "mins")
  if (!is.numeric(tt) || anyNA(tt) || any(tt < 0)) {
    stop(fn, "`travel_time$minutes` must be numeric, non-negative and non-missing.", call. = FALSE)
  }
  if (any(tt > 24 * 60)) {
    stop(fn, "travel times over 24 hours; are they in seconds rather than minutes?", call. = FALSE)
  }
  if (!is.numeric(catchment) || !length(catchment) || anyNA(catchment) || any(catchment <= 0) ||
      is.unsorted(catchment, strictly = TRUE)) {
    stop(fn, "`catchment` must be positive, strictly increasing minutes.", call. = FALSE)
  }
  if (!is.numeric(decay) || length(decay) != length(catchment) || anyNA(decay) ||
      any(decay < 0 | decay > 1) || any(diff(decay) > 0)) {
    stop(fn, "`decay` must have one weight per band, each in [0, 1], non-increasing.", call. = FALSE)
  }
  di <- match(as.character(travel_time$demand_id), as.character(demand$id))
  sj <- match(as.character(travel_time$supply_id), as.character(supply$id))
  if (anyNA(di) || anyNA(sj)) {
    stop(fn, "`travel_time` references ids absent from `demand` or `supply`.", call. = FALSE)
  }
  if (anyDuplicated(paste(di, sj))) {
    stop(fn, "`travel_time` has duplicate demand-supply pairs.", call. = FALSE)
  }
  band <- findInterval(tt, c(0, catchment), left.open = TRUE, rightmost.closed = FALSE)
  band[tt == 0] <- 1L
  w <- ifelse(band >= 1L & band <= length(catchment), decay[pmax(band, 1L)], 0)

  sj_f <- factor(sj, levels = seq_len(nrow(supply)))
  wdem <- as.numeric(tapply(demand$population[di] * w, sj_f, sum, default = 0))
  ratio <- ifelse(wdem > 0, supply$capacity / wdem, NA_real_)
  contrib <- ratio[sj] * w
  contrib[is.na(contrib)] <- 0
  access <- as.numeric(tapply(contrib, factor(di, levels = seq_len(nrow(demand))), sum, default = 0))
  list(access = data.frame(id = demand$id, access = access),
       supply_ratio = data.frame(id = supply$id, ratio = ratio))
}
