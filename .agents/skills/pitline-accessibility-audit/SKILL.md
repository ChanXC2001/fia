---
name: pitline-accessibility-audit
description: Use when auditing PITLINE for iOS accessibility, including Dynamic Type, VoiceOver, Reduce Motion, Safe Area, button hit areas, accessibilityLabel coverage, semantic color usage, contrast, and layout behavior under accessibility settings.
---

# PITLINE Accessibility Audit

Use this skill to audit PITLINE screens, components, and interaction patterns for iOS accessibility.

## Audit Areas

- Dynamic Type: text should scale or have an intentional fixed-size exception for compact numeric data.
- VoiceOver: custom visuals, badges, charts, controls, and icon-only actions need meaningful labels.
- Reduce Motion: avoid essential meaning being carried only by animation.
- Safe Area: content should respect notches, home indicator, navigation bars, sheets, and tab bars.
- Hit Areas: controls should be comfortable to tap, especially chips, rows, icon buttons, and widget template cards.
- Contrast: text, badges, status colors, and team color surfaces must remain legible.
- Color Semantics: color must not be the only way to convey status.

## PITLINE-Specific Checks

- Race status badges should include readable text, not just color.
- Tyre compounds, flags, standings, trend changes, and live states need textual meaning.
- Track maps, helmets, team marks, charts, and widget previews should be accessible or hidden when decorative.
- Long Chinese race, team, and driver names must not overlap in compact layouts.
- Live Race updates should not disorient VoiceOver users.

## Review Workflow

1. Identify the screen or component being audited.
2. Check labels and semantics for custom UI.
3. Check Dynamic Type and small-width behavior.
4. Check color contrast and non-color cues.
5. Check motion and update behavior.
6. Recommend focused fixes without broad visual rewrites.

## Output Style

- Lead with high-impact accessibility risks.
- Include file and component references when available.
- Distinguish blocking issues from polish.
