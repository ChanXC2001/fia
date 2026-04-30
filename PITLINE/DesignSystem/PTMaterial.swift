import SwiftUI

/// PITLINE material weights.
/// Per whitepaper §8.8: Material is used sparingly — hero cards and tab bar
/// (system) yes, every list row no.
enum PTMaterial {
    /// Use for the smallest pill / chip surfaces.
    static let chip: Material = .ultraThinMaterial
    /// Default card surface.
    static let card: Material = .thinMaterial
    /// Hero / dialog surface.
    static let hero: Material = .regularMaterial
    /// Modal sheet surface.
    static let sheet: Material = .thickMaterial
}

/// Glass-material container — the standard PITLINE card.
struct GlassCard<Content: View>: View {
    var weight: Material = PTMaterial.card
    var cornerRadius: CGFloat = PTRadius.card
    var elevation: Int = 1
    var padding: EdgeInsets = EdgeInsets(top: PTSpacing.md, leading: PTSpacing.md, bottom: PTSpacing.md, trailing: PTSpacing.md)
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(weight, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .specularRim(cornerRadius: cornerRadius)
            .elevation(elevation)
    }
}

/// Hero glass surface — used for Dashboard / Standings leader cards.
/// Adds a team-color bloom underneath the glass.
struct HeroGlassCard<Content: View>: View {
    @Environment(\.teamPalette) private var team
    var cornerRadius: CGFloat = PTRadius.hero
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(PTSpacing.xl)
            .background(
                ZStack {
                    PTColor.surfaceElevated
                    team.primary.opacity(0.08)
                    team.accent.opacity(0.10)
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .specularRim(cornerRadius: cornerRadius)
            .elevation(2)
    }
}
