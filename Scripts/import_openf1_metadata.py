#!/usr/bin/env python3
"""Map OpenF1 meeting/session keys into PITLINE season seeds."""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
import unicodedata
from dataclasses import dataclass
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_METADATA_DIR = DATA_SEEDS / "openf1" / "metadata"
DEFAULT_MAPPING_REPORT = DATA_SEEDS / "openf1" / "openf1_mappings.json"


SESSION_LABELS: dict[str, tuple[str, str, str]] = {
    "FP1": ("fp1", "练习赛 1", "Practice 1"),
    "FP2": ("fp2", "练习赛 2", "Practice 2"),
    "FP3": ("fp3", "练习赛 3", "Practice 3"),
    "SQ": ("sq", "冲刺排位赛", "Sprint Qualifying"),
    "SPR": ("spr", "冲刺赛", "Sprint"),
    "Q": ("q", "排位赛", "Qualifying"),
    "RACE": ("race", "正赛", "Race"),
}

SESSION_ORDER = {
    "FP1": 10,
    "FP2": 20,
    "FP3": 30,
    "SQ": 40,
    "SPR": 50,
    "Q": 60,
    "RACE": 70,
}

REMOVE_TOKENS = {
    "formula",
    "one",
    "grand",
    "prix",
    "race",
    "racing",
    "round",
    "the",
    "of",
    "gp",
    "f1",
}


@dataclass(frozen=True)
class MatchResult:
    race_id: str
    meeting_key: str | None
    method: str
    score: float
    matched_name: str | None


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def value_text(value: Any) -> str:
    return "" if value is None else str(value)


def normalize_text(value: Any) -> str:
    text = unicodedata.normalize("NFKD", value_text(value)).encode("ascii", "ignore").decode("ascii")
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


def tokens(value: Any) -> set[str]:
    return {token for token in normalize_text(value).split() if token and token not in REMOVE_TOKENS}


def combined_race_tokens(race: dict[str, Any]) -> set[str]:
    values = [
        race.get("grandPrixNameEn"),
        race.get("officialEventName"),
        race.get("officialTitle"),
        race.get("city"),
        race.get("circuitId"),
    ]
    result: set[str] = set()
    for value in values:
        result.update(tokens(value))
    return result


def combined_meeting_tokens(meeting: dict[str, Any]) -> set[str]:
    values = [
        meeting.get("meeting_name"),
        meeting.get("meeting_official_name"),
        meeting.get("location"),
        meeting.get("circuit_short_name"),
        meeting.get("country_name"),
    ]
    result: set[str] = set()
    for value in values:
        result.update(tokens(value))
    return result


def parse_date(value: Any) -> dt.date | None:
    text = value_text(value)
    if not text:
        return None
    try:
        return dt.datetime.fromisoformat(text.replace("Z", "+00:00")).date()
    except ValueError:
        try:
            return dt.date.fromisoformat(text[:10])
        except ValueError:
            return None


def parse_datetime(value: Any) -> dt.datetime | None:
    text = value_text(value)
    if not text:
        return None
    try:
        parsed = dt.datetime.fromisoformat(text.replace("Z", "+00:00"))
        if parsed.tzinfo is None:
            parsed = parsed.replace(tzinfo=dt.timezone.utc)
        return parsed.astimezone(dt.timezone.utc)
    except ValueError:
        date_value = parse_date(text)
        if date_value:
            return dt.datetime(date_value.year, date_value.month, date_value.day, tzinfo=dt.timezone.utc)
    return None


def utc_iso(value: Any) -> str | None:
    parsed = parse_datetime(value)
    if not parsed:
        return None
    return parsed.replace(microsecond=0).isoformat().replace("+00:00", "Z")


def date_distance_score(race: dict[str, Any], meeting: dict[str, Any]) -> float:
    race_date = parse_date(race.get("raceStartAt")) or parse_date(race.get("weekendEndAt")) or parse_date(race.get("weekendStartAt"))
    start = parse_date(meeting.get("date_start"))
    end = parse_date(meeting.get("date_end")) or start
    if not race_date or not start:
        return 0.0
    if start <= race_date <= (end or start):
        return 35.0
    distance = min(abs((race_date - start).days), abs((race_date - (end or start)).days))
    if distance <= 1:
        return 28.0
    if distance <= 3:
        return 18.0
    if distance <= 7:
        return 8.0
    return 0.0


