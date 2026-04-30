---
name: pitline-design-system
description: Use when designing, reviewing, or refactoring PITLINE's iOS native visual system, including PTColor, PTFont, PTSpacing, PTRadius, PTShadow, PTMaterial, PTIcon, component tokens, semantic styling, and white-premium SwiftUI UI consistency.
---

# PITLINE Design System

Use this skill for work that touches PITLINE's visual language, component styling, or design tokens.

## Principles

- Follow iOS Native First and Apple HIG First.
- Preserve PITLINE's direction: White Premium, Light Layering, Soft Glass, Motorsport Precision, and Data-driven Cleanliness.
- Use Design System tokens before page-local styling.
- Avoid copying web CSS ideas directly into SwiftUI.

## Token Rules

- `PTColor` owns brand, semantic, status, text, surface, and adaptive color choices.
- `PTFont` owns type hierarchy and Dynamic Type-friendly text styles.
- `PTSpacing` owns spacing rhythm and screen edge padding.
- `PTRadius` owns corner radius levels.
- `PTShadow` owns elevation and subtle depth.
- `PTMaterial` owns glass/material surfaces and should stay restrained.
- `PTIcon` or SF Symbols should be preferred for repeated icon semantics.

## Component Rules

- Reuse existing atoms, molecules, organisms, and visual assets before adding new variants.
- Keep component variants few and meaningful.
- Do not let each page reinvent cards, badges, rows, charts, or buttons.
- Status colors must be semantic and consistent for live, upcoming, done, warning, success, and danger states.

## Review Checklist

- Does the UI use PITLINE tokens instead of magic values?
- Does the screen still read as native iOS rather than web UI?
- Are materials and shadows subtle enough for a white theme?
- Are data-heavy blocks visually calm and scannable?
- Does the design remain readable in dark mode and with Dynamic Type?
