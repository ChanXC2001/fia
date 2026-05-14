import Foundation
import SwiftUI

/// Phase 6A.17 — Canonical F1 livery colours per team.
///
/// PITLINE's mock snapshot has team `color` fields baked in but most are
/// placeholders (the same `#2f6df6` for nine teams) — fine for the rest of
/// the UI which routes through `TeamPalette`, but it produces a single-tone
/// globe when we want every done race to wear its winner's livery.
///
/// This catalog is intentionally hand-curated visual data, not domain data
/// — it lives next to the renderer that consumes it so changes are local.
/// If the snapshot ever ships real per-team hex codes, we can swap the
/// lookup back to `Team.color` without touching the renderer.
enum CanonicalTeamColor {
    /// Lower-case team-id → 6-digit hex (no `#`). 2026 grid.
    static let palette: [String: String] = [
        "mercedes":     "00D2BE",   // Petronas teal
        "ferrari":      "DC0000",   // Rosso corsa
        "red-bull":     "1E5BC6",   // Red Bull navy
        "mclaren":      "FF8700",   // Papaya
        "aston-martin": "006F62",   // Aston racing green
        "alpine":       "2293D1",   // Alpine blue
        "williams":     "005AFF",   // Williams blue
        "haas":         "B6BABD",   // Haas grey
        "audi":         "52E252",   // Audi green (2026 entry)
        "racing-bulls": "1634CB",   // RB navy
        "cadillac":     "111827",   // Cadillac black (2026 entry)
    ]

    /// Returns a `#`-prefixed hex string usable with `Color(hexString:)`,
    /// or `nil` if the team id isn't known to the canonical palette.
    static func hex(for teamId: String) -> String? {
        guard let value = palette[teamId.lowercased()] else { return nil }
        return "#" + value
    }

    /// Convenience: returns a SwiftUI `Color` already constructed, or `nil`.
    static func color(for teamId: String) -> Color? {
        guard let hex = hex(for: teamId) else { return nil }
        return Color(hexString: hex)
    }
}
