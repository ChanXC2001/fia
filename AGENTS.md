# PITLINE Agent Guide

## Project Root

The Xcode project root is:

```text
/Users/xc/Desktop/PITLINE/PITLINE
```

The app project is:

```text
PITLINE.xcodeproj
```

## Scope Guardrails

- Do not modify Swift source files, `.xcodeproj`, `.xcworkspace`, assets, entitlements, generated Info.plist settings, or resources unless the user explicitly asks for that task.
- Do not run destructive commands such as `rm`, `git reset`, or `git clean`.
- Prefer read-only inspection before edits.
- Keep changes scoped to the user's requested files and behavior.

## Local Skills

Project-local skills live in:

```text
.agents/skills/
```

Available PITLINE project skills:

- `pitline-skill-router`: Pick the correct project-local skills for a task and map external skill names to PITLINE equivalents.
- `pitline-skill-creator`: Create, update, review, or prune project-local skills under `.agents/skills/`.
- `pitline-development-superpowers`: Deep-analysis-first implementation, task decomposition, tests-first discipline, and build/test/simulator proof.
- `swiftui-pro`: SwiftUI implementation, review, layout, accessibility, and component guidance.
- `ios-refactor-architect`: iOS architecture, model, repository, navigation, WidgetKit, ActivityKit, and refactor planning guidance.
- `xcode-debug-workflow`: Xcode build, simulator, signing, resource, preview, and runtime diagnosis workflow.
- `f1-app-product-designer`: Formula 1 app product strategy, UX, information architecture, widget, live race, and Chinese localization guidance.
- `pitline-design-system`: PITLINE visual system, Design System tokens, component styling, semantic colors, typography, spacing, radius, material, shadow, icons, and white-premium UI consistency.
- `pitline-mock-data-repository`: Mock data, repository protocols, fixture boundaries, local JSON data flow, and first-phase no-real-API guardrails.
- `pitline-f1-domain-modeling`: F1 domain entities, race weekends, standings, typed statuses, sessions, widgets, live race events, and user preference semantics.
- `pitline-widgetkit-planner`: Widget Center planning, WidgetTemplate design, WidgetFamily mapping, AppIntent/App Group boundaries, and current-phase no Widget Extension guardrails.
- `pitline-live-activity-planner`: Live Race UI planning, LiveRaceState, LiveRaceEvent, Dynamic Island and Lock Screen mapping, and current-phase no ActivityKit extension guardrails.
- `pitline-accessibility-audit`: Dynamic Type, VoiceOver, Reduce Motion, Safe Area, tap targets, accessibility labels, semantic color, and contrast audits.
- `pitline-build-verification`: Xcode build verification, Preview planning, added-file checks, target membership triage, xcodebuild usage, failure classification, and rollback guidance.

Imported Matt Pocock stable skills:

- `setup-matt-pocock-skills`: Configure the imported engineering skills with this repo's issue tracker, triage labels, and domain docs. Run this before first use of the imported issue, PRD, triage, diagnosis, TDD, architecture, or zoom-out workflows.
- `diagnose`: Reproduce, minimise, hypothesise, instrument, fix, and regression-test hard bugs or performance regressions.
- `grill-with-docs`: Stress-test a plan against documented domain language and ADRs.
- `improve-codebase-architecture`: Find architecture and testability improvements using `CONTEXT.md` and ADRs.
- `prototype`: Build disposable prototypes for state, data-model, or UI direction checks.
- `tdd`: Run a red-green-refactor workflow for feature or bug work.
- `to-issues`: Break a plan, spec, or PRD into independently executable issues.
- `to-prd`: Convert current context into a PRD for the configured issue tracker.
- `triage`: Triage issues through a label-driven issue workflow.
- `zoom-out`: Explain how an unfamiliar code area fits into the larger system.
- `caveman`: Switch to an ultra-terse communication mode when explicitly requested.
- `grill-me`: Interview the user deeply to resolve plan or design decisions.
- `handoff`: Compact current context into a handoff document for another agent.
- `write-a-skill`: Create generic agent skills. Prefer `pitline-skill-creator` for PITLINE-local skills.
- `git-guardrails-claude-code`: Configure Claude Code hooks to block destructive git commands.
- `migrate-to-shoehorn`: Migrate TypeScript test assertions to `@total-typescript/shoehorn`; usually not relevant to this SwiftUI app unless TypeScript tooling is introduced.
- `scaffold-exercises`: Create course exercise structures; not part of normal PITLINE app work.
- `setup-pre-commit`: Set up Husky/lint-staged pre-commit hooks; not part of normal PITLINE iOS validation unless the repo adds Node tooling.

