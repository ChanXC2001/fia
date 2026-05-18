#!/usr/bin/env python3
"""Assemble a PITLINE app snapshot from the local SQLite archive seed.

Phase 1C output is intentionally written to DataSeeds/build instead of the app
bundle. This keeps the current UI stable while giving us a Codable-compatible
snapshot to validate before replacing MockData.json in a later phase.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sqlite3
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DB = ROOT / "DataSeeds" / "build" / "PitlineArchive.seed.sqlite"
DEFAULT_MOCK = ROOT / "PITLINE" / "Resources" / "MockData.json"
DEFAULT_OUTPUT_DIR = ROOT / "DataSeeds" / "build"

PRODUCT_KEYS = [
    "quickActions",
    "quickActionPanels",
    "contentCards",
    "widgetTemplates",
    "widgetThemes",
]

COUNTRY_ZH = {
    "AU": "澳大利亚",
    "AT": "奥地利",
    "AZ": "阿塞拜疆",
    "BH": "巴林",
    "BE": "比利时",
    "BR": "巴西",
    "CA": "加拿大",
    "CN": "中国",
    "FR": "法国",
    "DE": "德国",
    "GB": "英国",
    "HU": "匈牙利",
    "IT": "意大利",
    "JP": "日本",
    "MX": "墨西哥",
    "MC": "摩纳哥",
    "NL": "荷兰",
    "PT": "葡萄牙",
    "QA": "卡塔尔",
    "RU": "俄罗斯",
    "SA": "沙特阿拉伯",
    "SG": "新加坡",
    "ES": "西班牙",
    "TR": "土耳其",
    "AE": "阿拉伯联合酋长国",
    "US": "美国",
}


def row_dicts(cursor: sqlite3.Cursor, sql: str, params: tuple[Any, ...] = ()) -> list[dict[str, Any]]:
    return [dict(row) for row in cursor.execute(sql, params).fetchall()]


def one(cursor: sqlite3.Cursor, sql: str, params: tuple[Any, ...] = ()) -> dict[str, Any] | None:
    row = cursor.execute(sql, params).fetchone()
    return dict(row) if row else None


def whole_number(value: Any) -> int:
    if value is None:
        return 0
    return int(round(float(value)))


def date_from_iso(value: str | None) -> dt.date | None:
    if not value:
        return None
    try:
        return dt.date.fromisoformat(value[:10])
    except ValueError:
        return None


def datetime_from_iso(value: str | None) -> dt.datetime | None:
    if not value:
        return None
    try:
        parsed = dt.datetime.fromisoformat(value.replace("Z", "+00:00"))
        return parsed.astimezone(dt.timezone.utc)
    except ValueError:
        date_value = date_from_iso(value)
        if date_value:
            return dt.datetime(date_value.year, date_value.month, date_value.day, tzinfo=dt.timezone.utc)
    return None


def date_range(start: str | None, end: str | None) -> str:
    start_date = date_from_iso(start)
    end_date = date_from_iso(end)
    if not start_date and not end_date:
        return "待定"
    if not end_date:
        end_date = start_date
    if not start_date:
        start_date = end_date
    return f"{start_date:%m.%d} - {end_date:%m.%d}"


def date_label(value: str | None) -> str:
    value_date = date_from_iso(value)
    return f"{value_date:%m月%d日}" if value_date else "待定"


def local_start(value: str | None) -> str:
    value_datetime = datetime_from_iso(value)
    if not value_datetime:
        return "正赛待定"
    if "T" in value:
        return f"{value_datetime:%m/%d} 正赛 {value_datetime:%H:%M}"
    return f"{value_datetime:%m/%d} 正赛"


def split_lap_record(value: str | None) -> tuple[str, str] | None:
    if not value:
        return None
    parts = [part.strip() for part in value.split("·", 1)]
    if len(parts) == 2:
        return parts[0], parts[1]
    return value, ""


def race_stats(row: dict[str, Any]) -> list[dict[str, str]]:
    stats: list[dict[str, str]] = []
    if row.get("length_km") is not None:
        stats.append({"label": "赛道长度", "value": f"{row['length_km']:.3f}", "unit": "km"})
    if row.get("corners") is not None:
        stats.append({"label": "弯角数量", "value": str(row["corners"]), "unit": "个"})
    if row.get("first_grand_prix_year") is not None:
        stats.append({"label": "首次办赛", "value": str(row["first_grand_prix_year"]), "unit": ""})
    if row.get("race_laps") is not None:
        stats.append({"label": "比赛圈数", "value": str(row["race_laps"]), "unit": "圈"})
    if row.get("race_distance_km") is not None:
        stats.append({"label": "比赛距离", "value": f"{row['race_distance_km']:.3f}", "unit": "km"})
    lap_record = split_lap_record(row.get("lap_record"))
    if lap_record:
        stats.append({"label": "最快圈速", "value": lap_record[0], "unit": lap_record[1]})
    return stats


def session_rows(cursor: sqlite3.Cursor, race: dict[str, Any]) -> list[dict[str, Any]]:
    archive_sessions = row_dicts(
        cursor,
        """
        SELECT *
        FROM race_sessions
        WHERE race_weekend_id = ?
        ORDER BY start_at
        """,
        (race["id"],),
    )
    if archive_sessions:
        sessions: list[dict[str, Any]] = []
        for session in archive_sessions:
            start = datetime_from_iso(session.get("start_at"))
            end = datetime_from_iso(session.get("end_at"))
            if start and end:
                time_label = f"{start:%H:%M} - {end:%H:%M}"
            elif start:
                time_label = f"{start:%H:%M}"
            else:
                time_label = "待定"
            sessions.append(
                {
                    "type": session["session_type"],
                    "name": session["display_name_zh"],
                    "date": f"{start:%m月%d日}" if start else "待定",
                    "time": time_label,
                    "startAt": session.get("start_at"),
                    "endAt": session.get("end_at"),
                    "status": session["status"],
                }
            )
        return sessions

    race_date = date_from_iso(race.get("race_start_at"))
    qualifying_date = race_date - dt.timedelta(days=1) if race_date else date_from_iso(race.get("weekend_start_at"))

    has_qualifying = one(cursor, "SELECT 1 FROM qualifying_results WHERE race_weekend_id = ? LIMIT 1", (race["id"],)) is not None
    has_sprint = one(cursor, "SELECT 1 FROM sprint_results WHERE race_weekend_id = ? LIMIT 1", (race["id"],)) is not None
    has_race = one(cursor, "SELECT 1 FROM race_results WHERE race_weekend_id = ? LIMIT 1", (race["id"],)) is not None

    sessions: list[dict[str, Any]] = []
    status = "done" if race["status"] == "done" else "soon"
    if has_sprint:
        sprint_date = qualifying_date or race_date
        sessions.append(
            {
                "type": "SPR",
                "name": "冲刺赛",
                "date": f"{sprint_date:%m月%d日}" if sprint_date else "待定",
                "time": "已完赛" if status == "done" else "待定",
                "status": status,
            }
        )
    if has_qualifying:
        sessions.append(
            {
                "type": "Q",
                "name": "排位赛",
                "date": f"{qualifying_date:%m月%d日}" if qualifying_date else "待定",
                "time": "已完赛" if status == "done" else "待定",
                "status": status,
            }
        )
    if has_race:
        sessions.append(
            {
                "type": "RACE",
                "name": "正赛",
                "date": date_label(race.get("race_start_at")),
                "time": "已完赛" if status == "done" else "待定",
                "status": status,
            }
        )
    return sessions


def load_mock_product_sections(path: Path) -> dict[str, Any]:
    mock = json.loads(path.read_text(encoding="utf-8"))
    return {key: mock[key] for key in PRODUCT_KEYS if key in mock}


def load_source(cursor: sqlite3.Cursor, year: int) -> dict[str, Any]:
    rows = row_dicts(
        cursor,
        """
        SELECT DISTINCT url
        FROM data_sources
        WHERE url IS NOT NULL
          AND (
            url LIKE ?
            OR url LIKE ?
            OR url LIKE 'https://www.formula1.com/en/racing/%'
            OR url LIKE 'https://api.openf1.org/v1/championship_%'
          )
        ORDER BY url
        LIMIT 120
        """,
        (f"%/results/{year}/%", f"%/racing/{year}%"),
    )
    return {
        "label": "PITLINE SQLite archive seed",
        "updatedAt": dt.datetime.now(dt.timezone.utc).date().isoformat(),
        "links": [row["url"] for row in rows],
    }


def load_season(cursor: sqlite3.Cursor, year: int) -> dict[str, Any]:
    row = one(cursor, "SELECT * FROM seasons WHERE year = ?", (year,))
    if not row:
        raise ValueError(f"Season {year} is not available in the archive.")
    phase = "赛季已结束" if row["phase"] == "completed" else "赛季进行中"
    return {
        "year": year,
        "currentRound": row["current_round"] or 0,
        "completedRounds": row["completed_rounds"] or 0,
        "totalRounds": row["total_rounds"] or 0,
        "phase": phase,
    }


def latest_driver_team(cursor: sqlite3.Cursor, year: int, driver_id: str) -> str:
    row = one(
        cursor,
        """
        SELECT rr.team_id
        FROM race_results rr
        JOIN race_weekends rw ON rw.id = rr.race_weekend_id
        WHERE rw.year = ? AND rr.driver_id = ?
        ORDER BY rw.round DESC
        LIMIT 1
        """,
        (year, driver_id),
    )
    if row:
        return row["team_id"]

    row = one(
        cursor,
        """
        SELECT team_id
        FROM driver_team_seasons
        WHERE year = ? AND driver_id = ?
        ORDER BY COALESCE(round_end, 99) DESC, COALESCE(round_start, 0) DESC
        LIMIT 1
        """,
        (year, driver_id),
    )
    return row["team_id"] if row else ""


def driver_recent(cursor: sqlite3.Cursor, year: int, driver_id: str) -> list[str]:
    rows = row_dicts(
        cursor,
        """
        SELECT rr.classified_position, rr.status
        FROM race_results rr
        JOIN race_weekends rw ON rw.id = rr.race_weekend_id
        WHERE rw.year = ? AND rr.driver_id = ?
        ORDER BY rw.round DESC
        LIMIT 5
        """,
        (year, driver_id),
    )
    recent: list[str] = []
    for row in rows:
        if row.get("classified_position"):
            recent.append(f"P{row['classified_position']}")
        elif row.get("status"):
            recent.append(row["status"])
    return list(reversed(recent))


def driver_cumulative_points(cursor: sqlite3.Cursor, year: int, driver_id: str) -> list[int]:
    rows = row_dicts(
        cursor,
        """
        SELECT rw.round,
               COALESCE(rr.points, 0) + COALESCE(sr.points, 0) AS points
        FROM race_weekends rw
        LEFT JOIN race_results rr ON rr.race_weekend_id = rw.id AND rr.driver_id = ?
        LEFT JOIN sprint_results sr ON sr.race_weekend_id = rw.id AND sr.driver_id = ?
        WHERE rw.year = ? AND rw.status = 'done'
        ORDER BY rw.round
        """,
        (driver_id, driver_id, year),
    )
    total = 0.0
    cumulative: list[int] = []
    for row in rows:
        total += float(row["points"] or 0)
        cumulative.append(whole_number(total))
    return cumulative


def load_drivers(cursor: sqlite3.Cursor, year: int) -> list[dict[str, Any]]:
    rows = row_dicts(
        cursor,
        """
        SELECT dss.*, d.permanent_number, d.code, d.display_name_zh, d.display_name_en,
               d.nationality, d.country_code, d.date_of_birth, d.birth_place,
               d.headshot_url, d.headshot_asset, d.profile_url, d.wikipedia_url
        FROM driver_season_standings dss
        JOIN drivers d ON d.id = dss.driver_id
        WHERE dss.year = ?
        ORDER BY dss.position
        """,
        (year,),
    )
    drivers: list[dict[str, Any]] = []
    for row in rows:
        driver_id = row["driver_id"]
        wins = one(
            cursor,
            """
            SELECT COUNT(*) AS value
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            WHERE rw.year = ? AND rr.driver_id = ? AND rr.classified_position = 1
            """,
            (year, driver_id),
        )["value"]
        podiums = one(
            cursor,
            """
            SELECT COUNT(*) AS value
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            WHERE rw.year = ? AND rr.driver_id = ? AND rr.classified_position BETWEEN 1 AND 3
            """,
            (year, driver_id),
        )["value"]
        poles = one(
            cursor,
            """
            SELECT COUNT(*) AS value
            FROM qualifying_results qr
            JOIN race_weekends rw ON rw.id = qr.race_weekend_id
            WHERE rw.year = ? AND qr.driver_id = ? AND qr.position = 1
            """,
            (year, driver_id),
        )["value"]
        drivers.append(
            {
                "id": driver_id,
                "rank": row["position"],
                "number": row["permanent_number"] or "",
                "name": row["display_name_zh"],
                "latinName": row["display_name_en"].upper(),
                "code": row["code"] or "",
                "nationality": COUNTRY_ZH.get(row["country_code"], row["nationality"] or ""),
                "teamId": latest_driver_team(cursor, year, driver_id),
                "dateOfBirth": row.get("date_of_birth"),
                "birthPlace": row.get("birth_place"),
                "headshotUrl": row.get("headshot_url"),
                "headshotAsset": row.get("headshot_asset"),
                "profileUrl": row.get("profile_url"),
                "wikipediaUrl": row.get("wikipedia_url"),
                "points": whole_number(row["points"]),
                "wins": int(wins),
                "podiums": int(podiums),
                "poles": int(poles),
                "dnfs": int(row["dnfs"] or 0),
                "trend": 0,
                "seasonPoints": driver_cumulative_points(cursor, year, driver_id),
                "recent": driver_recent(cursor, year, driver_id),
            }
        )
    return drivers


def team_recent(cursor: sqlite3.Cursor, year: int, team_id: str) -> list[str]:
    rows = row_dicts(
        cursor,
        """
        SELECT rw.round, MIN(rr.classified_position) AS best_position
        FROM race_results rr
        JOIN race_weekends rw ON rw.id = rr.race_weekend_id
        WHERE rw.year = ? AND rr.team_id = ? AND rr.classified_position IS NOT NULL
        GROUP BY rw.round
        ORDER BY rw.round DESC
        LIMIT 5
        """,
        (year, team_id),
    )
    recent = [("W" if row["best_position"] == 1 else f"P{row['best_position']}") for row in rows]
    return list(reversed(recent))


def load_teams(cursor: sqlite3.Cursor, year: int) -> list[dict[str, Any]]:
    rows = row_dicts(
        cursor,
        """
        SELECT css.*, t.display_name_zh, t.display_name_en, t.short_name, t.code, t.country,
               t.full_name, t.base_location, t.primary_color, t.accent_color,
               t.logo_url, t.logo_asset, t.profile_url, t.wikipedia_url,
               tsi.chassis_name, tsi.engine_name, tsi.team_principal,
               tsi.technical_chief, tsi.first_team_entry
        FROM constructor_season_standings css
        JOIN teams t ON t.id = css.team_id
        LEFT JOIN team_season_identities tsi
          ON tsi.team_id = t.id AND tsi.year = css.year
        WHERE css.year = ?
        ORDER BY css.position
        """,
        (year,),
    )
    teams: list[dict[str, Any]] = []
    for row in rows:
        team_id = row["team_id"]
        wins = one(
            cursor,
            """
            SELECT COUNT(*) AS value
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            WHERE rw.year = ? AND rr.team_id = ? AND rr.classified_position = 1
            """,
            (year, team_id),
        )["value"]
        podiums = one(
            cursor,
            """
            SELECT COUNT(*) AS value
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            WHERE rw.year = ? AND rr.team_id = ? AND rr.classified_position BETWEEN 1 AND 3
            """,
            (year, team_id),
        )["value"]
        teams.append(
            {
                "id": team_id,
                "rank": row["position"],
                "name": row["display_name_zh"],
                "fullName": row.get("full_name"),
                "shortName": row["short_name"] or row["display_name_en"],
                "code": row["code"] or "",
                "country": row["country"] or "",
                "baseLocation": row.get("base_location"),
                "logoUrl": row.get("logo_url"),
                "logoAsset": row.get("logo_asset"),
                "profileUrl": row.get("profile_url"),
                "wikipediaUrl": row.get("wikipedia_url"),
                "chassisName": row.get("chassis_name"),
                "engineName": row.get("engine_name"),
                "teamPrincipal": row.get("team_principal"),
                "technicalChief": row.get("technical_chief"),
                "firstTeamEntry": row.get("first_team_entry"),
                "color": row["primary_color"] or "#2f6df6",
                "accent": row["accent_color"] or "#dbe7ff",
                "points": whole_number(row["points"]),
                "wins": int(wins),
                "podiums": int(podiums),
                "trend": 0,
                "recent": team_recent(cursor, year, team_id),
            }
        )
    return teams


def load_races(cursor: sqlite3.Cursor, year: int) -> list[dict[str, Any]]:
    rows = row_dicts(
        cursor,
        """
        SELECT rw.*, c.display_name_zh AS circuit_zh, c.display_name_en AS circuit_en,
               c.city, c.country, c.country_code AS circuit_country_code, c.length_km,
               c.first_grand_prix_year, c.race_laps, c.race_distance_km, c.lap_record,
               c.latitude, c.longitude, c.corners, c.track_map_path, c.track_map_asset,
               c.track_map_view_box, c.wikipedia_url
        FROM race_weekends rw
        JOIN circuits c ON c.id = rw.circuit_id
        WHERE rw.year = ?
        ORDER BY rw.round
        """,
        (year,),
    )
    races: list[dict[str, Any]] = []
    for row in rows:
        race_id = row["id"]
        short_id = race_id.split("-", 1)[1] if "-" in race_id else race_id
        race = {
            "id": short_id,
            "round": row["round"],
            "status": row["status"],
            "countryFlag": row["country_code"] or row["circuit_country_code"] or "",
            "name": row["grand_prix_name_zh"],
            "englishName": row["grand_prix_name_en"],
            "circuitId": row["circuit_id"],
            "circuitEnglishName": row["circuit_en"],
            "circuit": row["circuit_zh"] or row["circuit_en"],
            "city": row["city"] or "",
            "country": row["country"] or COUNTRY_ZH.get(row["country_code"], ""),
            "circuitLatitude": row.get("latitude"),
            "circuitLongitude": row.get("longitude"),
            "circuitCorners": row.get("corners"),
            "circuitFirstGrandPrixYear": row.get("first_grand_prix_year"),
            "circuitRaceDistanceKm": row.get("race_distance_km"),
            "circuitLapRecord": row.get("lap_record"),
            "circuitWikipediaUrl": row.get("wikipedia_url"),
            "dateRange": date_range(row.get("weekend_start_at"), row.get("weekend_end_at")),
            "localStart": local_start(row.get("race_start_at")),
            "timezone": "F1 官方 My Time",
            "timeZoneIdentifier": row.get("time_zone_identifier"),
            "weekendStartAt": row.get("weekend_start_at"),
            "weekendEndAt": row.get("weekend_end_at"),
            "raceStartAt": row.get("race_start_at"),
            "weather": "天气数据待接入",
            "countdown": {"days": "00", "hours": "00", "minutes": "00", "targetAt": row.get("race_start_at")},
            "stats": race_stats(row),
            "sessions": session_rows(cursor, row),
            "trackMap": None,
        }
        if row.get("track_map_path") or row.get("track_map_asset"):
            race["trackMap"] = {
                "path": row.get("track_map_path") or "M18 45 C30 24 57 20 74 30 C96 42 102 60 82 64 C61 68 35 62 18 45 Z",
                "sourceImage": row.get("track_map_asset"),
                "viewBox": row.get("track_map_view_box") or "0 0 120 80",
            }
        races.append(race)
    return races


def load_live_race(cursor: sqlite3.Cursor, year: int) -> dict[str, Any]:
    race = one(
        cursor,
        """
        SELECT rw.*, c.race_laps
        FROM race_weekends rw
        JOIN circuits c ON c.id = rw.circuit_id
        WHERE rw.year = ?
          AND rw.status = 'done'
          AND EXISTS (
              SELECT 1
              FROM race_results rr
              WHERE rr.race_weekend_id = rw.id
          )
        ORDER BY rw.round DESC
        LIMIT 1
        """,
        (year,),
    )
    if not race:
        return {
            "id": f"{year}-live",
            "raceId": "",
            "status": "暂无模拟",
            "lap": 0,
            "totalLaps": 0,
            "leaderDriverId": "",
            "leaderTeamId": "",
            "tyre": "M",
            "gap": "-",
            "nextUpdate": "数据每 3 秒自动更新",
            "eventTypes": [],
            "events": [],
            "standings": [],
        }

    result_rows = row_dicts(
        cursor,
        """
        SELECT rr.*, d.code, d.display_name_zh
        FROM race_results rr
        JOIN drivers d ON d.id = rr.driver_id
        WHERE rr.race_weekend_id = ?
        ORDER BY rr.classified_position IS NULL, rr.classified_position
        LIMIT 10
        """,
        (race["id"],),
    )
    leader = result_rows[0] if result_rows else {"driver_id": "", "team_id": "", "code": "", "display_name_zh": ""}
    total_laps = int(race.get("race_laps") or leader.get("laps_completed") or 0)
    lap = min(total_laps, max(1, round(total_laps * 0.78))) if total_laps else 0
    short_race_id = race["id"].split("-", 1)[1] if "-" in race["id"] else race["id"]
    standings = [
        {
            "position": row["classified_position"] or index + 1,
            "driverId": row["driver_id"],
            "gap": "Leader" if index == 0 else (row.get("time_or_gap") or "-"),
        }
        for index, row in enumerate(result_rows[:8])
    ]
    events = []
    if result_rows:
        events.append(
            {
                "id": "e1",
                "type": "overtake",
                "time": "12:42:18",
                "label": "领跑",
                "detail": f"{leader['display_name_zh']} 保持领先，当前模拟 P1",
                "position": "P1",
                "tone": "#2f6df6",
            }
        )
    if len(result_rows) > 1:
        events.append(
            {
                "id": "e2",
                "type": "system",
                "time": "12:39:33",
                "label": "间隔",
                "detail": f"{result_rows[1]['code']} 与领先者差距 {result_rows[1].get('time_or_gap') or '-'}",
                "position": "P2",
                "tone": "#20b486",
            }
        )
    events.extend(
        [
            {
                "id": "e3",
                "type": "pit",
                "time": "12:37:10",
                "label": "进站窗口",
                "detail": "中性胎策略窗口开启，模拟数据用于 UI 验证",
                "position": "-",
                "tone": "#f0b429",
            },
            {
                "id": "e4",
                "type": "flag",
                "time": "12:34:02",
                "label": "绿旗",
                "detail": "赛道状态正常",
                "position": "-",
                "tone": "#18b891",
            },
        ]
    )
    return {
        "id": f"{short_race_id}-live",
        "raceId": short_race_id,
        "status": "比赛进行中",
        "lap": lap,
        "totalLaps": total_laps,
        "leaderDriverId": leader["driver_id"],
        "leaderTeamId": leader["team_id"],
        "tyre": "M",
        "gap": standings[1]["gap"] if len(standings) > 1 else "-",
        "nextUpdate": "数据每 3 秒自动更新",
        "eventTypes": [
            {"id": "all", "label": "全部"},
            {"id": "overtake", "label": "超车"},
            {"id": "pit", "label": "进站"},
            {"id": "flag", "label": "旗语"},
            {"id": "system", "label": "系统"},
        ],
        "events": events,
        "standings": standings,
    }


def assemble_snapshot(db_path: Path, mock_path: Path, year: int) -> dict[str, Any]:
    connection = sqlite3.connect(db_path)
    connection.row_factory = sqlite3.Row
    try:
        cursor = connection.cursor()
        snapshot = {
            "source": load_source(cursor, year),
            "user": {
                "name": "F1 车迷",
                "handle": "@pitline",
                "favoriteDriverId": "kimi-antonelli",
                "favoriteTeamId": "mercedes",
            },
            "season": load_season(cursor, year),
            "teams": load_teams(cursor, year),
            "drivers": load_drivers(cursor, year),
            "races": load_races(cursor, year),
            "liveRace": load_live_race(cursor, year),
        }
        snapshot.update(load_mock_product_sections(mock_path))
        return snapshot
    finally:
        connection.close()


def main() -> int:
    parser = argparse.ArgumentParser(description="Assemble PITLINE PitlineSnapshot JSON from SQLite seed.")
    parser.add_argument("--year", type=int, default=2026)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    parser.add_argument("--mock", type=Path, default=DEFAULT_MOCK)
    parser.add_argument("--output", type=Path, default=None)
    args = parser.parse_args()

    output = args.output or (DEFAULT_OUTPUT_DIR / f"PitlineSnapshot.{args.year}.json")
    output.parent.mkdir(parents=True, exist_ok=True)
    snapshot = assemble_snapshot(args.db, args.mock, args.year)
    output.write_text(json.dumps(snapshot, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    manifest = {
        "output": str(output.relative_to(ROOT)),
        "year": args.year,
        "counts": {
            "teams": len(snapshot["teams"]),
            "drivers": len(snapshot["drivers"]),
            "races": len(snapshot["races"]),
            "links": len(snapshot["source"]["links"]),
        },
        "notes": [
            "This snapshot is generated outside the app bundle and does not replace PITLINE/Resources/MockData.json.",
            "Current app models store points as Int, so decimal historical points are rounded for Codable compatibility.",
        ],
    }
    manifest_path = output.with_suffix(".manifest.json")
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Snapshot built: {output}")
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
