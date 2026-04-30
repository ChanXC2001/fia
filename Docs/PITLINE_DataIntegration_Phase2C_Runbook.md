# PITLINE Data Integration Phase 2C Runbook

## Goal

Phase 2C performs the first runtime simulator sweep after the app starts using
`PitlineSnapshot.2026.json` as its primary bundle data source.

It verifies:

- Simulator build, install, launch, and screenshot capture.
- Home screen renders the generated next race.
- Route data exists for home, schedule, standings, widgets, and live race.
- Countdown UI prefers structured `targetAt` instead of stale display fields.

## Scope

Changed behavior:

- `CountdownView` now computes days, hours, and minutes from
  `CountdownFixture.targetAt` when available.
- Static countdown display fields remain as fallback for older fixtures.

Not changed:

- No visual redesign.
- No model field changes.
- No real API integration.
- No runtime SQLite integration.
- No WidgetKit Extension.
- No ActivityKit Extension.
- No third-party dependencies.
- No `.xcodeproj` edits.

## Commands

Run route/data matrix validation:

```bash
python3 Scripts/validate_phase2c_navigation_matrix.py
```

Build for iPhone 17 Pro simulator:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' -derivedDataPath /tmp/PITLINE_DerivedData_Sim build CODE_SIGNING_ALLOWED=NO
```

Install and launch:

```bash
xcrun simctl boot 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3
xcrun simctl bootstatus 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 -b
xcrun simctl install 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 /tmp/PITLINE_DerivedData_Sim/Build/Products/Debug-iphonesimulator/PITLINE.app
xcrun simctl launch --terminate-running-process 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 com.xc.PITLINE
```

Capture startup screenshot:

```bash
xcrun simctl io 5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3 screenshot /private/tmp/pitline_phase2c_home.png
```

## Current Phase 2C Result

- iPhone 17 Pro simulator build: pass.
- Install and launch: pass.
- Home screenshot: pass; Miami Grand Prix renders from generated data.
- Route/data matrix: pass.
- Countdown issue found and fixed: Miami no longer relies on stale `00 00 00`
  fixture values when `targetAt` is present.

`simctl` does not support tap automation in this environment, so deeper click
navigation should be manually checked in Simulator or covered later with a UI
test target.
