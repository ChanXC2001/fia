#!/usr/bin/env python3
"""Phase 6A — Locked acceptance validator for the Season Globe.

Runs eight structural checks that pin the Phase 6A deliverable in place:

    1. PitlineSnapshot.2026.json — 22 races, every `timeZoneIdentifier`
       non-UTC.
    2. PitlineGeoCatalog.json — 22 circuits, contiguous rounds 1..22,
       every entry has all expected fields with sane ranges.
    3. DotGlobePoints.json — non-empty, schema 1, all [lat, lng] pairs
       inside valid Earth bounds.
    4. All six Globe Swift sources are present.
    5. WidgetsScreen.swift no longer contains the retired widget gallery
       types.
    6. RootShell.swift, Navigator.swift, AppHeader.swift have the new
       "更多" tab label.
    7. SphericalProjectionTests.swift exists and declares the four new
       test suites.
    8. Runbook + manifest co-exist.

Exit code is 0 on full pass, 1 on any failure. Designed for CI gating
the Phase 6A merge.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

# ANSI for terminal readability — disabled if not a tty.
class C:
    GREEN = "\033[32m" if sys.stdout.isatty() else ""
    RED = "\033[31m" if sys.stdout.isatty() else ""
    YELLOW = "\033[33m" if sys.stdout.isatty() else ""
    BOLD = "\033[1m" if sys.stdout.isatty() else ""
    RESET = "\033[0m" if sys.stdout.isatty() else ""


def ok(msg: str) -> None:
    print(f"  {C.GREEN}✓{C.RESET} {msg}")


def fail(msg: str) -> None:
    print(f"  {C.RED}✗{C.RESET} {msg}")


def warn(msg: str) -> None:
    print(f"  {C.YELLOW}~{C.RESET} {msg}")


def heading(msg: str) -> None:
    print(f"\n{C.BOLD}{msg}{C.RESET}")


# Check 1 — Snapshot timezones ------------------------------------------------

def check_snapshot_timezones() -> list[str]:
    heading("Check 1 · PitlineSnapshot.2026.json timezones")
    errs: list[str] = []
    path = REPO_ROOT / "PITLINE" / "Resources" / "PitlineSnapshot.2026.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    races = data.get("races", [])
    if len(races) != 22:
        errs.append(f"expected 22 races, found {len(races)}")
        fail(f"race count = {len(races)}")
    else:
        ok("race count = 22")
    bad = [r["id"] for r in races
           if r.get("timeZoneIdentifier") in (None, "", "UTC")]
    if bad:
        errs.append(f"{len(bad)} races still have UTC timezone: {bad[:5]}")
        fail(f"{len(bad)} race(s) with UTC/missing tz")
    else:
        ok("all 22 races have IANA timezones")
    return errs


# Check 2 — GeoCatalog --------------------------------------------------------

def check_geo_catalog() -> list[str]:
    heading("Check 2 · PitlineGeoCatalog.json")
    errs: list[str] = []
    path = REPO_ROOT / "PITLINE" / "Resources" / "PitlineGeoCatalog.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    circuits = data.get("circuits", {})
    if len(circuits) != 22:
        errs.append(f"expected 22 circuits, found {len(circuits)}")
        fail(f"circuit count = {len(circuits)}")
        return errs
    ok("circuit count = 22")

    rounds = sorted(c["round"] for c in circuits.values())
    if rounds != list(range(1, 23)):
        errs.append(f"rounds not contiguous 1..22: {rounds}")
        fail(f"rounds = {rounds}")
    else:
        ok("rounds 1..22 contiguous")

    required = {"round", "grandPrixNameZh", "grandPrixShortEn",
                "circuitNameZh", "circuitNameEn", "cityZh", "cityEn",
                "countryZh", "countryEn", "countryCode", "flagEmoji",
                "latitude", "longitude", "timeZoneIdentifier", "isSprint",
                "wikipediaPage"}
    missing_fields = 0
    for cid, entry in circuits.items():
        missing = required - set(entry.keys())
        if missing:
            errs.append(f"{cid} missing fields: {missing}")
            missing_fields += 1
        if not (-90 <= entry.get("latitude", 999) <= 90):
            errs.append(f"{cid} lat out of range: {entry.get('latitude')}")
        if not (-180 <= entry.get("longitude", 999) <= 180):
            errs.append(f"{cid} lng out of range: {entry.get('longitude')}")
        if entry.get("timeZoneIdentifier") in (None, "", "UTC"):
            errs.append(f"{cid} bad timezone")
    if missing_fields == 0:
        ok("every circuit has all 16 required fields")
    if not [e for e in errs if "out of range" in e]:
        ok("all lat/lng pairs in valid Earth bounds")

    r07 = next((c for c in circuits.values() if c["round"] == 7), None)
    r14 = next((c for c in circuits.values() if c["round"] == 14), None)
    if r07 and r07.get("grandPrixShortEn") != "Barcelona-Catalunya GP":
        errs.append(f"R07 should be Barcelona-Catalunya GP, got {r07.get('grandPrixShortEn')}")
        fail("R07 name mismatch")
    else:
        ok("R07 = Barcelona-Catalunya GP")
    if r14 and (r14.get("grandPrixShortEn") != "Spanish GP" or r14.get("circuitNameEn") != "Madring"):
        errs.append(f"R14 should be Spanish GP @ Madring, got {r14}")
        fail("R14 mismatch")
    else:
        ok("R14 = Spanish GP @ Madring")
    return errs


# Check 3 — Dot globe points --------------------------------------------------

def check_dot_globe() -> list[str]:
    heading("Check 3 · DotGlobePoints.json")
    errs: list[str] = []
    path = REPO_ROOT / "PITLINE" / "Resources" / "DotGlobePoints.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schemaVersion") != 1:
        errs.append(f"schemaVersion = {data.get('schemaVersion')}, want 1")
        fail("schemaVersion mismatch")
    else:
        ok("schemaVersion = 1")
    pts = data.get("points", [])
    if len(pts) < 1000:
        errs.append(f"only {len(pts)} dots, want ≥ 1000")
        fail(f"{len(pts)} dots (< 1000)")
    else:
        ok(f"{len(pts)} dots (≥ 1000)")

    bad = 0
    for pair in pts:
        if not (isinstance(pair, list) and len(pair) == 2):
            bad += 1; continue
        lat, lng = pair
        if not (-90 <= lat <= 90 and -180 <= lng <= 180):
            bad += 1
    if bad > 0:
        errs.append(f"{bad} points out of [-90,90]/[-180,180]")
        fail(f"{bad} invalid points")
    else:
        ok("all dot coordinates inside Earth bounds")

    # Phase 6A.13 — verify the land source is Natural Earth, not the legacy
    # hand-drawn polygons. The presence of `landSource` is mandatory in the
    # post-6A.13 schema.
    source = data.get("landSource")
    if source is None:
        errs.append("missing 'landSource' field — regenerate with --natural-earth")
        fail("landSource field missing (run Phase 6A.13 build)")
    elif not source.startswith("natural_earth"):
        errs.append(f"landSource is '{source}', expected to start with 'natural_earth'")
        fail(f"landSource = {source}")
    else:
        ok(f"landSource = {source}")
    return errs


# Check 4 — Swift source presence ---------------------------------------------

def check_swift_sources() -> list[str]:
    heading("Check 4 · Swift source files")
    errs: list[str] = []
    required = [
        "PITLINE/Models/GeoCatalog.swift",
        "PITLINE/Components/Visuals/Globe/SphericalProjection.swift",
        "PITLINE/Components/Visuals/Globe/GlobeViewport.swift",
        "PITLINE/Components/Visuals/Globe/DotGlobeData.swift",
        "PITLINE/Components/Visuals/Globe/GlobeRaceMarker.swift",
        "PITLINE/Components/Visuals/Globe/GlobeRendererView.swift",
        "PITLINE/Components/Visuals/Globe/GlobeInteractionPolicy.swift",
        "PITLINE/Features/Widgets/WidgetsScreen.swift",
        "PITLINE/Features/Widgets/SeasonGlobe/SeasonGlobeContainer.swift",
        "PITLINE/Features/Widgets/SeasonGlobe/SelectedRaceCard.swift",
        "PITLINE/Features/Widgets/SeasonGlobe/SeasonRaceStrip.swift",
        # Phase 6B
        "PITLINE/Features/Widgets/SeasonGlobe/MiniSeasonGlobe.swift",
        # Phase 6A.17
        "PITLINE/Components/Visuals/Globe/CanonicalTeamColor.swift",
        # Phase 6A.19
        "PITLINE/Features/Widgets/SeasonGlobe/ImmersiveGlobeSheet.swift",
    ]
    for rel in required:
        p = REPO_ROOT / rel
        if p.exists():
            ok(rel)
        else:
            errs.append(f"missing: {rel}")
            fail(f"missing: {rel}")
    return errs


# Check 5 — WidgetsScreen rewrite ---------------------------------------------

def check_widgets_screen_rewrite() -> list[str]:
    heading("Check 5 · WidgetsScreen retired widget gallery")
    errs: list[str] = []
    p = REPO_ROOT / "PITLINE" / "Features" / "Widgets" / "WidgetsScreen.swift"
    body = p.read_text(encoding="utf-8")
    forbidden = ["WidgetFeaturedHero", "WidgetTemplateShelf",
                 "WidgetPreferencePanel", "WidgetShelfData"]
    for t in forbidden:
        if t in body:
            errs.append(f"WidgetsScreen.swift still references retired type: {t}")
            fail(f"still contains: {t}")
        else:
            ok(f"no reference to {t}")
    if "SeasonGlobeContainer" not in body:
        errs.append("WidgetsScreen.swift does not embed SeasonGlobeContainer")
        fail("missing SeasonGlobeContainer composition")
    else:
        ok("hosts SeasonGlobeContainer")
    return errs


# Check 6 — Tab label ---------------------------------------------------------

def check_tab_label() -> list[str]:
    heading("Check 6 · Tab label changed to 更多")
    errs: list[str] = []
    for rel in ("PITLINE/Shell/RootShell.swift",
                "PITLINE/Shell/Navigator.swift",
                "PITLINE/Shell/AppHeader.swift"):
        body = (REPO_ROOT / rel).read_text(encoding="utf-8")
        if "\"小组件\"" in body:
            errs.append(f"{rel} still contains \"小组件\"")
            fail(f"{rel}: 旧标签未替换")
        else:
            ok(f"{rel}: 旧标签已移除")
    return errs


# Check 6b — Phase 6B cross-tab integration ----------------------------------

def check_schedule_mini_globe() -> list[str]:
    heading("Check 6B · MiniSeasonGlobe routing")
    errs: list[str] = []
    p = REPO_ROOT / "PITLINE" / "Features" / "Schedule" / "ScheduleScreen.swift"
    body = p.read_text(encoding="utf-8")
    if "MiniSeasonGlobe(" in body:
        errs.append("ScheduleScreen.swift still embeds MiniSeasonGlobe")
        fail("ScheduleScreen still hosts MiniSeasonGlobe")
    else:
        ok("ScheduleScreen leaves globe navigation to 更多")

    p2 = REPO_ROOT / "PITLINE" / "Components" / "Visuals" / "Globe" / "GlobeRendererView.swift"
    body2 = p2.read_text(encoding="utf-8")
    if "singleTapNavigate" not in body2:
        errs.append("GlobeRendererView lacks singleTapNavigate parameter")
        fail("singleTapNavigate not wired through")
    else:
        ok("GlobeRendererView exposes singleTapNavigate")
    if "paintRouteArcs" not in body2:
        errs.append("GlobeRendererView lacks paintRouteArcs (Phase 6A.16)")
        fail("route arcs not implemented")
    else:
        ok("GlobeRendererView paints route arcs")

    # Phase 6C — Dashboard also hosts MiniSeasonGlobe.
    p3 = REPO_ROOT / "PITLINE" / "Features" / "Dashboard" / "DashboardScreen.swift"
    body3 = p3.read_text(encoding="utf-8")
    if "MiniSeasonGlobe(" not in body3:
        errs.append("DashboardScreen.swift does not embed MiniSeasonGlobe (Phase 6C)")
        fail("missing MiniSeasonGlobe in DashboardScreen")
    else:
        ok("DashboardScreen hosts MiniSeasonGlobe (6C)")

    # Phase 6A.17 — Canonical team palette is present.
    p4 = REPO_ROOT / "PITLINE" / "Components" / "Visuals" / "Globe" / "CanonicalTeamColor.swift"
    if p4.exists() and "mercedes" in p4.read_text(encoding="utf-8"):
        ok("CanonicalTeamColor palette present (6A.17)")
    else:
        errs.append("CanonicalTeamColor missing or empty")
        fail("CanonicalTeamColor not wired")
    return errs


# Check 7 — Tests presence ----------------------------------------------------

def check_tests() -> list[str]:
    heading("Check 7 · Globe tests")
    errs: list[str] = []
    p = REPO_ROOT / "PITLINETests" / "SphericalProjectionTests.swift"
    if not p.exists():
        errs.append("missing PITLINETests/SphericalProjectionTests.swift")
        fail("missing test file")
        return errs
    body = p.read_text(encoding="utf-8")
    for suite in ("SphericalProjection", "GlobeViewport",
                  "GlobeRaceMarker", "GeoCatalog"):
        if f"@Suite(\"{suite}\")" in body:
            ok(f"suite present: {suite}")
        else:
            errs.append(f"missing @Suite declaration: {suite}")
            fail(f"missing suite: {suite}")

    p2 = REPO_ROOT / "PITLINETests" / "GlobeInteractionTests.swift"
    if not p2.exists():
        errs.append("missing PITLINETests/GlobeInteractionTests.swift")
        fail("missing GlobeInteractionTests.swift")
    else:
        body2 = p2.read_text(encoding="utf-8")
        for needle in ("selectOnly", "selectAndNavigate", "nearestMarkerId"):
            if needle in body2:
                ok(f"interaction test covers {needle}")
            else:
                errs.append(f"GlobeInteractionTests.swift lacks {needle}")
                fail(f"missing {needle} coverage")
    return errs


# Check 8 — Runbook + manifest ------------------------------------------------

def check_runbook_manifest() -> list[str]:
    heading("Check 8 · Runbook + manifest")
    errs: list[str] = []
    for rel in ("Docs/PITLINE_Phase6A_Globe_Runbook.md",
                "DataSeeds/phase6a_manifest.json"):
        if (REPO_ROOT / rel).exists():
            ok(rel)
        else:
            errs.append(f"missing: {rel}")
            fail(f"missing: {rel}")
    return errs


def main() -> int:
    all_errs: list[str] = []
    for fn in (check_snapshot_timezones, check_geo_catalog, check_dot_globe,
               check_swift_sources, check_widgets_screen_rewrite,
               check_tab_label, check_schedule_mini_globe,
               check_tests, check_runbook_manifest):
        all_errs.extend(fn())

    print()
    if all_errs:
        print(f"{C.RED}{C.BOLD}FAIL — {len(all_errs)} issue(s){C.RESET}")
        for e in all_errs:
            print(f"  · {e}")
        return 1
    print(f"{C.GREEN}{C.BOLD}PASS — Phase 6A acceptance criteria all green.{C.RESET}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
