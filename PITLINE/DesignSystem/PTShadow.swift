import SwiftUI

/// PITLINE elevation = stacked shadows.
/// Per whitepaper §8.4 "Light Layering": shadows stay light to avoid the
/// heavy Web-style box-shadow look. Use `.elevation(level)` on a view.
extension View {
    @ViewBuilder
    func elevation(_ level: Int) -> some View {
        switch level {
        case 0:
            self
                .shadow(color: .black.opacity(0.04), radius: 1, y: 1)
        case 1:
            self
                .shadow(color: .black.opacity(0.035), radius: 2, y: 1)
                .shadow(color: .black.opacity(0.05), radius: 14, y: 6)
        case 2:
            self
                .shadow(color: .black.opacity(0.05), radius: 18, y: 8)
        case 3:
            self
                .shadow(color: .black.opacity(0.07), radius: 28, y: 14)
        default:
            self
        }
    }

    /// Specular rim — a 1pt inner highlight on top edge for glass surfaces.
    @ViewBuilder
    func specularRim(cornerRadius: CGFloat = PTRadius.card) -> some View {
        self.overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}
