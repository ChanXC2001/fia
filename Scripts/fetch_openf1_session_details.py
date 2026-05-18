#!/usr/bin/env python3
"""Fetch OpenF1 session detail endpoints for PITLINE Phase 5C.

This fetcher targets low-frequency session intelligence data used by Race
Detail. It defaults to every completed race-weekend session type PITLINE can
present: practice, qualifying, sprint qualifying, sprint, and race.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
import time
from pathlib import Path
from typing import Any

from openf1_client import OpenF1Error, config_from_environment, get_json, obtain_access_token


ROOT = Path(__file__).resolve().parents[1]
DATA_SEEDS = ROOT / "DataSeeds"
DEFAULT_OUTPUT_DIR = DATA_SEEDS / "openf1" / "session_details"
DEFAULT_MANIFEST = DATA_SEEDS / "openf1" / "openf1_session_details_fetch_manifest.json"

ENDPOINTS = {
    "session_result": "v1/session_result",
    "stints": "v1/stints",
    "starting_grid": "v1/starting_grid",
    "pit": "v1/pit",
    "overtakes": "v1/overtakes",
    "race_control": "v1/race_control",
    "weather": "v1/weather",
}


class RateLimiter:
    def __init__(self, min_interval_seconds: float) -> None:
        self.min_interval_seconds = min_interval_seconds
        self.previous_at = 0.0

    def wait(self) -> None:
        elapsed = time.monotonic() - self.previous_at
        if elapsed < self.min_interval_seconds:
            time.sleep(self.min_interval_seconds - elapsed)
        self.previous_at = time.monotonic()


def read_json(path: Path, default: Any) -> Any:
    if not path.exists():
        return default
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def ensure_list(value: Any, endpoint: str) -> list[dict[str, Any]]:
    if not isinstance(value, list):
        raise OpenF1Error(f"{endpoint} returned {type(value).__name__}, expected list")
    return [item for item in value if isinstance(item, dict)]


def request_rows(
    endpoint: str,
    session_key: str,
    *,
    token: str | None,
    limiter: RateLimiter,
    max_retries: int,
    timeout: int,
) -> tuple[list[dict[str, Any]], str | None]:
    last_error: Exception | None = None
    for attempt in range(max_retries + 1):
        limiter.wait()
        try:
            rows = ensure_list(
                get_json(endpoint, params={"session_key": session_key}, token=token, timeout=timeout),
                endpoint,
            )
            return rows, None
        except OpenF1Error as error:
            last_error = error
            message = str(error)
            if "HTTP 404" in message:
                return [], "No OpenF1 rows for this endpoint/session."
            retryable = any(needle in message for needle in ["HTTP 429", "HTTP 500", "HTTP 502", "HTTP 503", "HTTP 504", "network error"])
            if not retryable or attempt >= max_retries:
                raise
            time.sleep(min(30.0, 2.0 * (attempt + 1)))
    raise OpenF1Error(f"{endpoint} failed after retry: {last_error}")


def parse_years(values: list[str]) -> list[int]:
    years: set[int] = set()
    for value in values:
        for part in value.split(","):
            part = part.strip()
            if not part:
                continue
            if "-" in part:
                start_text, end_text = part.split("-", 1)
                years.update(range(int(start_text), int(end_text) + 1))
            else:
                years.add(int(part))
    return sorted(years)


def parse_instant(value: Any) -> dt.datetime | None:
    if not isinstance(value, str) or not value:
        return None
    try:
        parsed = dt.datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=dt.timezone.utc)
    return parsed.astimezone(dt.timezone.utc)


def session_is_completed(session: dict[str, Any], completed_before: dt.datetime) -> bool:
    if session.get("status") == "done":
        return True
    end_at = parse_instant(session.get("endAt"))
    return bool(end_at and end_at <= completed_before)


def session_targets(
    year: int,
    session_types: set[str],
    include_upcoming: bool,
    completed_before: dt.datetime,
) -> list[dict[str, Any]]:
    race_by_id = {
        race["id"]: race
        for race in read_json(DATA_SEEDS / "seasons" / str(year) / "races.json", [])
    }
    sessions = read_json(DATA_SEEDS / "seasons" / str(year) / "race_sessions.json", [])
    targets: list[dict[str, Any]] = []
    for session in sessions:
        session_key = session.get("sessionKey")
        if not session_key or session.get("sessionType") not in session_types:
            continue
        if not include_upcoming and not session_is_completed(session, completed_before):
            continue
        race = race_by_id.get(session.get("raceWeekendId"), {})
        targets.append({
            "year": year,
            "raceWeekendId": session["raceWeekendId"],
            "sessionId": session["id"],
            "sessionKey": str(session_key),
            "sessionType": session["sessionType"],
            "meetingKey": str(race.get("meetingKey") or ""),
            "round": race.get("round"),
            "raceStatus": race.get("status"),
            "sessionStatus": session.get("status"),
        })
    return sorted(targets, key=lambda item: (item.get("round") or 999, item["sessionType"], item["sessionKey"]))


def fetch_endpoint_year(
    endpoint_id: str,
    endpoint: str,
    year: int,
    targets: list[dict[str, Any]],
    *,
    token: str | None,
    limiter: RateLimiter,
    max_retries: int,
    timeout: int,
    output_dir: Path,
) -> dict[str, Any]:
    bundles: list[dict[str, Any]] = []
    for target in targets:
        rows, warning = request_rows(
            endpoint,
            target["sessionKey"],
            token=token,
            limiter=limiter,
            max_retries=max_retries,
            timeout=timeout,
        )
        bundles.append({
            **target,
            "endpoint": endpoint_id,
            "rows": rows,
            **({"warning": warning} if warning else {}),
        })

    write_json(output_dir / f"{endpoint_id}.{year}.json", bundles)
    return {
        "endpoint": endpoint_id,
        "year": year,
        "sessions": len(bundles),
        "sessionsWithRows": sum(1 for item in bundles if item["rows"]),
        "rows": sum(len(item["rows"]) for item in bundles),
        "warnings": sum(1 for item in bundles if item.get("warning")),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch OpenF1 Phase 5C session detail endpoints.")
    parser.add_argument("--years", nargs="+", default=["2023-2026"])
    parser.add_argument(
        "--session-types",
        default="FP1,FP2,FP3,SQ,SPR,Q,RACE",
        help="Comma-separated PITLINE session types. Default: FP1,FP2,FP3,SQ,SPR,Q,RACE.",
    )
    parser.add_argument("--endpoints", default="session_result,stints,starting_grid,pit,overtakes,race_control,weather")
    parser.add_argument("--include-upcoming", action="store_true", help="Include sessions not marked done.")
    parser.add_argument(
        "--completed-before",
        default=None,
        help="UTC cutoff for treating ended sessions as completed even if local status is stale. Default: now.",
    )
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT_DIR)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--env-file", type=Path, default=ROOT / ".env.openf1")
    parser.add_argument("--authenticated", action="store_true")
    parser.add_argument("--min-interval", type=float, default=1.05)
    parser.add_argument("--max-retries", type=int, default=3)
    parser.add_argument("--timeout", type=int, default=30)
    args = parser.parse_args()

    years = parse_years(args.years)
    session_types = {item.strip().upper() for item in args.session_types.split(",") if item.strip()}
    endpoint_ids = [item.strip() for item in args.endpoints.split(",") if item.strip()]
    unknown = [endpoint_id for endpoint_id in endpoint_ids if endpoint_id not in ENDPOINTS]
    if unknown:
        raise OpenF1Error(f"Unknown endpoints: {unknown}")
    completed_before = parse_instant(args.completed_before) if args.completed_before else dt.datetime.now(dt.timezone.utc)
    if completed_before is None:
        raise OpenF1Error(f"Invalid --completed-before value: {args.completed_before}")

    config = config_from_environment(args.env_file)
    token = config.access_token
    if args.authenticated and not token:
        token_response = obtain_access_token(config, timeout=args.timeout)
        token_value = token_response.get("access_token")
        if not isinstance(token_value, str) or not token_value:
            raise OpenF1Error("Token response did not contain access_token")
        token = token_value

    limiter = RateLimiter(args.min_interval)
    stats: list[dict[str, Any]] = []
    target_counts: dict[str, int] = {}
    for year in years:
        default_targets = session_targets(
            year,
            session_types,
            include_upcoming=args.include_upcoming,
            completed_before=completed_before,
        )
        target_counts[str(year)] = len(default_targets)
        for endpoint_id in endpoint_ids:
            # OpenF1's starting_grid endpoint is keyed by the qualifying
            # session for a race weekend. The data still belongs to the
            # race-detail surface, but querying RACE session keys returns 404.
            if endpoint_id == "starting_grid" and "RACE" in session_types:
                targets = session_targets(
                    year,
                    {"Q"},
                    include_upcoming=args.include_upcoming,
                    completed_before=completed_before,
                )
            elif endpoint_id == "overtakes":
                targets = session_targets(
                    year,
                    {"RACE"} if "RACE" in session_types else set(),
                    include_upcoming=args.include_upcoming,
                    completed_before=completed_before,
                )
            else:
                targets = default_targets
            stats.append(
                fetch_endpoint_year(
                    endpoint_id,
                    ENDPOINTS[endpoint_id],
                    year,
                    targets,
                    token=token,
                    limiter=limiter,
                    max_retries=args.max_retries,
                    timeout=args.timeout,
                    output_dir=args.output_dir,
                )
            )

    manifest = {
        "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "phase": "5C-openf1-session-intelligence-fetch",
        "source": "https://api.openf1.org",
        "authenticated": bool(token),
        "years": years,
        "sessionTypes": sorted(session_types),
        "includeUpcoming": args.include_upcoming,
        "completedBefore": completed_before.replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "targetCounts": target_counts,
        "rateLimitPolicy": {
            "minIntervalSeconds": args.min_interval,
            "maxRequestsPerMinuteTarget": int(60 / args.min_interval),
        },
        "stats": stats,
    }
    write_json(args.manifest, manifest)
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except OpenF1Error as error:
        print(f"OpenF1 session detail fetch failed: {error}", file=sys.stderr)
        sys.exit(1)
