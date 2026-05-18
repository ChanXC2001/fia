---
name: pitline-skill-router
description: Use at the start of PITLINE tasks to choose the right project-local skills, especially when the user asks for deep analysis, multiple skills, phase continuation, UI/product work, data work, build verification, or simulator validation.
---

# PITLINE Skill Router

Use this skill to decide which PITLINE project skills should guide a task.

## Routing Rules

- Product, feature scope, F1 information architecture, Chinese UX copy: use `f1-app-product-designer`.
- SwiftUI layout, navigation, state, components, charts, animation, or interaction: use `swiftui-pro`.
- Visual style, Fresh Blue, glass surfaces, typography, spacing, cards, tokens: use `pitline-design-system`.
- Architecture, model boundaries, repository shape, navigation, refactor sequencing: use `ios-refactor-architect`.
- Driver, team, race, session, standings, timeline, F1 semantics: use `pitline-f1-domain-modeling`.
- Mock data, local JSON, repository contracts, fixture boundaries: use `pitline-mock-data-repository`.
- Widget planning: use `pitline-widgetkit-planner`.
- Live race or future Dynamic Island / Lock Screen planning: use `pitline-live-activity-planner`.
- Accessibility, Dynamic Type, VoiceOver, Reduce Motion, safe areas: use `pitline-accessibility-audit`.
- Build, test, simulator, resource, target membership, Xcode issues: use `pitline-build-verification` and `xcode-debug-workflow`.
- Task execution discipline, tests-first thinking, verification evidence: use `pitline-development-superpowers`.
- Creating or updating project-local skills: use `pitline-skill-creator`.

## Workflow

1. Read `AGENTS.md` first when the task touches project structure, data phases, or validation.
2. Pick the smallest set of skills that actually changes the outcome.
3. State which skills are being used and why in one concise update.
4. Do not load every skill for broad analysis; load only the skills relevant to the current work.
5. If a requested skill name is external or not installed, map it to the closest PITLINE local skill and call out the mapping.

## Guardrails

- Do not create app code, targets, resources, or scripts just because a skill exists.
- Do not duplicate an existing skill under a new marketing-style name.
- Keep project-local skills focused on PITLINE workflows, not generic internet content production.
