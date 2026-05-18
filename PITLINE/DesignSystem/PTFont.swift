import SwiftUI

/// PITLINE typography — semantic, Dynamic Type-aware.
/// Per whitepaper §8.5: prefer system Text Styles, build hierarchy with weight.
///
/// Bodies, titles, captions all use system text styles so they respond to the
/// user's Dynamic Type setting. Numeric "stat" displays are intentionally
/// fixed-size (Apple HIG §Typography allows this for tabular data) and use
/// `.monospacedDigit()` to keep widths stable when values change.
enum PTFont {

    // MARK: Titles (responsive to Dynamic Type)
    static let heroTitle: Font     = .system(.title, design: .default).weight(.bold)
    static let pageTitle: Font     = .system(.largeTitle, design: .default).weight(.bold)
    static let sectionTitle: Font  = .system(.title2, design: .default).weight(.bold)
    static let cardTitle: Font     = .system(.title3, design: .default).weight(.semibold)

    // MARK: Body / caption (responsive)
    static let body: Font          = .system(.body)
    static let bodyMedium: Font    = .system(.body).weight(.semibold)
    static let footnote: Font      = .system(.callout)
    static let footnoteMedium: Font = .system(.callout).weight(.medium)
    static let caption: Font       = .system(.footnote).weight(.medium)
    static let label: Font         = .system(.caption).weight(.semibold)

    // MARK: Numeric / "stat" displays (fixed-size by design)
    /// Used by hero numerals like "P01" or large lap counts.
    static let heroNumber: Font    = .system(size: 56, weight: .heavy, design: .rounded).monospacedDigit()
    static let largeNumber: Font   = .system(size: 36, weight: .bold, design: .rounded).monospacedDigit()
    static let statLarge: Font     = .system(size: 28, weight: .heavy, design: .rounded).monospacedDigit()
    static let statMedium: Font    = .system(size: 24, weight: .bold, design: .rounded).monospacedDigit()
    static let statSmall: Font     = .system(size: 19, weight: .bold, design: .rounded).monospacedDigit()

    /// Tabular-data text that should preserve column alignment.
    static let mono: Font          = .system(size: 14, weight: .medium, design: .monospaced).monospacedDigit()
}
