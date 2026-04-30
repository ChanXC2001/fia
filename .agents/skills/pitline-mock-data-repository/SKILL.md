---
name: pitline-mock-data-repository
description: Use when working with PITLINE mock data, Repository Protocols, MockPitlineRepository, MockPitlineData, local JSON fixtures, and data access boundaries; prevents Views from hardcoding business data and keeps real API integration out of the first phase.
---

# PITLINE Mock Data Repository

Use this skill for mock data, repository contracts, fixtures, and screen data flow.

## Current Phase Boundary

- Do not connect real APIs in the first phase.
- Do not add networking, backend services, auth, subscriptions, or API keys unless explicitly requested.
- Keep mock data local, deterministic, and easy to replace later.

## Data Access Rules

- Views should not hardcode business data such as driver standings, race dates, team stats, widget templates, or live events.
- Views should read through the repository, store, view model, or passed model values.
- Keep fixture fields aligned with realistic future data contracts.
- Prefer typed values for anything that drives sorting, filtering, countdowns, reminders, widgets, or live activities.

## Repository Rules

- Keep repository protocols small and feature-oriented.
- Make future remote replacement possible without rewriting screens.
- Separate local fixture loading from product decisions.
- Avoid leaking JSON-specific details into SwiftUI views.

## Mock Data Checklist

- Can each page render from local fixtures without network access?
- Are missing or partial data states represented?
- Are statuses normalized instead of free-form strings where behavior depends on them?
- Is there one source of truth for favorites, season state, races, teams, drivers, widgets, and live race state?
- Are fixture values clearly unofficial or mock when they are not verified product data?
