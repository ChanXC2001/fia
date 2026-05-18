#!/usr/bin/env python3
"""Validate PITLINE Phase 3B SQLite runtime activation.

Phase 3B introduces a SQLite-backed loader that overlays the JSON shell.
This validator checks the artifacts and code paths exist:

* The bundled SQLite resource is in PITLINE/Resources/.
* SQLiteConnection.swift + SQLiteSnapshotLoader.swift exist.
* LocalRepository.loadSnapshot() actually calls applySQLiteOverlay.
* The bundled .sqlite has the expected season + race counts and the
  Miami reference race carries the current DataSeeds raceStartAt.
"""
from __future__ import annotations

import json
import pathlib
import sqlite3
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]
APP_DIR = ROOT / "PITLINE"
DATA_DIR = APP_DIR / "Data"
RESOURCES = APP_DIR / "Resources"
SQLITE_RESOURCE = RESOURCES / "PitlineArchive.sqlite"
MIAMI_SEED = ROOT / "DataSeeds" / "seasons" / "2026" / "races.json"


def expected_miami_race_start() -> str | None:
    try:
        races = json.loads(MIAMI_SEED.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    for race in races:
        if isinstance(race, dict) and race.get("id") == "2026-miami":
            return race.get("raceStartAt")
    return None


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    # 1. Source files exist
    sqlite_conn = DATA_DIR / "SQLiteConnection.swift"
    sqlite_loader = DATA_DIR / "SQLiteSnapshotLoader.swift"
    repository = DATA_DIR / "Repository.swift"
    add("source.SQLiteConnection.exists", sqlite_conn.is_file(),
        f"path={sqlite_conn.relative_to(ROOT)}")
    add("source.SQLiteSnapshotLoader.exists", sqlite_loader.is_file(),
        f"path={sqlite_loader.relative_to(ROOT)}")
    add("source.Repository.exists", repository.is_file(),
        f"path={repository.relative_to(ROOT)}")

    # 2. SQLite imported and called
    if sqlite_conn.is_file():
        body = sqlite_conn.read_text(encoding="utf-8")
        add("source.usesImportSQLite3",
            "import SQLite3" in body,
            "must use system SQLite3 module (no third-party deps)")
        add("source.opensReadOnly",
            "SQLITE_OPEN_READONLY" in body,
            "must open the archive read-only")
    if sqlite_loader.is_file():
        body = sqlite_loader.read_text(encoding="utf-8")
        add("loader.queriesSeasons",
            "FROM seasons" in body,
            "must query the seasons table")
        add("loader.queriesRaceWeekends",
            "FROM race_weekends" in body,
            "must query the race_weekends table")
        add("loader.queriesDriverStandings",
            "driver_season_standings" in body,
            "must query driver_season_standings")
        add("loader.queriesConstructorStandings",
            "constructor_season_standings" in body,
            "must query constructor_season_standings")
        add("loader.stripsYearPrefix",
            "stripYearPrefix" in body,
            "must strip 'YYYY-' prefix from race IDs to match JSON convention")
    if repository.is_file():
        body = repository.read_text(encoding="utf-8")
        add("repository.callsApplySQLiteOverlay",
            "applySQLiteOverlay" in body,
            "Repository must invoke the SQLite overlay step")
        add("repository.bundleLooksUpPitlineArchive",
            'forResource: "PitlineArchive"' in body and "withExtension: \"sqlite\"" in body,
            "Bundle must look up PitlineArchive.sqlite")

    # 3. Bundled SQLite resource present
    add("resource.PitlineArchive.exists",
        SQLITE_RESOURCE.is_file(),
        f"path={SQLITE_RESOURCE.relative_to(ROOT)}")
    if SQLITE_RESOURCE.is_file():
        size = SQLITE_RESOURCE.stat().st_size
        add("resource.PitlineArchive.nonEmpty",
            size > 100_000,
            f"size_bytes={size}")

    # 4. Database content sanity for the current season (2026)
    if SQLITE_RESOURCE.is_file():
        try:
            con = sqlite3.connect(SQLITE_RESOURCE)
            cur = con.cursor()
            cur.execute("SELECT COUNT(*) FROM seasons")
            seasons = cur.fetchone()[0]
            add("db.seasonsCount",
                seasons >= 7,
                f"seasons_in_db={seasons} (expected >= 7 for 2020-2026)")

            cur.execute("SELECT COUNT(*) FROM race_weekends WHERE year=2026")
            races_2026 = cur.fetchone()[0]
            add("db.races2026Count",
                races_2026 >= 22,
                f"race_weekends.year=2026 -> {races_2026}")

            cur.execute("""
                SELECT race_start_at FROM race_weekends
                WHERE year=2026 AND id='2026-miami'
            """)
            miami_row = cur.fetchone()
            expected_miami_start = expected_miami_race_start()
            add("db.miamiHasRaceStartAt",
                miami_row is not None and miami_row[0] == expected_miami_start,
                f"miami.race_start_at={miami_row[0] if miami_row else 'missing'} expected={expected_miami_start}")

            cur.execute("""
                SELECT COUNT(*) FROM driver_season_standings WHERE year=2026
            """)
            drivers_standing = cur.fetchone()[0]
            add("db.driverStandings2026",
                drivers_standing >= 20,
                f"driver_season_standings.year=2026 -> {drivers_standing}")

            cur.execute("""
                SELECT COUNT(*) FROM constructor_season_standings WHERE year=2026
            """)
            cons_standing = cur.fetchone()[0]
            add("db.constructorStandings2026",
                cons_standing >= 10,
                f"constructor_season_standings.year=2026 -> {cons_standing}")

            cur.execute("""
                SELECT COUNT(*)
                FROM race_weekends rw
                WHERE rw.status = 'done'
                    AND NOT EXISTS (
                        SELECT 1
                        FROM race_results rr
                        WHERE rr.race_weekend_id = rw.id
                    )
            """)
            done_races_without_results = cur.fetchone()[0]
            add("db.doneRacesHaveRaceResults",
                done_races_without_results == 0,
                f"completed race weekends missing race_results={done_races_without_results}")

            cur.execute("""
                SELECT COUNT(*) FROM driver_season_standings
                WHERE wins IS NULL OR podiums IS NULL
            """)
            driver_metric_nulls = cur.fetchone()[0]
            add("db.driverStandingMetricsPresent",
                driver_metric_nulls == 0,
                f"driver standings rows missing wins/podiums={driver_metric_nulls}")

            cur.execute("""
                SELECT COUNT(*) FROM constructor_season_standings
                WHERE wins IS NULL OR podiums IS NULL
            """)
            constructor_metric_nulls = cur.fetchone()[0]
            add("db.constructorStandingMetricsPresent",
                constructor_metric_nulls == 0,
                f"constructor standings rows missing wins/podiums={constructor_metric_nulls}")

            cur.execute("""
                WITH expected AS (
                    SELECT
                        rw.year AS year,
                        rr.driver_id AS driver_id,
                        SUM(CASE WHEN rr.classified_position = 1 THEN 1 ELSE 0 END) AS wins,
                        SUM(CASE WHEN rr.classified_position BETWEEN 1 AND 3 THEN 1 ELSE 0 END) AS podiums
                    FROM race_results rr
                    INNER JOIN race_weekends rw ON rw.id = rr.race_weekend_id
                    GROUP BY rw.year, rr.driver_id
                )
                SELECT COUNT(*)
                FROM driver_season_standings standings
                LEFT JOIN expected
                    ON expected.year = standings.year
                    AND expected.driver_id = standings.driver_id
                WHERE standings.wins != COALESCE(expected.wins, 0)
                    OR standings.podiums != COALESCE(expected.podiums, 0)
            """)
            driver_metric_mismatches = cur.fetchone()[0]
            add("db.driverStandingMetricsMatchRaceResults",
                driver_metric_mismatches == 0,
                f"driver standings wins/podiums mismatches={driver_metric_mismatches}")

            cur.execute("""
                WITH expected AS (
                    SELECT
                        rw.year AS year,
                        rr.team_id AS team_id,
                        SUM(CASE WHEN rr.classified_position = 1 THEN 1 ELSE 0 END) AS wins,
                        SUM(CASE WHEN rr.classified_position BETWEEN 1 AND 3 THEN 1 ELSE 0 END) AS podiums
                    FROM race_results rr
                    INNER JOIN race_weekends rw ON rw.id = rr.race_weekend_id
                    GROUP BY rw.year, rr.team_id
                )
                SELECT COUNT(*)
                FROM constructor_season_standings standings
                LEFT JOIN expected
                    ON expected.year = standings.year
                    AND expected.team_id = standings.team_id
                WHERE standings.wins != COALESCE(expected.wins, 0)
                    OR standings.podiums != COALESCE(expected.podiums, 0)
            """)
            constructor_metric_mismatches = cur.fetchone()[0]
            add("db.constructorStandingMetricsMatchRaceResults",
                constructor_metric_mismatches == 0,
                f"constructor standings wins/podiums mismatches={constructor_metric_mismatches}")
            con.close()
        except sqlite3.DatabaseError as exc:
            add("db.connectable", False, f"sqlite error: {exc}")

    # 5. JSON shell still bundled (Phase 3B preserves the fallback)
    json_shell = RESOURCES / "PitlineSnapshot.2026.json"
    add("resource.JSONShell.stillPresent",
        json_shell.is_file(),
        f"path={json_shell.relative_to(ROOT)}")

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    output = {
        "phase": "3B",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "sqliteIsPrimaryForHistoricalDomains": (
                "SQLite carries season + drivers + teams + races + sessions; "
                "JSON shell stays as the source for liveRace, user, widget "
                "templates, content cards, and quick actions."
            ),
            "noThirdPartyDeps": (
                "All SQLite access uses Apple's system SQLite3 module."
            ),
            "fallbackPreserved": (
                "If the SQLite resource is missing or fails to open, "
                "LocalRepository continues with the JSON-only path."
            ),
        },
        "issueCounts": {
            "blocker": len(blockers),
            "warning": 0,
        },
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
