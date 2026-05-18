#!/usr/bin/env python3
"""Validate PITLINE Phase 4B archive graph integration.

Phase 4B adds read-model queries that connect drivers, teams, seasons,
circuits, and race classifications through the bundled SQLite archive.
"""
from __future__ import annotations

import json
import pathlib
import sqlite3
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_DIR = ROOT / "PITLINE"
DATA_DIR = APP_DIR / "Data"
MODELS_DIR = APP_DIR / "Models"
RESOURCES = APP_DIR / "Resources"
TESTS_DIR = ROOT / "PITLINETests"
SQLITE_RESOURCE = RESOURCES / "PitlineArchive.sqlite"

EXPECTED_INDEXES = {
    "idx_race_results_driver",
    "idx_race_results_team",
    "idx_race_results_weekend_team",
    "idx_qualifying_results_driver",
    "idx_qualifying_results_team",
    "idx_sprint_results_driver",
    "idx_sprint_results_team",
    "idx_race_weekends_year_circuit",
}


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    models = MODELS_DIR / "ArchiveGraphModels.swift"
    store = DATA_DIR / "ArchiveGraphStore.swift"
    repository = DATA_DIR / "Repository.swift"
    tests = TESTS_DIR / "ArchiveGraphTests.swift"
    schema = ROOT / "Docs" / "PITLINE_Archive_Schema_v0.sql"

    add("source.ArchiveGraphModels.exists", models.is_file(), f"path={models.relative_to(ROOT)}")
    add("source.ArchiveGraphStore.exists", store.is_file(), f"path={store.relative_to(ROOT)}")
    add("source.Repository.exists", repository.is_file(), f"path={repository.relative_to(ROOT)}")
    add("tests.ArchiveGraphTests.exists", tests.is_file(), f"path={tests.relative_to(ROOT)}")
    add("schema.exists", schema.is_file(), f"path={schema.relative_to(ROOT)}")

    if models.is_file():
        body = models.read_text(encoding="utf-8")
        for needle in [
            "ArchiveDriverCareer",
            "ArchiveDriverSeason",
            "ArchiveTeamSeason",
            "ArchiveRaceClassification",
            "ArchiveCircuitHistory",
        ]:
            add(f"models.contains.{needle}", needle in body, f"need {needle}")

    if store.is_file():
        body = store.read_text(encoding="utf-8")
        for needle in [
            "func driverCareer",
            "func driverSeason",
            "func teamSeason",
            "func raceClassification",
            "func circuitHistory",
            "JOIN race_weekends",
            "JOIN drivers",
            "JOIN teams",
        ]:
            add(f"store.contains.{needle}", needle in body, f"need '{needle}'")

    if repository.is_file():
        body = repository.read_text(encoding="utf-8")
        for needle in [
            "func driverCareer(_ driverId: String)",
            "func driverSeason(driverId: String, year: Int)",
            "func teamSeason(teamId: String, year: Int)",
            "func raceClassification(year: Int, raceId: String)",
            "func circuitHistory(circuitId: String)",
            "ArchiveGraphStore(url:",
        ]:
            add(f"repository.contains.{needle}", needle in body, f"need '{needle}'")

    if schema.is_file():
        body = schema.read_text(encoding="utf-8")
        for index_name in EXPECTED_INDEXES:
            add(f"schema.index.{index_name}", index_name in body, f"need index {index_name}")

    add("resource.PitlineArchive.exists", SQLITE_RESOURCE.is_file(), f"path={SQLITE_RESOURCE.relative_to(ROOT)}")

    if SQLITE_RESOURCE.is_file():
        try:
            con = sqlite3.connect(SQLITE_RESOURCE)
            con.row_factory = sqlite3.Row
            cur = con.cursor()

            index_rows = cur.execute(
                "SELECT name FROM sqlite_master WHERE type = 'index'"
            ).fetchall()
            actual_indexes = {row["name"] for row in index_rows}
            for index_name in EXPECTED_INDEXES:
                add(
                    f"db.index.{index_name}",
                    index_name in actual_indexes,
                    f"index={index_name}",
                )

            hamilton_japan = cur.execute(
                """
                SELECT rr.classified_position,
                       rr.points,
                       rr.team_id,
                       t.display_name_en AS team_name,
                       rw.circuit_id
                FROM race_results rr
                JOIN race_weekends rw ON rw.id = rr.race_weekend_id
                JOIN teams t ON t.id = rr.team_id
                WHERE rw.year = 2026
                  AND rw.id = '2026-japan'
                  AND rr.driver_id = 'lewis-hamilton'
                """
            ).fetchone()
            add(
                "db.sample.hamilton2026JapanFerrariP6",
                hamilton_japan is not None
                and hamilton_japan["team_id"] == "ferrari"
                and hamilton_japan["classified_position"] == 6
                and float(hamilton_japan["points"]) == 8,
                f"row={dict(hamilton_japan) if hamilton_japan else None}",
            )

            ferrari = cur.execute(
                """
                SELECT position, points
                FROM constructor_season_standings
                WHERE year = 2026 AND team_id = 'ferrari'
                """
            ).fetchone()
            add(
                "db.sample.ferrari2026Standing",
                ferrari is not None and ferrari["position"] == 2,
                f"row={dict(ferrari) if ferrari else None}",
            )

            suzuka_count = cur.execute(
                """
                SELECT COUNT(*)
                FROM race_weekends
                WHERE circuit_id = 'suzuka-circuit'
                """
            ).fetchone()[0]
            add(
                "db.sample.suzukaHistoryDepth",
                suzuka_count >= 5,
                f"suzuka_race_weekends={suzuka_count}",
            )

            japan_winner = cur.execute(
                """
                SELECT rr.driver_id, rr.team_id
                FROM race_results rr
                JOIN race_weekends rw ON rw.id = rr.race_weekend_id
                WHERE rw.year = 2026
                  AND rw.id = '2026-japan'
                  AND rr.classified_position = 1
                """
            ).fetchone()
            add(
                "db.sample.japan2026Winner",
                japan_winner is not None
                and japan_winner["driver_id"] == "kimi-antonelli"
                and japan_winner["team_id"] == "mercedes",
                f"row={dict(japan_winner) if japan_winner else None}",
            )

            con.close()
        except sqlite3.DatabaseError as exc:
            add("db.connectable", False, f"sqlite error: {exc}")

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    output = {
        "phase": "4B",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "archiveGraphReadModel": (
                "Repository now exposes driver, team, race, and circuit graph "
                "queries backed by the bundled SQLite archive."
            ),
            "localFirst": (
                "Phase 4B remains offline deterministic; external data fetching "
                "belongs to enrichment scripts, not app runtime."
            ),
            "uiBoundary": (
                "No new screen is required for this phase. UI can consume these "
                "queries in the next phase without changing the archive schema."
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
