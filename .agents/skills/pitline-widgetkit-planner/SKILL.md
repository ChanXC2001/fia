---
name: pitline-widgetkit-planner
description: Use when planning PITLINE's widget center UI, WidgetTemplate model, WidgetFamily mapping, AppIntent configuration boundaries, App Group data strategy, and future WidgetKit implementation; current phase must not create a Widget Extension.
---

# PITLINE WidgetKit Planner

Use this skill to plan PITLINE widgets and the Widget Center product surface.

## Current Phase Boundary

- Do not create a Widget Extension in the current phase.
- Do not edit Xcode targets, entitlements, App Groups, or project files unless explicitly requested.
- Do not use widgets for second-by-second live race timing.

## Widget Center Goals

- Make the Widget Center feel like an iOS system capability hub, not a decorative card gallery.
- Let users understand templates, sizes, themes, and favorite object configuration.
- Keep the first version focused on core templates.

## WidgetTemplate Planning

Each template should clarify:

- Widget purpose: countdown, schedule, favorite driver, favorite team, season progress, or live status summary.
- Future `WidgetFamily` mapping: small, medium, large, accessory circular, accessory rectangular, accessory inline, or watch-oriented surface.
- Configuration object: race, driver, team, season, or user favorite.
- Refresh expectation: low-frequency timeline or app-provided update.
- Data source: shared local snapshot, App Group later, or ActivityKit if truly live.

## Future WidgetKit Boundaries

- `WidgetTemplate` maps to `WidgetFamily`.
- User choices map to AppIntent configuration.
- Shared data should eventually move through App Group storage.
- TimelineProvider should consume prepared, compact widget data.
- Live race sustained state belongs to ActivityKit, not normal WidgetKit timelines.

## Review Checklist

- Is each template glanceable in under a few seconds?
- Is the first version overloading the widget page with too many filters?
- Are favorites and themes reusable between app UI and future widgets?
- Is the implementation still UI-only unless the user asks for the real extension?
