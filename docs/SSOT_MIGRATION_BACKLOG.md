# SSOT migration backlog — consumers → `mufflyaccess`

Tracked backlog for replacing hand-rolled code in the three SSOT consumer
repositories (`isochrones`, `cliff`, `twostep`) with calls to the shared
`mufflyaccess` package, **without** altering validated scientific methodology.

- **Audited against:** `mufflyaccess` v0.17.0 at commit
  `378476de51e2db996dc6f8feb8765c0e37f1f35a` (`main` HEAD at audit time).
  NOTE: the consumers' `Remotes: mufflyt/mufflyaccess` entry carries **no commit
  or tag ref**, so this is **not an immutable pin** — each build installs
  whatever `main` HEAD is at that time. Re-verify equality if `main` has
  advanced past the commit above.
- **Audit date:** 2026-12-21.
- **Method:** per-repo static sweep matching each consumer's code against the 141
  exported symbols on *behavior*, not name. Every consumer already `Imports:`
  `mufflyaccess`, so every item below is "the dependency is already present —
  use it *here* too," never "add a dependency."

## Governance rule (standing)

> **Shared-package implementations replace duplicated code only when behavioral
> equivalence is demonstrated. Scientific-methodology changes require separate
> validation and explicit PI approval. A single-source-of-truth consolidation
> must never become an undocumented methodology migration.**

Operationally this splits every candidate into three phases with rising risk and
rising approval burden. Phase 3 items are *frozen* pending PI sign-off and are
listed here precisely so they are not swept in by a well-meaning cleanup.

## Acceptance requirements (apply to every migration PR)

1. Verify each replacement against the version consumers actually **install** —
   `main` HEAD at build time. The `Remotes` entry has no commit/tag ref, so
   there is no immutable pin; audited at commit `378476d` (v0.17.0), and
   equality must be re-checked if `main` has advanced.
2. Confirm exact equality of **values, types, ordering, names, and dimensions**.
3. Verify the symbol is **exported** (present in `NAMESPACE`).
4. **Preserve** existing dependency versions and lockfiles — no version bumps.
5. Do **not** remove fallback behavior without independently establishing
   equivalence of the fallback path.
6. Demonstrate **unchanged scientific outputs** via existing fixtures /
   reproducible comparisons (the consumer's own test suite in CI is the
   reproducible check; note where a value-identical swap makes output change
   impossible by construction).
7. Keep **auto-merge disabled** pending human review. One focused PR per repo
   per phase.
8. Do **not** touch frozen manuscript artifacts; no production DB runs for
   constant/format changes.

---

## Phase 1 — Constants only (low risk, behavior-identical)

| Repo | Priority | Scope |
|------|:--------:|-------|
| twostep | 1 | CONUS definitions, ACS variable codes, CI constants |
| cliff | 2 | Geographic + CI constants |
| isochrones | 3 | Geographic constants, contour bands, MOE constants |

### twostep (priority 1) — *merged (mufflyt/twostep#21, squash `038f2b5`)*

All exact matches (value + order + name) against v0.17.0 @ `378476d`; symbols
all exported.

- **`CONUS_STATE_FIPS`** — `conus()/conus_states()` helpers that hardcode
  `sprintf("%02d", c(1,4:6,8:13,16:42,44:51,53:56))` in 10 scripts:
  `scripts/inferential_stats_access.R:34`, `cell_level_zero_access_2020.R:30`,
  `seam_test_subgroup.R:29`, `run_2sfca.R:306`, `seam_test_2sfca.R:155`,
  `map_2sfca_coverage_by_year.R:32`, `prefetch_2sfca_acs.R:12`,
  `stratify_allyears_access.R:54`, `sensitivity_e2sfca_2020.R:67`,
  `tools/multiverse/age_matched_denominators.R:80`. → `mufflyaccess::CONUS_STATE_FIPS`
  (the idiom `manuscript_e2sfca_values.R:151` already uses). Guarded by
  `tests/testthat/test-ssot-conus-fips.R`.
- **`TOTAL_FEMALE_VAR` / `RACE_FEMALE_VARS`** — `B01001_026` + the six race
  codes: full 7-var vector at `inferential_stats_access.R:38`; `female_pop`
  single-var at `run_2sfca.R:350,375`, `seam_test_2sfca.R:159,166`,
  `map_allsubspec_allyears_access_surface.R:83`, `map_go_2020_access_surface.R:31`,
  `map_fpmrs_allyears_access_surface.R:65`, `prefetch_2sfca_acs.R:17`; 3-var
  custom-name subsets at `sensitivity_e2sfca_2020.R:105`,
  `tools/multiverse/fetch_tract_geometry.R:20`.
- **`CI_Z95` (1.96) / `ACS_MOE_Z90` (1.645)** — `inst/scripts/calculate_subspecialty_accessibility.R:249-250`
  (`1.96`); `inferential_stats_access.R:86` (`moe/1.645`, the generic MOE→SE
  conversion — **not** the MC-draw method, which stays in Phase 3).

