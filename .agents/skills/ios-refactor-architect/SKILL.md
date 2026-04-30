---
name: ios-refactor-architect
description: Use when planning or performing iOS architecture changes in PITLINE, including SwiftUI feature boundaries, Repository and model design, WidgetKit or ActivityKit preparation, navigation structure, data flow, modularization, and refactor sequencing.
---

# iOS Refactor Architect

Use this skill for structural decisions and refactors in PITLINE.

## Architectural Principles

- Preserve the native SwiftUI direction from the whitepapers: iOS Native First, HIG First, Design System Before Pages, and Mock Data Before Real API.
- Keep changes scoped and incremental. Avoid broad rewrites unless the user explicitly asks for a larger refactor.
- Protect the existing feature boundaries: `App`, `Shell`, `DesignSystem`, `Components`, `Features`, `Models`, `Data`, and `Resources`.
- Prefer domain models over display strings when data must drive time, sorting, filtering, reminders, widgets, or live activities.
- Keep views dependent on repositories, view models, or environment state rather than raw fixture files.
- Design for replacement: mock data should be swappable with remote or cached data without rewriting screens.

## PITLINE Refactor Priorities

1. Stabilize racing domain models: season, race, session, driver, team, standing, widget template, live race state, and event timeline.
2. Make time and timezone data strongly typed before implementing reminders, countdowns, widgets, or live race flows.
3. Keep WidgetKit and ActivityKit contracts separate from screen-only mock UI.
4. Reuse existing navigation and environment action patterns before adding new routing machinery.
5. Keep Design System tokens authoritative for color, type, spacing, radius, material, shadow, and motion.

## Refactor Workflow

- First map the current dependency path from model to repository to view.
- Identify the smallest durable boundary to change.
- Keep public behavior stable unless the user asks for behavior changes.
- Add focused tests or build checks when changing models, repository contracts, navigation, or shared components.
- Update docs or `AGENTS.md` only when the workflow changes for future agents.

## Guardrails

- Do not mix product experiments with architecture cleanup in the same patch unless required.
- Do not introduce third-party UI, navigation, chart, or state libraries without explicit approval.
- Do not move files only for aesthetics; move files when ownership or build clarity improves.
