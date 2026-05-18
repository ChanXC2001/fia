#!/usr/bin/env python3
"""Fetch low-frequency OpenF1 metadata for PITLINE archive linking.

The script writes raw OpenF1 meetings, sessions, and per-race driver rosters
under DataSeeds/openf1/metadata. It does not write account credentials or
access tokens. Historical REST data can be fetched without authentication;
use --authenticated only after a local .env.openf1 exists.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import sys
import time
from pathlib import Path
from typing import Any

from openf1_client import (
    OpenF1Error,
    config_from_environment,
    get_json,
    obtain_access_token,
)


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT_DIR = ROOT / "DataSeeds" / "openf1" / "metadata"
DEFAULT_MANIFEST = ROOT / "DataSeeds" / "openf1" / "openf1_fetch_manifest.json"


class RateLimiter:
    def __init__(self, min_interval_seconds: float) -> None:
        self.min_interval_seconds = min_interval_seconds
        self.previous_at = 0.0

    def wait(self) -> None:
        now = time.monotonic()
        elapsed = now - self.previous_at
        if elapsed < self.min_interval_seconds:
            time.sleep(self.min_interval_seconds - elapsed)
        self.previous_at = time.monotonic()


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def ensure_list(value: Any, endpoint: str) -> list[dict[str, Any]]:
    if not isinstance(value, list):
        raise OpenF1Error(f"{endpoint} returned {type(value).__name__}, expected list")
    rows: list[dict[str, Any]] = []
    for item in value:
        if isinstance(item, dict):
            rows.append(item)
    return rows


def request_with_retry(
    endpoint: str,
    params: dict[str, Any],
    *,
    token: str | None,
    limiter: RateLimiter,
    max_retries: int,
    timeout: int,
) -> list[dict[str, Any]]:
    last_error: Exception | None = None
    for attempt in range(max_retries + 1):
        limiter.wait()
        try:
            return ensure_list(get_json(endpoint, params=params, token=token, timeout=timeout), endpoint)
        except OpenF1Error as error:
            last_error = error
            retryable = any(needle in str(error) for needle in ["HTTP 429", "HTTP 500", "HTTP 502", "HTTP 503", "HTTP 504", "network error"])
            if not retryable or attempt >= max_retries:
                raise
            time.sleep(min(30.0, 2.0 * (attempt + 1)))
    raise OpenF1Error(f"{endpoint} failed after retry: {last_error}")


def row_key(row: dict[str, Any], key: str) -> str:
    value = row.get(key)
    return "" if value is None else str(value)


def sort_by_keys(rows: list[dict[str, Any]], keys: list[str]) -> list[dict[str, Any]]:
    return sorted(rows, key=lambda row: tuple(row_key(row, key) for key in keys))


def driver_roster_session_rows(sessions: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Return race-weekend sessions that PITLINE can show in Race Detail."""

    supported_session_names = {
        "practice 1",
        "practice 2",
        "practice 3",
        "qualifying",
        "sprint qualifying",
        "sprint",
        "race",
    }
    supported_session_types = {"practice", "qualifying", "race"}
    rows = [
        session
        for session in sessions
        if str(session.get("session_name", "")).lower() in supported_session_names
        or str(session.get("session_type", "")).lower() in supported_session_types
    ]
    return sort_by_keys(rows, ["date_start", "meeting_key", "session_key"])


