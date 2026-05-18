#!/usr/bin/env python3
"""Validate PITLINE Phase 7A product hardening artifacts."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path
from typing import Any


ROOT = Path(__file__).resolve().parents[1]
APP_DIR = ROOT / "PITLINE"


def read(rel: str) -> str:
    path = ROOT / rel
    return path.read_text(encoding="utf-8") if path.is_file() else ""


def run_validator(script: str) -> dict[str, Any]:
    result = subprocess.run(
        [sys.executable, script],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    return {
        "returncode": result.returncode,
        "stdout": result.stdout.strip()[-4000:],
        "stderr": result.stderr.strip()[-4000:],
    }


def check(name: str, ok: bool, detail: Any, severity: str = "blocker") -> dict[str, Any]:
    return {
        "name": name,
        "ok": ok,
        "severity": severity,
        "detail": detail,
    }


def contains(rel: str, *needles: str) -> bool:
    body = read(rel)
    return all(needle in body for needle in needles)


def swift_sources() -> list[Path]:
    return sorted(APP_DIR.rglob("*.swift"))


def main() -> int:
    checks: list[dict[str, Any]] = []

    required = [
        "Docs/PITLINE_Phase7A_Product_Hardening_Runbook.md",
        "DataSeeds/phase7a_product_hardening_manifest.json",
        "Scripts/capture_phase7a_screenshot_matrix.py",
        "Scripts/validate_phase7a_product_hardening.py",
        "PITLINE/Components/Visuals/Globe/GlobeInteractionPolicy.swift",
        "PITLINETests/GlobeInteractionTests.swift",
    ]
    for rel in required:
        checks.append(check(f"exists.{rel}", (ROOT / rel).is_file(), rel))

    phase2e = run_validator("Scripts/validate_phase2e_ui_time_surface.py")
    checks.append(check("validator.phase2e", phase2e["returncode"] == 0, phase2e))

    phase6a = run_validator("Scripts/validate_phase6a_globe.py")
    checks.append(check("validator.phase6a", phase6a["returncode"] == 0, phase6a))

    checks.extend([
        check(
            "schedule.countdownTargetDate",
            contains(
                "PITLINE/Features/Schedule/ScheduleHeroSections.swift",
                "ScheduleCountdownStrip(fixture:",
                "TimelineView",
                "targetDate",
            ),
            "Schedule hero countdown uses targetDate + TimelineView",
        ),
        check(
            "raceDetail.countdownTargetDate",
            contains(
                "PITLINE/Features/RaceDetail/RaceDetailHeroCards.swift",
                "RaceDetailCountdownCard(fixture:",
                "TimelineView",
                "targetDate",
                "displayTimeReference",
            ),
            "Race Detail hero consumes structured time reference and live countdown",
        ),
        check(
            "globe.interactionPolicy",
            contains(
                "PITLINE/Components/Visuals/Globe/GlobeInteractionPolicy.swift",
                "selectOnly",
                "selectAndNavigate",
                "nearestMarkerId",
            ),
            "marker tap policy and hit tester are extracted",
        ),
        check(
            "globe.rendererUsesPolicy",
            contains(
                "PITLINE/Components/Visuals/Globe/GlobeRendererView.swift",
                "GlobeInteractionPolicy.markerTapAction",
                "GlobeMarkerHitTester.nearestMarkerId",
                "onMarkerSelect",
            ),
            "renderer delegates marker action and dot hit testing",
        ),
        check(
            "globe.widgetsMarkerCache",
            contains(
                "PITLINE/Features/Widgets/WidgetsScreen.swift",
                "markerCache",
                "markerSourceKey",
                "refreshMarkerCacheIfNeeded",
            ),
            "More page caches render-ready globe markers",
        ),
        check(
            "globe.selectedRaceCardA11y",
            contains(
                "PITLINE/Features/Widgets/SeasonGlobe/SelectedRaceCard.swift",
                ".accessibilityElement(children: .contain)",
                "查看 \\(marker.grandPrixNameZh) 赛事详情",
            ) and ".accessibilityElement(children: .combine)" not in read("PITLINE/Features/Widgets/SeasonGlobe/SelectedRaceCard.swift"),
            "selected card is a container and the detail button owns the action label",
        ),
        check(
            "globe.interactionTests",
            contains(
                "PITLINETests/GlobeInteractionTests.swift",
                "Full globe marker taps select only",
                "Preview globe marker taps select and navigate",
                "Hit tester ignores back hemisphere markers",
            ),
            "interaction behavior is covered by Swift tests",
        ),
        check(
            "screenshotMatrix.scenarios",
            contains(
                "Scripts/capture_phase7a_screenshot_matrix.py",
                "SIMCTL_CHILD_PITLINE_INITIAL_TAB",
                "\"initialTab\": \"widgets\"",
                "01_home_light",
                "02_widgets_light",
                "03_widgets_dark",
            ),
            "screenshot script captures Home and More tab scenarios",
        ),
    ])

    manifest_path = ROOT / "DataSeeds/phase7a_product_hardening_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if manifest_path.is_file() else {}
    checks.extend([
        check("manifest.phase", manifest.get("phase") == "7A", manifest.get("phase")),
        check("manifest.status", manifest.get("status") in {"implemented", "validated"}, manifest.get("status")),
        check("manifest.noNewBottomTab", manifest.get("routeGraph", {}).get("bottomTabsAdded") is False, manifest.get("routeGraph")),
        check("manifest.liveBoundary", manifest.get("liveBoundary", {}).get("swiftUICallsOpenF1Directly") is False, manifest.get("liveBoundary")),
    ])

    sensitive_needles = [
        "OPENF1_USERNAME",
        "OPENF1_PASSWORD",
        "OPENF1_TOPIC",
        "mqtt://",
        "mqtts://",
    ]
    sensitive_hits: list[str] = []
    for source in swift_sources():
        body = source.read_text(encoding="utf-8")
        for needle in sensitive_needles:
            if needle in body:
                sensitive_hits.append(f"{source.relative_to(ROOT)}:{needle}")
    checks.append(check("liveBoundary.noSecretsOrTopicsInSwift", not sensitive_hits, sensitive_hits or "clean"))

    blockers = [item for item in checks if not item["ok"] and item["severity"] == "blocker"]
    output = {
        "phase": "7A-product-hardening",
        "ok": not blockers,
        "issueCounts": {"blocker": len(blockers)},
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 0 if not blockers else 1


if __name__ == "__main__":
    raise SystemExit(main())
