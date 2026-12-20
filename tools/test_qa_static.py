#!/usr/bin/env python3
"""Regression suite for tools/qa_static.py.

Makes the qa_static.py validation reproducible instead of a one-off report. It
builds an ISOLATED fixture from the real repository inputs in a temp directory
(production files are never touched), injects one representative defect at a
time, runs qa_static.py against the copy, and asserts the finding.

What this proves, and what it does NOT:
  * It exercises the EIGHT defect classes qa_static.py is designed to catch,
    plus a clean negative control and two false-positive probes. Passing shows
    the tool covers those eight constructed classes and is clean on an
    unmodified tree -- NOT a general detection-accuracy rate over unknown
    defects.
  * The STRING-LITERAL probe (FP2) asserts a KNOWN false positive: a `pkg::`
    inside a string is flagged because the check (like CI's own deps-declared
    job) matches by regex, not by parsing R. The test pins that behaviour so a
    future change to it is noticed; it is not a bug to be "fixed" here.

No R runtime required. Run standalone:   python3 tools/test_qa_static.py
Exit status is non-zero if any case fails.
"""
import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOL = os.path.join(ROOT, "tools", "qa_static.py")
API = os.path.join("tests", "testthat", "api-surface.txt")
# A real R file we append defects to (exists, is scanned by every check path).
RFILE = os.path.join("R", "urps_state_alloc.R")

results = []  # (name, ok, detail)


def build_fixture(dst):
    """Copy exactly the inputs qa_static.py reads into an isolated fixture."""
    os.makedirs(os.path.join(dst, "tools"))
    shutil.copy(TOOL, os.path.join(dst, "tools", "qa_static.py"))
    for f in ("NAMESPACE", "DESCRIPTION"):
        shutil.copy(os.path.join(ROOT, f), os.path.join(dst, f))
    for d in ("R", "man", "tests"):
        shutil.copytree(os.path.join(ROOT, d), os.path.join(dst, d))


def run(fixture):
    """Run the fixture's own qa_static.py; return (exit_code, stdout)."""
    p = subprocess.run([sys.executable, os.path.join(fixture, "tools", "qa_static.py")],
                       capture_output=True, text=True)
    return p.returncode, p.stdout


def ns_exports():
    ns = open(os.path.join(ROOT, "NAMESPACE")).read()
    return sorted(re.findall(r"^export\(([^)]+)\)", ns, re.M))


def real_api_entries(fixture):
    return [l.strip() for l in open(os.path.join(fixture, API))
            if l.strip() and not l.startswith("#")]


def check(name, condition, detail=""):
    results.append((name, bool(condition), detail))


def case(name, mutate, assertion):
    """Build a fresh fixture, mutate it, run, and assert on (code, out)."""
    with tempfile.TemporaryDirectory() as tmp:
        fx = os.path.join(tmp, "fx")
        build_fixture(fx)
        mutate(fx)
        code, out = run(fx)
        ok, detail = assertion(code, out)
        check(name, ok, detail)


def append(fx, relpath, text):
    with open(os.path.join(fx, relpath), "a") as fh:
        fh.write(text)


def has(out, *subs):
    return all(s in out for s in subs)


# ---------------------------------------------------------------- the cases ---
def negative_control(code, out):
    # Clean copy: no FAIL-level finding, exit 0. (Does NOT assert a WARN count,
    # so it stays valid whether or not the two version constants are present.)
    return (code == 0 and "  0 FAIL" in out), out.strip().splitlines()[-1]


