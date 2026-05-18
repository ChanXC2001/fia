# PITLINE OpenF1 Phase 5C Runbook

## Goal

Phase 5C turns the OpenF1 `session_key` bridge from Phase 5B into a local session-intelligence archive.

This phase imports:

- `v1/session_result`
- `v1/starting_grid`
- `v1/race_control`
- `v1/weather`
- race-session driver rosters from the Phase 5B `v1/drivers` metadata

The target product surface is Race Detail: session results, starting grid, race-control timeline, and weather summary.

## Important Endpoint Detail

OpenF1 `starting_grid` is queried with the qualifying session key for the race weekend, not the race session key. PITLINE stores the grid by race weekend so `raceSessionDetail(..., sessionType: "RACE")` can still expose it for Race Detail.

## Data Flow

```text
OpenF1 session endpoints
        |
        v
DataSeeds/openf1/session_details/*.json
        |
        v
DataSeeds/openf1/normalized/*.json
        |
        v
DataSeeds/build/PitlineArchive.seed.sqlite
        |
        v
PITLINE/Resources/PitlineArchive.sqlite
        |
        v
LocalRepository.raceSessionDetail(year:raceId:sessionType:)
```

SwiftUI screens still read through repository APIs. The iOS app does not call OpenF1 directly.

## Scope

Default fetch scope:

- Years: `2023-2026`
- Session type: completed `RACE` sessions
- 2026: sessions already marked `done`, plus sessions whose structured `endAt`
  is before the fetch cutoff. This prevents a stale local `soon` status from
  excluding an already-finished race from the archive.

The fetcher intentionally skips upcoming sessions by default because OpenF1 may already publish future meeting/session keys while detail endpoints remain empty.

## Commands

Fetch details:

```bash
python3 Scripts/fetch_openf1_session_details.py --years 2023-2026
```

For a deterministic cutoff, pass an explicit UTC instant:

```bash
python3 Scripts/fetch_openf1_session_details.py --years 2026 --completed-before 2026-05-04T16:00:00Z
```

If only the starting-grid endpoint needs refreshing:

```bash
python3 Scripts/fetch_openf1_session_details.py --years 2023-2026 --endpoints starting_grid
```

Normalize:

```bash
python3 Scripts/import_openf1_session_details.py --years 2023-2026
```

Rebuild:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
python3 Scripts/assemble_pitline_snapshot.py --year 2026
cp DataSeeds/build/PitlineArchive.seed.sqlite PITLINE/Resources/PitlineArchive.sqlite
cp DataSeeds/build/PitlineSnapshot.2026.json PITLINE/Resources/PitlineSnapshot.2026.json
```

Validate:

```bash
python3 Scripts/validate_openf1_session_details.py
python3 Scripts/validate_openf1_session_details.py --required-years 2026 --completed-before 2026-05-04T16:00:00Z
python3 Scripts/validate_2026_completed_openf1_archive.py --completed-before 2026-05-04T16:00:00Z
python3 Scripts/validate_openf1_metadata_import.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
```

## Archive Tables

Phase 5C adds:

- `openf1_session_driver_rosters`
- `openf1_session_results`
- `openf1_starting_grids`
- `openf1_race_control_events`
- `openf1_weather_samples`

These tables keep OpenF1 driver numbers as the stable per-session join key. PITLINE driver/team IDs remain the archive's primary identity layer; OpenF1 rosters are used for session-specific display names, team names, team colors, and headshot URLs.

## Product Boundary

Do not import high-frequency `car_data`, `location`, or `team_radio` in this phase. Those endpoints need aggregation, caching, and rights/UX decisions before app display.

## Next Phase

Phase 5D should add the first UI surfaces on Race Detail:

- Starting grid section.
- Race-control timeline.
- Race weather summary.
- Session result list.

Phase 5E can then add authenticated live refresh or MQTT/WebSocket cache workers for current sessions.