def name_score(race: dict[str, Any], meeting: dict[str, Any]) -> float:
    race_tokens = combined_race_tokens(race)
    meeting_tokens = combined_meeting_tokens(meeting)
    if not race_tokens or not meeting_tokens:
        return 0.0
    overlap = race_tokens & meeting_tokens
    if not overlap:
        return 0.0
    return 30.0 * (len(overlap) / max(1, min(len(race_tokens), len(meeting_tokens))))


def country_score(race: dict[str, Any], meeting: dict[str, Any]) -> float:
    race_country = value_text(race.get("countryCode")).upper()
    meeting_country = value_text(meeting.get("country_code")).upper()
    return 25.0 if race_country and race_country == meeting_country else 0.0


def meeting_name(meeting: dict[str, Any] | None) -> str | None:
    if not meeting:
        return None
    return meeting.get("meeting_name") or meeting.get("meeting_official_name")


def best_meeting_match(race: dict[str, Any], meetings: list[dict[str, Any]]) -> MatchResult:
    by_key = {
        value_text(meeting.get("meeting_key")): meeting
        for meeting in meetings
        if meeting.get("meeting_key") is not None
    }

    for candidate_key in [race.get("meetingKey"), race.get("formula1RaceKey")]:
        key = value_text(candidate_key)
        if key and key in by_key:
            meeting = by_key[key]
            return MatchResult(race["id"], key, "exact-key", 100.0, meeting_name(meeting))

    best: tuple[float, dict[str, Any] | None] = (0.0, None)
    for meeting in meetings:
        score = country_score(race, meeting) + date_distance_score(race, meeting) + name_score(race, meeting)
        if score > best[0]:
            best = (score, meeting)

    if best[1] is None or best[0] < 55.0:
        return MatchResult(race["id"], None, "unmatched", best[0], meeting_name(best[1]))
    return MatchResult(race["id"], value_text(best[1].get("meeting_key")), "fuzzy", best[0], meeting_name(best[1]))


def session_type_code(session: dict[str, Any]) -> str | None:
    name = normalize_text(f"{session.get('session_type', '')} {session.get('session_name', '')}")
    if "practice 1" in name or "free practice 1" in name or "fp1" in name:
        return "FP1"
    if "practice 2" in name or "free practice 2" in name or "fp2" in name:
        return "FP2"
    if "practice 3" in name or "free practice 3" in name or "fp3" in name:
        return "FP3"
    if "sprint shootout" in name or "sprint qualifying" in name:
        return "SQ"
    if "sprint" in name and "qualifying" not in name and "shootout" not in name:
        return "SPR"
    if "qualifying" in name:
        return "Q"
    if "race" in name:
        return "RACE"
    return None


def session_status(session: dict[str, Any], race: dict[str, Any]) -> str:
    race_status = race.get("status")
    if race_status == "done":
        return "done"
    end = parse_datetime(session.get("date_end"))
    start = parse_datetime(session.get("date_start"))
    now = dt.datetime.now(dt.timezone.utc)
    if end and end < now:
        return "done"
    if start and start <= now and (not end or end >= now):
        return "live"
    return "soon"


def session_row(session: dict[str, Any], race: dict[str, Any], source_id: str) -> dict[str, Any] | None:
    code = session_type_code(session)
    if not code:
        return None
    suffix, zh, en = SESSION_LABELS[code]
    return {
        "id": f"{race['id']}-{suffix}",
        "raceWeekendId": race["id"],
        "sessionKey": value_text(session.get("session_key")) or None,
        "sessionType": code,
        "displayNameZh": zh,
        "displayNameEn": en,
        "startAt": utc_iso(session.get("date_start")),
        "endAt": utc_iso(session.get("date_end")),
        "timeZoneIdentifier": "UTC",
        "status": session_status(session, race),
        "sourceId": source_id,
    }


