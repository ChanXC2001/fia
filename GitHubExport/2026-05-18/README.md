# PITLINE Project Data Export

Generated on 2026-05-18 from local project:

`/Users/xc/Desktop/PITLINE/PITLINE`

This export is intentionally a knowledge/data package, not a full source mirror.
It excludes `.derivedData`, `.git.disabled`, `.env.openf1`, simulator products,
and large bundled archives. The goal is to preserve the useful project
architecture, data inventory, UI layout structure, and race-detail redesign
direction in a lightweight GitHub repository.

## Files

- `project-analysis.md` - architecture, data flow, resource inventory, and
  product/UI findings.
- `ui-layout-map.json` - machine-readable UI layout and data dependency map.
- `race-detail-v2-layout.md` - recommended next race-detail UI structure.
- `race-detail-v2-finished.svg` - low-fidelity visual layout reference for the
  finished-race detail screen.

## Key Finding

PITLINE is a native SwiftUI F1 app with a mature local data foundation:

- 5-tab shell: Home, Schedule, Standings, Widgets/More, Profile.
- App-facing detail routes: race, season race, driver, team, live race, season
  overview, picks prediction, post-race rating.
- Bundle-backed data layer: `PitlineSnapshot.2026.json` plus
  `PitlineArchive.sqlite` overlay.
- Archive scale observed locally: 77 seasons, 1171 race weekends, 25467 race
  result rows, 12989 OpenF1 weather samples.
- UI system: semantic SwiftUI design tokens in `PTColor`, `PTFont`,
  `PTSpacing`, `PTRadius`, `PTShadow`, and `PTMaterial`.
