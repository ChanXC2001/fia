#!/usr/bin/env python3
"""Enrich PITLINE DataSeeds with Formula1.com race-detail result pages.

Phase 1B adds:
- Circuit name/city enrichment from race detail pages.
- Full race classifications.
- Qualifying results.
- Sprint result files when available.

This script uses only Python's standard library and writes DataSeeds JSON files.
"""

from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import re
import sys
import time
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import (  # noqa: E402
    BASE_URL,
    DATA_SEEDS,
    MONTHS,
    canonical_team,
    code_from_driver_text,
    collapse,
    driver_id_from_href,
    fetch_html,
    full_url,
    merge_by_id,
    parse_points,
    parse_result_table_html,
    read_json,
    slugify,
    source_record,
    write_json,
)

SPRINT_RACE_IDS = {
    "2021-great-britain",
    "2021-italy",
    "2021-brazil",
    "2022-emilia-romagna",
    "2022-austria",
    "2022-brazil",
    "2023-azerbaijan",
    "2023-austria",
    "2023-belgium",
    "2023-qatar",
    "2023-united-states",
    "2023-brazil",
    "2024-china",
    "2024-miami",
    "2024-austria",
    "2024-united-states",
    "2024-brazil",
    "2024-qatar",
    "2025-china",
    "2025-miami",
    "2025-belgium",
    "2025-united-states",
    "2025-brazil",
    "2025-qatar",
    "2026-china",
}


def strip_tags(value: str) -> str:
    value = re.sub(r"<[^>]+>", "", value)
    return collapse(html.unescape(value))


def extract_event_metadata(html_text: str) -> dict[str, str | None]:
    before_table = html_text[: html_text.find('id="results-table"')]
    h1_matches = re.findall(r"<h1[^>]*>(.*?)</h1>", before_table, flags=re.DOTALL)
    h1 = strip_tags(h1_matches[-1]) if h1_matches else None

    metadata_matches = re.findall(
        r'<p class="[^"]*Text-module_upper[^"]*">([^<]+)</p>\s*<p class="[^"]*">([^<]+)</p>',
        before_table,
        flags=re.DOTALL,
    )
    date_range = None
    venue_line = None
    if metadata_matches:
        date_range, venue_line = metadata_matches[-1]
        date_range = collapse(date_range)
        venue_line = collapse(venue_line)

    circuit_name = None
    city = None
    if venue_line:
        parts = [part.strip() for part in venue_line.split(",", 1)]
        circuit_name = parts[0] or None
        city = parts[1] if len(parts) > 1 else None

    start_at, end_at = parse_weekend_range(date_range)

    return {
        "officialTitle": h1,
        "officialDateRange": date_range,
        "circuitName": circuit_name,
        "city": city,
        "weekendStartAt": start_at,
        "weekendEndAt": end_at,
    }


def parse_weekend_range(value: str | None) -> tuple[str | None, str | None]:
    if not value:
        return None, None

    # Examples:
    # 29 Feb - 02 Mar 2024
    # 24 - 26 May 2024
    match = re.match(r"(\d{1,2})\s+([A-Za-z]{3})\s+-\s+(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})", value)
    if match:
        start_day, start_month, end_day, end_month, year = match.groups()
        return (
            make_date(year, start_month, start_day),
            make_date(year, end_month, end_day),
        )

    match = re.match(r"(\d{1,2})\s+-\s+(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})", value)
    if match:
        start_day, end_day, month, year = match.groups()
        return (
            make_date(year, month, start_day),
            make_date(year, month, end_day),
        )

    return None, None


def make_date(year: str, month_name: str, day: str) -> str | None:
    month = MONTHS.get(month_name.title())
    if not month:
        return None
    return dt.date(int(year), month, int(day)).isoformat()


def normalized_driver(driver_text: str, href: str | None = None) -> tuple[str, str, str | None]:
    name, code = code_from_driver_text(driver_text)
    return driver_id_from_href(href, name), name, code


def int_or_none(value: str) -> int | None:
    value = collapse(value)
    return int(value) if value.isdigit() else None


def points_or_zero(value: str) -> int | float:
    try:
        points = parse_points(value)
    except ValueError:
        return 0
    return int(points) if points.is_integer() else points


