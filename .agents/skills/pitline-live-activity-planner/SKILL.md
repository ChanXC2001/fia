---
name: pitline-live-activity-planner
description: Use when planning PITLINE Live Race UI, LiveRaceState, LiveRaceEvent, event timelines, lap progress, Dynamic Island and Lock Screen representations, and future ActivityKit mapping; current phase must not create an ActivityKit extension.
---

# PITLINE Live Activity Planner

Use this skill to plan live race experiences, Live Race UI, and future ActivityKit mapping.

## Current Phase Boundary

- Do not create an ActivityKit extension or Widget Extension in the current phase.
- Do not edit entitlements, App Groups, Xcode targets, or project files unless explicitly requested.
- Do not connect real live timing APIs unless explicitly requested.

## Live Race UX Goals

- Separate glanceable race state from dense event history.
- Prioritize lap progress, leader, gap, tyre, flags, safety car, and key position changes.
- Keep event updates calm and readable during long race sessions.
- Use Live Activity previews as product planning surfaces until real ActivityKit work begins.

## Domain Planning

`LiveRaceState` should be able to describe:

- Race identity and status.
- Current lap and total laps.
- Leader and top positions.
- Key gaps.
- Flag and safety car state.
- Tyre compounds where relevant.
- Last meaningful event and event timeline.
- Next update freshness.

`LiveRaceEvent` should include:

- Event type, timestamp, lap, severity, affected driver/team, position, and localized summary.
- Enough structure to filter events without parsing text.

## Future ActivityKit Mapping

- `LiveRaceState` should map cleanly to ActivityKit `ContentState`.
- Static race metadata should map to `ActivityAttributes`.
- Plan separate representations for Lock Screen, Dynamic Island compact, expanded, and minimal states.
- Keep normal widgets for low-frequency summaries; use Live Activities for sustained race state.

## Review Checklist

- Is live state useful at a glance?
- Are event filters based on structured event types?
- Does the UI avoid noisy animation during frequent updates?
- Could this state be safely displayed on the Lock Screen without overcrowding?
