#!/usr/bin/env python3
"""Small OpenF1 client for PITLINE seed and verification scripts.

This module is intentionally standard-library only. It is for local/backend
ETL use, not for embedding OpenF1 account credentials in the iOS app.
"""

from __future__ import annotations

import json
import os
import socket
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ENV_FILE = ROOT / ".env.openf1"
DEFAULT_API_BASE = "https://api.openf1.org"


@dataclass(frozen=True)
class OpenF1Config:
    username: str | None
    password: str | None
    api_base: str = DEFAULT_API_BASE
    access_token: str | None = None


class OpenF1Error(RuntimeError):
    pass


def load_env_file(path: Path = DEFAULT_ENV_FILE) -> dict[str, str]:
    values: dict[str, str] = {}
    if not path.exists():
        return values

    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key.strip()] = value.strip().strip('"').strip("'")
    return values


def config_from_environment(env_file: Path = DEFAULT_ENV_FILE) -> OpenF1Config:
    file_values = load_env_file(env_file)

    def value(name: str) -> str | None:
        raw = os.environ.get(name) or file_values.get(name)
        return raw or None

    return OpenF1Config(
        username=value("OPENF1_USERNAME"),
        password=value("OPENF1_PASSWORD"),
        api_base=value("OPENF1_API_BASE") or DEFAULT_API_BASE,
        access_token=value("OPENF1_ACCESS_TOKEN"),
    )


def obtain_access_token(config: OpenF1Config, timeout: int = 30) -> dict[str, Any]:
    if not config.username or not config.password:
        raise OpenF1Error(
            "Missing OPENF1_USERNAME or OPENF1_PASSWORD. "
            "Copy .env.openf1.example to .env.openf1 and fill it locally."
        )

    body = urllib.parse.urlencode({
        "username": config.username,
        "password": config.password,
    }).encode("utf-8")
    request = urllib.request.Request(
        f"{config.api_base.rstrip('/')}/token",
        data=body,
        method="POST",
        headers={
            "Content-Type": "application/x-www-form-urlencoded",
            "Accept": "application/json",
            "User-Agent": "PITLINE-OpenF1-ETL/0.1 (+local development)",
        },
    )
    return _request_json(request, timeout=timeout)


def get_json(path: str,
             params: dict[str, Any] | None = None,
             token: str | None = None,
             config: OpenF1Config | None = None,
             timeout: int = 30) -> list[Any] | dict[str, Any]:
    config = config or config_from_environment()
    base = config.api_base.rstrip("/")
    query = urllib.parse.urlencode(params or {}, doseq=True)
    url = f"{base}/{path.lstrip('/')}"
    if query:
        url = f"{url}?{query}"

    headers = {
        "Accept": "application/json",
        "User-Agent": "PITLINE-OpenF1-ETL/0.1 (+local development)",
    }
    bearer = token or config.access_token
    if bearer:
        headers["Authorization"] = f"Bearer {bearer}"

    request = urllib.request.Request(url, headers=headers)
    return _request_json(request, timeout=timeout)


def _request_json(request: urllib.request.Request, timeout: int) -> list[Any] | dict[str, Any]:
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            payload = response.read().decode("utf-8")
    except urllib.error.HTTPError as error:
        detail = error.read().decode("utf-8", "ignore")
        raise OpenF1Error(f"OpenF1 HTTP {error.code}: {detail}") from error
    except urllib.error.URLError as error:
        raise OpenF1Error(f"OpenF1 network error: {error}") from error
    except TimeoutError as error:
        raise OpenF1Error(f"OpenF1 network error: {error}") from error
    except socket.timeout as error:
        raise OpenF1Error(f"OpenF1 network error: {error}") from error

    try:
        parsed = json.loads(payload)
    except json.JSONDecodeError as error:
        raise OpenF1Error("OpenF1 returned non-JSON response") from error
    return parsed
