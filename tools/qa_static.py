#!/usr/bin/env python3
"""Static QA for the mufflyaccess R package -- a fast, R-independent preflight.

Runs in well under 100 ms and reproduces the cheap CI quality gates WITHOUT an
R toolchain, so a contributor (or a container) without R can catch obvious
breakage before pushing into the ~45-minute CI matrix. It does NOT replace CI.

VALIDATED SCOPE (measured 2026-12-20; the checks are exercised by the companion
regression suite tools/test_qa_static.py). Two checks SUPPLEMENT CI -- they
catch a defect class no CI job does; three MIRROR a CI job and exist here only
for speed and for running without R:

  SUPPLEMENTS CI
  * docs-in-sync  flags an @export whose object never reaches NAMESPACE -- e.g.
                  an @export on a bare symbol, which roxygen silently skips.
                  CI's docs-in-sync only diffs roxygenise() output, so a skipped
                  block leaves no diff and CI stays green; this surfaces it.
                  STRUCTURAL: it reads @export tags by regex, it does not run
                  roxygen, so it detects the bare-symbol / not-in-NAMESPACE
                  class, not every way roxygen can drop an export.
                  FAIL-level (gates): this is the one check with proven value
                  beyond CI, so the static-preflight CI job (ci.yml) enforces
                  it. Evidence: two @export'd version constants entered in
                  48483db (2026-08-09) absent from NAMESPACE and survived on
                  green main until 2026-12-20 -- ~4 months CI never caught.
  * hygiene       TODO/FIXME/XXX/HACK markers in R/ (WARN, no CI job covers
                  these). Advisory only -- does not gate.

  MIRRORS CI (redundant with a CI job; kept for the no-R preflight)
  * deps-declared every pkg:: / library() in R/ + tests/ is declared in
                  DESCRIPTION. Mirrors the ci.yml deps-declared job's exact
                  algorithm -- including its one KNOWN FALSE POSITIVE: a pkg::
                  inside a STRING LITERAL is flagged, because this and CI both
                  match by regex, not by parsing R. Comments are ignored.
                  (R package names have no underscores, matching [A-Za-z0-9.].)
  * api-surface   tests/testthat/api-surface.txt == NAMESPACE exports,
                  de-duplicated and in the file's collation. Mirrors
                  tests/testthat/test-api-surface.R in the CI test suite.
  * man-coverage  every export has a man/*.Rd \\alias; no duplicate aliases.
                  Mirrors what R CMD check (CI `check`, error-on=warning)
                  reports as undocumented / duplicated objects.

CANNOT run without R -- left entirely to CI: the testthat suite, R CMD check,
lintr, spelling (hunspell), byte-identical roxygenise() regeneration, pkgdown,
and the coverage floor.

Exit status is non-zero only if a FAIL-level finding is present (WARN and info
do not fail the run).

Usage:  python3 tools/qa_static.py        # from the repo root, or anywhere
"""
import os
import re
import glob
import sys

# Repo root = parent of this tools/ directory, so it runs from anywhere.
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

findings = []  # (severity, check, message)


def add(sev, chk, msg):
    findings.append((sev, chk, msg))


# ---------------------------------------------------------------- NAMESPACE ---
ns = open("NAMESPACE").read()
ns_exports = set(re.findall(r"^export\(([^)]+)\)", ns, re.M))
ns_s3 = set(re.findall(r"^S3method\(([^)]+)\)", ns, re.M))

# ---------------------------------------- CHECK 1: deps-declared (FAITHFUL) ---
dcf = open("DESCRIPTION").read()


def dcf_field(name):
    m = re.search(rf"^{name}:(.*?)(?=^\S|\Z)", dcf, re.M | re.S)
    if not m:
        return []
    return [re.sub(r"\s*\(.*", "", p).strip()
            for p in m.group(1).split(",") if p.strip()]


declared = set()
for f in ("Depends", "Imports", "Suggests", "LinkingTo"):
    declared |= {d for d in dcf_field(f) if d}
pkg_name = re.search(r"^Package:\s*(\S+)", dcf, re.M).group(1)
declared |= {"R", "base", "methods", pkg_name}

used = set()
files = (glob.glob("R/**/*.R", recursive=True)
         + glob.glob("tests/**/*.R", recursive=True))
for f in files:
    for ln in open(f, errors="replace"):
        if re.match(r"^\s*#", ln):
            continue
        used |= set(re.findall(r"[A-Za-z][A-Za-z0-9.]*(?=::)", ln))
        for m in re.findall(r"(?:library|require)\(([^)]*)\)", ln):
            used.add(m.replace('"', "").replace("'", "").strip())
used = {u for u in used if u and re.fullmatch(r"[A-Za-z0-9.]+", u)}
missing = sorted(used - declared)
if missing:
    add("FAIL", "deps-declared",
        "Undeclared package(s) referenced in R/ or tests/: " + ", ".join(missing))
else:
    add("ok", "deps-declared",
        f"all {len(used)} referenced package(s) declared in DESCRIPTION")

# ------------------------------------- CHECK 2: api-surface.txt vs NAMESPACE ---
surf = [l.strip() for l in open("tests/testthat/api-surface.txt")
        if l.strip() and not l.startswith("#")]
surf_set = set(surf)
only_ns = sorted(ns_exports - surf_set)
only_surf = sorted(surf_set - ns_exports)
if only_ns:
    add("FAIL", "api-surface",
        "Exported but MISSING from api-surface.txt: " + ", ".join(only_ns))