**Deferred from twostep Phase 1 (verify-first, order mismatch):**
`CONUS_STATE_ABBR` at `compute_age_restricted_access.R:37` and
`fetch_tract_geometry.R:19` (`setdiff(c(state.abb,"DC"), c("AK","HI"))`). The
set is identical (49 units) but the SSOT orders **DC after CT** whereas the
inline derivation puts **DC last**. Both uses are GEOID-keyed `get_acs` fetches,
so almost certainly order-immaterial — but `fetch_tract_geometry.R` rbinds in
input order into a cached artifact, so confirm no downstream row-order / hash /
fixture dependence before swapping.

### cliff (priority 2) — *merged (mufflyt/cliff#75, squash `0e13b4b`)*

- **`NON_CONTIGUOUS_FIPS`** — `R/conus.R:19` ✅ **done** —
  `CONUS_EXCLUDE_FIPS <- mufflyaccess::NON_CONTIGUOUS_FIPS`. The two vectors are
  **set-equivalent, not byte-identical**: element ordering differs
  (`02,15,72,60,66,69,78` vs the SSOT's `02,15,60,66,69,72,78`). Verified
  order-immaterial for all current cliff consumers — the constant is used only
  via `%in%` (`is_conus_fips`) and set-membership / `setequal` assertions, never
  positional indexing — so the substitution is behavior-preserving today. The
  retained `stopifnot()` block (7 two-digit codes incl. 02/15, no dupes) doubles
  as a load-time equivalence guard; `is_conus_fips`/`in_conus_bbox` helpers kept
  local.
- **`CI_Z95` (1.96)** — `R/workforce_constants.R:112` ✅ **done** —
  `WORKFORCE_CI_Z95 <- mufflyaccess::CI_Z95` (imported value is identical to the
  bare double `1.96`; retained `stopifnot` asserts `== round(qnorm(0.975), 2)`).
  The `code/01`–`code/03` literals were intentionally left untouched (legacy /
  the deliberate 1.645 90% CI); the SSOT guard tests scope the bare-1.96 ban to
  `scripts/` only. The original pre-substitution bullet below is retained for
  provenance:
  <br>_(orig.)_ `WORKFORCE_CI_Z95 <- 1.96`;
  bare literals at `code/01_consolidate_workforce_data.R:179-180`,
  `code/02_create_figures.R:78-79`; **`ACS_MOE_Z90` (1.645)** at
  `code/03_create_abstract_figure.R:87-88`.

### isochrones (priority 3)

- **`ACS_MOE_Z90` / `CI_Z95` / `MOE90_TO_CI95_FACTOR`** — local re-declaration
  `R/moe_propagation.R:95-99`; verbatim copy `manuscript/R/00_manuscript_utils.R:19-30`;
  inline `1.96/1.645` at `vignettes/step-4-accessibility-analysis.Rmd:134`,
  `manuscript/docs/analysis.Rmd:682` (manuscript Rmd → treat as Phase-2/manuscript,
  not a code swap).
- **`CANONICAL_BANDS` / `get_canonical_bands` / `PRIMARY_ACCESS_BAND_*`** — local
  SSOT `R/contour_bands.R:37` (`c(30L,60L,120L,180L)`) → convert to a shim;
  ~12 scripts hardcode `c(30,60,120,180)` (`scripts/enforce_nesting_containment.R:48`,
  `coverage_grain_figures.R:31`, `diagnose_isochrone_coverage.R:137`,
  `fill_missing_60min_isochrones.R:383`, `generate_nesting_appendix_figures.R:37`,
  `vignettes/npi_to_isochrones.Rmd:118`, …).
- **`NON_CONTIGUOUS_FIPS/CODES` / `CONUS_STATE_ABBR/FIPS`** — local SSOT
  `R/geographic_classification.R` (point it at mufflyaccess); hardcoded
  `c("02","15","60","66","69","72","78")` copies + `error=` fallbacks at
  `manuscript/R/create_figure1_national_map.R:599`,
  `scripts/analysis/run_v2_area_weighted_access_v310.R:166`,
  `R/audit_overlap_tract_coverage.R:40`, and several map scripts.

Follow the existing isochrones shim pattern (`R/safe_divide.R`,
`R/pfd_prevalence.R` are already pure shims).

---

## Phase 2 — Shared functions (medium risk; test edges, not just formulas)

Evaluate **after** Phase 1 constants merge. Identical formulas do **not** prove
identical behavior — for each, test missing values, zero denominators, return
types/shape, and numerical equivalence.

- **`annual_trend()`** — exact at twostep `inferential_stats_access.R:157`
  (`lm`+`summary`+`confint` on year); isochrones `analysis/GO_access_analysis_code.Rmd`
  (several univariate `lm(~year)` slopes, :1043/:1208/:5166),
  `manuscript/submission_*/verify_manuscript_against_source.R:73`. Univariate
  only — exclude multivariable `lm` and HAC/Newey-West variants.
- **`safe_percent()` / `safe_divide()`** — isochrones `generate_qa_report.R:70`,
  `access_level_categorization.R:312/402`, local `safe_pct` in
  `run_v2_area_weighted_access_v310.R:97`; twostep `urps_accessibility_scenarios.R:163`.
  Watch the zero-denominator contract (`safe_percent` → 0, not NA).
- **`calculate_proportion_ci()`** — cliff `calculate_retirement_cliff_statistics.R:284`
  (identical Wilson math; edge differences in `is.na(n)` and `method` field).
- **Obstetric interpolation** — cliff `demand_lifecourse/demand-birth_history.R`:
  `cesarean_rate_for_year` (:66) and `completed_parity_for_cohort` (:83) are
  behavior-identical `approx(rule=2)` reimplementations. (`cohort_vaginal_exposure`
  → Phase 3.)
- **`standardize_state_name()`** — isochrones `R/utils/normalize_state_abbr.R:47`,
  `R/utils/state_normalization.R:40` + ~6 inline `state.abb[match()]` crosswalks.
- **`weighted_mean_all()` / `p_adjust_family()`** — scalar `sum(a*w)/sum(w)` and
  grouped `p.adjust` across all three repos; confirm NA handling + family grouping.
- **`fingerprint_object()`** — cliff `R/wc_retirement_hazard.R:43`
  (`digest(x, algo="sha256")`). ⚠️ Per-file provenance manifests are **not**
  `fingerprint_files()` (which returns a single combined hash) and md5 sites
  don't match — exclude those.
- **`canon_geoid()` / `read_geoid_csv()`** — cliff `R/access_surface.R`;
  isochrones CSV readers. Approximate: `canon_geoid` also validates/NA-coerces.

---

## Phase 3 — Methodological differences (FROZEN — require explicit PI approval)

Do **not** touch without separate validation and sign-off.

| Component | Repos | Ruling |
|-----------|-------|--------|
| Areal interpolation (`isochrone_population`) | isochrones `02c_..._PRODUCTION.R:354`, `02_..._CORRECTED.R`, `run_hpsa_validation_v2_memory_safe.R:346` | Validate against multipart-GEOID and MOE regression cases before any swap |
| E2SFCA engine (`e2sfca`) | twostep `two_step_floating_catchment.R`, `desjardins7_e2sfca.R`; cliff consumes | **Preserve unchanged** — sha256-pinned, adversarially tested scientific core |
| Monte-Carlo weighted CI (`mc_weighted_ci`) | twostep `inferential_stats_access.R:119-134` | **Preserve** the existing Normal-unclamped draw (SSOT uses lognormal — a deliberate methodological divergence) |
| Proportion testing (`calculate_two_prop_test`, `calculate_rural_metro_comparison`) | cliff `calculate_retirement_cliff_statistics.R:164/399`; isochrones `GO_access_analysis_code.Rmd:925` | **Preserve** validated published method — SSOT auto-selects Fisher/chi-squared and yields different p-values; consumer tests assert plain `prop.test` |
| Vaginal-exposure rounding (`cohort_vaginal_exposure`) | cliff `demand-birth_history.R:101` | **Investigate upstreaming cliff's correction** — cliff enforces `vaginal+cesarean==total`; the SSOT still has the additive-rounding drift cliff fixed. cliff is the better implementation; fix mufflyaccess, do not downgrade cliff |
| PFD prevalence (`pfd_prevalence`) | cliff `R/pfd_prevalence.R` | **Preserve study-specific assumptions** — cliff uses Nygaard 2008; SSOT uses Wu 2014. Different studies, not interchangeable |
| Rurality classification (`rurality_from_ruca`) | isochrones `table1_enrichment_fallbacks.R:188`; twostep `compute_desert_and_ruca.R:38` | **Preserve existing classification granularity** — SSOT is 2-level; consumers' 4-level metro/micro/small-town/rural schemes are not offered |

**Also correctly excluded as non-matches** (not duplication): test oracles /
reference implementations that must stay independent; md5 and per-file-hash
provenance; ZIP/ZCTA padding (not Census GEOIDs); synthetic-NPI fixtures; z-score
*breakpoints* for hotspot binning (not the CI z-multiplier).

---

## Status log

| Date | Repo | Phase | PR | State |
|------|------|:-----:|----|-------|
| 2026-12-21 | twostep | 1 | mufflyt/twostep#21 | **merged** (squash `038f2b5`) |
| 2026-12-21 | cliff | 1 | mufflyt/cliff#75 | **merged** (squash `0e13b4b`) |
| 2026-12-21 | isochrones | 1 | _(not started — on hold pending coordination)_ | — |

**Phase 1 status:** twostep ✅ merged · cliff ✅ merged · isochrones ⏸ on hold
(active production / identity-adjudication / infra investigations in that repo;
no branches, file changes, or PRs without explicit authorization — read-only
inventory only). Phase 2 (shared functions) remains gated on completion of all
three Phase 1 constants migrations.