def fetch_year(
    year: int,
    *,
    token: str | None,
    limiter: RateLimiter,
    output_dir: Path,
    include_drivers: bool,
    max_retries: int,
    timeout: int,
) -> dict[str, Any]:
    meetings = sort_by_keys(
        request_with_retry(
            "v1/meetings",
            {"year": year},
            token=token,
            limiter=limiter,
            max_retries=max_retries,
            timeout=timeout,
        ),
        ["date_start", "meeting_key"],
    )
    sessions = sort_by_keys(
        request_with_retry(
            "v1/sessions",
            {"year": year},
            token=token,
            limiter=limiter,
            max_retries=max_retries,
            timeout=timeout,
        ),
        ["date_start", "meeting_key", "session_key"],
    )

    write_json(output_dir / f"meetings.{year}.json", meetings)
    write_json(output_dir / f"sessions.{year}.json", sessions)

    driver_payload: list[dict[str, Any]] = []
    missing_driver_sessions = 0
    if include_drivers:
        for session in driver_roster_session_rows(sessions):
            session_key = session.get("session_key")
            if session_key is None:
                continue
            try:
                drivers = sort_by_keys(
                    request_with_retry(
                        "v1/drivers",
                        {"session_key": session_key},
                        token=token,
                        limiter=limiter,
                        max_retries=max_retries,
                        timeout=timeout,
                    ),
                    ["driver_number", "name_acronym", "full_name"],
                )
                error_detail = None
            except OpenF1Error as error:
                if "HTTP 404" not in str(error):
                    raise
                drivers = []
                error_detail = "No OpenF1 driver rows for this session."
                missing_driver_sessions += 1
            driver_payload.append({
                "year": year,
                "meetingKey": row_key(session, "meeting_key"),
                "sessionKey": row_key(session, "session_key"),
                "sessionName": session.get("session_name"),
                "dateStart": session.get("date_start"),
                "drivers": drivers,
                **({"warning": error_detail} if error_detail else {}),
            })
        write_json(output_dir / f"drivers.{year}.json", driver_payload)

    return {
        "year": year,
        "meetings": len(meetings),
        "sessions": len(sessions),
        "driverRosterSessions": len(driver_payload),
        "driverRosterSessionsMissingRows": missing_driver_sessions,
        "drivers": sum(len(item["drivers"]) for item in driver_payload),
    }


def parse_years(values: list[str]) -> list[int]:
    years: set[int] = set()
    for value in values:
        for part in value.split(","):
            part = part.strip()
            if not part:
                continue
            if "-" in part:
                start_text, end_text = part.split("-", 1)
                start = int(start_text)
                end = int(end_text)
                years.update(range(start, end + 1))
            else:
                years.add(int(part))
    return sorted(years)


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch OpenF1 metadata used to link PITLINE race/session seeds.")
    parser.add_argument("--years", nargs="+", default=["2023-2026"], help="Years or ranges, e.g. 2023 2024 or 2023-2026.")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_OUTPUT_DIR)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--env-file", type=Path, default=ROOT / ".env.openf1")
    parser.add_argument("--authenticated", action="store_true", help="Use local OpenF1 credentials or OPENF1_ACCESS_TOKEN.")
    parser.add_argument("--skip-drivers", action="store_true", help="Fetch meetings and sessions only.")
    parser.add_argument("--min-interval", type=float, default=1.05, help="Delay between requests. Default stays below 60 requests/min.")
    parser.add_argument("--max-retries", type=int, default=3)
    parser.add_argument("--timeout", type=int, default=30)
    args = parser.parse_args()

    years = parse_years(args.years)
    config = config_from_environment(args.env_file)
    token: str | None = config.access_token
    if args.authenticated and not token:
        token_response = obtain_access_token(config, timeout=args.timeout)
        token_value = token_response.get("access_token")
        if not isinstance(token_value, str) or not token_value:
            raise OpenF1Error("Token response did not contain access_token")
        token = token_value

    limiter = RateLimiter(args.min_interval)
    stats = [
        fetch_year(
            year,
            token=token,
            limiter=limiter,
            output_dir=args.output_dir,
            include_drivers=not args.skip_drivers,
            max_retries=args.max_retries,
            timeout=args.timeout,
        )
        for year in years
    ]

    manifest = {
        "generatedAt": dt.datetime.now(dt.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        "source": "https://api.openf1.org",
        "authenticated": bool(token),
        "years": years,
        "rateLimitPolicy": {
            "minIntervalSeconds": args.min_interval,
            "maxRequestsPerMinuteTarget": int(60 / args.min_interval),
        },
        "files": {
            "meetings": [str((args.output_dir / f"meetings.{year}.json").relative_to(ROOT)) for year in years],
            "sessions": [str((args.output_dir / f"sessions.{year}.json").relative_to(ROOT)) for year in years],
            "drivers": [] if args.skip_drivers else [str((args.output_dir / f"drivers.{year}.json").relative_to(ROOT)) for year in years],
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
        print(f"OpenF1 metadata fetch failed: {error}", file=sys.stderr)
        sys.exit(1)
