# PITLINE Data Integration Phase 2D Runbook

## Goal

Phase 2D clarifies PITLINE's time semantics after generated 2026 data is wired
into the app.

The rule is:

- `raceStartAt`, `weekendStartAt`, `weekendEndAt`, `session.startAt`,
  `session.endAt`, and `countdown.targetAt` are structured ISO8601 instants.
- Values ending in `Z` are UTC absolute instants.
- SwiftUI should format these instants in the device time zone for user-facing
  labels.
- Legacy display fields such as `localStart`, `session.date`, and `session.time`
  stay as fallback-only copy for old fixtures.

## Scope

Changed behavior:

- Race start labels now prefer `Race.raceStartAt`.
- Session date/time labels now prefer `Session.startAt` and `Session.endAt`.
- Race detail time reference now says `设备本地时间` when structured time exists.

Not changed:

- No visual redesign.
- No model field changes.
- No real API integration.
- No runtime SQLite integration.
- No WidgetKit Extension.
- No ActivityKit Extension.
- No third-party dependencies.
- No `.xcodeproj` edits.

## Validation

Run:

```bash
python3 Scripts/validate_phase2d_time_semantics.py
python3 Scripts/validate_phase2c_navigation_matrix.py
python3 Scripts/validate_phase2b_app_snapshot.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

Then run both standard builds:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' -derivedDataPath /tmp/PITLINE_DerivedData_Sim build CODE_SIGNING_ALLOWED=NO
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Manual Check

On a device using Asia/Shanghai time, Miami's `2026-05-03T20:00:00Z` should
display as `05/04 正赛 04:00`. Other device time zones should display their own
local equivalent while countdown continues to use the same absolute instant.
