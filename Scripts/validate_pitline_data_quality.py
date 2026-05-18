#!/usr/bin/env python3
"""Validate PITLINE archive and generated app snapshots before app integration.

Phase 1E is a data quality gate. It checks the local SQLite archive and the
generated PitlineSnapshot JSON without touching app runtime resources.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sqlite3
from dataclasses import dataclass, asdict
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DB = ROOT / "DataSeeds" / "build" / "PitlineArchive.seed.sqlite"
DEFAULT_BUILD_DIR = ROOT / "DataSeeds" / "build"

SNAPSHOT_TOP_KEYS = {
    "source",
    "user",
    "season",
    "teams",
    "drivers",
    "races",
    "quickActions",
    "quickActionPanels",
    "contentCards",
    "widgetTemplates",
    "widgetThemes",
    "liveRace",
}

RACE_STATUSES = {"next", "upcoming", "done", "live"}
SESSION_STATUSES = {"done", "soon", "live", "idle"}
SESSION_TYPES = {"FP1", "FP2", "FP3", "SQ", "SPR", "SPRINT", "Q", "RACE"}
RACE_POINTS_BY_POSITION = {
    1: 25,
    2: 18,
    3: 15,
    4: 12,
    5: 10,
    6: 8,
    7: 6,
    8: 4,
    9: 2,
    10: 1,
}
NON_STANDARD_RACE_POINTS_RACES = {
    "2021-belgium",
}
CONSTRUCTOR_POINTS_ADJUSTMENTS = {
    (2020, "racing-point"): -15.0,
}


@dataclass
class Issue:
    severity: str
    code: str
    message: str
    context: dict[str, Any]


def now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def parse_datetime(value: str | None) -> dt.datetime | None:
    if not value:
        return None
    try:
        return dt.datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(dt.timezone.utc)
    except ValueError:
        try:
            date_value = dt.date.fromisoformat(value[:10])
            return dt.datetime(date_value.year, date_value.month, date_value.day, tzinfo=dt.timezone.utc)
        except ValueError:
            return None


def row_dicts(cursor: sqlite3.Cursor, sql: str, params: tuple[Any, ...] = ()) -> list[dict[str, Any]]:
    return [dict(row) for row in cursor.execute(sql, params).fetchall()]


def scalar(cursor: sqlite3.Cursor, sql: str, params: tuple[Any, ...] = ()) -> Any:
    return cursor.execute(sql, params).fetchone()[0]


def add_issue(issues: list[Issue], severity: str, code: str, message: str, **context: Any) -> None:
    issues.append(Issue(severity=severity, code=code, message=message, context=context))


def load_snapshot(path: Path, issues: list[Issue]) -> dict[str, Any]:
    if not path.exists():
        add_issue(issues, "blocker", "snapshot_missing", "Generated snapshot file is missing.", path=str(path.relative_to(ROOT)))
        return {}
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        add_issue(issues, "blocker", "snapshot_json_invalid", "Generated snapshot is not valid JSON.", path=str(path.relative_to(ROOT)), error=str(error))
        return {}


def validate_archive(cursor: sqlite3.Cursor, year: int, issues: list[Issue]) -> dict[str, Any]:
    metrics: dict[str, Any] = {}

    foreign_key_errors = [tuple(row) for row in cursor.execute("PRAGMA foreign_key_check").fetchall()]
    metrics["foreignKeyErrors"] = len(foreign_key_errors)
    if foreign_key_errors:
        add_issue(issues, "blocker", "sqlite_foreign_key_errors", "SQLite archive has foreign key errors.", errors=foreign_key_errors[:20])

    tables = [
        "data_sources",
        "drivers",
        "teams",
        "circuits",
        "seasons",
        "race_weekends",
        "race_sessions",
        "race_results",
        "qualifying_results",
        "sprint_results",
        "driver_season_standings",
        "constructor_season_standings",
    ]
    metrics["tableCounts"] = {table: scalar(cursor, f"SELECT COUNT(*) FROM {table}") for table in tables}

    season = row_dicts(cursor, "SELECT * FROM seasons WHERE year = ?", (year,))
    if not season:
        add_issue(issues, "blocker", "season_missing", "Requested season is missing from SQLite archive.", year=year)
        return metrics
    season_row = season[0]
    metrics["season"] = season_row

    race_count = scalar(cursor, "SELECT COUNT(*) FROM race_weekends WHERE year = ?", (year,))
    session_count = scalar(
        cursor,
        """
        SELECT COUNT(*)
        FROM race_sessions rs
        JOIN race_weekends rw ON rw.id = rs.race_weekend_id
        WHERE rw.year = ?
        """,
        (year,),
    )
    status_counts = row_dicts(cursor, "SELECT status, COUNT(*) AS count FROM race_weekends WHERE year = ? GROUP BY status ORDER BY status", (year,))
    session_type_counts = row_dicts(
        cursor,
        """
        SELECT rs.session_type, COUNT(*) AS count
        FROM race_sessions rs
        JOIN race_weekends rw ON rw.id = rs.race_weekend_id
        WHERE rw.year = ?
        GROUP BY rs.session_type
        ORDER BY rs.session_type
        """,
        (year,),
    )
    metrics["raceWeekendCount"] = race_count
    metrics["raceSessionCount"] = session_count
    metrics["raceStatusCounts"] = status_counts
    metrics["sessionTypeCounts"] = session_type_counts

    if season_row["total_rounds"] != race_count:
        add_issue(
            issues,
            "blocker",
            "season_total_rounds_mismatch",
            "Season totalRounds does not match race_weekends count.",
            seasonTotalRounds=season_row["total_rounds"],
            raceWeekendCount=race_count,
        )

    next_count = scalar(cursor, "SELECT COUNT(*) FROM race_weekends WHERE year = ? AND status = 'next'", (year,))
    live_count = scalar(cursor, "SELECT COUNT(*) FROM race_weekends WHERE year = ? AND status = 'live'", (year,))
    if year == 2026 and next_count + live_count != 1:
        add_issue(issues, "blocker", "current_season_next_race_missing", "Current season should have exactly one next/live race.", nextCount=next_count, liveCount=live_count)

    unknown_statuses = row_dicts(cursor, "SELECT id, status FROM race_weekends WHERE year = ? AND status NOT IN ('next','upcoming','done','live')", (year,))
    if unknown_statuses:
        add_issue(issues, "blocker", "race_status_unknown", "Race weekend contains unsupported status values.", rows=unknown_statuses[:20])

    unknown_session_statuses = row_dicts(
        cursor,
        """
        SELECT rs.id, rs.status
        FROM race_sessions rs
        JOIN race_weekends rw ON rw.id = rs.race_weekend_id
        WHERE rw.year = ? AND rs.status NOT IN ('done','soon','live','idle')
        """,
        (year,),
    )
    if unknown_session_statuses:
        add_issue(issues, "blocker", "session_status_unknown", "Race session contains unsupported status values.", rows=unknown_session_statuses[:20])

    unknown_session_types = row_dicts(
        cursor,
        """
        SELECT rs.id, rs.session_type
        FROM race_sessions rs
        JOIN race_weekends rw ON rw.id = rs.race_weekend_id
        WHERE rw.year = ? AND rs.session_type NOT IN ('FP1','FP2','FP3','SQ','SPR','SPRINT','Q','RACE')
        """,
        (year,),
    )
    if unknown_session_types:
        add_issue(issues, "warning", "session_type_unknown", "Race session contains a type not yet mapped to app UI.", rows=unknown_session_types[:20])

    missing_race_session = row_dicts(
        cursor,
        """
        SELECT rw.id
        FROM race_weekends rw
        LEFT JOIN race_sessions rs ON rs.race_weekend_id = rw.id AND rs.session_type = 'RACE'
        WHERE rw.year = ? AND rs.id IS NULL
        ORDER BY rw.round
        """,
        (year,),
    )
    if missing_race_session:
        add_issue(issues, "blocker", "race_session_missing_race", "One or more race weekends are missing a RACE session.", rows=missing_race_session[:20])

    thin_session_weekends = row_dicts(
        cursor,
        """
        SELECT rw.id, COUNT(rs.id) AS sessions
        FROM race_weekends rw
        LEFT JOIN race_sessions rs ON rs.race_weekend_id = rw.id
        WHERE rw.year = ?
        GROUP BY rw.id
        HAVING sessions < 4
        ORDER BY rw.round
        """,
        (year,),
    )
    if thin_session_weekends:
        add_issue(issues, "warning", "race_weekend_few_sessions", "Race weekend has fewer than four sessions.", rows=thin_session_weekends[:20])

    missing_circuit_facts = row_dicts(
        cursor,
        """
        SELECT id, display_name_en
        FROM circuits
        WHERE length_km IS NULL OR race_laps IS NULL OR race_distance_km IS NULL
        ORDER BY id
        """,
    )
    metrics["circuitsMissingCoreFacts"] = len(missing_circuit_facts)
    if missing_circuit_facts:
        add_issue(issues, "warning", "circuit_core_facts_missing", "One or more circuits are missing length/laps/race distance.", rows=missing_circuit_facts[:20])

    resultless_done = row_dicts(
        cursor,
        """
        SELECT rw.id
        FROM race_weekends rw
        LEFT JOIN race_results rr ON rr.race_weekend_id = rw.id
        LEFT JOIN race_sessions rs ON rs.race_weekend_id = rw.id AND rs.session_type = 'RACE'
        LEFT JOIN openf1_session_results openf1_result ON openf1_result.race_session_id = rs.id
        WHERE rw.year = ? AND rw.status = 'done'
        GROUP BY rw.id
        HAVING COUNT(rr.id) = 0 AND COUNT(openf1_result.id) = 0
        ORDER BY rw.round
        """,
        (year,),
    )
    if resultless_done:
        add_issue(
            issues,
            "blocker",
            "done_race_without_results",
            "Done race has neither Formula1.com race results nor OpenF1 session results.",
            rows=resultless_done,
        )

    future_with_results = row_dicts(
        cursor,
        """
        SELECT rw.id,
               COUNT(DISTINCT rr.id) AS raceResults,
               COUNT(DISTINCT openf1_result.id) AS openf1Results
        FROM race_weekends rw
        LEFT JOIN race_results rr ON rr.race_weekend_id = rw.id
        LEFT JOIN race_sessions rs ON rs.race_weekend_id = rw.id AND rs.session_type = 'RACE'
        LEFT JOIN openf1_session_results openf1_result ON openf1_result.race_session_id = rs.id
        WHERE rw.year = ? AND rw.status IN ('next', 'upcoming')
        GROUP BY rw.id
        HAVING COUNT(DISTINCT rr.id) > 0 OR COUNT(DISTINCT openf1_result.id) > 0
        ORDER BY rw.round
        """,
        (year,),
    )
    if future_with_results:
        add_issue(issues, "warning", "future_race_has_results", "Future race unexpectedly has race results.", rows=future_with_results[:20])

    if year >= 2020:
        race_point_mismatches = row_dicts(
            cursor,
            """
            SELECT rw.id AS raceWeekendId,
                   rr.driver_id AS driverId,
                   rr.classified_position AS classifiedPosition,
                   rr.fastest_lap_rank AS fastestLapRank,
                   rr.points AS actualPoints
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            WHERE rw.year = ?
              AND rr.classified_position BETWEEN 1 AND 10
            ORDER BY rw.round, rr.classified_position
            """,
            (year,),
        )
        invalid_race_points: list[dict[str, Any]] = []
        for row in race_point_mismatches:
            if row["raceWeekendId"] in NON_STANDARD_RACE_POINTS_RACES:
                continue
            expected = float(RACE_POINTS_BY_POSITION.get(row["classifiedPosition"], 0))
            if 2019 <= year <= 2024 and row["classifiedPosition"] <= 10 and row["fastestLapRank"] == 1:
                expected += 1
            if abs(float(row["actualPoints"] or 0) - expected) > 0.001:
                invalid = dict(row)
                invalid["expectedPoints"] = expected
                invalid_race_points.append(invalid)
        if invalid_race_points:
            add_issue(
                issues,
                "blocker",
                "race_result_points_mismatch",
                "Race result points do not match the modern F1 scoring model.",
                rows=invalid_race_points[:20],
            )

        driver_points_mismatches = row_dicts(
            cursor,
            """
            WITH race_points AS (
                SELECT rw.year, rr.driver_id, SUM(rr.points) AS points
                FROM race_results rr
                JOIN race_weekends rw ON rw.id = rr.race_weekend_id
                WHERE rw.year = ?
                GROUP BY rw.year, rr.driver_id
            ),
            sprint_points AS (
                SELECT rw.year, sr.driver_id, SUM(sr.points) AS points
                FROM sprint_results sr
                JOIN race_weekends rw ON rw.id = sr.race_weekend_id
                WHERE rw.year = ?
                GROUP BY rw.year, sr.driver_id
            )
            SELECT ds.year,
                   ds.driver_id AS driverId,
                   ds.points AS standingPoints,
                   ROUND(COALESCE(rp.points, 0) + COALESCE(sp.points, 0), 3) AS resultPoints
            FROM driver_season_standings ds
            LEFT JOIN race_points rp ON rp.year = ds.year AND rp.driver_id = ds.driver_id
            LEFT JOIN sprint_points sp ON sp.year = ds.year AND sp.driver_id = ds.driver_id
            WHERE ds.year = ?
              AND ABS(ds.points - ROUND(COALESCE(rp.points, 0) + COALESCE(sp.points, 0), 3)) > 0.001
            ORDER BY ds.position
            """,
            (year, year, year),
        )
        if driver_points_mismatches:
            add_issue(
                issues,
                "blocker",
                "driver_standing_points_mismatch",
                "Driver standing points do not match race plus sprint result points.",
                rows=driver_points_mismatches[:20],
            )

        constructor_points_rows = row_dicts(
            cursor,
            """
            WITH race_points AS (
                SELECT rw.year, rr.team_id, SUM(rr.points) AS points
                FROM race_results rr
                JOIN race_weekends rw ON rw.id = rr.race_weekend_id
                WHERE rw.year = ?
                GROUP BY rw.year, rr.team_id
            ),
            sprint_points AS (
                SELECT rw.year, sr.team_id, SUM(sr.points) AS points
                FROM sprint_results sr
                JOIN race_weekends rw ON rw.id = sr.race_weekend_id
                WHERE rw.year = ?
                GROUP BY rw.year, sr.team_id
            )
            SELECT cs.year,
                   cs.team_id AS teamId,
                   cs.points AS standingPoints,
                   ROUND(COALESCE(rp.points, 0) + COALESCE(sp.points, 0), 3) AS resultPoints
            FROM constructor_season_standings cs
            LEFT JOIN race_points rp ON rp.year = cs.year AND rp.team_id = cs.team_id
            LEFT JOIN sprint_points sp ON sp.year = cs.year AND sp.team_id = cs.team_id
            WHERE cs.year = ?
            ORDER BY cs.position
            """,
            (year, year, year),
        )
        constructor_points_mismatches: list[dict[str, Any]] = []
        for row in constructor_points_rows:
            adjustment = CONSTRUCTOR_POINTS_ADJUSTMENTS.get((row["year"], row["teamId"]), 0.0)
            expected = float(row["resultPoints"] or 0) + adjustment
            if abs(float(row["standingPoints"] or 0) - expected) > 0.001:
                invalid = dict(row)
                invalid["expectedStandingPoints"] = expected
                invalid["knownAdjustment"] = adjustment
                constructor_points_mismatches.append(invalid)
        if constructor_points_mismatches:
            add_issue(
                issues,
                "blocker",
                "constructor_standing_points_mismatch",
                "Constructor standing points do not match race plus sprint result points after known penalties.",
                rows=constructor_points_mismatches[:20],
            )

    source_missing_url = row_dicts(cursor, "SELECT id FROM data_sources WHERE url IS NULL OR url = '' ORDER BY id LIMIT 20")
    metrics["dataSourcesMissingUrl"] = scalar(cursor, "SELECT COUNT(*) FROM data_sources WHERE url IS NULL OR url = ''")
    if source_missing_url:
        add_issue(issues, "info", "data_source_url_missing", "Some data source records do not have URLs.", rows=source_missing_url)

    return metrics


def validate_snapshot(snapshot: dict[str, Any], year: int, issues: list[Issue]) -> dict[str, Any]:
    metrics: dict[str, Any] = {}
    if not snapshot:
        return metrics

    missing_keys = sorted(SNAPSHOT_TOP_KEYS - set(snapshot.keys()))
    extra_keys = sorted(set(snapshot.keys()) - SNAPSHOT_TOP_KEYS)
    if missing_keys:
        add_issue(issues, "blocker", "snapshot_top_level_keys_missing", "Snapshot is missing top-level keys required by PitlineSnapshot.", keys=missing_keys)
    if extra_keys:
        add_issue(issues, "warning", "snapshot_top_level_keys_extra", "Snapshot contains unexpected top-level keys.", keys=extra_keys)

    metrics["snapshotCounts"] = {
        "teams": len(snapshot.get("teams", [])),
        "drivers": len(snapshot.get("drivers", [])),
        "races": len(snapshot.get("races", [])),
        "sourceLinks": len(snapshot.get("source", {}).get("links", [])),
    }

    season = snapshot.get("season", {})
    if season.get("year") != year:
        add_issue(issues, "blocker", "snapshot_season_year_mismatch", "Snapshot season year does not match requested year.", expected=year, actual=season.get("year"))
    if season.get("totalRounds") != len(snapshot.get("races", [])):
        add_issue(issues, "blocker", "snapshot_total_rounds_mismatch", "Snapshot totalRounds does not match races count.", totalRounds=season.get("totalRounds"), races=len(snapshot.get("races", [])))

    team_ids = {team.get("id") for team in snapshot.get("teams", [])}
    driver_ids = {driver.get("id") for driver in snapshot.get("drivers", [])}
    race_ids = {race.get("id") for race in snapshot.get("races", [])}

    for driver in snapshot.get("drivers", []):
        if driver.get("teamId") not in team_ids:
            add_issue(issues, "blocker", "snapshot_driver_team_missing", "Driver references a team not present in snapshot teams.", driverId=driver.get("id"), teamId=driver.get("teamId"))
        if not driver.get("name") or not driver.get("latinName") or not driver.get("code"):
            add_issue(issues, "warning", "snapshot_driver_display_incomplete", "Driver is missing display name, latinName, or code.", driverId=driver.get("id"))

    for race in snapshot.get("races", []):
        if race.get("status") not in RACE_STATUSES:
            add_issue(issues, "blocker", "snapshot_race_status_unknown", "Snapshot race contains unsupported status.", raceId=race.get("id"), status=race.get("status"))
        if not race.get("raceStartAt"):
            add_issue(issues, "blocker", "snapshot_race_start_missing", "Race is missing raceStartAt.", raceId=race.get("id"))
        elif parse_datetime(race.get("raceStartAt", {}).get("iso8601") if isinstance(race.get("raceStartAt"), dict) else race.get("raceStartAt")) is None:
            add_issue(issues, "blocker", "snapshot_race_start_invalid", "Race has invalid raceStartAt.", raceId=race.get("id"), value=race.get("raceStartAt"))
        if not race.get("sessions"):
            add_issue(issues, "blocker", "snapshot_race_sessions_missing", "Race has no sessions.", raceId=race.get("id"))
        if not any(session.get("type") == "RACE" for session in race.get("sessions", [])):
            add_issue(issues, "blocker", "snapshot_race_session_missing_race", "Race has no RACE session in snapshot.", raceId=race.get("id"))
        for session in race.get("sessions", []):
            if session.get("type") not in SESSION_TYPES:
                add_issue(issues, "warning", "snapshot_session_type_unknown", "Snapshot session type is not currently mapped.", raceId=race.get("id"), sessionType=session.get("type"))
            if session.get("status") not in SESSION_STATUSES:
                add_issue(issues, "blocker", "snapshot_session_status_unknown", "Snapshot session status is unsupported.", raceId=race.get("id"), status=session.get("status"))

    next_like = [race for race in snapshot.get("races", []) if race.get("status") in {"next", "live"}]
    if year == 2026 and len(next_like) != 1:
        add_issue(issues, "blocker", "snapshot_next_race_count", "Current-season snapshot should contain exactly one next/live race.", count=len(next_like), races=[race.get("id") for race in next_like])

    live_race = snapshot.get("liveRace", {})
    if live_race.get("raceId") and live_race.get("raceId") not in race_ids:
        add_issue(issues, "blocker", "snapshot_live_race_missing", "LiveRace references a race not present in snapshot races.", raceId=live_race.get("raceId"))
    if live_race.get("leaderDriverId") and live_race.get("leaderDriverId") not in driver_ids:
        add_issue(issues, "blocker", "snapshot_live_leader_missing", "LiveRace leaderDriverId is not present in snapshot drivers.", driverId=live_race.get("leaderDriverId"))
    for standing in live_race.get("standings", []):
        if standing.get("driverId") not in driver_ids:
            add_issue(issues, "blocker", "snapshot_live_standing_driver_missing", "LiveRace standing references missing driver.", driverId=standing.get("driverId"))

    return metrics


def write_markdown(path: Path, report: dict[str, Any]) -> None:
    issues = report["issues"]
    by_severity: dict[str, list[dict[str, Any]]] = {"blocker": [], "warning": [], "info": []}
    for issue in issues:
        by_severity.setdefault(issue["severity"], []).append(issue)

    lines = [
        "# PITLINE Data Quality Report",
        "",
        f"- Generated at: `{report['generatedAt']}`",
        f"- Year: `{report['year']}`",
        f"- Overall: `{report['overall']}`",
        f"- Blockers: `{len(by_severity.get('blocker', []))}`",
        f"- Warnings: `{len(by_severity.get('warning', []))}`",
        f"- Info: `{len(by_severity.get('info', []))}`",
        "",
        "## Metrics",
        "",
        "```json",
        json.dumps(report["metrics"], ensure_ascii=False, indent=2),
        "```",
        "",
        "## Issues",
        "",
    ]
    if not issues:
        lines.append("No issues found.")
    else:
        for severity in ["blocker", "warning", "info"]:
            rows = by_severity.get(severity, [])
            if not rows:
                continue
            lines.append(f"### {severity.title()}")
            lines.append("")
            for issue in rows:
                lines.append(f"- `{issue['code']}`: {issue['message']}")
                if issue.get("context"):
                    lines.append(f"  - context: `{json.dumps(issue['context'], ensure_ascii=False)}`")
            lines.append("")

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines).rstrip() + "\n", encoding="utf-8")


def validate(args: argparse.Namespace) -> dict[str, Any]:
    issues: list[Issue] = []
    metrics: dict[str, Any] = {}

    connection = sqlite3.connect(args.db)
    connection.row_factory = sqlite3.Row
    try:
        cursor = connection.cursor()
        metrics["archive"] = validate_archive(cursor, args.year, issues)
    finally:
        connection.close()

    snapshot_path = args.snapshot or (DEFAULT_BUILD_DIR / f"PitlineSnapshot.{args.year}.json")
    snapshot = load_snapshot(snapshot_path, issues)
    metrics["snapshot"] = validate_snapshot(snapshot, args.year, issues)

    issue_dicts = [asdict(issue) for issue in issues]
    blockers = [issue for issue in issue_dicts if issue["severity"] == "blocker"]
    return {
        "generatedAt": now_iso(),
        "year": args.year,
        "overall": "pass" if not blockers else "fail",
        "inputs": {
            "db": str(args.db.relative_to(ROOT) if args.db.is_relative_to(ROOT) else args.db),
            "snapshot": str(snapshot_path.relative_to(ROOT) if snapshot_path.is_relative_to(ROOT) else snapshot_path),
        },
        "metrics": metrics,
        "issues": issue_dicts,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate PITLINE data archive and generated snapshot quality.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    parser.add_argument("--snapshot", type=Path, default=None)
    parser.add_argument("--output-json", type=Path, default=None)
    parser.add_argument("--output-md", type=Path, default=None)
    args = parser.parse_args()
    output_json = args.output_json or (DEFAULT_BUILD_DIR / f"PitlineDataQuality.{args.year}.json")
    output_md = args.output_md or (DEFAULT_BUILD_DIR / f"PitlineDataQuality.{args.year}.md")

    report = validate(args)
    output_json.parent.mkdir(parents=True, exist_ok=True)
    output_json.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    write_markdown(output_md, report)

    manifest_path = ROOT / "DataSeeds" / "phase1e_manifest.json"
    existing_manifest: dict[str, Any] = {}
    if manifest_path.exists():
        try:
            existing_manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            existing_manifest = {}

    manifest = {
        "updatedAt": report["generatedAt"],
        "year": args.year,
        "overall": report["overall"],
        "outputs": {
            "json": str(output_json.relative_to(ROOT) if output_json.is_relative_to(ROOT) else output_json),
            "markdown": str(output_md.relative_to(ROOT) if output_md.is_relative_to(ROOT) else output_md),
        },
        "issueCounts": {
            "blocker": sum(1 for issue in report["issues"] if issue["severity"] == "blocker"),
            "warning": sum(1 for issue in report["issues"] if issue["severity"] == "warning"),
            "info": sum(1 for issue in report["issues"] if issue["severity"] == "info"),
        },
    }
    if existing_manifest.get("swiftCodableDecode"):
        manifest["swiftCodableDecode"] = existing_manifest["swiftCodableDecode"]
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0 if report["overall"] == "pass" else 1


if __name__ == "__main__":
    raise SystemExit(main())