def update_session_rows(
    year: int,
    races: list[dict[str, Any]],
    sessions: list[dict[str, Any]],
    existing_rows: list[dict[str, Any]],
) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    race_by_key = {value_text(race.get("meetingKey")): race for race in races if race.get("meetingKey") is not None}
    openf1_sessions_by_race: dict[str, list[dict[str, Any]]] = {}
    for session in sessions:
        race = race_by_key.get(value_text(session.get("meeting_key")))
        if race:
            openf1_sessions_by_race.setdefault(race["id"], []).append(session)

    rows_by_id = {row["id"]: dict(row) for row in existing_rows}
    report_rows: list[dict[str, Any]] = []
    source_id = f"openf1-{year}-sessions"
    for race in races:
        for session in openf1_sessions_by_race.get(race["id"], []):
            next_row = session_row(session, race, source_id)
            if not next_row:
                continue
            existing = rows_by_id.get(next_row["id"])
            if existing is None:
                existing = next(
                    (
                        row
                        for row in rows_by_id.values()
                        if row.get("raceWeekendId") == race["id"]
                        and row.get("sessionType") == next_row["sessionType"]
                        and row.get("sessionKey") in (None, next_row["sessionKey"])
                    ),
                    None,
                )
            if existing:
                before = existing.get("sessionKey")
                existing["sessionKey"] = next_row["sessionKey"]
                if not existing.get("startAt"):
                    existing["startAt"] = next_row["startAt"]
                if not existing.get("endAt"):
                    existing["endAt"] = next_row["endAt"]
                if not existing.get("timeZoneIdentifier"):
                    existing["timeZoneIdentifier"] = "UTC"
                rows_by_id[existing["id"]] = existing
                action = "updated" if before != next_row["sessionKey"] else "preserved"
            else:
                rows_by_id[next_row["id"]] = next_row
                action = "created"
            report_rows.append({
                "raceId": race["id"],
                "sessionId": existing["id"] if existing else next_row["id"],
                "sessionKey": next_row["sessionKey"],
                "sessionType": next_row["sessionType"],
                "action": action,
            })

    deduped_by_race_type: dict[tuple[str, str], dict[str, Any]] = {}
    for row in rows_by_id.values():
        key = (row.get("raceWeekendId"), row.get("sessionType"))
        if not all(key):
            continue
        race = next((item for item in races if item["id"] == row.get("raceWeekendId")), None)
        suffix = SESSION_LABELS.get(row.get("sessionType"), ("", "", ""))[0]
        canonical_id = f"{race['id']}-{suffix}" if race and suffix else row.get("id")
        previous = deduped_by_race_type.get(key)
        if previous is None:
            deduped_by_race_type[key] = row
            continue
        current_is_canonical = row.get("id") == canonical_id
        previous_is_canonical = previous.get("id") == canonical_id
        if current_is_canonical and not previous_is_canonical:
            deduped_by_race_type[key] = row
        elif current_is_canonical == previous_is_canonical and row.get("sessionKey") and not previous.get("sessionKey"):
            deduped_by_race_type[key] = row

    def sort_key(row: dict[str, Any]) -> tuple[Any, ...]:
        race = next((item for item in races if item["id"] == row.get("raceWeekendId")), None)
        return (
            race.get("round", 999) if race else 999,
            SESSION_ORDER.get(row.get("sessionType"), 999),
            row.get("startAt") or "",
            row.get("id") or "",
        )

    return sorted(deduped_by_race_type.values(), key=sort_key), report_rows


