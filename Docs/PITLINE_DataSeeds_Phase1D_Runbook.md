# PITLINE DataSeeds Phase 1D Runbook

## Goal

Phase 1D completes the current-season calendar layer for PITLINE.

Earlier phases used Formula1.com result pages, which only expose completed race
weekends. Phase 1D adds the app-facing schedule data needed for:

- next-race detection
- countdowns
- schedule pages
- WidgetKit planning
- Live Activity planning
- future notification planning

## Inputs

```text
DataSeeds/seasons/2026/races.json
DataSeeds/catalog/circuits.json
https://www.formula1.com/en/racing/2026
https://www.formula1.com/en/racing/2026/<race-slug>
```

## Outputs

```text
DataSeeds/seasons/2026/calendar.json
DataSeeds/seasons/2026/race_sessions.json
DataSeeds/seasons/2026/races.json
DataSeeds/seasons/2026/season.json
DataSeeds/catalog/circuits.json
DataSeeds/catalog/data_sources.json
DataSeeds/phase1d_manifest.json
DataSeeds/build/PitlineArchive.seed.sqlite
DataSeeds/build/PitlineSnapshot.2026.json
```

## Commands

Generate Phase 1D calendar and sessions:

```bash
python3 Scripts/enrich_phase1d_calendar.py --year 2026 --fetch --allow-partial --delay 0.05
```

Rebuild SQLite:

```bash
python3 Scripts/build_pitline_archive.py --overwrite
```

Generate the current app-compatible snapshot:

```bash
python3 Scripts/assemble_pitline_snapshot.py --year 2026
```

Validate:

```bash
PYTHONPYCACHEPREFIX=/tmp/pitline_pycache python3 -m py_compile \
  Scripts/fetch_f1_official_seeds.py \
  Scripts/enrich_f1_official_phase1b.py \
  Scripts/enrich_phase1c_catalog.py \
  Scripts/enrich_phase1d_calendar.py \
  Scripts/build_pitline_archive.py \
  Scripts/assemble_pitline_snapshot.py

sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite "PRAGMA foreign_key_check;"

sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite \
  "SELECT status, COUNT(*) FROM race_weekends WHERE year=2026 GROUP BY status;"

sqlite3 DataSeeds/build/PitlineArchive.seed.sqlite \
  "SELECT session_type, COUNT(*) FROM race_sessions GROUP BY session_type;"
```

## Current Phase 1D Counts

- 2026 race weekends: 22.
- Completed rounds: 3.
- Next round: 4, Miami.
- Race sessions: 110.
- Session distribution:
  - FP1: 22
  - FP2: 16
  - FP3: 16
  - SQ: 6
  - SPR: 6
  - Q: 22
  - RACE: 22
- New circuit added: `madring`.

## Boundaries

- Phase 1D still does not modify `PITLINE/Resources/MockData.json`.
- Phase 1D still does not wire SQLite into the app runtime.
- No real-time API, Widget Extension, ActivityKit Extension, login, payments,
  ads, or third-party libraries are introduced.
- The current Formula1.com racing calendar lists 22 rounds for 2026 as of this
  run. If Formula1.com changes the live calendar again, rerun this phase and
  review the diff before using the generated snapshot in the app.

## Notes

The Formula1.com race pages no longer expose full visible schedules for the
first three completed 2026 races in the same way as upcoming races. For those
three completed rounds, Phase 1D uses the previously verified app seed schedule
times as a fallback while keeping the race result data from Formula1.com result
pages.
