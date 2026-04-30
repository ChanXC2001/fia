#!/usr/bin/env python3
"""Validate PITLINE Phase 3D audit deliverables.

Phase 3D is verification-only — no app source changes. The validator checks
that the four audit reports + the consolidated issue queue exist, have
non-trivial content, and reference the expected sub-views.
"""
from __future__ import annotations

import json
import pathlib
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]
PHASE3D = ROOT / "DataSeeds" / "phase3d"
REVIEWS = PHASE3D / "ux_reviews"


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    # 1. Required audit deliverables
    expected = [
        (PHASE3D / "perf_static_analysis.md",
         ["P-1", "P-2", "P-3", "P-4", "P-5", "Real-device trace recipe"]),
        (REVIEWS / "WidgetsScreen_review.md",
         ["W-1", "WidgetTemplateShelf", "Liquid Glass"]),
        (REVIEWS / "LiveRaceSheet_review.md",
         ["L-1", "HeroBlock", "runLapTicker", "archive"]),
        (REVIEWS / "DashboardScreen_review.md",
         ["D-1", "D-2", "归档", "Phase 2E"]),
        (PHASE3D / "issue_queue.md",
         ["P-1", "W-1", "L-1", "D-1", "Phase 3D.1", "Phase 3D.2"]),
    ]

    for path, needles in expected:
        rel = path.relative_to(ROOT)
        add(f"file.{path.name}.exists", path.is_file(), str(rel))
        if path.is_file():
            body = path.read_text(encoding="utf-8")
            add(f"file.{path.name}.minLength",
                len(body) > 1500,
                f"length={len(body)} (need > 1500 chars)")
            for needle in needles:
                add(f"file.{path.name}.contains.{needle}",
                    needle in body,
                    f"missing reference to '{needle}'")

    # 2. Phase 3D should NOT add Swift source files (audit-only).
    swift_files_in_phase3d = list(PHASE3D.rglob("*.swift"))
    add("phase3d.noSwiftSourcesUnderPhase3DDir",
        len(swift_files_in_phase3d) == 0,
        f"unexpected swift files under DataSeeds/phase3d: {swift_files_in_phase3d}")

    # 3. Issue queue must surface bolded medium items as a recommended schedule.
    queue_path = PHASE3D / "issue_queue.md"
    if queue_path.is_file():
        body = queue_path.read_text(encoding="utf-8")
        for needle in ["Phase 3D.1", "Phase 3D.2", "Phase 3D.3", "Phase 3D.4"]:
            add(f"queue.contains.{needle}",
                needle in body,
                f"queue must schedule '{needle}'")

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    output = {
        "phase": "3D",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "auditOnly": "Phase 3D produces audit reports under DataSeeds/phase3d; no application Swift sources are modified.",
            "issueQueueAuthoritative": "DataSeeds/phase3d/issue_queue.md is the canonical schedule for Phase 3D.x point releases.",
            "perfTraceDeferred": "Live Instruments trace deferred to a real device; static analysis is the in-phase deliverable.",
        },
        "issueCounts": {
            "blocker": len(blockers),
            "warning": 0,
        },
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
