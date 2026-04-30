---
name: swiftui-pro
description: Use when building, reviewing, or refactoring SwiftUI views in the PITLINE iOS app, especially for native iOS layout, navigation, state, accessibility, Dynamic Type, animations, materials, and reusable component design.
---

# SwiftUI Pro

Use this skill for SwiftUI implementation and review work in PITLINE.

## Core Rules

- Prefer native SwiftUI primitives: `TabView`, `NavigationStack`, `ScrollView`, `List`, `LazyVStack`, `LazyVGrid`, `Toolbar`, `Button`, `Picker`, `Menu`, and `Sheet`.
- Keep views small enough to read, but do not split components before there is a real reuse or clarity benefit.
- Use PITLINE Design System tokens before local styling: `PTColor`, `PTFont`, `PTSpacing`, `PTRadius`, `PTMaterial`, `PTShadow`, `Motion`, and `PTIcon`.
- Prefer semantic colors and Dynamic Type text styles. Fixed sizes are acceptable mainly for compact numeric data and stable racing telemetry.
- Avoid web-style translation patterns: CSS-like magic numbers, absolute positioning, hover thinking, duplicated shadows, and overly stacked glass materials.
- Use SF Symbols for system actions and status icons unless the project already has a better domain-specific visual.

## Layout Checklist

- Respect safe areas and Tab Bar avoidance.
- Verify long Chinese text, English labels, race names, driver names, and team names do not clip.
- Use stable sizing for repeated rows, widget previews, stat tiles, and charts.
- Avoid text overlap at small device widths and with Dynamic Type.
- Use `lineLimit`, `minimumScaleFactor`, wrapping, or layout changes intentionally.

## State And Interaction

- Keep transient UI state local with `@State`.
- Put shared app state in the existing environment/store pattern.
- Keep navigation through the existing `PitlineDestination` and environment actions unless a new route is genuinely needed.
- Make tappable areas comfortable and obvious.
- Add accessibility labels for custom visuals, badges, icon-only controls, and non-text data.

## Validation

- Build with `xcodebuild` after meaningful SwiftUI changes.
- Review previews or run the app when UI layout changes are broad.
- Check light/dark mode, Dynamic Type, Reduce Motion, and VoiceOver implications for user-facing screens.
