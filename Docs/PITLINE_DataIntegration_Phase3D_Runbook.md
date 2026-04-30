# PITLINE Data Integration Phase 3D Runbook

## Goal

Phase 3D is an **audit-only** sub-phase. Its purpose is to surface
candidate refactor / polish / performance items that have accumulated
through Phase 2E (Dynamic Type fixes), Phase 3B (SQLite runtime), and
Phase 3C (multi-season selector), and to schedule them into queued
sub-phases without modifying application code in this pass.

The four deliverables are reports, not code:

1. Static performance analysis (replaces live Instruments trace —
   simulator + xctrace / SwiftUI template combination is unreliable on
   Xcode 26.4 + iOS 26.4 sim; recipe preserved for real-device run).
2. UX review of `WidgetsScreen.swift` (449 lines).
3. UX review of `LiveRaceSheet.swift` (414 lines).
4. UX review of `DashboardScreen.swift` post-Phase-2E + 3C archive-mode.
5. Consolidated issue queue with Phase 3D.x scheduling proposal.

## Scope

### Added
- `DataSeeds/phase3d/perf_static_analysis.md`
- `DataSeeds/phase3d/ux_reviews/WidgetsScreen_review.md`
- `DataSeeds/phase3d/ux_reviews/LiveRaceSheet_review.md`
- `DataSeeds/phase3d/ux_reviews/DashboardScreen_review.md`
- `DataSeeds/phase3d/issue_queue.md`
- `Scripts/validate_phase3d_audit.py`
- `DataSeeds/phase3d_manifest.json`
- `Docs/PITLINE_DataIntegration_Phase3D_Runbook.md` (this file)

### Not changed
- **Zero application Swift sources modified.** The whole point of Phase 3D
  is to *queue* work, not to do it.
- Zero `.xcodeproj` edits.
- Zero model field changes.
- Zero new third-party dependencies.
- Existing Phase 3A test net (28 cases) is not touched.

## Why Static Performance Analysis (and Not a Live Trace)

We attempted both Apple's `xctrace record` CLI directly and AvdLee's
`record_trace.py` Python wrapper. Findings:

- The **SwiftUI** template is **not supported on the simulator** runtime
  (Xcode 26.4 / iOS 26.4 sim) — the recording aborts with
  `"The SwiftUI instrument is not supported on the Simulator."`
- The **Animation Hitches** template is similarly unsupported on
  simulator — `"Hitches is not supported on this platform."`
- **Time Profiler** with `--launch com.xc.PITLINE` against a simulator
  UDID hangs without producing trace data; killing it leaves only an
  empty `Trace1.run/RunIssues.storedata`.

A real-device run with `xctrace --attach com.xc.PITLINE` against a
physical iPhone is the canonical workflow but is outside Phase 3
delegation scope (we have not been granted device pairing in this
session). The recipe is documented at the bottom of
`perf_static_analysis.md`; rerun this once a device is wired.

The static analysis substitutes by reading the implicated code paths and
estimating worst-case CPU / memory characteristics analytically. It
catches the same class of issue (`P-1` `TimelineView` phase desync,
`P-3` `Array(map:)` allocation hot loop, `P-4` SQLite-on-main-actor
cost) without needing the trace bundle.

## Issue Queue (Summary)

The full table lives in `DataSeeds/phase3d/issue_queue.md`. High-leverage
items by severity:

| ID | Action |
|----|--------|
| **P-1** | Hoist single `TimelineView` so all `CountdownView` instances tick on the same beat |
| **W-1** | Memoize `WidgetsScreen.visibleShelves` shelf construction |
| **L-1** | Split `HeroBlock` into header + stat grid + progress footer |
| **L-4** | Archive-mode banner / disable for LiveRace when `selectedSeason != current` |
| **D-1** | Conditional eyebrow copy on Dashboard hero in archive mode |
| **D-2** | `CountdownView` archive-ended display variant |

### Recommended Phase 3D.x scheduling

| Sub-phase | Scope | Estimated cost |
|-----------|-------|----------------|
| 3D.1 | Quick wins: D-1, D-3, P-3, W-1, P-2, L-3 | ≤ 60 min |
| 3D.2 | File decomposition: W-2, L-1 | ≤ 90 min |
| 3D.3 | Archive-mode polish: D-2, L-4 | ≤ 120 min |
| 3D.4 | Perf tuning gated by real-device trace: P-1, P-4 | trace-driven |
| 4+ | Liquid Glass + Widget Extension absorbs W-3, L-2, L-6, L-8 | per phase |

## Validation

```bash
# Phase 3D audit
python3 Scripts/validate_phase3d_audit.py

# Phase 2 + 3A + 3B + 3C regression (everything stays green)
python3 Scripts/validate_phase3c_multi_season.py
python3 Scripts/validate_phase3b_sqlite_runtime.py
python3 Scripts/validate_phase3a_test_coverage.py
python3 Scripts/validate_phase2e_ui_time_surface.py
python3 Scripts/validate_phase2d_time_semantics.py
python3 Scripts/validate_phase2c_navigation_matrix.py
python3 Scripts/validate_phase2b_app_snapshot.py
python3 Scripts/validate_pitline_data_quality.py --year 2026

# Test suite still 28/28 (no source changes)
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test CODE_SIGNING_ALLOWED=NO

# Generic-iOS build still works
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Result

- ✅ `validate_phase3d_audit.py`: 38 / 38 checks pass.
- ✅ All earlier Phase validators still green; no app code touched.
- ✅ Test suite still 28 / 28 pass.
- ✅ Generic iOS build still succeeds.
- ✅ 16 issue items queued across 4 reports + 1 consolidated queue file.
- ✅ Phase 3C `deferredToPhase3D` items are absorbed: D-1 / D-2 / D-3 /
  L-4 cover all four entries from `phase3c_manifest.json`.

## Exit Criteria — Phase 3D

- ✅ Four UX/perf reports archived under `DataSeeds/phase3d/`.
- ✅ Consolidated issue queue exists with Phase 3D.x scheduling proposal.
- ✅ Validator confirms reports exist with non-trivial content and the
  expected references.
- ✅ Zero Swift source edits; Phase 3A test net unaffected; full build
  pipeline unchanged.
- ✅ Phase 3C deferred polish items absorbed into the Phase 3D queue.
