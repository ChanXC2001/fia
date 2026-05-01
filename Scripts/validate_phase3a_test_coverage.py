#!/usr/bin/env python3
"""Validate PITLINE Phase 3A test coverage.

Phase 3A locks Phase 2D/2E findings as Swift Testing unit tests. This
validator checks the test target is in place, the expected test files
exist, and the canonical Phase 2E timezone matrix appears as test
arguments — so the matrix can never silently drop a zone.
"""
from __future__ import annotations

import json
import pathlib
import re
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]
TESTS_DIR = ROOT / "PITLINETests"
PBXPROJ = ROOT / "PITLINE.xcodeproj" / "project.pbxproj"

EXPECTED_FILES = [
    "SmokeTest.swift",
    "TestFixtures.swift",
    "PitlineModelsTests.swift",
    "RepositoryTests.swift",
    "CountdownLogicTests.swift",
    "TimezoneRenderingTests.swift",
    # Path C (Phase 3D.1) UI test net additions
    "ViewSmokeTests.swift",
    "ArchiveSeasonIntegrationTests.swift",
]

REQUIRED_TIMEZONE_PAIRS = [
    ("Asia/Shanghai", "05/04 正赛 04:00"),
    ("America/Los_Angeles", "05/03 正赛 13:00"),
    ("Europe/London", "05/03 正赛 21:00"),
    ("Pacific/Auckland", "05/04 正赛 08:00"),
    ("America/New_York", "05/03 正赛 16:00"),
]


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    # 1. Tests directory exists with all expected files.
    add(
        "tests.directoryExists",
        TESTS_DIR.is_dir(),
        f"path={TESTS_DIR.relative_to(ROOT)}",
    )
    for name in EXPECTED_FILES:
        f = TESTS_DIR / name
        add(
            f"tests.file.{name}",
            f.is_file(),
            f"path={f.relative_to(ROOT)}",
        )

    # 2. project.pbxproj declares PITLINETests target.
    pbx_text = PBXPROJ.read_text(encoding="utf-8")
    add(
        "pbxproj.declaresPITLINETestsTarget",
        "PITLINETests" in pbx_text,
        "PITLINETests must appear in pbxproj",
    )
    add(
        "pbxproj.declaresUnitTestProductType",
        "com.apple.product-type.bundle.unit-test" in pbx_text,
        "unit-test product type must appear",
    )
    add(
        "pbxproj.testHostBoundToApp",
        "TEST_HOST" in pbx_text and "PITLINE.app" in pbx_text,
        "test host must point at PITLINE.app",
    )

    # 3. Timezone matrix is fully present in TimezoneRenderingTests.
    tz_path = TESTS_DIR / "TimezoneRenderingTests.swift"
    tz_text = tz_path.read_text(encoding="utf-8") if tz_path.is_file() else ""
    for tz_id, expected_label in REQUIRED_TIMEZONE_PAIRS:
        add(
            f"tz.matrix.{tz_id}",
            tz_id in tz_text and expected_label in tz_text,
            f"need pair ({tz_id}, {expected_label})",
        )

    # 4. Countdown zero-crossing test exists (uses max(0,...) principle).
    cd_path = TESTS_DIR / "CountdownLogicTests.swift"
    cd_text = cd_path.read_text(encoding="utf-8") if cd_path.is_file() else ""
    add(
        "countdown.testsZeroCrossing",
        "max(0," in cd_text and "negativeClampsToZero" in cd_text,
        "need a test that asserts negative remaining clamps to 0",
    )

    # 5. displayTimeReference both branches tested.
    pm_path = TESTS_DIR / "PitlineModelsTests.swift"
    pm_text = pm_path.read_text(encoding="utf-8") if pm_path.is_file() else ""
    add(
        "displayTimeReference.modernBranchTest",
        "modernBranchReturnsDeviceLocal" in pm_text,
        "expected test name modernBranchReturnsDeviceLocal",
    )
    add(
        "displayTimeReference.legacyBranchTest",
        "legacyBranchReturnsTimezoneString" in pm_text,
        "expected test name legacyBranchReturnsTimezoneString",
    )

    # 6. AppStore.timezoneRevision observation test.
    rt_path = TESTS_DIR / "RepositoryTests.swift"
    rt_text = rt_path.read_text(encoding="utf-8") if rt_path.is_file() else ""
    add(
        "appStore.timezoneRevision.observed",
        "revisionIncrementsOnNotification" in rt_text and "NSSystemTimeZoneDidChange" in rt_text,
        "must post NSSystemTimeZoneDidChange and assert revision increment",
    )

    # 7. Total test functions count >= 12.
    test_func_re = re.compile(r"(?<![A-Za-z0-9_])func\s+\w+\(", re.MULTILINE)
    total_funcs = 0
    for name in EXPECTED_FILES:
        f = TESTS_DIR / name
        if f.is_file():
            body = f.read_text(encoding="utf-8")
            # Count only top-level test funcs (those preceded by @Test or in @Suite struct
            # functions that take test arguments). A simple heuristic: count `@Test` lines.
            total_funcs += len(re.findall(r"@Test\b", body))
    add(
        "tests.atLeast12TestAnnotations",
        total_funcs >= 12,
        f"@Test occurrences = {total_funcs}",
    )

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    output = {
        "phase": "3A",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "phase3aLocksPhase2EWithTests": (
                "Phase 3A turns Phase 2E's manual screenshot evidence into "
                "Swift Testing assertions; the bundled snapshot is no longer "
                "the only authority — tests are."
            ),
        },
        "issueCounts": {
            "blocker": len(blockers),
            "warning": 0,
        },
        "totalTestAnnotations": total_funcs,
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
