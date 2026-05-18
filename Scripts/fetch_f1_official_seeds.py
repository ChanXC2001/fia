#!/usr/bin/env python3
"""Fetch first-pass PITLINE seeds from Formula1.com official result pages.

This script intentionally uses only Python's standard library. It creates
DataSeeds/ catalog and season JSON files for standings and race-result
summaries. It does not modify the app runtime resources.
"""

from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import re
import socket
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from html.parser import HTMLParser
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
YEARS = range(2020, 2027)
BASE_URL = "https://www.formula1.com"


MONTHS = {
    "Jan": 1,
    "Feb": 2,
    "Mar": 3,
    "Apr": 4,
    "May": 5,
    "Jun": 6,
    "Jul": 7,
    "Aug": 8,
    "Sep": 9,
    "Oct": 10,
    "Nov": 11,
    "Dec": 12,
}


TEAM_CANONICAL_RULES: list[tuple[str, str, str]] = [
    ("red bull racing", "red-bull", "Red Bull Racing"),
    ("mclaren", "mclaren", "McLaren"),
    ("aston martin", "aston-martin", "Aston Martin"),
    ("racing point", "racing-point", "Racing Point"),
    ("alpine", "alpine", "Alpine"),
    ("alphatauri", "alphatauri", "AlphaTauri"),
    ("racing bulls", "racing-bulls", "Racing Bulls"),
    ("rb", "rb", "RB"),
    ("haas", "haas", "Haas"),
    ("williams", "williams", "Williams"),
    ("kick sauber", "sauber", "Sauber"),
    ("alfa romeo", "alfa-romeo", "Alfa Romeo"),
    ("sauber", "sauber", "Sauber"),
    ("audi", "audi", "Audi"),
    ("cadillac", "cadillac", "Cadillac"),
    ("renault", "renault", "Renault"),
    ("mercedes-benz", "mercedes", "Mercedes"),
    ("mercedes", "mercedes", "Mercedes"),
    ("ferrari", "ferrari", "Ferrari"),
]


ENGINE_WORDS = {
    "aramco",
    "bwt",
    "f1",
    "honda",
    "rbpt",
    "racing",
    "renault",
    "mercedes",
    "ferrari",
}


def slugify(value: str) -> str:
    value = value.lower()
    value = value.replace("&", " and ")
    value = re.sub(r"[^a-z0-9]+", "-", value)
    value = re.sub(r"-+", "-", value).strip("-")
    return value or "unknown"


def collapse(value: str) -> str:
    value = html.unescape(value).replace("\xa0", " ")
    return re.sub(r"\s+", " ", value).strip()


def title_from_slug(slug: str) -> str:
    return " ".join(part.capitalize() for part in slug.split("-"))


def full_url(href: str | None) -> str | None:
    if not href:
        return None
    if href.startswith("http"):
        return href
    return f"{BASE_URL}{href}"


def code_from_driver_text(text: str) -> tuple[str, str | None]:
    text = collapse(text)
    match = re.match(r"(.+?)([A-Z]{3})$", text)
    if not match:
        return text, None
    return collapse(match.group(1)), match.group(2)


def driver_id_from_href(href: str | None, name: str) -> str:
    if href:
        parts = [part for part in href.split("/") if part]
        if parts:
            return slugify(parts[-1])
    return slugify(name)


def race_slug_from_href(href: str | None, name: str) -> tuple[str, str | None]:
    if href:
        match = re.search(r"/races/(\d+)/([^/]+)/", href)
        if match:
            return slugify(match.group(2)), match.group(1)
    return slugify(name), None


def canonical_team(name: str) -> tuple[str, str]:
    normalized = collapse(name).lower()
    for token, team_id, display_name in TEAM_CANONICAL_RULES:
        if normalized == token or normalized.startswith(f"{token} "):
            return team_id, display_name

    words = [word for word in re.split(r"[^a-z0-9]+", normalized) if word]
    core_words = [word for word in words if word not in ENGINE_WORDS]
    core = " ".join(core_words[:3] or words[:3])
    return slugify(core), title_from_slug(slugify(core))


def parse_points(value: str) -> float:
    value = collapse(value).replace(",", "")
    if not value:
        return 0.0
    return float(value)


