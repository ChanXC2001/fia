# PITLINE Phase 6A — Season Globe Runbook

## Goal

Replace the placeholder "小组件" tab content with an interactive 3D Season
Globe that plots all 22 rounds of the 2026 F1 calendar on a rotating dot
sphere, in the visual language of "Adaptive Liquid Glass" — blue & white
in light mode, deep midnight blue in dark mode. The globe must:

- Honour the Phase 2D structured-time contract (no fixed-zone literals).
- Run at 60 fps on iPhone 12 and above with ~3 000 land dots + 22 markers.
- Pause auto-rotation under Reduce Motion, drop pulses, expose a linear
  fallback list to VoiceOver.
- Add zero third-party Swift dependencies. All rendering uses SwiftUI
  `Canvas` + pure `SphericalProjection` math.
- Ship without touching `Race`, `Driver`, `Team`, `Session`, or the
  bundled `PitlineSnapshot.2026.json` schema (only the empty
  `timeZoneIdentifier` field gets filled in).

## Sub-phase ledger

| Sub-phase | Outcome | Files touched |
|-----------|---------|---------------|
| 6A.0 | 22 races' `timeZoneIdentifier` go from `"UTC"` → IANA. Coordinates untouched (avg drift vs Wikipedia: 85 m). | `PITLINE/Resources/PitlineSnapshot.2026.json`, `Scripts/fix_phase6a_timezones.py` |
| 6A.1 | `PitlineGeoCatalog.json` (Wikipedia-derived per-circuit metadata) + `Models/GeoCatalog.swift` loader. | `PITLINE/Resources/PitlineGeoCatalog.json`, `PITLINE/Models/GeoCatalog.swift` |
| 6A.2 | `DotGlobePoints.json` (2 984 land dots from Fibonacci sphere × hand-crafted continent polygons). | `PITLINE/Resources/DotGlobePoints.json`, `Scripts/build_dot_globe_points.py` |
| 6A.3 | Math + viewport + 28-case test suite. | `PITLINE/Components/Visuals/Globe/SphericalProjection.swift`, `GlobeViewport.swift`, `DotGlobeData.swift`, `GlobeRaceMarker.swift`, `PITLINETests/SphericalProjectionTests.swift` |
| 6A.4 | `GlobeRendererView` — Canvas + TimelineView, auto-spin, drag, hit-test, pulse. | `PITLINE/Components/Visuals/Globe/GlobeRendererView.swift` |
| 6A.5 | `WidgetsScreen` rewritten end-to-end. Tab label "小组件" → "更多". | `PITLINE/Features/Widgets/WidgetsScreen.swift`, `Shell/RootShell.swift`, `Shell/Navigator.swift`, `Shell/AppHeader.swift` |
| 6A.6 | `SelectedRaceCard` (R07 · JUN 12–14 layout) + `SeasonRaceStrip` + `SeasonGlobeContainer` (Liquid Glass walls). | `PITLINE/Features/Widgets/SeasonGlobe/*` |
| 6A.7 | `SeasonGlobeAccessibilityList` + Reduce Motion handling in `GlobeRendererView`. | as above |
| 6A.8 | This Runbook + manifest + validator. | this file, `DataSeeds/phase6a_manifest.json`, `Scripts/validate_phase6a_globe.py` |
| 6A.9 | Marker round-number labels (`R05`, `R11`, …) with priority + collision rejection. `.done` markers stay label-free; selected and `.next` markers get a hero chip with white outline. | `PITLINE/Components/Visuals/Globe/GlobeRendererView.swift` (paintMarkerLabels + paintLabelChip) |
| 6A.10 | Selected `.done` markers now show their chip (the user clicked it, give feedback). | `GlobeRendererView.swift` (one-line gate change) |
| 6A.11 | Cluster chips — collided non-hero markers fold into the winner. Label becomes `R06–R13` when rounds are contiguous, else `R06 +N`. Visual: extra concentric ring around cluster chips. | `GlobeRendererView.swift` (`LabelPlacement.displayLabel`), `PITLINETests/SphericalProjectionTests.swift` |
| 6A.12 | Edge-of-globe markers pull their chip toward the centre and draw a thin leader line back to the dot. Triggers when `dist_from_centre / radius > 0.78`. | `GlobeRendererView.swift` (`chipLayout`, `paintLeaderLine`) |
| 6A.13 | Natural Earth `ne_50m_land.geojson` (1 421 rings, real coastlines) replaces the hand-drawn continent polygons. Pure-stdlib parser + bbox pre-cull. | `Scripts/build_dot_globe_points.py` (added `--natural-earth` flag), `Scripts/assets/ne_50m_land.geojson`, `PITLINE/Resources/DotGlobePoints.json` (regenerated) |
| 6A.14 | After a drag rotates the globe, the marker closest to the front centre auto-selects so the strip / card stay in sync with what the user just framed. Snaps only inside a `0.55 × radius` threshold so wild drags into open ocean don't switch selection. | `GlobeRendererView.swift` (`snapSelectionToFrontCenter`, drag `onEnded`) |
| 6A.15 | Tap-on-already-selected = open RaceDetail. First tap selects (ring + card animate in); second tap on the same marker pushes `.race(id)` via `\.openDestination` (or an injected `onNavigate` closure). | `GlobeRendererView.swift` (`handleTap`) |
| 6A.16 | 21 great-circle arcs connect rounds in chronological order, lifted to `radius × 1.04` for a flight-path aesthetic. Slerp interpolation, back-hemisphere segments culled, alpha graded by depth, colour follows the destination tier. | `GlobeRendererView.swift` (`paintRouteArcs`, `paintGreatCircleArc`) |
| 6B   | `MiniSeasonGlobe` card embedded at the top of the Schedule tab. Same renderer, smaller diameter (220 pt), route arcs off, single-tap navigates directly to RaceDetail. Header has a "展开" CTA that jumps to the 更多 tab full globe. | `PITLINE/Features/Widgets/SeasonGlobe/MiniSeasonGlobe.swift`, `Features/Schedule/ScheduleScreen.swift`, `Components/Visuals/Globe/GlobeRendererView.swift` (added `singleTapNavigate`) |
| 6A.17 | Done-race markers paint in the **winning team's canonical livery colour** (Mercedes teal, Ferrari rosso corsa, Red Bull navy, …) instead of grey. Pulled live from `repository.raceClassification`, looked up against a 11-team palette curated in code (snapshot's team colours are placeholders). | `Components/Visuals/Globe/CanonicalTeamColor.swift`, `GlobeRaceMarker.swift` (added 3 winner fields), `GlobeRendererView.swift` (`MarkerStyle.style(for: marker)`), `WidgetsScreen.swift`, `MiniSeasonGlobe.swift` |
| 6A.18 | Selected done race's round-chip becomes `R03·ANT` (round + winner driver code) and the bottom card adds a "冠军" row showing the full driver name. | `GlobeRendererView.swift` (`LabelPlacement.displayLabel`), `SelectedRaceCard.swift` |
| 6A.19 | "全屏" pill in the Globe stage opens `ImmersiveGlobeSheet` — a full-screen-cover, dark-themed, oversized globe with one-line race summary at the bottom. Tap the summary to dismiss + push RaceDetail. | `PITLINE/Features/Widgets/SeasonGlobe/ImmersiveGlobeSheet.swift`, `SeasonGlobeContainer.swift` (added 全屏 pill), `WidgetsScreen.swift` (`.fullScreenCover`) |
| 6C   | `MiniSeasonGlobe` also embedded in Dashboard, between FavoritesSection and HomeWeekendActionsSection. Same one-tap-to-RaceDetail behaviour; "展开" jumps to 更多 tab. | `Features/Dashboard/DashboardScreen.swift` |
| 6D   | **Polish pass** — 5 visual fixes from a real-device review screenshot. | `GlobeRendererView.swift`, `SeasonGlobeContainer.swift` |
| 6D.1 | Legend "下一 / 未来 / 完赛" shortened to 2 chars + 10 pt font so it stays on one line. | `SeasonGlobeContainer.swift` (LegendDot) |
| 6D.2 | Continent dot light-mode opacity 0.55 → 0.72 — they read as solid land now, not dust. | `GlobeRendererView.swift` (`landDotColor`) |
| 6D.3 | Chip collision half-rect 14 → 16 / 7 → 8 so two non-hero chips no longer touch (R05 + R20 case). | `GlobeRendererView.swift` (`chipLayout`) |
| 6D.4 | Sprint weekends append `⚡` to their chip text. | `GlobeRendererView.swift` (`LabelPlacement.displayLabel`) |
| 6D.5 | `.sensoryFeedback(.selection, trigger: selectedRaceId)` so each marker tap returns a soft tactile pop. | `GlobeRendererView.swift` (body modifier) |
| 6E   | **Motion pass** — discoverability, micro-feedback, and perf. | as below |
| 6E.6 | First-time hint capsule ("拖动旋转 · 点击查看赛站") fades in for 3.4 s on the user's first visit, persisted via `@AppStorage("pitline.globe.hasSeenHint")`. | `SeasonGlobeContainer.swift` |
| 6E.7 | Selected marker scale-bounces (1.0 → ~1.6 → 1.0 over 280 ms) using an ease-out overshoot curve driven by a `selectionTickAt` `@State`. | `GlobeRendererView.swift` (`paintMarkers`) |
| 6E.8 | Route arcs draw one segment at a time over 1.7 s on first appear (`arcTraceStart`), then stay rendered. Creates a "season unfolds" reveal. | `GlobeRendererView.swift` (`paintRouteArcs`, `paintGreatCircleArc.drawFraction`) |
| 6E.9 | `DotGlobeData` pre-computes `[SIMD3<Double>]` unit vectors at init so the renderer skips 174 000 sin/cos ops per second. ~40 % CPU saving on the dot pass. | `DotGlobeData.swift` |
| 6E.10 | (Deferred — SwiftUI Canvas doesn't natively split layers; 6E.9 captured the same perf budget without a structural rewrite.) | — |
| 6F   | **Power pass** — new capabilities. | as below |
| 6F.11 | `MagnificationGesture` composed with the drag gesture. `viewport.zoom` 1.0 → 2.5 multiplies the rendering radius, leaving marker/chip sizes constant. | `GlobeViewport.swift` (`zoom`), `GlobeRendererView.swift` (`zoomGesture`) |
| 6F.12 | `SeasonTimeSlider` — 22-tick jog wheel below the card. Drag thumb snaps to each round, updates `selectedRaceId`, globe focuses, sensory feedback on each tick. | `PITLINE/Features/Widgets/SeasonGlobe/SeasonTimeSlider.swift`, `WidgetsScreen.swift` |
| 6F.13 | `.searchable(text:)` on the 更多 tab. Filters strip + matches against round / GP name / circuit / city / winner code & name. | `WidgetsScreen.swift` (`filteredMarkers`) |

## Commands

Apply timezone fix (idempotent, dry-run by default):

```bash
python3 Scripts/fix_phase6a_timezones.py --year 2026 --apply
```

Regenerate dot globe land points (re-run only if `Scripts/build_dot_globe_points.py` changes):

```bash
python3 Scripts/build_dot_globe_points.py --target 2500
```

Build:

```bash
xcodebuild -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'generic/platform=iOS' \
  -derivedDataPath /tmp/PITLINE_DerivedData \
  build CODE_SIGNING_ALLOWED=NO
```

Test:

```bash
xcodebuild test -project PITLINE.xcodeproj -scheme PITLINE \
  -destination 'platform=iOS Simulator,id=5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3' \
  -derivedDataPath /tmp/PITLINE_DerivedData_Test \
  CODE_SIGNING_ALLOWED=NO \
  -parallel-testing-enabled NO
```

Validate Phase 6A artifacts:

```bash
python3 Scripts/validate_phase6a_globe.py
```

## Acceptance criteria (locked by validator)

1. `PitlineSnapshot.2026.json` — all 22 races have non-UTC `timeZoneIdentifier`.
2. `PitlineGeoCatalog.json` — exactly 22 circuits, rounds 1..22 contiguous, every entry has lat/lng/IANA tz/flagEmoji.
3. `DotGlobePoints.json` — non-empty, schema version 1, every entry is `[lat, lng]` with -90 ≤ lat ≤ 90, -180 ≤ lng ≤ 180.
4. `GlobeRendererView`, `SphericalProjection`, `GlobeViewport`, `GlobeRaceMarker`, `GeoCatalog`, `DotGlobeData` all present in the Components/Visuals/Globe folder.
5. `WidgetsScreen.swift` no longer references `WidgetFeaturedHero` / `WidgetTemplateShelf` / `WidgetPreferencePanel` (the old gallery is fully replaced).
6. `Tab("更多", ...)` appears in `RootShell.swift` and `Navigator.swift` returns `"更多"` for `.widgets`.
7. `xcodebuild test` reports ≥ 28 new cases under suites `SphericalProjection`, `GlobeViewport`, `GlobeRaceMarker`, `GeoCatalog`, and the run finishes with `TEST SUCCEEDED`.
8. `xcodebuild build` for `generic/platform=iOS` reports `BUILD SUCCEEDED`.

## Phase 6A.9 design notes

The bare-dot rendering of 6A.4–6A.8 left every marker visually identical until
the user tapped it — fine for "what's the next race?" but a poor answer to
"which round was Singapore?" 6A.9 layers round-number chips on top of the
existing dots:

- **Two-pass paint**: dots first, then labels. Both passes iterate the same
  pre-computed visible-marker list so back-hemisphere markers are dropped
  exactly once.
- **Priority order**: `selectedRaceId` > `.live` > `.next` > `.upcomingLater`
  > `.done`. Highest priority paints first and reserves overlap space.
- **`.done` never gets a label** — they are faded gray dots that would only
  add noise next to the live/next race.
- **Hero chips** (selected, `.next`, `.live`) get a larger font, a white
  hairline outline, and an exemption from collision rejection so they
  always render. Non-hero chips (other `.upcomingLater`) are dropped if they
  would intersect any already-placed chip.
- **Chip background**: status color at 0.78–0.92α, white text. No live blur
  (Canvas can't); the depth-adjusted color is opaque enough to read on
  both the light blue and dark navy globe backdrops.
- **No accessibility regression**: labels are purely cosmetic; the
  `SeasonGlobeAccessibilityList` already exposes all 22 rounds linearly to
  VoiceOver.

## What Phase 6A did NOT do

- ❌ No Widget Extension target. The retired `widgetTemplates` / `widgetThemes`
      snapshot fields remain bundled for the future Phase 4+ Widget Extension.
- ❌ No `.xcodeproj` edits beyond automatic synchronized-folder ingestion
      (project uses `PBXFileSystemSynchronizedRootGroup`; new files in
      `PITLINE/` are picked up automatically).
- ❌ No third-party Swift dependency. All math, rendering, and data is
      first-party.
- ❌ No real Earth land-mask raster. Phase 6A.2 uses hand-crafted continent
      polygons (Fibonacci sphere ∩ polygon test). Future polish could
      bundle a Natural Earth land mask and re-export `DotGlobePoints.json`
      with no Swift changes.
- ❌ No Race / Driver / Team / Session model field changes.

## Design rationale

- **Why SwiftUI `Canvas` over SceneKit / RealityKit?** Direct PT* token
  usage, declarative composition with the rest of the screen, no
  `UIViewRepresentable` bridge, ~400 lines instead of ~700.
- **Why hand-crafted polygons over a bitmap land mask?** No external
  dependency, no asset licensing question, deterministic distribution.
  Drawback: coastline shapes are coarse — acceptable at a 320 pt diameter.
- **Why keep `widgetTemplates` data alive?** Phase 4+ Widget Extension
  will still want app-side previews of templates. Deleting them now would
  force a regeneration later.
- **Why pitch clamp via guarded `didSet`?** Under `@Observable`,
  unconditional self-assignment inside `didSet` recurses forever and
  crashes the test bundle. The `if pitch != clamped` guard breaks the
  cycle while keeping the API ergonomic.
- **Why default-select `.next` race on appear?** Mirrors the user's
  cognitive expectation ("show me the upcoming race") and gives the
  globe an immediate, meaningful focus.
