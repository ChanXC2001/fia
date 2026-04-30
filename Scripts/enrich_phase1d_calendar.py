#!/usr/bin/env python3
"""Phase 1D official calendar and race session enrichment.

This phase fills the gap between Formula1.com result pages, which only expose
completed races, and the app's need for a full current-season schedule with
future sessions. It writes seed JSON only; it does not modify app resources.
"""

from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import re
import sys
import time
from html.parser import HTMLParser
from pathlib import Path
from typing import Any

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from fetch_f1_official_seeds import DATA_SEEDS, BASE_URL, fetch_html, read_json, source_record, write_json  # noqa: E402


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

SESSION_TYPES = {
    "Practice 1": ("FP1", "练习赛 1"),
    "Practice 2": ("FP2", "练习赛 2"),
    "Practice 3": ("FP3", "练习赛 3"),
    "Sprint Qualifying": ("SQ", "冲刺排位赛"),
    "Sprint": ("SPR", "冲刺赛"),
    "Qualifying": ("Q", "排位赛"),
    "Race": ("RACE", "正赛"),
}

# Source of truth: Formula1.com /en/racing/2026 as observed for Phase 1D.
# This list intentionally mirrors the official current 22-round calendar. It is
# paired with per-race page fetching so session times and circuit facts can still
# be refreshed without changing the static round map.
CALENDAR_2026 = [
    {
        "round": 1,
        "slug": "australia",
        "meetingName": "Australia",
        "grandPrixNameZh": "澳大利亚大奖赛",
        "eventTitle": "FORMULA 1 QATAR AIRWAYS AUSTRALIAN GRAND PRIX 2026",
        "dateRange": "06 - 08 Mar",
        "countryCode": "AU",
        "circuitId": "albert-park-grand-prix-circuit",
    },
    {
        "round": 2,
        "slug": "china",
        "meetingName": "China",
        "grandPrixNameZh": "中国大奖赛",
        "eventTitle": "FORMULA 1 HEINEKEN CHINESE GRAND PRIX 2026",
        "dateRange": "13 - 15 Mar",
        "countryCode": "CN",
        "circuitId": "shanghai-international-circuit",
    },
    {
        "round": 3,
        "slug": "japan",
        "meetingName": "Japan",
        "grandPrixNameZh": "日本大奖赛",
        "eventTitle": "FORMULA 1 ARAMCO JAPANESE GRAND PRIX 2026",
        "dateRange": "27 - 29 Mar",
        "countryCode": "JP",
        "circuitId": "suzuka-circuit",
    },
    {
        "round": 4,
        "slug": "miami",
        "meetingName": "Miami",
        "grandPrixNameZh": "迈阿密大奖赛",
        "eventTitle": "FORMULA 1 CRYPTO.COM MIAMI GRAND PRIX 2026",
        "dateRange": "01 - 03 May",
        "countryCode": "US",
        "circuitId": "miami-international-autodrome",
    },
    {
        "round": 5,
        "slug": "canada",
        "meetingName": "Canada",
        "grandPrixNameZh": "加拿大大奖赛",
        "eventTitle": "FORMULA 1 LENOVO GRAND PRIX DU CANADA 2026",
        "dateRange": "22 - 24 May",
        "countryCode": "CA",
        "circuitId": "circuit-gilles-villeneuve",
    },
    {
        "round": 6,
        "slug": "monaco",
        "meetingName": "Monaco",
        "grandPrixNameZh": "摩纳哥大奖赛",
        "eventTitle": "FORMULA 1 LOUIS VUITTON GRAND PRIX DE MONACO 2026",
        "dateRange": "05 - 07 Jun",
        "countryCode": "MC",
        "circuitId": "circuit-de-monaco",
    },
    {
        "round": 7,
        "slug": "barcelona-catalunya",
        "meetingName": "Barcelona-Catalunya",
        "grandPrixNameZh": "巴塞罗那-加泰罗尼亚大奖赛",
        "eventTitle": "FORMULA 1 MSC CRUISES GRAN PREMIO DE BARCELONA-CATALUNYA 2026",
        "dateRange": "12 - 14 Jun",
        "countryCode": "ES",
        "circuitId": "circuit-de-barcelona-catalunya",
    },
    {
        "round": 8,
        "slug": "austria",
        "meetingName": "Austria",
        "grandPrixNameZh": "奥地利大奖赛",
        "eventTitle": "FORMULA 1 LENOVO AUSTRIAN GRAND PRIX 2026",
        "dateRange": "26 - 28 Jun",
        "countryCode": "AT",
        "circuitId": "red-bull-ring",
    },
    {
        "round": 9,
        "slug": "great-britain",
        "meetingName": "Great Britain",
        "grandPrixNameZh": "英国大奖赛",
        "eventTitle": "FORMULA 1 PIRELLI BRITISH GRAND PRIX 2026",
        "dateRange": "03 - 05 Jul",
        "countryCode": "GB",
        "circuitId": "silverstone-circuit",
    },
    {
        "round": 10,
        "slug": "belgium",
        "meetingName": "Belgium",
        "grandPrixNameZh": "比利时大奖赛",
        "eventTitle": "FORMULA 1 MOËT & CHANDON BELGIAN GRAND PRIX 2026",
        "dateRange": "17 - 19 Jul",
        "countryCode": "BE",
        "circuitId": "circuit-de-spa-francorchamps",
    },
    {
        "round": 11,
        "slug": "hungary",
        "meetingName": "Hungary",
        "grandPrixNameZh": "匈牙利大奖赛",
        "eventTitle": "FORMULA 1 AWS HUNGARIAN GRAND PRIX 2026",
        "dateRange": "24 - 26 Jul",
        "countryCode": "HU",
        "circuitId": "hungaroring",
    },
    {
        "round": 12,
        "slug": "netherlands",
        "meetingName": "Netherlands",
        "grandPrixNameZh": "荷兰大奖赛",
        "eventTitle": "FORMULA 1 HEINEKEN DUTCH GRAND PRIX 2026",
        "dateRange": "21 - 23 Aug",
        "countryCode": "NL",
        "circuitId": "circuit-zandvoort",
    },
    {
        "round": 13,
        "slug": "italy",
        "meetingName": "Italy",
        "grandPrixNameZh": "意大利大奖赛",
        "eventTitle": "FORMULA 1 PIRELLI GRAN PREMIO D’ITALIA 2026",
        "dateRange": "04 - 06 Sep",
        "countryCode": "IT",
        "circuitId": "autodromo-nazionale-monza",
    },
    {
        "round": 14,
        "slug": "spain",
        "meetingName": "Spain",
        "grandPrixNameZh": "西班牙大奖赛",
        "eventTitle": "FORMULA 1 TAG HEUER GRAN PREMIO DE ESPAÑA 2026",
        "dateRange": "11 - 13 Sep",
        "countryCode": "ES",
        "circuitId": "madring",
    },
    {
        "round": 15,
        "slug": "azerbaijan",
        "meetingName": "Azerbaijan",
        "grandPrixNameZh": "阿塞拜疆大奖赛",
        "eventTitle": "FORMULA 1 QATAR AIRWAYS AZERBAIJAN GRAND PRIX 2026",
        "dateRange": "24 - 26 Sep",
        "countryCode": "AZ",
        "circuitId": "baku-city-circuit",
    },
    {
        "round": 16,
        "slug": "singapore",
        "meetingName": "Singapore",
        "grandPrixNameZh": "新加坡大奖赛",
        "eventTitle": "FORMULA 1 SINGAPORE AIRLINES SINGAPORE GRAND PRIX 2026",
        "dateRange": "09 - 11 Oct",
        "countryCode": "SG",
        "circuitId": "marina-bay-street-circuit",
    },
    {
        "round": 17,
        "slug": "united-states",
        "meetingName": "United States",
        "grandPrixNameZh": "美国大奖赛",
        "eventTitle": "FORMULA 1 MSC CRUISES UNITED STATES GRAND PRIX 2026",
        "dateRange": "23 - 25 Oct",
        "countryCode": "US",
        "circuitId": "circuit-of-the-americas",
    },
    {
        "round": 18,
        "slug": "mexico",
        "meetingName": "Mexico",
        "grandPrixNameZh": "墨西哥城大奖赛",
        "eventTitle": "FORMULA 1 GRAN PREMIO DE LA CIUDAD DE MÉXICO 2026",
        "dateRange": "30 Oct - 01 Nov",
        "countryCode": "MX",
        "circuitId": "aut-dromo-hermanos-rodr-guez",
    },
    {
        "round": 19,
        "slug": "brazil",
        "meetingName": "Brazil",
        "grandPrixNameZh": "圣保罗大奖赛",
        "eventTitle": "FORMULA 1 MSC CRUISES GRANDE PRÊMIO DE SÃO PAULO 2026",
        "dateRange": "06 - 08 Nov",
        "countryCode": "BR",
        "circuitId": "aut-dromo-jos-carlos-pace",
    },
    {
        "round": 20,
        "slug": "las-vegas",
        "meetingName": "Las Vegas",
        "grandPrixNameZh": "拉斯维加斯大奖赛",
        "eventTitle": "FORMULA 1 HEINEKEN LAS VEGAS GRAND PRIX 2026",
        "dateRange": "19 - 21 Nov",
        "countryCode": "US",
        "circuitId": "las-vegas-strip-circuit",
    },
    {
        "round": 21,
        "slug": "qatar",
        "meetingName": "Qatar",
        "grandPrixNameZh": "卡塔尔大奖赛",
        "eventTitle": "FORMULA 1 QATAR AIRWAYS QATAR GRAND PRIX 2026",
        "dateRange": "27 - 29 Nov",
        "countryCode": "QA",
        "circuitId": "lusail-international-circuit",
    },
    {
        "round": 22,
        "slug": "abu-dhabi",
        "pathSlug": "united-arab-emirates",
        "meetingName": "Abu Dhabi",
        "grandPrixNameZh": "阿布扎比大奖赛",
        "eventTitle": "FORMULA 1 ETIHAD AIRWAYS ABU DHABI GRAND PRIX 2026",
        "dateRange": "04 - 06 Dec",
        "countryCode": "AE",
        "circuitId": "yas-marina-circuit",
    },
]

