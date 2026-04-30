# UX Review — `WidgetsScreen.swift`

- **Path**: [`PITLINE/Features/Widgets/WidgetsScreen.swift`](../../../PITLINE/Features/Widgets/WidgetsScreen.swift)
- **Lines**: 449
- **Audit date**: 2026-04-30 (Phase 3D)
- **Reviewer scope**: structure, decomposition, performance, accessibility,
  iOS 26 Liquid Glass adoption opportunities. **No code edits in Phase 3D.**

## Composition map

| Sub-view | Lines | Role |
|----------|------:|------|
| `WidgetsScreen` (root) | 7-143 | category strip + featured + shelves + preference panel |
| `WidgetShelfData` (struct) | 145-150 | data carrier |
| `WidgetFeaturedHero` | 152-181 | hero block above shelves |
| `WidgetPreviewCluster` | 183-202 | dual-widget visual |
| `WidgetCapabilityPill` | 204-221 | capability badge |
| `WidgetTemplateShelf` | 223-248 | one shelf row + horizontal scroll |
| `WidgetTemplateCard` | 250-294 | individual widget card |
| `WidgetPreferencePanel` | 296-362 | bottom-of-screen settings panel |
| `PreferenceLabel` | 364-372 | typography helper |
| `WidgetDriverChip` | 374-403 | favourite driver picker chip |
| `WidgetThemeTile` | 405-444 | colour theme tile |

## Findings

### W-1 (medium) — `visibleShelves` rebuilds five filtered arrays per body render
**Where**: `WidgetsScreen.swift:47-85`. `visibleShelves` constructs `allShelves`
with five separate `templates(where:)` invocations, then filters again by
`activeCategory`. Each `templates(where:)` is `store.snapshot.widgetTemplates.filter(...)`,
i.e. an O(n) pass. With six templates today the cost is < 100 µs per render,
but the structure makes future growth painful.

**Fix candidate** (Phase 3D.1, ~10 minutes): partition once with `Dictionary(grouping:)`
keyed by template type, then look up by key. Pure local refactor inside the
helper — no public API change.

```swift
private var visibleShelves: [WidgetShelfData] {
    let groups = Dictionary(grouping: store.snapshot.widgetTemplates) { ... }
    // build shelves from groups
}
```

### W-2 (low) — File length pushes against project conventions
449 lines × 11 sub-views in one file. PITLINE's `RaceRow.swift`,
`Countdown.swift`, and `AppStoreFlowComponents.swift` are similarly mixed,
but at this size the file becomes a noticeable load for new readers and
editors. Splitting candidates:

- `WidgetsScreen.swift` — root view + `visibleShelves` only
- `WidgetTemplateShelf.swift` — shelf + card + capability pill
- `WidgetPreferencePanel.swift` — preference panel + chips + tiles + label
- `WidgetFeaturedHero.swift` — hero + preview cluster

Estimated cost: 30 min; pure file-system shuffle, no behaviour change.
Schedule for Phase 3D.2.

### W-3 (low) — Liquid Glass adoption opportunities
**Where**: `WidgetCapabilityPill` (`PTColor.controlFill`, line 219) and
`WidgetThemeTile` (`PTColor.controlFill`, line 434). Both are static fill
backgrounds. Under iOS 26 Liquid Glass these are natural surfaces for
`.glassEffect()` + `.glassEffectContainer()`. Phase 4 Liquid Glass deep
adoption can promote them; not urgent now.

### W-4 (low) — Accessibility wins to keep in mind for Phase 4
- `WidgetDriverChip.accessibilityLabel` (line 401) reads driver name + state.
  Good. Could also include team name for context.
- `WidgetTemplateCard.accessibilityLabel` (line 292) does name + type +
  saved-state. Consider including the description for VoiceOver users who
  cannot see the subtitle.
- `WidgetPreviewCluster` is `accessibilityHidden` (line 191, 196). Correct —
  decoration only.
- `PreferenceLabel` is read as part of its parent VStack with no explicit
  trait. Default behaviour suffices.

### W-5 (none — affirmation) — Layered accessibility hides + labels are right
The pattern of `accessibilityHidden(true)` on child decorative previews +
explicit `accessibilityLabel` on the parent button is the right idiom.
Good adherence to Apple HIG.

## Open issues queue (Phase 3D.x candidates)

| ID | Severity | Effort | Action |
|----|---------|-------:|--------|
| W-1 | medium | 10 min | Memoize `visibleShelves` shelf construction |
| W-2 | low | 30 min | Split into 4 files |
| W-3 | low | 1 h | Adopt `.glassEffect` on pills + tiles |
| W-4 | low | 30 min | Enrich VoiceOver labels with team / description |

None are Phase 3D blockers. None are Phase 3 blockers.