def parse_position(value: str) -> int | None:
    value = collapse(value)
    return int(value) if value.isdigit() else None


def compact_number(value: float) -> int | float:
    return int(value) if value.is_integer() else value


def parse_race_date(date_text: str, year: int) -> str | None:
    match = re.match(r"(\d{1,2})\s+([A-Za-z]{3})", collapse(date_text))
    if not match:
        return None
    day = int(match.group(1))
    month = MONTHS.get(match.group(2).title())
    if not month:
        return None
    return dt.date(year, month, day).isoformat()


@dataclass
class Cell:
    text: str
    href: str | None = None


class ResultTableParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.in_results = False
        self.results_depth = 0
        self.in_svg = 0
        self.in_row = False
        self.in_cell = False
        self.current_cell_parts: list[str] = []
        self.current_cell_href: str | None = None
        self.current_row: list[Cell] = []
        self.rows: list[list[Cell]] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        attrs_map = dict(attrs)
        if attrs_map.get("id") == "results-table":
            self.in_results = True
            self.results_depth = 1
            return

        if not self.in_results:
            return

        self.results_depth += 1
        if tag == "svg":
            self.in_svg += 1
        elif tag == "tr":
            self.in_row = True
            self.current_row = []
        elif tag in {"td", "th"} and self.in_row:
            self.in_cell = True
            self.current_cell_parts = []
            self.current_cell_href = None
        elif tag == "a" and self.in_cell and self.current_cell_href is None:
            self.current_cell_href = attrs_map.get("href")

    def handle_endtag(self, tag: str) -> None:
        if not self.in_results:
            return

        if tag == "svg" and self.in_svg:
            self.in_svg -= 1
        elif tag in {"td", "th"} and self.in_cell:
            text = collapse("".join(self.current_cell_parts))
            self.current_row.append(Cell(text=text, href=self.current_cell_href))
            self.in_cell = False
        elif tag == "tr" and self.in_row:
            if self.current_row:
                self.rows.append(self.current_row)
            self.current_row = []
            self.in_row = False

        self.results_depth -= 1
        if self.results_depth <= 0:
            self.in_results = False

    def handle_data(self, data: str) -> None:
        if self.in_results and self.in_cell and not self.in_svg:
            self.current_cell_parts.append(data)


def fetch_html(url: str, attempts: int = 3) -> str:
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": "PITLINE-SeedBuilder/0.1 (+local development)",
            "Accept": "text/html,application/xhtml+xml",
        },
    )
    last_error: Exception | None = None
    for attempt in range(1, attempts + 1):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return response.read().decode("utf-8", "ignore")
        except (urllib.error.URLError, TimeoutError, ConnectionError, OSError, socket.timeout) as error:
            last_error = error
            if attempt < attempts:
                time.sleep(0.8 * attempt)
    raise RuntimeError(f"Failed to fetch {url} after {attempts} attempts: {last_error}")


def parse_result_table(url: str) -> list[list[Cell]]:
    html_text = fetch_html(url)
    return parse_result_table_html(html_text, url)


def parse_result_table_html(html_text: str, label: str = "html document") -> list[list[Cell]]:
    parser = ResultTableParser()
    parser.feed(html_text)
    if len(parser.rows) < 2:
        raise ValueError(f"No result table rows parsed from {label}")
    return parser.rows