def main():
    EXP = ns_exports()[0]  # a real export, used by the man/api-surface cases

    # Negative control ---------------------------------------------------------
    case("neg-control (clean -> no FAIL, exit 0)", lambda fx: None, negative_control)

    # D1 deps-declared: undeclared pkg via `::` in real code -------------------
    case("D1 deps-declared",
         lambda fx: append(fx, RFILE, "\nzzz <- function() zzzfakepkgreg::foo()\n"),
         lambda c, o: (c == 1 and has(o, "FAIL", "deps-declared", "zzzfakepkgreg"), "detected"))

    # D2 api-surface: entry present that is not exported -----------------------
    case("D2 api-surface EXTRA",
         lambda fx: append(fx, API, "zzz_phantom_reg\n"),
         lambda c, o: (c == 1 and has(o, "FAIL", "api-surface", "NOT exported", "zzz_phantom_reg"),
                       "detected"))

    # D3 api-surface: duplicate of a REAL export (not a comment line) ----------
    case("D3 api-surface DUPLICATE",
         lambda fx: append(fx, API, EXP + "\n"),
         lambda c, o: (c == 1 and has(o, "FAIL", "Duplicate", EXP), "detected: " + EXP))

    # D4 api-surface: set still equal, order broken -> sort WARN ---------------
    def swap(fx):
        p = os.path.join(fx, API)
        L = open(p).read().splitlines()
        for i in range(len(L) - 1):
            if L[i] and L[i + 1] and not L[i].startswith("#"):
                L[i], L[i + 1] = L[i + 1], L[i]
                break
        open(p, "w").write("\n".join(L) + "\n")
    case("D4 api-surface SORT",
         swap,
         lambda c, o: (has(o, "WARN", "api-surface", "sort order"), "detected"))

    # D5 docs-in-sync: new bare-symbol @export (mirrors the real defect) -------
    case("D5 docs-in-sync (@export not exported)",
         lambda fx: append(fx, RFILE, "\n#' @export\nzzz_fake_reg_const\n"),
         lambda c, o: (c == 1 and has(o, "FAIL", "docs-in-sync", "zzz_fake_reg_const"),
                       "detected + gates"))

    # D6 man-coverage: export loses its man alias ------------------------------
    def drop_man(fx):
        mandir = os.path.join(fx, "man")
        for rd in os.listdir(mandir):
            txt = open(os.path.join(mandir, rd)).read()
            if re.search(r"\\alias\{" + re.escape(EXP) + r"\}", txt):
                os.remove(os.path.join(mandir, rd))
    case("D6 man-coverage MISSING",
         drop_man,
         lambda c, o: (c == 1 and has(o, "FAIL", "man-coverage", EXP), "detected: " + EXP))

    # D7 man-coverage: duplicate alias across Rd files -------------------------
    def dup_alias(fx):
        mandir = os.path.join(fx, "man")
        others = [f for f in os.listdir(mandir)
                  if f.endswith(".Rd") and f != EXP + ".Rd"]
        append(fx, os.path.join("man", others[0]), "\\alias{" + EXP + "}\n")
    case("D7 man-coverage DUP alias",
         dup_alias,
         lambda c, o: (has(o, "WARN", "man-coverage", ">1 Rd", EXP), "detected: " + EXP))

    # D8 hygiene: TODO marker --------------------------------------------------
    case("D8 hygiene (TODO)",
         lambda fx: append(fx, RFILE, "\n# TODO: regression marker\n"),
         lambda c, o: (has(o, "hygiene", "TODO"), "detected"))

    # FP1 deps-declared: `::` only in a COMMENT must be ignored (TN) -----------
    case("FP1 deps comment ignored (true negative)",
         lambda fx: append(fx, RFILE, "\n# zzzfp1pkgreg::ignored_in_comment()\n"),
         lambda c, o: ("zzzfp1pkgreg" not in o, "correctly not flagged"))

    # FP2 deps-declared: `::` in a STRING literal IS flagged (known limitation)-
    case("FP2 deps string-literal flagged (known FP, shared with CI)",
         lambda fx: append(fx, RFILE, '\nm <- "see zzzfp2pkgreg::bar"\n'),
         lambda c, o: (has(o, "FAIL", "zzzfp2pkgreg"), "flagged as documented"))

    # ---------------------------------------------------------------- report --
    width = max(len(n) for n, _, _ in results)
    print("=" * (width + 20))
    print("  qa_static.py regression suite")
    print("=" * (width + 20))
    npass = 0
    for name, ok, detail in results:
        print(f"  {'PASS' if ok else 'FAIL'}  {name.ljust(width)}  {detail}")
        npass += ok
    print("-" * (width + 20))
    print(f"  {npass}/{len(results)} passed")
    sys.exit(0 if npass == len(results) else 1)


if __name__ == "__main__":
    main()
