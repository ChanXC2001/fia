# PITLINE Data Integration Phase 2B Runbook

## Goal

Phase 2B verifies the app can safely run on the generated 2026 snapshot after
Phase 2A switched `LocalRepository` to prefer `PitlineSnapshot.2026.json`.

This phase keeps the current UI direction and fixes only compatibility issues:

- Stale mock IDs in Swift screens or previews.
- Data-driven default selections.
- Missing-reference empty states.
- App-bundle snapshot drift from `DataSeeds/build`.

## Scope

Changed behavior:

- Widget default followed driver is now data-driven from `UserPreference` or the
  first available driver.
- Driver detail preview now uses the generated 2026 driver id
  `kimi-antonelli`.
- Live race screen shows a clear empty state if its race/leader/team references
  are incomplete.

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

Run the app snapshot compatibility check:

```bash
python3 Scripts/validate_phase2b_app_snapshot.py
```

Run the Phase 1E quality gate:

```bash
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

Run the standard iOS build check:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Manual Navigation Sweep

After build succeeds, verify these screens in simulator:

- Home: next race hero opens Miami race detail.
- Schedule: all filters render and race rows open detail.
- Standings: driver and team modes open detail screens.
- Widgets: default followed driver highlights the generated favorite driver.
- Live race: opens as a pushed screen and can navigate to its referenced race.

Keep `MockData.json` bundled until the navigation sweep passes.
