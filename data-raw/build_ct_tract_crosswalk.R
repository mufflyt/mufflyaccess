#!/usr/bin/env Rscript
# =============================================================================
# Build the Connecticut 2020 -> 2022 census tract GEOID crosswalk
# =============================================================================
# Run from the package root:
#   Rscript data-raw/build_ct_tract_crosswalk.R
#
# WHY THIS EXISTS. In 2022 the Census Bureau replaced Connecticut's eight
# counties (09001-09015) with nine planning regions (09110-09190) as county
# equivalents. Tract boundaries and 6-digit tract codes did not change, but the
# county part of every CT tract GEOID did. Census 2020 geocoding returns the old
# county-based GEOIDs; ACS 2022+ tables are keyed on the planning-region ones.
# A join between the two drops every CT row without an error.
#
# HOW. Both Census relationship files below carry the TIGER object ID (OID) of
# each tract. The OID survives the county relabel, so joining on it pairs each
# 2020 tract with its 2022 tract with no geometry and no guessing. The result is
# then cross-checked two ways: (1) the tract code is unchanged, and (2) the old
# county implied by the official county-to-county-subdivision crosswalk (via the
# town each 2022 tract lies in) equals the old county in the 2020 GEOID.
#
# Sources (U.S. Census Bureau, downloaded 2026-12-09):
#   https://www2.census.gov/geo/docs/maps-data/data/rel2020/tract/tab20_tract20_tract10_st09.txt
#   https://www2.census.gov/geo/docs/maps-data/data/rel2022/acs22_cousub22_tract22_st09.txt
#   https://www2.census.gov/geo/docs/reference/ct_change/ct_cou_to_cousub_crosswalk.txt
# =============================================================================

base <- "https://www2.census.gov/geo/docs"
urls <- c(
  tract20 = file.path(base, "maps-data/data/rel2020/tract/tab20_tract20_tract10_st09.txt"),
  tract22 = file.path(base, "maps-data/data/rel2022/acs22_cousub22_tract22_st09.txt"),
  cousub  = file.path(base, "reference/ct_change/ct_cou_to_cousub_crosswalk.txt")
)
dl_dir <- Sys.getenv("CT_CROSSWALK_DL_DIR", file.path(tempdir(), "ct_crosswalk"))
dir.create(dl_dir, showWarnings = FALSE, recursive = TRUE)

read_census <- function(key) {
  f <- file.path(dl_dir, basename(urls[[key]]))
  if (!file.exists(f)) utils::download.file(urls[[key]], f, mode = "wb", quiet = TRUE)
  utils::read.delim(f, sep = "|", colClasses = "character",
                    fileEncoding = "UTF-8-BOM", check.names = FALSE)
}

t20 <- unique(read_census("tract20")[, c("OID_TRACT_20", "GEOID_TRACT_20")])
t22_raw <- read_census("tract22")
t22 <- unique(t22_raw[, c("OID_TRACT_22", "GEOID_TRACT_22")])
cw <- merge(t20, t22, by.x = "OID_TRACT_20", by.y = "OID_TRACT_22")

out <- data.frame(
  tract_geoid_2020 = cw$GEOID_TRACT_20,
  tract_geoid_2022 = cw$GEOID_TRACT_22,
  stringsAsFactors = FALSE
)
out <- out[order(out$tract_geoid_2020), ]

# ---- checks ----------------------------------------------------------------
stopifnot(
  nrow(out) == nrow(t20),                                # every 2020 tract paired
  !anyDuplicated(out$tract_geoid_2020),
  !anyDuplicated(out$tract_geoid_2022),
  all(grepl("^090(0[13579]|1[135])[0-9]{6}$", out$tract_geoid_2020)),
  all(grepl("^091[1-9]0[0-9]{6}$", out$tract_geoid_2022)),
  substr(out$tract_geoid_2020, 6, 11) == substr(out$tract_geoid_2022, 6, 11)
)
# Only 2022-only tract should be the Long Island Sound water tract.
extra <- setdiff(t22$GEOID_TRACT_22, out$tract_geoid_2022)
stopifnot(all(substr(extra, 6, 11) == "990000"))

# Independent check through towns: old county of each 2022 tract's town.
cs <- read_census("cousub")
names(cs) <- sub("\n.*", "", names(cs))
town_old_county <- setNames(paste0("09", cs$OLD_COUNTYFP), cs$NEW_COUSUB_GEOID)
via_town <- unique(data.frame(
  tract_geoid_2022 = t22_raw$GEOID_TRACT_22,
  old_county = unname(town_old_county[t22_raw$GEOID_COUSUB_22])
))
chk <- merge(out, via_town, by = "tract_geoid_2022")
stopifnot(!anyNA(chk$old_county),
          all(substr(chk$tract_geoid_2020, 1, 5) == chk$old_county))

dest <- file.path("inst", "extdata", "geo", "ct_tract_crosswalk_2020_2022.csv")
dir.create(dirname(dest), showWarnings = FALSE, recursive = TRUE)
utils::write.csv(out, dest, row.names = FALSE)
cat("wrote", nrow(out), "rows to", dest, "\n")