Skill-name mapping for common external prompts:

- `Skill Creator` -> `pitline-skill-creator`.
- `Find Skills` -> `pitline-skill-router`.
- `Superpowers` / test-driven development -> `pitline-development-superpowers`.
- `Matt Pocock Skills` / `setup Matt Pocock skills` -> `setup-matt-pocock-skills`.
- `diagnose`, `tdd`, `triage`, `to-issues`, `to-prd`, `zoom-out` -> use the imported Matt Pocock skill, plus PITLINE-local skills when the work touches SwiftUI, F1 domain, data phases, or build verification.
- `J Stack`, `frontend master`, `Frontend Design` -> use `swiftui-pro`, `pitline-design-system`, and `f1-app-product-designer` together when the task is PITLINE UI work.
- Content publishing skills such as `xhs-images`, `markdown-to-html`, social posting, or generic translation are not installed by default. Add them only when the user explicitly asks for PITLINE content-production workflows.

## Agent skills

### Issue tracker

Issues and PRDs are tracked as local Markdown files under `.scratch/<feature-slug>/`. See `Docs/agents/issue-tracker.md`.

### Triage labels

Use the default Matt Pocock five-label vocabulary for local Markdown issue status. See `Docs/agents/triage-labels.md`.

### Domain docs

PITLINE is a single-context SwiftUI iOS app; domain docs live at the repo root and under `Docs/`. See `Docs/agents/domain.md`.

## Build Check