def row_is_no_result(row: list[Any]) -> bool:
    text = " ".join(getattr(cell, "text", "") for cell in row).lower()
    return "no results" in text or "currently available" in text


def ensure_driver(catalog: dict[str, dict[str, Any]], driver_id: str, name: str, code: str | None, source_id: str) -> None:
    if driver_id in catalog:
        if code and not catalog[driver_id].get("code"):
            catalog[driver_id]["code"] = code
        return
    catalog[driver_id] = {
        "id": driver_id,
        "permanentNumber": None,
        "code": code,
        "displayNameZh": name,
        "displayNameEn": name,
        "givenName": name.split(" ", 1)[0] if " " in name else None,
        "familyName": name.rsplit(" ", 1)[-1] if " " in name else name,
        "nationality": None,
        "countryCode": None,
        "dateOfBirth": None,
        "headshotUrl": None,
        "profileUrl": None,
        "sourceId": source_id,
    }


def ensure_team(catalog: dict[str, dict[str, Any]], team_id: str, display_name: str, source_id: str, url: str | None = None) -> None:
    if team_id in catalog:
        return
    catalog[team_id] = {
        "id": team_id,
        "displayNameZh": display_name,
        "displayNameEn": display_name,
        "shortName": display_name,
        "code": team_id[:3].upper(),
        "country": None,
        "countryCode": None,
        "baseLocation": None,
        "primaryColor": None,
        "accentColor": None,
        "logoUrl": None,
        "profileUrl": url,
        "sourceId": source_id,
    }