def write_json(path: Path, value: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(value, handle, ensure_ascii=False, indent=2)
        handle.write("\n")


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


def merge_by_id(existing: list[dict[str, Any]], incoming: list[dict[str, Any]]) -> list[dict[str, Any]]:
    merged = {item["id"]: item for item in existing}
    for item in incoming:
        current = merged.get(item["id"], {})
        merged[item["id"]] = {**current, **item}
    return sorted(merged.values(), key=lambda item: item["id"])


def source_record(source_id: str, name: str, url: str, retrieved_at: str, notes: str) -> dict[str, Any]:
    return {
        "id": source_id,
        "name": name,
        "url": url,
        "retrievedAt": retrieved_at,
        "trustLevel": "official-reference",
        "notes": notes,
    }


def collect_year(year: int, retrieved_at: str, include_races: bool = True) -> dict[str, Any]:
    print(f"Fetching Formula1.com official results for {year}...")

    driver_url = f"{BASE_URL}/en/results/{year}/drivers"
    team_url = f"{BASE_URL}/en/results/{year}/team"
    races_url = f"{BASE_URL}/en/results/{year}/races"

    driver_source = f"f1-official-{year}-drivers"
    constructor_source = f"f1-official-{year}-constructors"
    races_source = f"f1-official-{year}-races"

    drivers_catalog: dict[str, dict[str, Any]] = {}
    teams_catalog: dict[str, dict[str, Any]] = {}
    circuits_catalog: dict[str, dict[str, Any]] = {}
    data_sources = [
        source_record(driver_source, f"Formula1.com {year} Drivers' Standings", driver_url, retrieved_at, "Official F1 result page parsed into PITLINE seed format."),
        source_record(constructor_source, f"Formula1.com {year} Teams' Standings", team_url, retrieved_at, "Official F1 result page parsed into PITLINE seed format."),
    ]
    if include_races:
        data_sources.append(source_record(
            races_source,
            f"Formula1.com {year} Race Results",
            races_url,
            retrieved_at,
            "Official F1 race-results page parsed into PITLINE race-weekend skeleton format.",
        ))

    driver_rows = parse_result_table(driver_url)[1:]
    driver_standings: list[dict[str, Any]] = []
    driver_team_seasons: dict[str, dict[str, Any]] = {}

    for row in driver_rows:
        if len(row) < 5:
            continue
        position = parse_position(row[0].text)
        if position is None:
            continue
        driver_name, code = code_from_driver_text(row[1].text)
        driver_id = driver_id_from_href(row[1].href, driver_name)
        team_id, team_display = canonical_team(row[3].text)
        points = compact_number(parse_points(row[4].text))

        drivers_catalog[driver_id] = {
            "id": driver_id,
            "permanentNumber": None,
            "code": code,
            "displayNameZh": driver_name,
            "displayNameEn": driver_name,
            "givenName": driver_name.split(" ", 1)[0] if " " in driver_name else None,
            "familyName": driver_name.rsplit(" ", 1)[-1] if " " in driver_name else driver_name,
            "nationality": row[2].text,
            "countryCode": row[2].text,
            "dateOfBirth": None,
            "headshotUrl": None,
            "profileUrl": full_url(row[1].href),
            "sourceId": driver_source,
        }
        teams_catalog[team_id] = {
            "id": team_id,
            "displayNameZh": team_display,
            "displayNameEn": team_display,
            "shortName": team_display,
            "code": team_id[:3].upper(),
            "country": None,
            "countryCode": None,
            "baseLocation": None,
            "primaryColor": None,
            "accentColor": None,
            "logoUrl": None,
            "profileUrl": full_url(row[3].href),
            "sourceId": driver_source,
        }

        driver_standings.append(
            {
                "id": f"{year}-driver-standings-{position}-{driver_id}",
                "year": year,
                "driverId": driver_id,
                "position": position,
                "points": points,
                "sourceId": driver_source,
                "officialTeamName": row[3].text,
            }
        )
        mapping_id = f"{year}-{driver_id}-{team_id}-race"
        driver_team_seasons[mapping_id] = {
            "id": mapping_id,
            "driverId": driver_id,
            "teamId": team_id,
            "year": year,
            "roundStart": 1,
            "roundEnd": None,
            "role": "race",
            "carNumber": None,
            "sourceId": driver_source,
            "officialTeamName": row[3].text,
        }

    try:
        constructor_rows = parse_result_table(team_url)[1:]
    except (RuntimeError, ValueError) as error:
        print(f"  constructor standings skipped for {year}: {error}", file=sys.stderr)
        constructor_rows = []
    constructor_standings: list[dict[str, Any]] = []
    team_season_identities: dict[str, dict[str, Any]] = {}

    for row in constructor_rows:
        if len(row) < 3:
            continue
        position = parse_position(row[0].text)
        if position is None:
            continue
        team_id, team_display = canonical_team(row[1].text)
        points = compact_number(parse_points(row[2].text))

        teams_catalog[team_id] = {
            "id": team_id,
            "displayNameZh": team_display,
            "displayNameEn": team_display,
            "shortName": team_display,
            "code": team_id[:3].upper(),
            "country": None,
            "countryCode": None,
            "baseLocation": None,
            "primaryColor": None,
            "accentColor": None,
            "logoUrl": None,
            "profileUrl": full_url(row[1].href),
            "sourceId": constructor_source,
        }
        constructor_standings.append(
            {
                "id": f"{year}-constructor-standings-{position}-{team_id}",
                "year": year,
                "teamId": team_id,
                "position": position,
                "points": points,
                "sourceId": constructor_source,
                "officialTeamName": row[1].text,
            }
        )
        identity_id = f"{year}-{team_id}"
        team_season_identities[identity_id] = {
            "id": identity_id,
            "teamId": team_id,
            "year": year,
            "entrantName": row[1].text,
            "chassisName": None,
            "engineName": None,
            "teamPrincipal": None,
            "technicalChief": None,
            "primaryColor": None,
            "accentColor": None,
            "sourceId": constructor_source,
        }

    races: list[dict[str, Any]] = []

    if include_races:
        race_rows = parse_result_table(races_url)[1:]
        seen_race_keys: set[str] = set()
        used_race_ids: set[str] = set()
        for index, row in enumerate(race_rows, start=1):
            if len(row) < 6:
                continue
            race_name = row[0].text
            race_slug, formula1_race_key = race_slug_from_href(row[0].href, race_name)
            dedupe_key = formula1_race_key or full_url(row[0].href) or f"{race_slug}-{row[1].text}"
            if dedupe_key in seen_race_keys:
                continue
            seen_race_keys.add(dedupe_key)

            base_race_id = f"{year}-{race_slug}"
            race_id = base_race_id
            if race_id in used_race_ids:
                suffix = formula1_race_key or str(index)
                race_id = f"{base_race_id}-{suffix}"
            used_race_ids.add(race_id)
            circuit_id = f"unknown-{race_slug}"
            race_date = parse_race_date(row[1].text, year)
            winner_name, winner_code = code_from_driver_text(row[2].text)
            winning_team_id, _ = canonical_team(row[3].text)

            circuits_catalog[circuit_id] = {
                "id": circuit_id,
                "displayNameZh": f"{race_name} 赛道待补齐",
                "displayNameEn": f"{race_name} circuit pending enrichment",
                "city": None,
                "country": None,
                "countryCode": None,
                "latitude": None,
                "longitude": None,
                "lengthKm": None,
                "corners": None,
                "firstGrandPrixYear": None,
                "raceLaps": int(row[4].text) if row[4].text.isdigit() else None,
                "lapRecord": None,
                "trackMapPath": None,
                "trackMapViewBox": None,
                "sourceId": races_source,
                "notes": "Placeholder circuit generated from Formula1.com race-results table; enrich from official race/schedule pages in a later phase.",
            }
            races.append(
                {
                    "id": race_id,
                    "year": year,
                    "round": index,
                    "circuitId": circuit_id,
                    "meetingKey": None,
                    "formula1RaceKey": formula1_race_key,
                    "grandPrixNameZh": f"{race_name}大奖赛",
                    "grandPrixNameEn": race_name if race_name.endswith("Grand Prix") else f"{race_name} Grand Prix",
                    "officialEventName": race_name,
                    "countryCode": None,
                    "status": "done",
                    "weekendStartAt": None,
                    "weekendEndAt": None,
                    "raceStartAt": race_date,
                    "raceDateText": row[1].text,
                    "timeZoneIdentifier": None,
                    "officialUrl": full_url(row[0].href),
                    "sourceId": races_source,
                    "winnerName": winner_name,
                    "winnerCode": winner_code,
                    "winningTeamId": winning_team_id,
                    "winningTeamName": row[3].text,
                    "laps": int(row[4].text) if row[4].text.isdigit() else None,
                    "winningTime": row[5].text,
                    "notes": "First-pass race result skeleton from Formula1.com; circuit metadata and full classification are not included in this endpoint.",
                }
            )

    season = {
        "year": year,
        "name": f"{year} Formula 1 Season",
        "currentRound": len(races),
        "completedRounds": len(races),
        "totalRounds": len(races),
        "phase": "in-progress" if year == max(YEARS) else "completed",
        "sourceId": races_source if include_races else driver_source,
        "notes": "Round count is based on Formula1.com race-results rows, not the full future schedule for an in-progress season."
        if include_races
        else "Standings-only historical seed; race-weekend skeletons intentionally omitted to avoid placeholder circuit data.",
    }

    return {
        "dataSources": data_sources,
        "drivers": list(drivers_catalog.values()),
        "teams": list(teams_catalog.values()),
        "circuits": list(circuits_catalog.values()),
        "season": season,
        "driverStandings": driver_standings,
        "constructorStandings": constructor_standings,
        "driverTeamSeasons": sorted(driver_team_seasons.values(), key=lambda item: item["id"]),
        "teamSeasonIdentities": sorted(team_season_identities.values(), key=lambda item: item["id"]),
        "races": races,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch PITLINE Phase 1 seeds from Formula1.com official result pages.")
    parser.add_argument("--years", nargs="*", type=int, default=list(YEARS), help="Years to fetch. Defaults to 2020 2021 ... 2026.")
    parser.add_argument("--delay", type=float, default=0.4, help="Delay between years to be gentle with the official site.")
    parser.add_argument("--standings-only", action="store_true", help="Fetch drivers/constructors/team identities without generating race-weekend skeletons.")
    parser.add_argument("--keep-going", action="store_true", help="Skip failed years and still write successful years plus catalog updates.")
    args = parser.parse_args()

    retrieved_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")

    all_sources: list[dict[str, Any]] = []
    all_drivers: list[dict[str, Any]] = read_json(DATA_SEEDS / "catalog" / "drivers.json", [])
    all_teams: list[dict[str, Any]] = read_json(DATA_SEEDS / "catalog" / "teams.json", [])
    all_circuits: list[dict[str, Any]] = read_json(DATA_SEEDS / "catalog" / "circuits.json", [])
    manifest: dict[str, Any] = {"retrievedAt": retrieved_at, "years": {}}
    failed_years: dict[str, str] = {}

    for year in args.years:
        try:
            collected = collect_year(year, retrieved_at, include_races=not args.standings_only)
        except (RuntimeError, urllib.error.URLError, TimeoutError, OSError, ValueError) as error:
            print(f"Failed to fetch {year}: {error}", file=sys.stderr)
            if not args.keep_going:
                return 1
            failed_years[str(year)] = str(error)
            manifest["years"][str(year)] = {"error": str(error)}
            continue

        season_dir = DATA_SEEDS / "seasons" / str(year)
        write_json(season_dir / "season.json", collected["season"])
        write_json(season_dir / "driver_standings.json", collected["driverStandings"])
        write_json(season_dir / "constructor_standings.json", collected["constructorStandings"])
        write_json(season_dir / "driver_team_seasons.json", collected["driverTeamSeasons"])
        write_json(season_dir / "team_season_identities.json", collected["teamSeasonIdentities"])
        if args.standings_only:
            race_path = season_dir / "races.json"
            if race_path.exists():
                write_json(race_path, [])
        else:
            write_json(season_dir / "races.json", collected["races"])

        all_sources.extend(collected["dataSources"])
        all_drivers = merge_by_id(all_drivers, collected["drivers"])
        all_teams = merge_by_id(all_teams, collected["teams"])
        all_circuits = merge_by_id(all_circuits, collected["circuits"])

        manifest["years"][str(year)] = {
            "driverStandings": len(collected["driverStandings"]),
            "constructorStandings": len(collected["constructorStandings"]),
            "driverTeamSeasons": len(collected["driverTeamSeasons"]),
            "teamSeasonIdentities": len(collected["teamSeasonIdentities"]),
            "races": len(collected["races"]),
        }
        time.sleep(args.delay)

    existing_sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id(existing_sources, all_sources))
    write_json(DATA_SEEDS / "catalog" / "drivers.json", all_drivers)
    write_json(DATA_SEEDS / "catalog" / "teams.json", all_teams)
    write_json(DATA_SEEDS / "catalog" / "circuits.json", all_circuits)
    if failed_years:
        manifest["failedYears"] = failed_years
    write_json(DATA_SEEDS / "manifest.json", manifest)

    if failed_years:
        print(f"Seed fetch complete with {len(failed_years)} skipped year(s).")
    else:
        print("Seed fetch complete.")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
