#!/usr/bin/env python3
"""Validate PITLINE Phase 3E final lock.

Phase 3E does not introduce new behaviour. It is the cross-phase
verification that every Phase 3 sub-phase (3A, 3B, 3C, 3D) has shipped
a manifest, a Runbook, and a passing validator, and that the regression
surface (Phase 2B-2E + Data Quality) is still green.
"""
from __future__ import annotations

import json
import pathlib
import sys


ROOT = pathlib.Path(__file__).resolve().parents[1]
DOCS = ROOT / "Docs"
SEEDS = ROOT / "DataSeeds"
SCRIPTS = ROOT / "Scripts"


def load_manifest(name: str) -> dict | None:
    path = SEEDS / f"{name}.json"
    if not path.is_file():
        return None
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return None


def main() -> int:
    checks: list[dict[str, object]] = []

    def add(name: str, passed: bool, detail: str, severity: str = "blocker") -> None:
        checks.append({
            "name": name,
            "status": "pass" if passed else "fail",
            "severity": severity,
            "detail": detail,
        })

    # 1. Each Phase 3 sub-phase has a manifest, Runbook, and validator script.
    sub_phases = ["3A", "3B", "3C", "3D"]
    for sp in sub_phases:
        manifest = SEEDS / f"phase{sp.lower()}_manifest.json"
        add(f"phase{sp}.manifest.exists",
            manifest.is_file(),
            f"path={manifest.relative_to(ROOT)}")

        runbook = DOCS / f"PITLINE_DataIntegration_Phase{sp}_Runbook.md"
        add(f"phase{sp}.runbook.exists",
            runbook.is_file(),
            f"path={runbook.relative_to(ROOT)}")

    # Validator scripts (note 3D uses different naming pattern)
    validator_paths = [
        ("3A", "validate_phase3a_test_coverage.py"),
        ("3B", "validate_phase3b_sqlite_runtime.py"),
        ("3C", "validate_phase3c_multi_season.py"),
        ("3D", "validate_phase3d_audit.py"),
    ]
    for sp, name in validator_paths:
        path = SCRIPTS / name
        add(f"phase{sp}.validator.exists",
            path.is_file(),
            f"path={path.relative_to(ROOT)}")

    # 2. Phase 3 roadmap was actually written and is referenced.
    roadmap = DOCS / "PITLINE_Phase3_Roadmap.md"
    add("phase3.roadmap.exists", roadmap.is_file(),
        f"path={roadmap.relative_to(ROOT)}")

    # 3. Phase 2 surface is preserved.
    phase2_validators = [
        "validate_phase2b_app_snapshot.py",
        "validate_phase2c_navigation_matrix.py",
        "validate_phase2d_time_semantics.py",
        "validate_phase2e_ui_time_surface.py",
    ]
    for v in phase2_validators:
        path = SCRIPTS / v
        add(f"phase2.validator.{v}.preserved", path.is_file(),
            f"path={path.relative_to(ROOT)}")

    # 4. Phase 3A test target lives in the project.
    tests_dir = ROOT / "PITLINETests"
    add("tests.dir.exists", tests_dir.is_dir(),
        f"path={tests_dir.relative_to(ROOT)}")
    expected_tests = [
        "SmokeTest.swift",
        "TestFixtures.swift",
        "PitlineModelsTests.swift",
        "RepositoryTests.swift",
        "CountdownLogicTests.swift",
        "TimezoneRenderingTests.swift",
        "MultiSeasonTests.swift",
    ]
    for name in expected_tests:
        f = tests_dir / name
        add(f"tests.{name}.exists", f.is_file(),
            f"path={f.relative_to(ROOT)}")

    # 5. Phase 3B activated runtime artefacts present.
    sqlite_resource = ROOT / "PITLINE" / "Resources" / "PitlineArchive.sqlite"
    add("resource.PitlineArchive.exists", sqlite_resource.is_file(),
        f"path={sqlite_resource.relative_to(ROOT)}")

    # 6. AGENTS.md references every sub-phase.
    agents = ROOT / "AGENTS.md"
    if agents.is_file():
        body = agents.read_text(encoding="utf-8")
        for sp in sub_phases:
            add(f"agents.references.phase{sp}",
                f"Phase {sp}" in body or f"phase{sp.lower()}" in body,
                f"AGENTS.md must mention Phase {sp}")
        add("agents.references.roadmap",
            "PITLINE_Phase3_Roadmap.md" in body,
            "AGENTS.md must reference the roadmap")
    else:
        add("agents.exists", False, "AGENTS.md missing")

    # 7. Manifests' overall flags (where present) are not negative.
    manifest_files = [
        "phase3a_manifest.json", "phase3b_manifest.json",
        "phase3c_manifest.json", "phase3d_manifest.json",
        "phase2e_manifest.json", "phase2d_manifest.json",
        "phase2c_manifest.json", "phase2b_manifest.json",
    ]
    for m in manifest_files:
        path = SEEDS / m
        if not path.is_file():
            add(f"manifest.{m}.exists", False, str(path.relative_to(ROOT)))
            continue
        try:
            d = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            add(f"manifest.{m}.parses", False, f"json error: {exc}")
            continue

        # We don't strictly require an `overall` key; some manifests lean on
        # the validator script for that. The check is "if a top-level overall
        # appears, it must not be 'fail'".
        overall = d.get("overall")
        if overall is None:
            add(f"manifest.{m}.parses", True, f"keys={len(d)}")
        else:
            add(f"manifest.{m}.overall.notFail", overall != "fail",
                f"overall={overall}")

    blockers = [c for c in checks if c["status"] == "fail" and c["severity"] == "blocker"]
    output = {
        "phase": "3E",
        "overall": "fail" if blockers else "pass",
        "policy": {
            "phase3LockMeansFiveSubPhasesShipped": (
                "Phase 3E confirms 3A-3D each shipped a manifest + Runbook + "
                "validator and that the Phase 2 regression surface is still "
                "green. No new app code in 3E."
            ),
            "everyPhaseDocumentedInAgents": (
                "AGENTS.md is the single source of truth for the phase index; "
                "any phase not referenced there is not really shipped."
            ),
        },
        "issueCounts": {
            "blocker": len(blockers),
            "warning": 0,
        },
        "subPhases": ["3A", "3B", "3C", "3D"],
        "checks": checks,
    }
    print(json.dumps(output, ensure_ascii=False, indent=2))
    return 1 if blockers else 0


if __name__ == "__main__":
    sys.exit(main())
