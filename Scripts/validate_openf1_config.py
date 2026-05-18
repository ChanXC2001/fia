#!/usr/bin/env python3
"""Validate PITLINE OpenF1 configuration scaffolding."""

from __future__ import annotations

import json
import pathlib
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    gitignore = ROOT / ".gitignore"
    example = ROOT / ".env.openf1.example"
    client = ROOT / "Scripts" / "openf1_client.py"
    verifier = ROOT / "Scripts" / "verify_openf1_auth.py"
    docs = ROOT / "Docs" / "PITLINE_OpenF1_Phase5A_Runbook.md"

    add("gitignore.exists", gitignore.is_file(), ".gitignore")
    if gitignore.is_file():
        body = gitignore.read_text(encoding="utf-8")
        add("gitignore.ignoresLocalOpenF1Env", ".env.openf1" in body, "must ignore .env.openf1")

    add("envExample.exists", example.is_file(), ".env.openf1.example")
    if example.is_file():
        body = example.read_text(encoding="utf-8")
        add("envExample.hasUsernameKey", "OPENF1_USERNAME=" in body, "template must include username key")
        add("envExample.hasPasswordKey", "OPENF1_PASSWORD=" in body, "template must include password key")
        add("envExample.hasNoFilledPassword", "OPENF1_PASSWORD=\n" in body, "template must not include a real password")

    add("client.exists", client.is_file(), "Scripts/openf1_client.py")
    if client.is_file():
        body = client.read_text(encoding="utf-8")
        for needle in [
            "https://api.openf1.org",
            "Content-Type",
            "application/x-www-form-urlencoded",
            "Authorization",
            "Bearer",
            "OPENF1_USERNAME",
            "OPENF1_PASSWORD",
        ]:
            add(f"client.contains.{needle}", needle in body, f"need {needle}")
        add("client.noLiteralExampleSecret", "YOUR_PASSWORD" not in body, "client must not contain sample secret values")

    add("verifier.exists", verifier.is_file(), "Scripts/verify_openf1_auth.py")
    if verifier.is_file():
        body = verifier.read_text(encoding="utf-8")
        add("verifier.doesNotPrintAccessToken",
            '"accessToken"' not in body and '"access_token": access_token' not in body,
            "verifier should not include a token field in its JSON output")
        add("verifier.callsTokenExchange", "obtain_access_token" in body, "verifier must test token exchange")

    add("docs.exists", docs.is_file(), "Docs/PITLINE_OpenF1_Phase5A_Runbook.md")

    blockers = [check for check in checks if check["status"] == "fail" and check["severity"] == "blocker"]
    print(json.dumps({
        "phase": "5A-openf1-config",
        "overall": "fail" if blockers else "pass",
        "issueCounts": {
            "blocker": len(blockers),
            "warning": sum(1 for check in checks if check["status"] == "fail" and check["severity"] == "warning"),
        },
        "checks": checks,
    }, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
