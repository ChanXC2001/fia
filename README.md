# PITLINE

PITLINE is a native SwiftUI iOS app for Formula 1 race information, season
archives, live race surfaces, driver/team detail pages, picks, and post-race
ratings.

## Open The Project

- Xcode project: `PITLINE.xcodeproj`
- App target / scheme: `PITLINE`
- Tests: `PITLINETests`
- Main app code: `PITLINE/`

After cloning on another Mac, open `PITLINE.xcodeproj` in Xcode and run the
`PITLINE` scheme. The app is designed to work from bundled local data first, so
the page layouts and core page data are available without private credentials.

## What This Repository Preserves

- SwiftUI page layout and navigation: `PITLINE/Features/`, `PITLINE/Shell/`
- Shared UI system: `PITLINE/DesignSystem/`, `PITLINE/Components/`
- Bundled runtime data: `PITLINE/Resources/`
- Source data and rebuild inputs: `DataSeeds/`
- Data build and validation scripts: `Scripts/`
- Product/runbook notes: `Docs/`, `DesignNotes/`, `GitHubExport/`
- Test coverage for models, repository loading, live API mapping, archive data,
  globe interaction, and view smoke checks: `PITLINETests/`

## Data Boundary

The app uses bundled snapshot/archive data for normal local rendering:

- `PITLINE/Resources/PitlineSnapshot.2026.json`
- `PITLINE/Resources/PitlineArchive.sqlite`
- `PITLINE/Resources/DriverCareerArchive.json`
- `PITLINE/Resources/FeaturedRaces.2020-2026.json`

OpenF1 live data is kept behind the app-facing boundary in
`PITLINE/Data/PitlineLiveAPIRepository.swift` and
`PITLINE/Data/PitlineLiveStore.swift`. Private credentials are not required for
the checked-in UI/data experience.

## Intentionally Excluded

The repository should not include local machine output or secrets:

- `.env.openf1`
- `.derivedData/`
- `.DS_Store`
- `.git.disabled/`
- raw live runtime captures under `DataSeeds/openf1/live/runtime/`
- raw live archives under `DataSeeds/openf1/live/archive/`
- local OpenF1 screenshots under `DataSeeds/openf1/screenshots/`

Use `.env.openf1.example` as the template if a future machine needs real
OpenF1 capture credentials.