def parse_race_classification(race: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    for row_index, row in enumerate(rows[1:], start=1):
        if row_is_no_result(row) or len(row) < 7:
            continue
        driver_id, driver_name, code = normalized_driver(row[2].text, row[2].href)
        team_id, team_display = canonical_team(row[3].text)
        ensure_driver(drivers, driver_id, driver_name, code, source_id)
        ensure_team(teams, team_id, team_display, source_id, full_url(row[3].href))

        position = int_or_none(row[0].text)
        time_or_gap = row[5].text
        status = "finished" if position is not None else collapse(row[0].text or time_or_gap)

        results.append(
            {
                "id": f"{race['id']}-race-result-{row_index}-{driver_id}",
                "raceWeekendId": race["id"],
                "driverId": driver_id,
                "teamId": team_id,
                "classifiedPosition": position,
                "gridPosition": None,
                "points": points_or_zero(row[6].text),
                "lapsCompleted": int_or_none(row[4].text),
                "status": status,
                "timeOrGap": time_or_gap,
                "fastestLapRank": None,
                "fastestLapTime": None,
                "sourceId": source_id,
                "carNumber": row[1].text,
                "officialTeamName": row[3].text,
            }
        )
    return results


def parse_qualifying(race: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    for row in rows[1:]:
        if row_is_no_result(row) or len(row) < 5:
            continue
        driver_id, driver_name, code = normalized_driver(row[2].text, row[2].href)
        team_id, team_display = canonical_team(row[3].text)
        ensure_driver(drivers, driver_id, driver_name, code, source_id)
        ensure_team(teams, team_id, team_display, source_id, full_url(row[3].href))

        results.append(
            {
                "id": f"{race['id']}-qualifying-{driver_id}",
                "raceWeekendId": race["id"],
                "driverId": driver_id,
                "teamId": team_id,
                "position": int_or_none(row[0].text),
                "q1": row[4].text or None,
                "q2": row[5].text if len(row) > 5 and row[5].text else None,
                "q3": row[6].text if len(row) > 6 and row[6].text else None,
                "sourceId": source_id,
                "carNumber": row[1].text,
                "officialTeamName": row[3].text,
            }
        )
    return results


def parse_sprint(race: dict[str, Any], rows: list[list[Any]], source_id: str, drivers: dict[str, dict[str, Any]], teams: dict[str, dict[str, Any]]) -> list[dict[str, Any]]:
    results: list[dict[str, Any]] = []
    for row in rows[1:]:
        if row_is_no_result(row) or len(row) < 7:
            continue
        driver_id, driver_name, code = normalized_driver(row[2].text, row[2].href)
        team_id, team_display = canonical_team(row[3].text)
        ensure_driver(drivers, driver_id, driver_name, code, source_id)
        ensure_team(teams, team_id, team_display, source_id, full_url(row[3].href))

        results.append(
            {
                "id": f"{race['id']}-sprint-result-{driver_id}",
                "raceWeekendId": race["id"],
                "driverId": driver_id,
                "teamId": team_id,
                "position": int_or_none(row[0].text),
                "points": points_or_zero(row[6].text),
                "lapsCompleted": int_or_none(row[4].text),
                "status": "finished" if int_or_none(row[0].text) is not None else collapse(row[0].text or row[5].text),
                "timeOrGap": row[5].text,
                "sourceId": source_id,
                "carNumber": row[1].text,
                "officialTeamName": row[3].text,
            }
        )
    return results


def load_catalog_map(name: str) -> dict[str, dict[str, Any]]:
    items = read_json(DATA_SEEDS / "catalog" / name, [])
    return {item["id"]: item for item in items}


def referenced_circuits() -> set[str]:
    referenced: set[str] = set()
    for season_dir in sorted((DATA_SEEDS / "seasons").glob("[0-9][0-9][0-9][0-9]")):
        for race in read_json(season_dir / "races.json", []):
            circuit_id = race.get("circuitId")
            if circuit_id:
                referenced.add(circuit_id)
    return referenced


def main() -> int:
    parser = argparse.ArgumentParser(description="Enrich DataSeeds from Formula1.com race-detail pages.")
    parser.add_argument("--years", nargs="*", type=int, default=list(range(2020, 2027)))
    parser.add_argument("--delay", type=float, default=0.15)
    parser.add_argument("--race-only", action="store_true", help="Fetch only race classifications and preserve existing qualifying/sprint files.")
    parser.add_argument("--include-sprint", action="store_true", help="Fetch sprint-results pages for known sprint weekends.")
    parser.add_argument("--sprint-all", action="store_true", help="Fetch sprint-results pages for every race, including expected empty pages.")
    args = parser.parse_args()

    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    data_sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    drivers = load_catalog_map("drivers.json")
    teams = load_catalog_map("teams.json")
    circuits = load_catalog_map("circuits.json")

    existing_manifest = read_json(DATA_SEEDS / "phase1b_manifest.json", {})
    manifest: dict[str, Any] = {
        "retrievedAt": retrieved_at,
        "years": dict(existing_manifest.get("years", {})),
    }

    for year in args.years:
        season_dir = DATA_SEEDS / "seasons" / str(year)
        races = read_json(season_dir / "races.json", [])
        if not races:
            print(f"Skipping {year}: no races.json")
            continue

        race_results: list[dict[str, Any]] = []
        qualifying_results: list[dict[str, Any]] = read_json(season_dir / "qualifying_results.json", []) if args.race_only else []
        sprint_results: list[dict[str, Any]] = read_json(season_dir / "sprint_results.json", []) if args.race_only else []
        existing_race_results_by_weekend: dict[str, list[dict[str, Any]]] = {}
        if args.race_only:
            for item in read_json(season_dir / "race_results.json", []):
                race_weekend_id = item.get("raceWeekendId")
                if race_weekend_id:
                    existing_race_results_by_weekend.setdefault(race_weekend_id, []).append(item)
        updated_races: list[dict[str, Any]] = []

        for race in races:
            race_url = race.get("officialUrl")
            if not race_url:
                updated_races.append(race)
                continue

            print(f"Enriching {race['id']}...", flush=True)
            race_source = f"f1-official-{race['id']}-race-result"
            qualifying_source = f"f1-official-{race['id']}-qualifying"
            sprint_source = f"f1-official-{race['id']}-sprint-result"

            try:
                race_html = fetch_html(race_url)
                rows = parse_result_table_html(race_html, race_url)
            except Exception as error:  # noqa: BLE001 - keep seed run resilient.
                print(f"  race result failed: {error}", file=sys.stderr, flush=True)
                race_results.extend(existing_race_results_by_weekend.get(race["id"], []))
                updated_races.append(race)
                continue

            metadata = extract_event_metadata(race_html)
            circuit_name = metadata.get("circuitName")
            if circuit_name:
                circuit_id = slugify(circuit_name)
                race["circuitId"] = circuit_id
                race["weekendStartAt"] = metadata.get("weekendStartAt") or race.get("weekendStartAt")
                race["weekendEndAt"] = metadata.get("weekendEndAt") or race.get("weekendEndAt")
                race["officialTitle"] = metadata.get("officialTitle")
                race["officialDateRange"] = metadata.get("officialDateRange")
                race["city"] = metadata.get("city")
                circuits[circuit_id] = {
                    "id": circuit_id,
                    "displayNameZh": circuit_name,
                    "displayNameEn": circuit_name,
                    "city": metadata.get("city"),
                    "country": None,
                    "countryCode": race.get("countryCode"),
                    "latitude": None,
                    "longitude": None,
                    "lengthKm": None,
                    "corners": None,
                    "firstGrandPrixYear": None,
                    "raceLaps": race.get("laps"),
                    "lapRecord": None,
                    "trackMapPath": None,
                    "trackMapViewBox": None,
                    "sourceId": race_source,
                    "notes": "Circuit name and city parsed from Formula1.com race result detail page.",
                }

            data_sources.append(
                source_record(
                    race_source,
                    f"Formula1.com {race['id']} Race Result",
                    race_url,
                    retrieved_at,
                    "Official F1 race result detail page parsed into PITLINE seed format.",
                )
            )
            race_results.extend(parse_race_classification(race, rows, race_source, drivers, teams))

            if not args.race_only:
                qualifying_url = race_url.replace("/race-result", "/qualifying")
                try:
                    qualifying_html = fetch_html(qualifying_url)
                    qualifying_rows = parse_result_table_html(qualifying_html, qualifying_url)
                    parsed_qualifying = parse_qualifying(race, qualifying_rows, qualifying_source, drivers, teams)
                    if parsed_qualifying:
                        qualifying_results.extend(parsed_qualifying)
                        data_sources.append(
                            source_record(
                                qualifying_source,
                                f"Formula1.com {race['id']} Qualifying",
                                qualifying_url,
                                retrieved_at,
                                "Official F1 qualifying result page parsed into PITLINE seed format.",
                            )
                        )
                except Exception as error:  # noqa: BLE001
                    print(f"  qualifying skipped: {error}", file=sys.stderr, flush=True)

            should_fetch_sprint = (
                not args.race_only
                and (args.sprint_all or (args.include_sprint and race["id"] in SPRINT_RACE_IDS))
            )
            if should_fetch_sprint:
                sprint_url = race_url.replace("/race-result", "/sprint-results")
                try:
                    sprint_html = fetch_html(sprint_url)
                    sprint_rows = parse_result_table_html(sprint_html, sprint_url)
                    parsed_sprint = parse_sprint(race, sprint_rows, sprint_source, drivers, teams)
                    if parsed_sprint:
                        sprint_results.extend(parsed_sprint)
                        data_sources.append(
                            source_record(
                                sprint_source,
                                f"Formula1.com {race['id']} Sprint Result",
                                sprint_url,
                                retrieved_at,
                                "Official F1 sprint result page parsed into PITLINE seed format.",
                            )
                        )
                except Exception as error:  # noqa: BLE001
                    print(f"  sprint skipped: {error}", file=sys.stderr, flush=True)

            updated_races.append(race)
            time.sleep(args.delay)

        write_json(season_dir / "races.json", updated_races)
        write_json(season_dir / "race_results.json", race_results)
        write_json(season_dir / "qualifying_results.json", qualifying_results)
        write_json(season_dir / "sprint_results.json", sprint_results)

        manifest["years"][str(year)] = {
            "races": len(updated_races),
            "raceResults": len(race_results),
            "qualifyingResults": len(qualifying_results),
            "sprintResults": len(sprint_results),
        }

    referenced_circuit_ids = referenced_circuits()
    circuits = {
        key: value
        for key, value in circuits.items()
        if not (key.startswith("unknown-") and key not in referenced_circuit_ids)
    }

    write_json(DATA_SEEDS / "catalog" / "drivers.json", sorted(drivers.values(), key=lambda item: item["id"]))
    write_json(DATA_SEEDS / "catalog" / "teams.json", sorted(teams.values(), key=lambda item: item["id"]))
    write_json(DATA_SEEDS / "catalog" / "circuits.json", sorted(circuits.values(), key=lambda item: item["id"]))
    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id([], data_sources))
    write_json(DATA_SEEDS / "phase1b_manifest.json", manifest)

    print("Phase 1B enrichment complete.")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
