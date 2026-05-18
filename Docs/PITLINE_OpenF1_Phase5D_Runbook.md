# PITLINE OpenF1 Phase 5D Runbook

## Goal

Phase 5D exposes the Phase 5C OpenF1 session intelligence archive on Race Detail.

The iOS app still reads from the bundled local archive through `LocalRepository`; SwiftUI does not call OpenF1 directly and does not know whether a row came from OpenF1, Formula1.com seeds, or a manual correction.

## UI Surface

Race Detail now includes a `赛况档案` section.

When OpenF1-backed session data exists, the section shows:

- Overview with podium, weather, and key race-control preview.
- Starting grid.
- Race classification.
- Race-control timeline.

When the race has no detailed archive payload yet, the section shows a compact pending state. This covers upcoming races and older sessions without complete OpenF1 data.

## Data Flow

```text
PITLINE/Resources/PitlineArchive.sqlite
        |
        v
LocalRepository.raceSessionDetail(year:raceId:sessionType:)
        |
        v
RaceDetailScreen
        |
        v
RaceSessionIntelligenceContainer
```

## Files

- `PITLINE/Features/RaceDetail/RaceDetailScreen.swift`
- `PITLINE/Features/RaceDetail/RaceSessionIntelligenceSection.swift`
- `PITLINETests/ViewSmokeTests.swift`

## Verification

Run:

```bash
python3 Scripts/validate_openf1_session_details.py
python3 Scripts/validate_openf1_metadata_import.py
python3 Scripts/validate_phase4b_archive_graph.py
python3 Scripts/validate_phase3b_sqlite_runtime.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

Then build and test the iOS target with XcodeBuildMCP or:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

## Next Phase

Phase 5E should decide whether to add authenticated live refresh workers or keep OpenF1 as an offline archive update path until the first Live Activity integration.
