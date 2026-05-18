# PITLINE OpenF1 Phase 5B Runbook

## Goal

Phase 5B connects OpenF1's low-frequency metadata to PITLINE's existing local archive.

This phase imports:

- OpenF1 `meeting_key` into PITLINE race weekends.
- OpenF1 `session_key` into PITLINE race sessions.
- Raw OpenF1 meetings, sessions, and race-session driver rosters under `DataSeeds/openf1/metadata`.

It does not import high-frequency telemetry, location, car data, or team radio.

## Data Boundary

OpenF1 metadata is used as a join layer, not as the app's only source of truth.

```text
OpenF1 meetings/sessions/drivers
        |
        v
DataSeeds/openf1/metadata/*.json
        |
        v
DataSeeds/seasons/<year>/races.json
DataSeeds/seasons/<year>/race_sessions.json
        |
        v
DataSeeds/build/PitlineArchive.seed.sqlite
        |
        v
PITLINE/Resources/PitlineArchive.sqlite
```

The app still reads through the local SQLite archive and repository layer. SwiftUI screens should not call OpenF1 directly.

## Security Boundary

Phase 5B can run against historical OpenF1 REST endpoints without authentication. Credentials are only needed for paid real-time access, higher limits, or authenticated REST checks.

Do not commit:

- `.env.openf1`
- OpenF1 password
- OAuth access tokens
- Any token cache

The tracked outputs from this phase contain public historical metadata and join keys only.

## Rate Limit

The OpenF1 subscription note lists a REST limit of 6 requests/second and 60 requests/minute.

`Scripts/fetch_openf1_metadata.py` defaults to a 1.05-second interval between requests. That intentionally targets less than 60 requests/minute. If driver rosters are enabled, the script fetches one roster per race session, so a multi-season run can take a few minutes.

## Commands

Fetch public historical metadata:

```bash
python3 Scripts/fetch_openf1_metadata.py --years 2023-2026
```

Fetch only meetings and sessions:

```bash
python3 Scripts/fetch_openf1_metadata.py --years 2023-2026 --skip-drivers
```

Import OpenF1 keys into PITLINE seeds:

```bash
python3 Scripts/import_openf1_metadata.py --years 2023-2026
```

Rebuild archive and app resources:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
python3 Scripts/assemble_pitline_snapshot.py --year 2026
cp DataSeeds/build/PitlineArchive.seed.sqlite PITLINE/Resources/PitlineArchive.sqlite
cp DataSeeds/build/PitlineSnapshot.2026.json PITLINE/Resources/PitlineSnapshot.2026.json
```

Validate:

```bash
python3 Scripts/validate_openf1_metadata_import.py
python3 Scripts/validate_openf1_config.py
python3 Scripts/validate_phase4b_archive_graph.py
python3 Scripts/validate_phase3b_archive_read_model.py
python3 Scripts/validate_phase3c_multi_season.py
python3 Scripts/validate_pitline_data_quality.py --year 2026
python3 -m py_compile Scripts/openf1_client.py Scripts/fetch_openf1_metadata.py Scripts/import_openf1_metadata.py Scripts/validate_openf1_metadata_import.py Scripts/verify_openf1_auth.py Scripts/validate_openf1_config.py
git diff --check
```

## Matching Rules

Race weekend mapping uses:

- Existing `meetingKey` if it already matches OpenF1.
- Existing Formula1.com race key if it matches OpenF1 `meeting_key`.
- Country, date overlap, and normalized English name tokens as a fallback.

Session mapping uses:

- `meeting_key` to locate the PITLINE race weekend.
- `session_name` and `session_type` to normalize into PITLINE types:
  `FP1`, `FP2`, `FP3`, `SQ`, `SPR`, `Q`, `RACE`.
- OpenF1 `date_start` and `date_end` normalized to UTC ISO strings for newly created historical session rows.

Existing PITLINE session timing is preserved unless a row is missing structured times.

## Next Phase

Phase 5C should use the imported `session_key` values to pull race-control, weather, starting-grid, and session-result data into normalized archive tables. High-frequency feeds should still be routed through a cache/backend layer before app consumption.
