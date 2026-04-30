---
name: pitline-f1-domain-modeling
description: Use when modeling or reviewing PITLINE Formula 1 domain entities such as Driver, Team, Race, Circuit, RaceSession, StandingEntry, WidgetTemplate, LiveRaceEvent, UserPreference, season state, standings, race weekends, and typed F1 data semantics.
---

# PITLINE F1 Domain Modeling

Use this skill when creating or reviewing PITLINE Formula 1 domain models and data semantics.

## Core Entities

- `Driver`: identity, number, code, nationality, team, standings, season results, and favorite state.
- `Team`: identity, colors, country, drivers, constructor standing, points, wins, podiums, and recent form.
- `Race`: round, name, circuit, city, country, dates, status, sessions, track facts, and result state.
- `Circuit`: layout, length, laps, corners, records, track map, and venue metadata.
- `RaceSession`: practice, qualifying, sprint, sprint shootout, race, local time, status, and timezone.
- `StandingEntry`: rank, points, gap, trend, recent form, and source timestamp.
- `WidgetTemplate`: kind, family, supported object type, theme, and future WidgetKit mapping.
- `LiveRaceEvent`: type, timestamp, lap, affected driver/team, severity, and display summary.
- `UserPreference`: favorite driver/team, notifications, widget defaults, theme, locale, and time display preference.

## Modeling Rules

- Prefer strongly typed enums for statuses, session types, compounds, event types, and widget kinds.
- Avoid using display strings as behavior flags.
- Store time as dates plus timezone where behavior needs countdowns, reminders, or widgets.
- Separate display text from data identity.
- Keep F1-specific concepts explicit enough for Chinese localization and explanation.

## Product Semantics

- Race weekend state should support before, during, and after race flows.
- Standings should support both driver and constructor contexts.
- Sprint weekends should not be forced into a normal weekend shape.
- Live race state should be suitable for future ActivityKit `ContentState`.
- Widget data should be glanceable and low-frequency unless mapped to Live Activities.

## Review Checklist

- Can the model support sorting, filtering, and navigation without string parsing?
- Can the model survive partial official data?
- Can the same model power app screens, widgets, and live surfaces with clear boundaries?
- Is the model free of UI-only assumptions unless it is explicitly a view model?
