# PITLINE — Session Handoff (read this first)

> **Purpose**: drop into a fresh Claude Code session without replaying the
> previous one. Written 2026-05-01 after Path C committed.

## Project

- Path: `/Users/xc/Desktop/PITLINE3/PITLINE`
- Xcode: `PITLINE.xcodeproj` · scheme `PITLINE`
- Sim UDID: `5B3A1A91-84DE-46A0-ADA6-B88CAF99BEE3` (iPhone 17 Pro, iOS 26.4)
- Bundle: `com.xc.PITLINE`

## Status (all green)

- 4 local commits, tag `phase-3-complete`. **Never pushed to GitHub by policy.**
- `xcodebuild test`: 37 / 37 PASS
- 9 validators (`Scripts/validate_phase{2b,2c,2d,2e,3a,3b,3c,3d,3e}*.py` + data quality 2026): all `overall=pass`
- `xcodebuild generic/iOS`: BUILD SUCCEEDED

## Commit log

```
868bf8b  Path C: UI test net (+9 cases). 28 -> 37 total.
e49d6c5  Phase 3D.1 quick wins: D-1 archive eyebrow + D-3 hide LiveRaceEntry + W-1 visibleShelves grouping
ac31f00  Phase 0-3 complete: data foundation, time semantics, tests, SQLite, multi-season
d9c1628  Initial Commit
```

## Phases done

| Phase | Status | Index |
|-------|--------|-------|
| 0–1 (data foundation + ETL) | ✅ | `Docs/PITLINE_Data_Foundation_Phase0.md` |
| 2A–2E (JSON + structured time + UX lock) | ✅ | `Docs/PITLINE_DataIntegration_Phase2*.md` |
| 3A (test infra) | ✅ | `Docs/PITLINE_DataIntegration_Phase3A_Runbook.md` |
| 3B (SQLite runtime) | ✅ | `Docs/PITLINE_DataIntegration_Phase3B_Runbook.md` |
| 3C (multi-season picker) | ✅ | `Docs/PITLINE_DataIntegration_Phase3C_Runbook.md` |
| 3D (audit + 16 issue queue) | ✅ | `Docs/PITLINE_DataIntegration_Phase3D_Runbook.md` |
| 3E (lock) | ✅ | `Docs/PITLINE_DataIntegration_Phase3E_Runbook.md` |

Single-page roadmap: `Docs/PITLINE_Phase3_Roadmap.md` and `Docs/PITLINE_Phase3_Lock_Summary.md`.

## Tooling installed

- `~/.claude/skills/`: 10 global skills (incl. `karpathy-guidelines`, `swiftui-liquid-glass`, `swiftui-expert-skill`, `ios-simulator-skill`, `swift-testing-pro`, `swiftui-ui-patterns`, `swiftui-ux-review`, `swiftdata-pro`, `on-device-ai`, `swift-concurrency-pro`)
- `.agents/skills/`: 11 PITLINE-specific skills
- `~/.claude.json`: MCP server `xcodebuildmcp` registered (Sentry's, Homebrew install)
- `.gitignore`: minimal — `.DS_Store`, `xcuserdata/`, `*.pbxproj.backup-*`

## Hard constraints (do not violate)

1. No third-party Swift dependencies. SQLite via `import SQLite3`. No SPM additions.
2. No `git push` to GitHub.
3. No `.xcodeproj` edits unless explicitly requested.
4. No app code edits unless explicitly requested.
5. Local commits OK without per-batch confirmation (this session relaxed AGENTS.md default).
6. `karpathy-guidelines` is the working discipline: surface assumptions, simplest viable, surgical changes, goal-driven verification.

## Open work — pending user decision

User asked for a **big UI redesign** keeping blue/white + iOS 26 Liquid Glass.
4 concepts on the table, **no decision made yet**:

| Concept | Pitch | Cost | Risk |
|---------|-------|------|------|
| **A · Glass Track** | Heavy `.glassEffect()` adoption everywhere; subtle blue tint; same IA | 10–14 h | Medium |
| **B · Race Day Hero** | Today becomes full-screen hero on race weekends; tab bar morphs into status capsule during live | 14–20 h | High |
| **C · Pit Wall** | Information-dense; Swift Charts sparklines on standings; tyre/strategy timelines | 12–16 h | Medium-high (data extension needed) |
| **D · Apex Story** | Race weekend = swipeable 5-page story; cinematic | 18–25 h | Very high |

**My recommendation: A solo, or A then B**. Skill `swiftui-liquid-glass` already loaded for the implementation phase.

User has not yet answered:

1. Which concept (A / B / C / D / A+B / other)?
2. Race-day special behaviour even with fake LiveRace data?
3. Hour budget cap?
4. Reference apps / inspirations?

## Other paths still on the menu (from the bigger roadmap)

| Path | Description | Cost |
|------|-------------|------|
| Path D | Phase 4 Widget Extension (.xcodeproj surgery + App Group) | ~6 h |
| Path E | Driver/Team identity-vs-standings split (architecture debt) | ~4 h |
| Path F | Phase 5 Real API (Jolpica / OpenF1) | ~10 h |
| Phase 3D.2 | File decomposition: split WidgetsScreen + LiveRaceSheet | ~1.5 h |
| Phase 3D.3 | Archive-mode polish: D-2 (countdown variant) + L-4 (LiveRace banner) | ~2 h |
| Phase 3D.4 | Perf tuning gated by real-device Instruments trace | trace-driven |

Phase 3D issue queue: `DataSeeds/phase3d/issue_queue.md` (13 still open after 3D.1 closed 3).

## Known minor noise

- After running `validate_pitline_data_quality.py --year 2026`, three files
  drift only their `updatedAt` timestamps:
  `DataSeeds/build/PitlineDataQuality.2026.{json,md}`,
  `DataSeeds/phase1e_manifest.json`. Not a bug. Don't commit unless paired
  with a real change.

## How to start the next session

Tell Claude Code:

```
读 Docs/handoff.md。我想 [<选 concept A / 4 / D / 其他>]。
```

Or if you want to switch direction entirely:

```
读 Docs/handoff.md。先不做 UI redesign,改做 [path D / E / F / Phase 3D.2 / 3D.3]。
```

The new session will pick up with full context from this doc + `AGENTS.md`.
