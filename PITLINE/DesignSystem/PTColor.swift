import SwiftUI

/// PITLINE color system — semantic, theme-aware.
/// Per whitepaper §8.4: avoid `Color(hex:)` in pages; route through `PTColor`.
///
/// Brand colors are the only literal hex values in the app. Surface / text
/// colors prefer SwiftUI's adaptive `Color` so the palette responds to light
/// and dark mode automatically.
enum PTColor {

    // MARK: Brand
    static let primary       = Color(hex: 0x2F6DF6)
    static let primaryStrong = Color(hex: 0x1558EA)
    static let primarySoft   = Color(hex: 0xD9E7FF)

    // MARK: Semantic accents
    static let mint    = Color(hex: 0x29B89F)
    static let purple  = Color(hex: 0x8068FF)
    static let coral   = Color(hex: 0xFF6B64)
    static let orange  = Color(hex: 0xF09A34)
    static let amber   = Color(hex: 0xF0B429)
    static let success = Color(hex: 0x22B573)
    static let warning = Color(hex: 0xF09A34)
    static let danger  = Color(hex: 0xEF3B4D)
    static let live    = Color(hex: 0xEF3B4D)

    // MARK: Text — adaptive
    static let textPrimary   = Color.primary
    static let textSecondary = Color.secondary
    static let textTertiary  = Color(uiColor: .tertiaryLabel)

    // MARK: Surfaces — adaptive
    static let background       = Color(uiColor: .systemBackground)
    static let surface          = Color(uiColor: .secondarySystemBackground)
    static let surfaceElevated  = Color(uiColor: .tertiarySystemBackground)
    static let line             = Color(uiColor: .separator)

    // MARK: App Store-style page foundation — used by ScreenBackground
    static let wallpaperTop    = Color(uiColor: .systemBackground)
    static let wallpaperMid    = Color(uiColor: .systemBackground)
    static let wallpaperBottom = Color(uiColor: .secondarySystemBackground)
    static let cardStroke      = Color(uiColor: .separator).opacity(0.16)
    static let controlFill     = Color(uiColor: .secondarySystemFill)

    /// Translate a status tone (used by `RaceStatusMeta`) to an adaptive color.
    static func tone(for status: String) -> Color {
        switch status {
        case "blue":            return primary
        case "red", "live":     return danger
        case "muted":           return textTertiary
        case "neutral":         return textSecondary
        case "soon":            return orange
        case "done":            return success
        default:                return textSecondary
        }
    }
}

/// A team's color identity. Injected via `\.teamPalette` for hero / accent surfaces.
struct TeamPalette: Equatable {
    var primary: Color
    var accent: Color
    var onPrimary: Color = .white

    static let `default` = TeamPalette(primary: PTColor.primary, accent: PTColor.primarySoft)
}

private struct TeamPaletteKey: EnvironmentKey {
    static let defaultValue = TeamPalette.default
}

extension EnvironmentValues {
    var teamPalette: TeamPalette {
        get { self[TeamPaletteKey.self] }
        set { self[TeamPaletteKey.self] = newValue }
    }
}

extension TeamPalette {
    init(team: Team) {
        self.primary = Color(hexString: team.color) ?? PTColor.primary
        self.accent  = Color(hexString: team.accent) ?? PTColor.primarySoft
        self.onPrimary = .white
    }
}
