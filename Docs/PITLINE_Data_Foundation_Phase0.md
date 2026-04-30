# PITLINE Data Foundation Phase 0

## Goal

PITLINE is moving from a polished mock-driven iOS experience into a credible Formula 1 data product. The next step is not another UI pass and not a direct API integration. The next step is to define a durable data foundation that can support:

- 2020-present driver standings.
- 2020-present constructor standings.
- Driver and team detail pages with richer historical context.
- Race weekends, sessions, results, circuits, and source attribution.
- Future OpenF1/Jolpica/official-results syncing without rewriting SwiftUI screens.

This phase intentionally does not:

- Connect real APIs.
- Install third-party libraries.
- Modify SwiftUI pages.
- Create WidgetKit or ActivityKit extensions.
- Replace the current `MockData.json` runtime path yet.

## Current Diagnosis

The current app data shape is a single `PitlineSnapshot` loaded by `LocalRepository` from `PITLINE/Resources/MockData.json`.

That is good for the first product prototype, but it mixes several categories of data:

- Identity data: driver name, team name, nationality, team color.
- Current-season ranking data: rank, points, wins, podiums, trend.
- Race calendar data: round, status, date range, sessions, circuit facts.
- Content presentation data: quick actions, content cards, widget templates.
- Live simulation data: lap, leader, events, standings.

The biggest issue is that `Driver` and `Team` currently carry fields such as `rank`, `points`, `wins`, `podiums`, `trend`, `recent`, and `teamId`. Those fields are not stable identity data. They are season-specific or round-specific facts. Once PITLINE supports 2020-2026, those values need to move into archive tables.

## Data Ownership

### Fixed Dictionaries

These can live as enums, small JSON files, or static local dictionaries because they are product semantics rather than changing race facts.

| Data | Recommended Owner | Notes |
| --- | --- | --- |
| Session kinds | Swift enum or reference JSON | Practice, qualifying, sprint, race. |
| Race/session statuses | Swift enum | Already partially typed in the app. |
| Tyre compounds | Swift enum | Useful for Live Race UI and color semantics. |
| Live event types | Swift enum or reference JSON | Overtake, pit, flag, system, safety car. |
| Country/flag display | Reference JSON | Keep tolerant of missing/unknown codes. |
| Chinese terminology | Reference JSON or localized strings | Product copy, not remote data. |
| Widget template categories | Product JSON | UI/product inventory, not F1 archive facts. |
| Points systems | Versioned rules table | Keep by year/race type because rules can change. |

### Local Archive Database

These should live in the main local archive database. They are structured, queryable, mostly historical, and useful offline.

| Data | Why It Belongs In SQLite |
| --- | --- |
| Seasons | Year-based navigation and status. |
| Driver profiles | Stable identity plus profile metadata. |
| Team profiles | Stable identity plus canonical color/name history. |
| Circuits | Shared across races and seasons. |
| Race weekends | Calendar, venue, country, sessions. |
| Race sessions | Timezone-aware schedule and result state. |
| Driver season standings | 2020-present historical rankings. |
| Constructor season standings | 2020-present historical rankings. |
| Driver-team seasons | Transfers and partial-season substitutions. |
| Race results | Per-race classification and points. |
| Qualifying results | Q1/Q2/Q3, grid, pole. |
| Sprint results | Sprint-specific classification and points. |
| Source records | Source URL, retrieval time, trust level. |

### Remote API / Cache

These should be fetched remotely only when the app explicitly enters a data-sync phase. API data should update local tables or cache tables; SwiftUI pages should continue reading through repository methods.

| Data | Source Direction | Notes |
| --- | --- | --- |
| 2020-present standings/results | Jolpica/official results | OpenF1 does not cover all of 2020-2022. |
| 2023-present detailed sessions | OpenF1 | Useful for sessions, telemetry-adjacent data. |
| Live position/intervals/race control/weather | OpenF1 | Do not directly poll from SwiftUI pages. |
| High-frequency car/location data | OpenF1 via aggregator/cache | Too noisy for normal app screens. |
| Current season refresh | API -> cache -> archive views | Use TTL and source attribution. |

References:

- OpenF1 official docs: https://openf1.org/docs/
- Jolpica F1 docs: https://github.com/jolpica/jolpica-f1/blob/main/docs/README.md
- SQLite overview: https://www.sqlite.org/about.html

## Recommended Storage Choice

Use SQLite as the PITLINE archive database.

Recommended split:

- `PitlineArchive.seed.sqlite`: bundled seed archive, read-only.
- `PitlineArchive.sqlite`: copied to Application Support on first launch, then used for app reads and safe updates.
- `PitlineCache.sqlite`: optional separate cache for API responses, TTL records, and temporary sync state.

SwiftData can be useful later for user-owned app data such as favorites, preferences, notification settings, and onboarding state. It should not be the main historical F1 archive.

GRDB.swift is a good future wrapper if third-party dependencies are allowed, but Phase 0 does not install it. The schema should remain plain SQLite-compatible.

## Target Architecture