COMPLETED_SESSION_FALLBACKS_2026 = {
    "australia": [
        ("FP1", "练习赛 1", "Practice 1", "2026-03-06T01:30:00Z", "2026-03-06T02:30:00Z"),
        ("FP2", "练习赛 2", "Practice 2", "2026-03-06T05:00:00Z", "2026-03-06T06:00:00Z"),
        ("FP3", "练习赛 3", "Practice 3", "2026-03-07T01:30:00Z", "2026-03-07T02:30:00Z"),
        ("Q", "排位赛", "Qualifying", "2026-03-07T05:00:00Z", "2026-03-07T06:00:00Z"),
        ("RACE", "正赛", "Race", "2026-03-08T04:00:00Z", "2026-03-08T06:00:00Z"),
    ],
    "china": [
        ("FP1", "练习赛 1", "Practice 1", "2026-03-13T03:30:00Z", "2026-03-13T04:30:00Z"),
        ("SQ", "冲刺排位赛", "Sprint Qualifying", "2026-03-13T07:30:00Z", "2026-03-13T08:14:00Z"),
        ("SPR", "冲刺赛", "Sprint", "2026-03-14T03:00:00Z", "2026-03-14T04:00:00Z"),
        ("Q", "排位赛", "Qualifying", "2026-03-14T07:00:00Z", "2026-03-14T08:00:00Z"),
        ("RACE", "正赛", "Race", "2026-03-15T07:00:00Z", "2026-03-15T09:00:00Z"),
    ],
    "japan": [
        ("FP1", "练习赛 1", "Practice 1", "2026-03-27T02:30:00Z", "2026-03-27T03:30:00Z"),
        ("FP2", "练习赛 2", "Practice 2", "2026-03-27T06:00:00Z", "2026-03-27T07:00:00Z"),
        ("FP3", "练习赛 3", "Practice 3", "2026-03-28T02:30:00Z", "2026-03-28T03:30:00Z"),
        ("Q", "排位赛", "Qualifying", "2026-03-28T06:00:00Z", "2026-03-28T07:00:00Z"),
        ("RACE", "正赛", "Race", "2026-03-29T05:00:00Z", "2026-03-29T07:00:00Z"),
    ],
}


class TextPartsParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.parts: list[str] = []

    def handle_data(self, data: str) -> None:
        value = re.sub(r"\s+", " ", html.unescape(data)).strip()
        if value:
            self.parts.append(value)


def text_parts(html_text: str) -> list[str]:
    parser = TextPartsParser()
    parser.feed(html_text)
    return parser.parts


def parse_date_range(value: str, year: int) -> tuple[str, str]:
    first = re.match(r"(\d{2}) - (\d{2}) ([A-Za-z]{3})", value)
    if first:
        month = MONTHS[first.group(3).title()]
        start = dt.date(year, month, int(first.group(1)))
        end = dt.date(year, month, int(first.group(2)))
        return start.isoformat(), end.isoformat()

    cross_month = re.match(r"(\d{2}) ([A-Za-z]{3}) - (\d{2}) ([A-Za-z]{3})", value)
    if cross_month:
        start = dt.date(year, MONTHS[cross_month.group(2).title()], int(cross_month.group(1)))
        end = dt.date(year, MONTHS[cross_month.group(4).title()], int(cross_month.group(3)))
        return start.isoformat(), end.isoformat()

    raise ValueError(f"Unsupported date range: {value}")


def utc_iso(date_value: dt.date, time_value: str) -> str:
    hour, minute = [int(part) for part in time_value.split(":", 1)]
    return dt.datetime(date_value.year, date_value.month, date_value.day, hour, minute, tzinfo=dt.timezone.utc).isoformat().replace("+00:00", "Z")