if only_surf:
    add("FAIL", "api-surface",
        "In api-surface.txt but NOT exported: " + ", ".join(only_surf))
if not only_ns and not only_surf:
    add("ok", "api-surface",
        f"api-surface.txt matches all {len(ns_exports)} NAMESPACE exports")
if len(surf) != len(surf_set):
    dups = sorted({x for x in surf if surf.count(x) > 1})
    add("FAIL", "api-surface", "Duplicate entries in api-surface.txt: " + ", ".join(dups))
# collation the file is kept in: case-folded, "_" before digits/letters
key = lambda s: s.lower().replace("_", "\x01")
if sorted(surf, key=key) != surf:
    add("WARN", "api-surface", "api-surface.txt is not in the expected sort order")

# --------------------------- CHECK 3: @export tags vs NAMESPACE (structural) ---
# Resolve the object each `#' @export` block documents. roxygen attaches the
# block to the next top-level object: an assignment (`name <- ...`), a bare
# STRING literal (`"name"`, the supported way to document a pre-assigned
# object), or a bare SYMBOL (`name`) -- but a bare symbol is NOT a form roxygen
# will export, so an @export block sitting on one silently produces no export.
# Resolving all three lets this check catch that bug class.
export_tagged = {}   # name -> "file:line" of the @export tag
for f in glob.glob("R/**/*.R", recursive=True):
    lines = open(f, errors="replace").read().splitlines()
    for i, ln in enumerate(lines):
        if not re.match(r"^#'\s*@export\b", ln):
            continue
        where = f"{f}:{i + 1}"
        m2 = re.match(r"^#'\s*@export\s+(\S+)", ln)
        if m2:
            export_tagged.setdefault(m2.group(1), where)
            continue
        for j in range(i + 1, min(i + 40, len(lines))):
            if lines[j].startswith("#'"):
                continue
            code = lines[j].strip()
            a = re.match(r'^(?:"([^"]+)"|`([^`]+)`|([A-Za-z.][A-Za-z0-9._]*))\s*(?:<-|=)', code)
            if a:
                export_tagged.setdefault(a.group(1) or a.group(2) or a.group(3), where)
            else:
                b = re.match(r'^(?:"([^"]+)"|([A-Za-z.][A-Za-z0-9._]*))\s*$', code)  # bare string/symbol
                if b:
                    export_tagged.setdefault(b.group(1) or b.group(2), where)
            break
tag_only = sorted(n for n in export_tagged if n not in ns_exports and n not in ns_s3)
if tag_only:
    locs = "; ".join(f"{n} ({export_tagged[n]})" for n in tag_only)
    add("FAIL", "docs-in-sync",
        "@export documented but NOT in NAMESPACE -- the object is silently "
        "unexported (roxygen won't export a bare-symbol block, or @keywords "
        "internal on the assignment overrode it; use a \"name\" string literal "
        "and re-run roxygenise()): " + locs)
else:
    add("ok", "docs-in-sync", "@export tags reconcile with NAMESPACE exports")

# --------------------------------- CHECK 4: man/ coverage of exports -----------
rd_alias = {}
for rd in glob.glob("man/*.Rd"):
    for al in re.findall(r"\\alias\{([^}]+)\}", open(rd, errors="replace").read()):
        rd_alias.setdefault(al, []).append(os.path.basename(rd))
undocumented = sorted(e for e in ns_exports if e not in rd_alias)
if undocumented:
    add("FAIL", "man-coverage", "Exported but NO man/*.Rd alias: " + ", ".join(undocumented))
else:
    add("ok", "man-coverage", f"every one of {len(ns_exports)} exports has a man/ page")
dup_alias = sorted(a for a, fs in rd_alias.items() if len(fs) > 1)
if dup_alias:
    add("WARN", "man-coverage", "alias documented in >1 Rd: " + ", ".join(dup_alias))

# --------------------------------- CHECK 5: hygiene ---------------------------
todo = []
for f in glob.glob("R/**/*.R", recursive=True):
    for i, ln in enumerate(open(f, errors="replace")):
        if re.search(r"\b(TODO|FIXME|XXX|HACK)\b", ln):
            todo.append(f"{f}:{i + 1}")
if todo:
    add("info", "hygiene", f"{len(todo)} TODO/FIXME/XXX marker(s) in R/ (first: {todo[0]})")
else:
    add("ok", "hygiene", "no TODO/FIXME/XXX markers in R/")

# ---------------------------------------------------------------- report ------
order = {"FAIL": 0, "WARN": 1, "info": 2, "ok": 3}
findings.sort(key=lambda x: order[x[0]])
nfail = sum(1 for s, _, _ in findings if s == "FAIL")
nwarn = sum(1 for s, _, _ in findings if s == "WARN")
print("=" * 72)
print(f"  mufflyaccess static QA  —  {len(files)} R/tests files, {len(ns_exports)} exports")
print("=" * 72)
tags = {"FAIL": "x FAIL", "WARN": "! WARN", "info": ". info", "ok": "  ok  "}
for sev, chk, msg in findings:
    print(f"{tags[sev]}  [{chk}] {msg}")
print("-" * 72)
print(f"  {nfail} FAIL, {nwarn} WARN")
sys.exit(1 if nfail else 0)
