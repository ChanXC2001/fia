#!/usr/bin/env python3
"""Verify local OpenF1 paid-account credentials without printing secrets."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from openf1_client import OpenF1Error, config_from_environment, get_json, obtain_access_token  # noqa: E402


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify PITLINE OpenF1 OAuth2 configuration.")
    parser.add_argument("--env-file", default=".env.openf1", help="Local env file with OPENF1_USERNAME and OPENF1_PASSWORD.")
    parser.add_argument("--endpoint", default="v1/sessions", help="OpenF1 endpoint path to test.")
    parser.add_argument("--year", type=int, default=2024, help="Year filter for the default sessions endpoint.")
    args = parser.parse_args()

    try:
        config = config_from_environment(Path(args.env_file))
        token_data = {"access_token": config.access_token, "expires_in": None, "token_type": "bearer"}
        if not config.access_token:
            token_data = obtain_access_token(config)

        access_token = token_data.get("access_token")
        if not isinstance(access_token, str) or not access_token:
            raise OpenF1Error("Token response did not include access_token.")

        params = {"year": args.year} if args.endpoint == "v1/sessions" else {}
        rows = get_json(args.endpoint, params=params, token=access_token, config=config)
        row_count = len(rows) if isinstance(rows, list) else 1

        print(json.dumps({
            "overall": "pass",
            "endpoint": args.endpoint,
            "tokenType": token_data.get("token_type"),
            "expiresIn": token_data.get("expires_in"),
            "rowCount": row_count,
            "note": "Access token was verified but not printed.",
        }, ensure_ascii=False, indent=2))
        return 0
    except OpenF1Error as error:
        print(json.dumps({
            "overall": "fail",
            "error": str(error),
            "note": "No secret values were printed.",
        }, ensure_ascii=False, indent=2))
        return 1


if __name__ == "__main__":
    sys.exit(main())