def session_status(start_at: str | None, end_at: str | None, now: dt.datetime) -> str:
    if not start_at:
        return "idle"
    start = dt.datetime.fromisoformat(start_at.replace("Z", "+00:00"))
    end = dt.datetime.fromisoformat((end_at or start_at).replace("Z", "+00:00"))
    if end < now:
        return "done"
    if start <= now <= end:
        return "live"
    return "soon"


def race_status(weekend_end_at: str, round_number: int, completed_rounds: int, now: dt.datetime) -> str:
    end = dt.datetime.fromisoformat(f"{weekend_end_at}T23:59:59+00:00")
    if round_number <= completed_rounds or end < now:
        return "done"
    if round_number == completed_rounds + 1:
        return "next"
    return "upcoming"


def parse_sessions(html_text: str, race_id: str, source_id: str, now: dt.datetime) -> list[dict[str, Any]]:
    parts = text_parts(html_text)
    sessions: list[dict[str, Any]] = []
    index = 0
    while index < len(parts):
        if not re.fullmatch(r"\d{2}", parts[index]):
            index += 1
            continue
        if index + 3 >= len(parts) or parts[index + 1] not in MONTHS or parts[index + 2] not in SESSION_TYPES:
            index += 1
            continue

        day = int(parts[index])
        month = MONTHS[parts[index + 1]]
        session_name = parts[index + 2]
        session_type, session_name_zh = SESSION_TYPES[session_name]
        start_time = parts[index + 3]
        if not re.fullmatch(r"\d{2}:\d{2}", start_time):
            index += 1
            continue

        date_value = dt.date(2026, month, day)
        start_at = utc_iso(date_value, start_time)
        end_at: str | None = None
        next_index = index + 4
        if next_index + 1 < len(parts) and parts[next_index] == "-" and re.fullmatch(r"\d{2}:\d{2}", parts[next_index + 1]):
            end_at = utc_iso(date_value, parts[next_index + 1])
            next_index += 2
        elif session_type == "RACE":
            end_at = (dt.datetime.fromisoformat(start_at.replace("Z", "+00:00")) + dt.timedelta(hours=2)).isoformat().replace("+00:00", "Z")

        sessions.append(
            {
                "id": f"{race_id}-{session_type.lower()}",
                "raceWeekendId": race_id,
                "sessionKey": None,
                "sessionType": session_type,
                "displayNameZh": session_name_zh,
                "displayNameEn": session_name,
                "startAt": start_at,
                "endAt": end_at,
                "timeZoneIdentifier": "UTC",
                "status": session_status(start_at, end_at, now),
                "sourceId": source_id,
            }
        )
        index = next_index

    return sessions


def clean_text(value: str | None) -> str:
    value = re.sub(r"<[^>]+>", "", value or "")
    return re.sub(r"\s+", " ", html.unescape(value)).strip()