def import_year(year: int, metadata_dir: Path, mapping_report: dict[str, Any]) -> dict[str, Any]:
    season_dir = DATA_SEEDS / "seasons" / str(year)
    races_path = season_dir / "races.json"
    if not races_path.exists():
        return {"year": year, "skipped": True, "reason": "missing season races.json"}

    meetings = read_json(metadata_dir / f"meetings.{year}.json", [])
    sessions = read_json(metadata_dir / f"sessions.{year}.json", [])
    if not meetings:
        return {"year": year, "skipped": True, "reason": "missing OpenF1 meetings metadata"}

    races = read_json(races_path, [])
    race_reports: list[dict[str, Any]] = []
    matched_count = 0
    changed_count = 0
    for race in races:
        result = best_meeting_match(race, meetings)
        before = race.get("meetingKey")
        if result.meeting_key:
            race["meetingKey"] = result.meeting_key
            matched_count += 1
        if race.get("meetingKey") and before != race.get("meetingKey"):
            changed_count += 1
        race_reports.append({
            "raceId": result.race_id,
            "meetingKey": race.get("meetingKey"),
            "method": result.method,
            "score": round(result.score, 2),
            "matchedName": result.matched_name,
        })

    write_json(races_path, sorted(races, key=lambda race: race["round"]))

    sessions_path = season_dir / "race_sessions.json"
    existing_sessions = read_json(sessions_path, [])
    updated_sessions, session_reports = update_session_rows(year, races, sessions, existing_sessions)
    if updated_sessions:
        write_json(sessions_path, updated_sessions)

    mapping_report.setdefault("raceMappings", {})[str(year)] = race_reports
    mapping_report.setdefault("sessionMappings", {})[str(year)] = session_reports

    return {
        "year": year,
        "races": len(races),
        "matchedRaces": matched_count,
        "changedRaces": changed_count,
        "sessions": len(updated_sessions),
        "sessionKeysMapped": sum(1 for row in updated_sessions if row.get("sessionKey")),
        "sessionRowsCreatedOrUpdated": len(session_reports),
    }


def ensure_openf1_sources(years: list[int], retrieved_at: str) -> None:
    path = DATA_SEEDS / "catalog" / "data_sources.json"
    sources = read_json(path, [])
    by_id = {item["id"]: dict(item) for item in sources}
    for year in years:
        by_id[f"openf1-{year}-sessions"] = {
            "id": f"openf1-{year}-sessions",
            "name": f"OpenF1 {year} Sessions",
            "url": f"https://api.openf1.org/v1/sessions?year={year}",
            "retrievedAt": retrieved_at,
            "trustLevel": "official-reference",
            "notes": "OpenF1 sessions endpoint used to link PITLINE race sessions to OpenF1 session_key values.",
        }
        by_id[f"openf1-{year}-meetings"] = {
            "id": f"openf1-{year}-meetings",
            "name": f"OpenF1 {year} Meetings",
            "url": f"https://api.openf1.org/v1/meetings?year={year}",
            "retrievedAt": retrieved_at,
            "trustLevel": "official-reference",
            "notes": "OpenF1 meetings endpoint used to link PITLINE race weekends to OpenF1 meeting_key values.",
        }
    write_json(path, [by_id[key] for key in sorted(by_id)])


def parse_years(values: list[str]) -> list[int]:
    years: set[int] = set()
    for value in values:
        for part in value.split(","):
            part = part.strip()
            if not part:
                continue
            if "-" in part:
                start, end = part.split("-", 1)
                years.update(range(int(start), int(end) + 1))
            else:
                years.add(int(part))
    return sorted(years)


def main() -> int:
    parser = argparse.ArgumentParser(description="Import OpenF1 meeting/session keys into PITLINE season seeds.")
    parser.add_argument("--years", nargs="+", default=["2023-2026"])
    parser.add_argument("--metadata-dir", type=Path, default=DEFAULT_METADATA_DIR)
    parser.add_argument("--mapping-report", type=Path, default=DEFAULT_MAPPING_REPORT)
    args = parser.parse_args()

    years = parse_years(args.years)
    generated_at = dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    report: dict[str, Any] = {
        "generatedAt": generated_at,
        "phase": "5B-openf1-metadata-import",
        "years": years,
        "raceMappings": {},
        "sessionMappings": {},
    }
    stats = [import_year(year, args.metadata_dir, report) for year in years]
    ensure_openf1_sources(years, generated_at)
    report["stats"] = stats
    write_json(args.mapping_report, report)
    print(json.dumps({"phase": report["phase"], "stats": stats}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
