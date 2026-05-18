#!/usr/bin/env python3
"""Backfill PITLINE session details from Formula1.com official result pages.

OpenF1 historical coverage starts later than PITLINE's archive window. This
script fills the 2020-2022 gap with official Formula1.com practice,
qualifying, sprint, and race result tables using the same normalized tables
that Race Detail already reads.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import (  # noqa: E402
    DATA_SEEDS,
    canonical_team,
    code_from_driver_text,
    collapse,
    driver_id_from_href,
    fetch_html,
    full_url,
    merge_by_id,
    parse_result_table_html,
    read_json,
    source_record,
    write_json,
)


NORMALIZED_DIR = DATA_SEEDS / "openf1" / "normalized"
MANIFEST_PATH = DATA_SEEDS / "f1_official_session_details_manifest.json"

SPRINT_RACE_IDS = {
    "2021-great-britain",
    "2021-italy",
    "2021-brazil",
    "2022-emilia-romagna",
    "2022-austria",
    "2022-brazil",
}


@dataclass(frozen=True)
class SessionPlan:
    session_type: str
    display_name_zh: str
    display_name_en: str
    url_suffix: str
    day_offset: int


STANDARD_WEEKEND = [
    SessionPlan("FP1", "练习赛一", "Practice 1", "practice/1", 0),
    SessionPlan("FP2", "练习赛二", "Practice 2", "practice/2", 0),
    SessionPlan("FP3", "练习赛三", "Practice 3", "practice/3", 1),
    SessionPlan("Q", "排位赛", "Qualifying", "qualifying", 1),
    SessionPlan("RACE", "正赛", "Race", "race-result", 2),
]

SPRINT_WEEKEND_2021_2022 = [
    SessionPlan("FP1", "练习赛一", "Practice 1", "practice/1", 0),
    SessionPlan("Q", "排位赛", "Qualifying", "qualifying", 0),
    SessionPlan("FP2", "练习赛二", "Practice 2", "practice/2", 1),
    SessionPlan("SPR", "冲刺赛", "Sprint", "sprint-results", 1),
    SessionPlan("RACE", "正赛", "Race", "race-result", 2),
]


def int_or_none(value: Any) -> int | None:
    text = collapse(str(value or ""))
    return int(text) if text.isdigit() else None


def value_text(value: Any) -> str | None:
    text = collapse(str(value or ""))
    return text or None


def looks_like_time(value: str | None) -> bool:
    if not value:
        return False
    return bool(re.match(r"^\d+(?::\d+){0,2}(?:[.,]\d+)?$", value.strip()))


def source_key(text: str | None) -> str:
    return collapse(text or "").lower()


def base_session_key(session_id: str) -> str:
    return f"f1-official-{session_id}"


def parse_date(value: str | None) -> dt.date | None:
    if not value:
        return None
    try:
        return dt.date.fromisoformat(value[:10])
    except ValueError:
        return None


def session_start_date(race: dict[str, Any], plan: SessionPlan) -> str | None:
    weekend_start = parse_date(race.get("weekendStartAt"))
    race_start = parse_date(race.get("raceStartAt"))
    if plan.session_type == "RACE" and race_start:
        return race_start.isoformat()
    if weekend_start:
        return (weekend_start + dt.timedelta(days=plan.day_offset)).isoformat()
    if race_start:
        fallback_offset = 0 if plan.session_type == "RACE" else -max(1, 2 - plan.day_offset)
        return (race_start + dt.timedelta(days=fallback_offset)).isoformat()
    return None


def session_plans_for_race(race_id: str) -> list[SessionPlan]:
    return SPRINT_WEEKEND_2021_2022 if race_id in SPRINT_RACE_IDS else STANDARD_WEEKEND


def result_url(race_url: str, plan: SessionPlan) -> str:
    return race_url.replace("/race-result", f"/{plan.url_suffix}")


def row_is_no_result(row: list[Any]) -> bool:
    text = " ".join(getattr(cell, "text", "") for cell in row).lower()
    return "no results" in text or "currently available" in text


def driver_name_code(cell: Any) -> tuple[str, str | None]:
    return code_from_driver_text(cell.text)


def ensure_catalog_entries(
    drivers: dict[str, dict[str, Any]],
    teams: dict[str, dict[str, Any]],
    driver_id: str,
    driver_name: str,
    code: str | None,
    team_id: str,
    team_name: str,
    source_id: str,
    team_href: str | None,
) -> None:
    drivers.setdefault(
        driver_id,
        {
            "id": driver_id,
            "permanentNumber": None,
            "code": code,
            "displayNameZh": driver_name,
            "displayNameEn": driver_name,
            "givenName": driver_name.split(" ", 1)[0] if " " in driver_name else None,
            "familyName": driver_name.rsplit(" ", 1)[-1] if " " in driver_name else driver_name,
            "nationality": None,
            "countryCode": None,
            "dateOfBirth": None,
            "headshotUrl": None,
            "profileUrl": None,
            "sourceId": source_id,
        },
    )
    if code and not drivers[driver_id].get("code"):
        drivers[driver_id]["code"] = code

    teams.setdefault(
        team_id,
        {
            "id": team_id,
            "displayNameZh": team_name,
            "displayNameEn": team_name,
            "shortName": team_name,
            "code": team_id[:3].upper(),
            "country": None,
            "countryCode": None,
            "baseLocation": None,
            "primaryColor": None,
            "accentColor": None,
            "logoUrl": None,
            "profileUrl": full_url(team_href),
            "sourceId": source_id,
        },
    )


def official_roster_row(
    session: dict[str, Any],
    car_number: int,
    driver_name: str,
    code: str | None,
    team_name: str,
    source_id: str,
) -> dict[str, Any]:
    name_parts = driver_name.split(" ", 1)
    first_name = name_parts[0] if name_parts else None
    last_name = name_parts[-1] if name_parts else None
    return {
        "id": f"{session['id']}-driver-{car_number}",
        "raceSessionId": session["id"],
        "raceWeekendId": session["raceWeekendId"],
        "sessionKey": session["sessionKey"],
        "meetingKey": None,
        "driverNumber": car_number,
        "nameAcronym": code,
        "fullName": driver_name,
        "firstName": first_name,
        "lastName": last_name,
        "broadcastName": f"{first_name[:1]} {last_name}".upper() if first_name and last_name else driver_name.upper(),
        "teamName": team_name,
        "teamColour": None,
        "headshotUrl": None,
        "sourceId": source_id,
    }


def official_result_row(
    session: dict[str, Any],
    car_number: int,
    position: int | None,
    duration: str | None,
    gap_to_leader: str | None,
    laps: int | None,
    index: int,
    source_id: str,
) -> dict[str, Any]:
    status_text = source_key(gap_to_leader or duration)
    return {
        "id": f"{session['id']}-result-{car_number}-{index}",
        "raceSessionId": session["id"],
        "raceWeekendId": session["raceWeekendId"],
        "sessionKey": session["sessionKey"],
        "meetingKey": None,
        "driverNumber": car_number,
        "position": position,
        "duration": duration,
        "gapToLeader": gap_to_leader,
        "lapsCompleted": laps,
        "dnf": 1 if "retired" in status_text or "dnf" in status_text else 0,
        "dns": 1 if "dns" in status_text or "did not start" in status_text else 0,
        "dsq": 1 if "dsq" in status_text or "disqualified" in status_text else 0,
        "sourceId": source_id,
    }


def parse_practice_rows(session: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    results: list[dict[str, Any]] = []
    rosters: list[dict[str, Any]] = []
    for index, row in enumerate(rows[1:]):
        if row_is_no_result(row) or len(row) < 6:
            continue
        position = int_or_none(row[0].text)
        car_number = int_or_none(row[1].text)
        if car_number is None:
            continue
        driver_name, code = driver_name_code(row[2])
        driver_id = driver_id_from_href(row[2].href, driver_name)
        team_id, team_display = canonical_team(row[3].text)
        ensure_catalog_entries(drivers, teams, driver_id, driver_name, code, team_id, team_display, source_id, row[3].href)
        raw_time = value_text(row[4].text)
        duration = raw_time if position == 1 and looks_like_time(raw_time) else None
        gap_to_leader = raw_time if position != 1 else None
        results.append(official_result_row(session, car_number, position, duration, gap_to_leader, int_or_none(row[5].text), index, source_id))
        rosters.append(official_roster_row(session, car_number, driver_name, code, team_display, source_id))
    return results, rosters


def parse_qualifying_rows(session: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    results: list[dict[str, Any]] = []
    rosters: list[dict[str, Any]] = []
    for index, row in enumerate(rows[1:]):
        if row_is_no_result(row) or len(row) < 8:
            continue
        position = int_or_none(row[0].text)
        car_number = int_or_none(row[1].text)
        if car_number is None:
            continue
        driver_name, code = driver_name_code(row[2])
        driver_id = driver_id_from_href(row[2].href, driver_name)
        team_id, team_display = canonical_team(row[3].text)
        ensure_catalog_entries(drivers, teams, driver_id, driver_name, code, team_id, team_display, source_id, row[3].href)
        q_times = [value_text(row[index].text) for index in (4, 5, 6) if index < len(row)]
        duration = next((item for item in reversed(q_times) if looks_like_time(item)), None)
        laps = int_or_none(row[7].text) if len(row) > 7 else None
        results.append(official_result_row(session, car_number, position, duration, None, laps, index, source_id))
        rosters.append(official_roster_row(session, car_number, driver_name, code, team_display, source_id))
    return results, rosters


def parse_race_or_sprint_rows(session: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    results: list[dict[str, Any]] = []
    rosters: list[dict[str, Any]] = []
    for index, row in enumerate(rows[1:]):
        if row_is_no_result(row) or len(row) < 7:
            continue
        position = int_or_none(row[0].text)
        car_number = int_or_none(row[1].text)
        if car_number is None:
            continue
        driver_name, code = driver_name_code(row[2])
        driver_id = driver_id_from_href(row[2].href, driver_name)
        team_id, team_display = canonical_team(row[3].text)
        ensure_catalog_entries(drivers, teams, driver_id, driver_name, code, team_id, team_display, source_id, row[3].href)
        time_or_gap = value_text(row[5].text)
        duration = time_or_gap if position == 1 and looks_like_time(time_or_gap) else None
        gap_to_leader = time_or_gap if position != 1 else None
        results.append(official_result_row(session, car_number, position, duration, gap_to_leader, int_or_none(row[4].text), index, source_id))
        rosters.append(official_roster_row(session, car_number, driver_name, code, team_display, source_id))
    return results, rosters


def parse_session_rows(session: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    session_type = session["sessionType"]
    if session_type.startswith("FP"):
        return parse_practice_rows(session, rows, source_id, drivers, teams)
    if session_type in {"Q", "SQ"}:
        return parse_qualifying_rows(session, rows, source_id, drivers, teams)
    return parse_race_or_sprint_rows(session, rows, source_id, drivers, teams)


def load_catalog_map(name: str) -> dict[str, dict[str, Any]]:
    return {item["id"]: item for item in read_json(DATA_SEEDS / "catalog" / name, [])}


def merge_rows_by_id(path: Path, incoming: list[dict[str, Any]]) -> list[dict[str, Any]]:
    existing = read_json(path, [])
    merged = {item["id"]: item for item in existing}
    for item in incoming:
        merged[item["id"]] = item
    return sorted(merged.values(), key=lambda item: item["id"])


def main() -> int:
    parser = argparse.ArgumentParser(description="Backfill Formula1.com official session details into PITLINE normalized seeds.")
    parser.add_argument("--years", nargs="+", type=int, default=[2020, 2021, 2022])
    parser.add_argument("--delay", type=float, default=0.15)
    parser.add_argument("--skip-existing", action="store_true", help="Skip fetching result pages when a session already has normalized rows.")
    args = parser.parse_args()

    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    drivers = load_catalog_map("drivers.json")
    teams = load_catalog_map("teams.json")
    sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    existing_result_ids = {
        row.get("raceSessionId")
        for row in read_json(NORMALIZED_DIR / "session_results.json", [])
        if isinstance(row, dict)
    }

    all_results: list[dict[str, Any]] = []
    all_rosters: list[dict[str, Any]] = []
    manifest: dict[str, Any] = {"retrievedAt": retrieved_at, "years": {}}

    for year in args.years:
        season_dir = DATA_SEEDS / "seasons" / str(year)
        races = read_json(season_dir / "races.json", [])
        if not races:
            continue

        existing_sessions = {item["id"]: item for item in read_json(season_dir / "race_sessions.json", [])}
        year_sessions: list[dict[str, Any]] = []
        year_results = 0
        year_rosters = 0
        year_fetches = 0
        year_failures: list[dict[str, str]] = []

        for race in races:
            race_url = race.get("officialUrl")
            if not race_url:
                continue
            for plan in session_plans_for_race(race["id"]):
                session_id = f"{race['id']}-{plan.session_type.lower()}"
                session = {
                    **existing_sessions.get(session_id, {}),
                    "id": session_id,
                    "raceWeekendId": race["id"],
                    "sessionKey": existing_sessions.get(session_id, {}).get("sessionKey") or base_session_key(session_id),
                    "sessionType": plan.session_type,
                    "displayNameZh": plan.display_name_zh,
                    "displayNameEn": plan.display_name_en,
                    "startAt": existing_sessions.get(session_id, {}).get("startAt") or session_start_date(race, plan),
                    "endAt": existing_sessions.get(session_id, {}).get("endAt"),
                    "timeZoneIdentifier": race.get("timeZoneIdentifier"),
                    "status": "done",
                    "sourceId": "f1-official-session-details",
                }
                existing_sessions[session_id] = session
                year_sessions.append(session)

                if args.skip_existing and session_id in existing_result_ids:
                    continue

                url = result_url(race_url, plan)
                source_id = f"f1-official-{session_id}-session-result"
                try:
                    html_text = fetch_html(url)
                    rows = parse_result_table_html(html_text, url)
                    results, rosters = parse_session_rows(session, rows, source_id, drivers, teams)
                except Exception as error:  # noqa: BLE001 - keep backfill resilient.
                    year_failures.append({"sessionId": session_id, "url": url, "error": str(error)})
                    continue

                if results:
                    sources.append(
                        source_record(
                            source_id,
                            f"Formula1.com {session_id} Session Result",
                            url,
                            retrieved_at,
                            "Official Formula1.com session result page normalized for PITLINE Race Detail.",
                        )
                    )
                    all_results.extend(results)
                    all_rosters.extend(rosters)
                    year_results += len(results)
                    year_rosters += len(rosters)
                    year_fetches += 1
                time.sleep(args.delay)

        write_json(
            season_dir / "race_sessions.json",
            sorted(existing_sessions.values(), key=lambda item: (item["raceWeekendId"], item.get("startAt") or "", item["sessionType"])),
        )
        manifest["years"][str(year)] = {
            "sessions": len(year_sessions),
            "fetchedSessionsWithRows": year_fetches,
            "sessionResults": year_results,
            "driverRosters": year_rosters,
            "failures": year_failures,
        }

    sources.append(
        source_record(
            "f1-official-session-details",
            "Formula1.com Session Detail Backfill",
            "https://www.formula1.com/en/results",
            retrieved_at,
            "Formula1.com official session result pages used for pre-OpenF1 PITLINE archive detail rows.",
        )
    )

    write_json(DATA_SEEDS / "catalog" / "drivers.json", sorted(drivers.values(), key=lambda item: item["id"]))
    write_json(DATA_SEEDS / "catalog" / "teams.json", sorted(teams.values(), key=lambda item: item["id"]))
    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id([], sources))
    write_json(NORMALIZED_DIR / "session_results.json", merge_rows_by_id(NORMALIZED_DIR / "session_results.json", all_results))
    write_json(NORMALIZED_DIR / "session_driver_rosters.json", merge_rows_by_id(NORMALIZED_DIR / "session_driver_rosters.json", all_rosters))
    write_json(MANIFEST_PATH, manifest)

    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