def parse_float_km(value: str | None) -> float | None:
    if not value:
        return None
    match = re.search(r"([0-9]+(?:\.[0-9]+)?)\s*km", value, re.IGNORECASE)
    return float(match.group(1)) if match else None


def parse_int(value: str | None) -> int | None:
    if not value:
        return None
    match = re.search(r"\d+", value)
    return int(match.group(0)) if match else None


def parse_circuit_facts(html_text: str) -> dict[str, Any]:
    facts: dict[str, Any] = {}
    for match in re.finditer(
        r"<dt[^>]*>(.*?)</dt>\s*<dd[^>]*>(.*?)</dd>(?:\s*<span[^>]*>(.*?)</span>)?",
        html_text,
        flags=re.DOTALL,
    ):
        label = clean_text(match.group(1))
        value = clean_text(match.group(2))
        extra = clean_text(match.group(3))
        if label == "Circuit Length":
            facts["lengthKm"] = parse_float_km(value)
        elif label == "First Grand Prix":
            facts["firstGrandPrixYear"] = parse_int(value)
        elif label == "Number of Laps":
            facts["raceLaps"] = parse_int(value)
        elif label == "Fastest lap time" and value != "--":
            facts["lapRecord"] = f"{value} · {extra}" if extra else value
        elif label == "Race Distance":
            facts["raceDistanceKm"] = parse_float_km(value)
    return {key: value for key, value in facts.items() if value is not None}


def parse_meeting_key(html_text: str) -> str | None:
    match = re.search(r"meeting=(\d+)", html_text)
    return match.group(1) if match else None


def fallback_sessions(slug: str, race_id: str, source_id: str, now: dt.datetime) -> list[dict[str, Any]]:
    sessions = []
    for session_type, zh, en, start_at, end_at in COMPLETED_SESSION_FALLBACKS_2026.get(slug, []):
        sessions.append(
            {
                "id": f"{race_id}-{session_type.lower()}",
                "raceWeekendId": race_id,
                "sessionKey": None,
                "sessionType": session_type,
                "displayNameZh": zh,
                "displayNameEn": en,
                "startAt": start_at,
                "endAt": end_at,
                "timeZoneIdentifier": "UTC",
                "status": session_status(start_at, end_at, now),
                "sourceId": source_id,
            }
        )
    return sessions


def merge_by_id(items: list[dict[str, Any]]) -> list[dict[str, Any]]:
    merged: dict[str, dict[str, Any]] = {}
    for item in items:
        current = merged.get(item["id"], {})
        merged[item["id"]] = {**current, **item}
    return sorted(merged.values(), key=lambda item: item["id"])


def ensure_madring(circuits: list[dict[str, Any]], facts: dict[str, Any], source_id: str) -> list[dict[str, Any]]:
    items = {item["id"]: dict(item) for item in circuits}
    item = items.get(
        "madring",
        {
            "id": "madring",
            "displayNameZh": "Madring 马德里赛道",
            "displayNameEn": "Madring",
            "city": "Madrid",
            "country": "西班牙",
            "countryCode": "ES",
            "latitude": None,
            "longitude": None,
            "lengthKm": None,
            "corners": 22,
            "firstGrandPrixYear": 2026,
            "raceLaps": None,
            "raceDistanceKm": None,
            "lapRecord": None,
            "trackMapPath": None,
            "trackMapViewBox": None,
            "sourceId": source_id,
            "notes": "Added in Phase 1D from Formula1.com 2026 Spanish Grand Prix page.",
        },
    )
    item.update(facts)
    item["sourceId"] = source_id
    items["madring"] = item
    return sorted(items.values(), key=lambda value: value["id"])