```text
Manual CSV / JSON seeds       Jolpica / OpenF1 / official checks
          |                                      |
          v                                      v
     Seed normalizer                       API DTO decoders
          |                                      |
          +-------------+------------------------+
                        v
                 Domain normalizer
                        |
                        v
              PitlineArchive.sqlite
                        |
                        v
             PitlineRepositoryProtocol
                        |
                        v
       SwiftUI Screens / Widgets / Live Race UI
```

The important rule: UI should not know whether data came from bundled seed files, SQLite, Jolpica, OpenF1, or a manual correction.

## Current Model Migration Map

| Current Model/Field | Future Owner | Reason |
| --- | --- | --- |
| `PitlineSnapshot.season` | `seasons` + current snapshot adapter | Keep year/status queryable. |
| `Driver.id/name/latinName/code/nationality/number` | `drivers` | Stable driver identity. |
| `Driver.teamId` | `driver_team_seasons` | A driver can change teams by season or mid-season. |
| `Driver.rank/points/wins/podiums/poles/dnfs/trend/recent` | `driver_season_standings` + result-derived summaries | Season-specific, not driver identity. |
| `Driver.seasonPoints` | `race_results` or `driver_round_points` view | Should be computed from per-race results. |
| `Team.id/name/shortName/code/country/color/accent` | `teams` + `team_season_identities` | Team names, colors, and sponsors can change. |
| `Team.rank/points/wins/podiums/trend/recent` | `constructor_season_standings` + result summaries | Season-specific. |
| `Race` | `race_weekends`, `circuits`, `race_sessions` | Split venue, weekend, and session facts. |
| `Race.stats` | `circuits` + `race_weekend_facts` | Some facts are circuit-level; some are event-specific. |
| `Session.type` | typed enum/reference table | Avoid behavior based on display strings. |
| `LiveRace` | future `live_race_states` or cache | Runtime/current state, not long-term archive. |
| `WidgetTemplate` | product JSON or widget catalog table | Product inventory, not F1 archive. |
| `ContentCard/QuickAction` | generated view model or product JSON | Presentation layer. |

## Repository Roadmap

### Phase 0: Documentation And Schema

Done in this pass:

- Define data ownership.
- Define SQLite schema v0.
- Define seed data format.
- Define migration and validation strategy.

### Phase 1: Seed Files

Add normalized seed files outside the app runtime path:

- `DataSeeds/catalog/drivers.json`
- `DataSeeds/catalog/teams.json`
- `DataSeeds/catalog/circuits.json`
- `DataSeeds/seasons/2020/driver_standings.json`
- `DataSeeds/seasons/2020/constructor_standings.json`
- `DataSeeds/seasons/2020/races.json`
- Repeat for 2021-present.

These files are source data, not UI fixtures.

### Phase 2: Archive Build Script

Add a local script that validates seed files and builds `PitlineArchive.seed.sqlite`.

The script should:

- Validate required IDs.
- Validate foreign keys.
- Validate that standings rank order matches points/order.
- Validate driver-team season mappings.
- Store source attribution.
- Produce a reproducible SQLite file.

### Phase 3: Database Repository

Add a new repository implementation behind the existing protocol.

Potential names:

- `PitlineArchiveDatabase`
- `ArchivePitlineRepository`
- `PitlineSnapshotAssembler`

The current screens can continue reading `PitlineSnapshot` while the repository internally assembles it from SQLite.

### Phase 4: UI Expansion

After repository stability:

- Add year selector to standings.
- Add historical sections to driver detail.
- Add historical sections to team detail.
- Add race result sections to race detail.

### Phase 5: Remote Sync

Only after the archive model is stable:

- Add Jolpica DTOs for historical/current standings and results.
- Add OpenF1 DTOs for 2023-present detailed/live data.
- Add cache TTL and source attribution.
- Keep remote data optional and recoverable.

## First Code Phase Blast Radius

The first real code phase should avoid UI changes and target only:

- `PITLINE/Models/ArchiveModels.swift`
- `PITLINE/Data/PitlineArchiveDatabase.swift`
- `PITLINE/Data/ArchivePitlineRepository.swift`
- `PITLINE/Data/PitlineSnapshotAssembler.swift`
- Seed data under a non-runtime folder until validated.

Do not modify:

- Existing screens.
- Design system.
- Xcode project unless files are not picked up by synchronized groups.
- Widget/Live Activity targets.
- Real API code.

## Validation Checklist

Before any UI depends on the archive:

- Every driver standing row resolves to a driver.
- Every constructor standing row resolves to a team.
- Every race resolves to a circuit.
- Every session resolves to a race weekend.
- Every result resolves to a driver and team.
- Every seed file has source attribution.
- Current `PitlineSnapshot` can still be assembled for the existing UI.
- Build succeeds with the existing Xcode command.

## Product Implication

PITLINE should become a local-first F1 companion:

- Archive data is always available offline.
- Current-season data can refresh when APIs are available.
- Live data enhances the race experience but does not own the product.
- Widgets and Live Activities receive curated low-frequency state, not raw high-frequency telemetry.