Use this compile check from the project root when source changes need validation:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE -destination 'generic/platform=iOS' -derivedDataPath /tmp/PITLINE_DerivedData build CODE_SIGNING_ALLOWED=NO
```

If a build fails because of sandbox restrictions rather than code errors, rerun the same command with approval instead of changing project files.

## Product Direction

PITLINE is a native iOS Formula 1 companion app. Preserve the direction from the whitepapers:

- iOS Native First.
- Apple HIG First.
- Design System Before Pages.
- Mock Data Before Real API until the user asks for real data integration.
- Widgets and Live Activities are key differentiators, but should be implemented with proper WidgetKit and ActivityKit boundaries.

## Data Foundation

Phase 0 data architecture documents live in:

```text
Docs/PITLINE_Data_Foundation_Phase0.md
Docs/PITLINE_Archive_Schema_v0.sql
Docs/PITLINE_Seed_Data_Format.md
Docs/PITLINE_DataSeeds_Phase1_Runbook.md
Docs/PITLINE_DataSeeds_Phase1B_Runbook.md
Docs/PITLINE_DataSeeds_Phase1C_Runbook.md
Docs/PITLINE_DataSeeds_Phase1D_Runbook.md
Docs/PITLINE_DataSeeds_Phase1E_Runbook.md
Docs/PITLINE_DataIntegration_Phase2A_Runbook.md
Docs/PITLINE_DataIntegration_Phase2B_Runbook.md
Docs/PITLINE_DataIntegration_Phase2C_Runbook.md
Docs/PITLINE_DataIntegration_Phase2D_Runbook.md
Docs/PITLINE_DataIntegration_Phase2E_Runbook.md
Docs/PITLINE_Phase3_Roadmap.md
Docs/PITLINE_DataIntegration_Phase3A_Runbook.md
Docs/PITLINE_DataIntegration_Phase3B_Runbook.md
Docs/PITLINE_DataIntegration_Phase3C_Runbook.md
Docs/PITLINE_DataIntegration_Phase3D_Runbook.md
Docs/PITLINE_DataIntegration_Phase3E_Runbook.md
Docs/PITLINE_Phase3_Lock_Summary.md
```

Use these documents before expanding PITLINE beyond `MockData.json` into 2020-present standings, richer driver/team profiles, SQLite archive storage, or future OpenF1/Jolpica syncing.

Phase 1 seed scripts live in:

```text
Scripts/fetch_f1_official_seeds.py
Scripts/enrich_f1_official_phase1b.py
Scripts/enrich_phase1c_catalog.py
Scripts/enrich_phase1d_calendar.py
Scripts/build_pitline_archive.py
Scripts/assemble_pitline_snapshot.py
Scripts/validate_pitline_data_quality.py
```

Generated Phase 1 data lives in:

```text
DataSeeds/
```

Phase 1C generated app-compatible snapshots live in:

```text
DataSeeds/build/PitlineSnapshot.<year>.json
```

Do not replace `PITLINE/Resources/MockData.json` with a generated snapshot
unless the user explicitly asks for that migration phase.

Phase 1D current-season calendar data lives in:

```text
DataSeeds/seasons/2026/calendar.json
DataSeeds/seasons/2026/race_sessions.json
DataSeeds/phase1d_manifest.json
```

Use Phase 1D before wiring schedule, countdown, WidgetKit planning, or Live
Activity planning to generated data.

Phase 1E data quality reports live in:

```text
DataSeeds/build/PitlineDataQuality.<year>.json
DataSeeds/build/PitlineDataQuality.<year>.md
DataSeeds/phase1e_manifest.json
```

Run Phase 1E before any repository integration or app-bundle snapshot migration.

Phase 2A repository integration lives in:

```text
Docs/PITLINE_DataIntegration_Phase2A_Runbook.md
DataSeeds/phase2a_manifest.json
PITLINE/Resources/PitlineSnapshot.2026.json
```

`LocalRepository` should load `PitlineSnapshot.2026.json` first, keep
`MockData.json` as fallback, and only use the in-memory repository fallback when
all bundled JSON fixtures are unavailable or fail to decode. Keep this phase
offline-only: no real API, no runtime SQLite, no Widget Extension, and no
ActivityKit Extension.

Phase 2B compatibility validation lives in:

```text
Docs/PITLINE_DataIntegration_Phase2B_Runbook.md
DataSeeds/phase2b_manifest.json
Scripts/validate_phase2b_app_snapshot.py
```

Run Phase 2B validation after changing app screens that depend on generated
snapshot IDs, favorites, live race references, standings rows, race detail
navigation, or widget defaults. Phase 2B should preserve the current UI effect
and remain offline-only.

Phase 2C simulator/runtime validation lives in:

```text
Docs/PITLINE_DataIntegration_Phase2C_Runbook.md
DataSeeds/phase2c_manifest.json
Scripts/validate_phase2c_navigation_matrix.py
```

Run Phase 2C after repository or data-display changes that should be verified in
simulator startup, home rendering, generated-data navigation routes, or
countdown behavior. `CountdownView` should prefer structured `targetAt` while
keeping legacy display fields as fallback.

Phase 2D time semantics validation lives in:

```text
Docs/PITLINE_DataIntegration_Phase2D_Runbook.md
DataSeeds/phase2d_manifest.json
Scripts/validate_phase2d_time_semantics.py
```

Treat `raceStartAt`, `session.startAt`, `session.endAt`, and
`countdown.targetAt` as structured instants. User-facing SwiftUI labels should
format these instants in the device time zone and keep legacy display strings
only as fallback copy.

Phase 2E UI time-surface validation lives in:

```text
Docs/PITLINE_DataIntegration_Phase2E_Runbook.md
DataSeeds/phase2e_manifest.json
DataSeeds/phase2e/screenshots/
Scripts/validate_phase2e_ui_time_surface.py
```

Run Phase 2E after any change to a screen that renders a `Race`, a `Session`,
or a `CountdownFixture`. Phase 2E must keep the structured display wrappers
(`Race.displayLocalStart`, `Race.displayTimeReference`,
`Session.displayDate`, `Session.displayTime`) as the only public consumption
contract for time strings. UI source must not embed fixed-zone literals such
as `北京时间` or `GMT+8`. The simulator screenshot matrix in
`DataSeeds/phase2e/screenshots/` is authoritative evidence that the same
absolute Miami instant (`2026-05-03T20:00:00Z`) produces five distinct local
display strings under five typical user time zones.

Phase 3A test infrastructure lives in:

```text
Docs/PITLINE_DataIntegration_Phase3A_Runbook.md
DataSeeds/phase3a_manifest.json
PITLINETests/
Scripts/validate_phase3a_test_coverage.py
```

`PITLINETests` is a Swift Testing unit-test bundle target added to
`PITLINE.xcodeproj`. It locks Phase 2D/2E findings as 22 test cases across 8
suites; the canonical Phase 2E timezone matrix (5 zones × Miami) is the
parameterized test `TimezoneRenderingTests.miamiPerTimeZone`. Once Phase 3A
lands, `xcodebuild test` is the authoritative gate — the simctl screenshot
matrix is supplementary.

Run the test suite with:

```bash
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test CODE_SIGNING_ALLOWED=NO
```

Phase 3B SQLite runtime activation lives in:

```text
Docs/PITLINE_DataIntegration_Phase3B_Runbook.md
DataSeeds/phase3b_manifest.json
DataSeeds/phase3b/screenshots/
PITLINE/Data/SQLiteConnection.swift
PITLINE/Data/SQLiteSnapshotLoader.swift
PITLINE/Resources/PitlineArchive.sqlite
Scripts/validate_phase3b_sqlite_runtime.py
```

After Phase 3B, `LocalRepository` loads the JSON shell first, then layers
`PitlineArchive.sqlite` on top to replace `season + teams + drivers + races`
with archive data. The JSON shell continues to own `liveRace`, `user`,
`widgetTemplates`, `quickActions`, `quickActionPanels`, `contentCards`, and
`widgetThemes`. SQLite access uses Apple's system `import SQLite3` only —
no third-party dependencies. If the SQLite resource is missing or fails to
open, `LocalRepository` falls back to the JSON-only path so the offline-first
guarantee from Phase 2A is preserved.

Phase 3C multi-season selector lives in:

```text
Docs/PITLINE_DataIntegration_Phase3C_Runbook.md
DataSeeds/phase3c_manifest.json
DataSeeds/phase3c/screenshots/
PITLINE/Features/Profile/SeasonPicker.swift
PITLINETests/MultiSeasonTests.swift
Scripts/validate_phase3c_multi_season.py
```

After Phase 3C, `AppStore` exposes `selectedSeason: Int`,
`availableSeasons: [Int]`, and `switchSeason(_:)`. The user enters the
picker through Profile → "归档赛季" → `SeasonPickerSheet`. `LocalRepository`
gains a `targetYear: Int?` init parameter so a season swap rebuilds it
against any year present in `PitlineArchive.sqlite`. `RootShell` composes
`(timezoneRevision, selectedSeason)` into its `.id()` so either signal
triggers a full view rebuild. A development-only `PITLINE_INITIAL_SEASON`
env var lets the screenshot matrix capture launch directly into any
archived year (mirrors the Phase 2E `TZ` pattern).

Phase 3D performance + UX audit lives in:

```text
Docs/PITLINE_DataIntegration_Phase3D_Runbook.md
DataSeeds/phase3d_manifest.json
DataSeeds/phase3d/perf_static_analysis.md
DataSeeds/phase3d/ux_reviews/
DataSeeds/phase3d/issue_queue.md
Scripts/validate_phase3d_audit.py
```

Phase 3D is **audit-only** — no Swift sources are modified. It produces
five reports (`perf_static_analysis.md`, three UX reviews, and a
consolidated `issue_queue.md`) that schedule 16 actionable items into
sub-phases 3D.1–3D.4 and Phase 4+. Highest-leverage medium items are
P-1 (CountdownView phase desync), W-1 (Widget shelf memoize), L-1
(HeroBlock split), L-4 (LiveRace archive-mode banner), D-1 (archive
eyebrow copy), and D-2 (countdown ended-state). Live Instruments trace
was deferred because the SwiftUI / Animation Hitches templates are not
supported on the iOS 26.4 simulator; the real-device recipe is preserved
in `perf_static_analysis.md`.

Phase 3E final lock lives in:

```text
Docs/PITLINE_DataIntegration_Phase3E_Runbook.md
Docs/PITLINE_Phase3_Lock_Summary.md
DataSeeds/phase3e_manifest.json
Scripts/validate_phase3e_lock.py
```

Phase 3E is **lock-only** — no Swift sources, no `.xcodeproj` edits, no
new resources. It runs the 9-validator regression sweep, the 28-case
test suite, and both `iOS Simulator` and `generic/platform=iOS` builds
end-to-end, then asserts that every Phase 3 sub-phase shipped a manifest,
a Runbook, and a passing validator. After Phase 3E:

- `xcodebuild test`: **28 / 28 pass**
- `xcodebuild build` for `generic/platform=iOS`: **BUILD SUCCEEDED**
- All 9 validators: **overall = pass**

Phase 4 (Widget Extension) entry pre-conditions are met: test net,
shareable SQLite resource, year-aware queries, and queued polish
backlog. The optional `git tag phase-3-complete` recipe is in the
Phase 3E Runbook; tag creation and any commit are deferred to the user
per the project's "no commit unless explicitly asked" rule.