def build_calendar(args: argparse.Namespace) -> int:
    year = args.year
    if year != 2026:
        raise ValueError("Phase 1D currently supports the 2026 current-season calendar.")

    now = dt.datetime.now(dt.timezone.utc)
    retrieved_at = now.replace(microsecond=0).isoformat().replace("+00:00", "Z")
    calendar_url = f"{BASE_URL}/en/racing/{year}"
    calendar_source_id = f"f1-official-{year}-calendar"

    existing_races = {item["id"]: item for item in read_json(DATA_SEEDS / "seasons" / str(year) / "races.json", [])}
    existing_sources = read_json(DATA_SEEDS / "catalog" / "data_sources.json", [])
    source_records = [
        source_record(
            calendar_source_id,
            f"Formula1.com {year} official race calendar",
            calendar_url,
            retrieved_at,
            "Official Formula1.com race calendar parsed into PITLINE current-season schedule seed.",
        )
    ]

    all_sessions: list[dict[str, Any]] = []
    all_races: list[dict[str, Any]] = []
    session_counts: dict[str, int] = {}
    circuit_facts_by_id: dict[str, dict[str, Any]] = {}

    completed_rounds = max((race["round"] for race in existing_races.values() if race.get("status") == "done"), default=0)

    for item in CALENDAR_2026:
        race_id = f"{year}-{item['slug']}"
        source_id = f"f1-official-{year}-{item['slug']}-schedule"
        path_slug = item.get("pathSlug", item["slug"])
        official_url = f"{BASE_URL}/en/racing/{year}/{path_slug}"
        weekend_start_at, weekend_end_at = parse_date_range(item["dateRange"], year)
        race = dict(existing_races.get(race_id, {}))
        html_text = ""
        sessions: list[dict[str, Any]] = []
        meeting_key = race.get("meetingKey")

        try:
            if args.fetch:
                html_text = fetch_html(official_url, attempts=2)
                sessions = parse_sessions(html_text, race_id, source_id, now)
                meeting_key = meeting_key or parse_meeting_key(html_text)
                facts = parse_circuit_facts(html_text)
                if facts:
                    circuit_facts_by_id[item["circuitId"]] = facts
        except Exception as error:
            if not args.allow_partial:
                raise
            print(f"schedule fetch skipped for {race_id}: {error}", flush=True)

        if not sessions:
            sessions = fallback_sessions(item["slug"], race_id, source_id, now)

        race_session = next((session for session in sessions if session["sessionType"] == "RACE"), None)
        status = race_status(weekend_end_at, item["round"], completed_rounds, now)
        race.update(
            {
                "id": race_id,
                "year": year,
                "round": item["round"],
                "circuitId": item["circuitId"],
                "meetingKey": meeting_key,
                "formula1RaceKey": race.get("formula1RaceKey") or meeting_key,
                "grandPrixNameZh": item["grandPrixNameZh"],
                "grandPrixNameEn": f"{item['meetingName']} Grand Prix" if item["meetingName"] not in {"Barcelona-Catalunya", "Abu Dhabi"} else race.get("grandPrixNameEn", f"{item['meetingName']} Grand Prix"),
                "officialEventName": item["meetingName"],
                "countryCode": item["countryCode"],
                "status": status,
                "weekendStartAt": sessions[0]["startAt"] if sessions else weekend_start_at,
                "weekendEndAt": weekend_end_at,
                "raceStartAt": race_session["startAt"] if race_session else race.get("raceStartAt") or weekend_end_at,
                "raceDateText": item["dateRange"],
                "timeZoneIdentifier": "UTC",
                "officialUrl": official_url,
                "sourceId": race.get("sourceId") if status == "done" and race.get("sourceId") else calendar_source_id,
                "officialTitle": item["eventTitle"],
                "officialDateRange": item["dateRange"],
                "notes": "Phase 1D current-season calendar row merged from Formula1.com racing schedule and result seeds.",
            }
        )
        all_races.append(race)
        all_sessions.extend(sessions)
        session_counts[race_id] = len(sessions)

        source_records.append(
            source_record(
                source_id,
                f"Formula1.com {year} {item['meetingName']} Grand Prix schedule",
                official_url,
                retrieved_at,
                "Official Formula1.com race page parsed into PITLINE race_sessions seed.",
            )
        )
        time.sleep(args.delay)

    season_path = DATA_SEEDS / "seasons" / str(year) / "season.json"
    season = read_json(season_path, {})
    next_round = min((race["round"] for race in all_races if race["status"] in {"next", "live"}), default=completed_rounds)
    season.update(
        {
            "year": year,
            "name": f"{year} Formula 1 Season",
            "currentRound": next_round,
            "completedRounds": completed_rounds,
            "totalRounds": len(all_races),
            "phase": "in-progress",
            "sourceId": calendar_source_id,
            "notes": "Phase 1D total round count is based on Formula1.com current official race calendar, not only completed results.",
        }
    )

    circuits = read_json(DATA_SEEDS / "catalog" / "circuits.json", [])
    by_circuit = {circuit["id"]: dict(circuit) for circuit in circuits}
    for circuit_id, facts in circuit_facts_by_id.items():
        if circuit_id == "madring":
            continue
        if circuit_id in by_circuit:
            by_circuit[circuit_id].update(facts)
            by_circuit[circuit_id]["sourceId"] = f"f1-official-circuit-facts-{circuit_id}"
    circuits = sorted(by_circuit.values(), key=lambda circuit: circuit["id"])
    circuits = ensure_madring(circuits, circuit_facts_by_id.get("madring", {}), "f1-official-2026-spain-schedule")

    fact_records = read_json(DATA_SEEDS / "catalog" / "circuit_facts_official.json", [])
    facts_by_circuit = {item["circuitId"]: item for item in fact_records}
    for item in CALENDAR_2026:
        circuit_id = item["circuitId"]
        facts = circuit_facts_by_id.get(circuit_id)
        if not facts:
            continue
        path_slug = item.get("pathSlug", item["slug"])
        facts_by_circuit[circuit_id] = {
            "circuitId": circuit_id,
            "raceId": f"{year}-{item['slug']}",
            "url": f"{BASE_URL}/en/racing/{year}/{path_slug}",
            **facts,
        }

    calendar = [
        {
            "id": race["id"],
            "year": race["year"],
            "round": race["round"],
            "slug": race["id"].split("-", 1)[1],
            "meetingKey": race.get("meetingKey"),
            "grandPrixNameZh": race["grandPrixNameZh"],
            "grandPrixNameEn": race["grandPrixNameEn"],
            "officialTitle": race.get("officialTitle"),
            "dateRange": race.get("officialDateRange"),
            "status": race["status"],
            "circuitId": race["circuitId"],
            "countryCode": race.get("countryCode"),
            "weekendStartAt": race.get("weekendStartAt"),
            "weekendEndAt": race.get("weekendEndAt"),
            "raceStartAt": race.get("raceStartAt"),
            "officialUrl": race.get("officialUrl"),
            "sourceId": calendar_source_id,
        }
        for race in all_races
    ]

    season_dir = DATA_SEEDS / "seasons" / str(year)
    write_json(season_dir / "season.json", season)
    write_json(season_dir / "calendar.json", calendar)
    write_json(season_dir / "races.json", sorted(all_races, key=lambda race: race["round"]))
    write_json(season_dir / "race_sessions.json", sorted(all_sessions, key=lambda session: (session["raceWeekendId"], session["startAt"] or "")))
    write_json(DATA_SEEDS / "catalog" / "circuits.json", circuits)
    write_json(DATA_SEEDS / "catalog" / "circuit_facts_official.json", [facts_by_circuit[key] for key in sorted(facts_by_circuit)])
    write_json(DATA_SEEDS / "catalog" / "data_sources.json", merge_by_id([*existing_sources, *source_records]))

    manifest = {
        "updatedAt": retrieved_at,
        "year": year,
        "calendarSource": calendar_url,
        "raceWeekends": len(all_races),
        "completedRounds": completed_rounds,
        "nextRound": next_round,
        "raceSessions": len(all_sessions),
        "sessionCounts": session_counts,
        "newCircuits": ["madring"],
        "notes": [
            "Generated from Formula1.com current official 2026 racing calendar and race detail pages.",
            "The current Formula1.com racing calendar lists 22 rounds as of this Phase 1D run.",
        ],
    }
    write_json(DATA_SEEDS / "phase1d_manifest.json", manifest)
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Enrich PITLINE seeds with official current-season calendar and session times.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--fetch", action="store_true", help="Fetch Formula1.com race pages for session times and circuit facts.")
    parser.add_argument("--allow-partial", action="store_true", help="Keep calendar rows even if one race page cannot be fetched.")
    parser.add_argument("--delay", type=float, default=0.1)
    args = parser.parse_args()
    return build_calendar(args)


if __name__ == "__main__":
    raise SystemExit(main())
