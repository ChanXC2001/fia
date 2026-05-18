# PITLINE Deep Project Analysis

## Scope

Local project root:

`/Users/xc/Desktop/PITLINE/PITLINE`

Xcode project:

`/Users/xc/Desktop/PITLINE/PITLINE/PITLINE.xcodeproj`

Important boundary:

- Local Git is intentionally disabled as `.git.disabled`.
- This export does not use the disabled local Git history.
- Do not upload `.env.openf1`, `.derivedData`, `.git.disabled`, app products,
  or simulator/test cache output.

## Product Shape

PITLINE is a native SwiftUI iOS F1 app. It is not a web shell and not a
prototype-only mock. The current implementation already has a real app shell,
archive data layer, detail routes, OpenF1 runtime boundary, local prediction
storage, and post-race rating surfaces.

The stable shell is:

1. `首页` / Home
2. `赛程` / Schedule
3. `榜单` / Standings
4. `更多` / Widgets
5. `我的` / Profile

Each tab owns its own `NavigationStack`. Detail screens are pushed through
`PitlineDestination`, not added as extra bottom tabs.

## Route Graph

Defined in:

- `PITLINE/Shell/RootShell.swift`
- `PITLINE/Shell/Navigator.swift`

Current destinations:

- `race(String)` -> `RaceDetailScreen`
- `seasonRace(year:raceId:)` -> `RaceDetailScreen` with archive year
- `driver(String)` -> `DriverDetailScreen`
- `team(String)` -> `TeamDetailScreen`
- `liveRace(String?)` -> `LiveRaceScreen`
- `seasonOverview(year:)` -> `SeasonOverviewScreen`
- `picksPrediction(year:raceId:)` -> `PicksPredictionScreen`
- `postRaceRating(year:raceId:)` -> `PostRaceRatingScreen`
- `featurePlaceholder(...)` -> `FeaturePlaceholderView`

The route discipline is healthy: detail functionality grows behind existing
entry points instead of expanding bottom navigation.

## Data Architecture

Primary repository:

- `PITLINE/Data/Repository.swift`

Core contract:

- `PitlineRepositoryProtocol`
- `LocalRepository`

Loading model:

1. Load JSON shell from `PitlineSnapshot.2026.json`.
2. Overlay archive season data from `PitlineArchive.sqlite`.
3. Fall back to `MockData.json` or in-memory fallback only when bundle loading
   fails.

This is a good architecture because the JSON snapshot can carry app shell data
while SQLite supplies richer historical/archive records.

Important resources:

- `PITLINE/Resources/PitlineSnapshot.2026.json`
- `PITLINE/Resources/PitlineArchive.sqlite`
- `PITLINE/Resources/DriverCareerArchive.json`
- `PITLINE/Resources/PitlineGeoCatalog.json`
- `PITLINE/Resources/DotGlobePoints.json`
- `DataSeeds/catalog/*.json`
- `DataSeeds/openf1/**/*.json`

Observed local archive scale:

| Table | Count |
| --- | ---: |
| seasons | 77 |
| race_weekends | 1171 |
| race_sessions | 460 |
| drivers | 799 |
| teams | 292 |
| race_results | 25467 |
| qualifying_results | 8424 |
| sprint_results | 523 |
| openf1_session_results | 7386 |
| openf1_weather_samples | 12989 |
| openf1_race_control_events | 7688 |

Recent race-weekend coverage sample:

| Year | Race weekends |
| --- | ---: |
| 2026 | 22 |
| 2025 | 24 |
| 2024 | 24 |
| 2023 | 22 |
| 2022 | 22 |
| 2021 | 22 |
| 2020 | 17 |

## OpenF1 Boundary

OpenF1 data is already isolated behind app-facing data/model layers. The app
does not need SwiftUI views to talk directly to OpenF1.

Relevant files:

- `PITLINE/Data/PitlineLiveStore.swift`
- `PITLINE/Data/PitlineLiveAPIRepository.swift`
- `PITLINE/Models/PitlineLiveAPIModels.swift`
- `Scripts/*openf1*`
- `DataSeeds/openf1/*`

Keep this boundary. Credentials and direct OpenF1 topics should not be placed
inside SwiftUI screens.

## Design System

The project already has a semantic design system:

- `PTColor`: brand, semantic accents, text, background, surfaces.
- `PTFont`: responsive title/body/caption styles plus fixed numeric stat styles.
- `PTSpacing`: 4/8-grid spacing scale.
- `PTRadius`: 14, 18, 24, 32, pill.
- `PTShadow`: light elevation levels.
- `PTMaterial`: material weights for glass/card/sheet surfaces.
- `Motion`: interaction animation constants.

Current brand base:

- Primary: `#2F6DF6`
- Primary Strong: `#1558EA`
- Primary Soft: `#D9E7FF`
- Main visual direction: Fresh Blue / white / light layering.

Any redesign should reuse these tokens rather than hardcoding per-screen
colors.

## UI Architecture

Feature modules:

- `Dashboard`: home hero, upcoming race summary, personal widgets.
- `Schedule`: season schedule controls, timeline, race rows.
- `Standings`: driver/team standings and battle cards.
- `Widgets`: season globe and utility widgets.
- `Profile`: profile/settings, local prediction and rating previews.
- `RaceDetail`: finished/upcoming race detail, schedule, results, circuit,
  weather, post-race actions.
- `LiveRace`: live/replay race center.
- `SeasonOverview`: season archive summary.
- `DriverDetail` / `TeamDetail`: archive profile detail pages.
- `Picks`: local race prediction flow.
- `PostRaceRatings`: local post-race scoring flow.

Shared UI components:

- `StatusBadge`
- `SectionHeader`
- `RaceRow`
- `PitlinePodiumView`
- `SegmentedControl`
- `Countdown`
- `CircuitAsset`
- `DriverAsset`
- `TeamAsset`
- `GlobeRendererView`

## Race Detail Current Layout

Current finished layout:

1. `RaceDetailFinishedHeroCard`
2. `RaceDetailResultsCard`
3. `RaceDetailWeatherPreviewCard(title: "Race Conditions")`
4. `RaceDetailCircuitOverviewCard`
5. `RaceDetailPostRaceActionsCard`

Current upcoming layout:

1. `RaceDetailUpcomingHeroCard`
2. `RaceDetailWeekendScheduleCard`
3. `RaceDetailCircuitOverviewCard`
4. `RaceDetailWeatherPreviewCard(title: "Weather / Track Condition")`
5. `RaceDetailPredictionCard`

The recent product decision is clear:

- Race Control should not be surfaced on the main race-detail page.
- Circuit information belongs before Post Race.
- The deeper improvement is to merge circuit and weather into a single
  `Race Context` module instead of stacking many separate cards.

## Useful Data To Preserve In This GitHub Repo

High-value, low-risk exports:

1. Project architecture summaries.
2. UI layout maps.
3. Design token maps.
4. Race-detail redesign specs.
5. Data inventory counts and table/schema notes.
6. Runbook indexes.
7. Screenshot manifest metadata, not the full image archive unless needed.

Low-value or risky exports:

1. `.derivedData` and simulator app products.
2. `.git.disabled` history.
3. `.env.openf1` secrets.
4. Full SQLite archive unless the target repo is intended to store data blobs.
5. Large screenshot folders unless curated.

## Recommendation

Use this GitHub repo as a PITLINE knowledge and design-data repository:

- `pitline-project-data/YYYY-MM-DD/` for structured exports.
- `ui-layout-map.json` as the machine-readable app layout contract.
- `race-detail-v2-layout.md` and SVGs for Figma / SwiftUI implementation
  planning.
- Keep source implementation in the local Xcode project or a dedicated app
  repository, not mixed into this lightweight data repo.
