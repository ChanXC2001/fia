#!/usr/bin/env python3
"""Validate PITLINE Phase 3C multi-season selector.

Phase 3C lets the user switch between any season present in the bundled
`PitlineArchive.sqlite`. This validator checks:

  * AppStore exposes selectedSeason / switchSeason / availableSeasons.
  * SeasonPicker.swift exists and ProfileScreen wires a sheet entry.
  * RootShell composes selectedSeason into its `.id()` so view rebuilds.
  * The bundled SQLite has every season the picker advertises and each
    season carries at least one race. Modern seasons from 1981 onward keep
    the old 15-race sanity floor; earlier Formula 1 calendars were shorter.
  * The 7-season screenshot matrix is in place under
    `DataSeeds/phase3c/screenshots/`.
"""
from __future__ import annotations

import json
import pathlib
import sqlite3
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_DIR = ROOT / "PITLINE"
DATA_DIR = APP_DIR / "Data"
PROFILE_DIR = APP_DIR / "Features" / "Profile"
SHELL_DIR = APP_DIR / "Shell"
RESOURCES = APP_DIR / "Resources"
SQLITE_RESOURCE = RESOURCES / "PitlineArchive.sqlite"
SCREENSHOTS = ROOT / "DataSeeds" / "phase3c" / "screenshots"


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    # 1. AppStore changes.
    repository = DATA_DIR / "Repository.swift"
    if repository.is_file():
        body = repository.read_text(encoding="utf-8")
        for needle, label in [
            ("var selectedSeason", "appStore.selectedSeason"),
            ("let availableSeasons", "appStore.availableSeasons"),
            ("func switchSeason", "appStore.switchSeason"),
            ("discoverAvailableSeasons", "repo.discoverAvailableSeasons"),
            ("targetYear: Int?", "repo.targetYear param"),
            ("PITLINE_INITIAL_SEASON", "dev env hook"),
        ]:
            add(label, needle in body, f"need '{needle}' in Repository.swift")
    else:
        add("repository.exists", False, str(repository))

    # 2. SeasonPicker UI exists.
    picker = PROFILE_DIR / "SeasonPicker.swift"
    add("ui.SeasonPicker.exists", picker.is_file(),
        f"path={picker.relative_to(ROOT)}")
    if picker.is_file():
        body = picker.read_text(encoding="utf-8")
        add("ui.SeasonPicker.callsSwitchSeason",
            "store.switchSeason" in body,
            "picker must invoke AppStore.switchSeason")
        add("ui.SeasonPicker.iteratesAvailableSeasons",
            "store.availableSeasons" in body,
            "picker must read availableSeasons")

    # 3. ProfileScreen wires the sheet.
    profile = PROFILE_DIR / "ProfileScreen.swift"
    if profile.is_file():
        body = profile.read_text(encoding="utf-8")
        add("ui.Profile.presentsSeasonPicker",
            "SeasonPickerSheet" in body and ".sheet" in body,
            "ProfileScreen must present SeasonPickerSheet via .sheet")
        add("ui.Profile.hasArchiveSection",
            "归档赛季" in body or "SeasonArchiveSection" in body,
            "ProfileScreen must show an archive-season entry row")
    else:
        add("profile.exists", False, str(profile))

    # 4. RootShell composes selectedSeason into its .id.
    shell = SHELL_DIR / "RootShell.swift"
    if shell.is_file():
        body = shell.read_text(encoding="utf-8")
        add("ui.RootShell.idIncludesSelectedSeason",
            "selectedSeason" in body and ".id(" in body,
            "RootShell .id() must depend on store.selectedSeason")
    else:
        add("rootShell.exists", False, str(shell))

    # 5. SQLite content sanity for the season picker.
    if SQLITE_RESOURCE.is_file():
        try:
            con = sqlite3.connect(SQLITE_RESOURCE)
            cur = con.cursor()
            cur.execute("SELECT year FROM seasons ORDER BY year DESC")
            years = [row[0] for row in cur.fetchall()]
            add("db.sevenOrMoreSeasons",
                len(years) >= 7,
                f"db_year_count={len(years)} years={years}")

            for year in years:
                cur.execute(
                    "SELECT COUNT(*) FROM race_weekends WHERE year=?",
                    (year,),
                )
                race_count = cur.fetchone()[0]
                expected_minimum = 15 if year >= 1981 else 1
                add(
                    f"db.season{year}.raceCount",
                    race_count >= expected_minimum,
                    f"year={year} races={race_count} expected_minimum={expected_minimum}",
                )
            con.close()
        except sqlite3.DatabaseError as exc:
            add("db.connectable", False, f"sqlite error: {exc}")
    else:
        add("db.exists", False, "PitlineArchive.sqlite missing")

    # 6. 7-season screenshot matrix.
    expected_screens = [
        "season_2020.jpg", "season_2021.jpg", "season_2022.jpg",
        "season_2023.jpg", "season_2024.jpg", "season_2025.jpg",
        "season_2026.jpg",
    ]
    if SCREENSHOTS.is_dir():
        for name in expected_screens:
            path = SCREENSHOTS / name
            add(f"screenshot.{name}",
                path.is_file(),
                f"path={path.relative_to(ROOT)}",
                severity="warning")
    else:
        add("screenshots.directoryExists", False,
            f"missing {SCREENSHOTS.relative_to(ROOT)}",
            severity="warning")

    # 7. Phase 3A test net knows about Phase 3C.
    multiseason_test = ROOT / "PITLINETests" / "MultiSeasonTests.swift"
    add("tests.MultiSeasonTests.exists",
        multiseason_test.is_file(),
        f"path={multiseason_test.relative_to(ROOT)}")
    if multiseason_test.is_file():
        body = multiseason_test.read_text(encoding="utf-8")
        for needle in ["switchSeasonReplacesData", "switchSeasonIgnoresUnknown",
                       "timezoneRenderingSurvivesSwap"]:
            add(f"tests.contains.{needle}",
                needle in body,
                f"need test {needle} in MultiSeasonTests")

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    output = {
        "phase": "3C",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "multiSeasonViaSQLite": (
                "AppStore.switchSeason rebuilds LocalRepository against the "
                "selected year of the bundled SQLite archive. The JSON shell "
                "(LiveRace, User, Widgets) stays constant across switches."
            ),
            "uiEntryPointKeptKlein": (
                "Profile -> sheet (decision-point #3 default). No global "
                "selector pollutes the tab bar."
            ),
            "rootRedrawOnSwitch": (
                "RootShell .id() composes (timezoneRevision, selectedSeason) "
                "so a season swap re-evaluates every time-rendering view."
            ),
            "developmentEnvHook": (
                "PITLINE_INITIAL_SEASON env var lets the season-matrix "
                "screenshot capture launch directly into any year."
            ),
        },
        "issueCounts": {
            "blocker": len(blockers),
            "warning": sum(1 for c in checks if c["status"] == "fail" and c["severity"] == "warning"),
        },
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
