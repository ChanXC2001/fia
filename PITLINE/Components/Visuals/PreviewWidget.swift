import SwiftUI

/// Cosmetic widget preview — shown in the Widgets tab template gallery.
/// Mirrors F11 `PreviewWidget`, but the visual is iOS-themed.
struct PreviewWidget: View {
    var wide: Bool = false
    var compact: Bool = false
    var tone: Int = 0

    private var palette: (Color, Color) {
        switch tone % 6 {
        case 0: return (PTColor.primary, PTColor.primarySoft)
        case 1: return (PTColor.purple, Color(hex: 0xE8E0FF))
        case 2: return (PTColor.success, Color(hex: 0xCDF0DC))
        case 3: return (PTColor.coral, Color(hex: 0xFFD9D5))
        case 4: return (PTColor.mint, Color(hex: 0xCAF1E6))
        default: return (PTColor.textPrimary, Color(hex: 0xD9DDE6))
        }
    }

    var body: some View {
        let (primary, accent) = palette
        let height: CGFloat = compact ? 96 : (wide ? 110 : 130)

        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: compact ? 14 : 22, style: .continuous)
                .fill(accent.opacity(0.85))
                .overlay(
                    RoundedRectangle(cornerRadius: compact ? 14 : 22, style: .continuous)
                        .fill(Color.white.opacity(0.30))
                )

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Circle().fill(primary).frame(width: 8, height: 8)
                    Text("PITLINE")
                        .font(.system(size: 8, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(primary)
                    Spacer()
                }
                Spacer()
                Text("P08")
                    .font(.system(size: compact ? 26 : 38, weight: .heavy, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                Capsule()
                    .fill(primary)
                    .frame(height: 4)
                    .frame(maxWidth: 56)
            }
            .padding(compact ? 8 : 12)
        }
        .frame(height: height)
        .frame(maxWidth: wide ? .infinity : nil)
        .specularRim(cornerRadius: compact ? 14 : 22)
        .elevation(1)
    }
}
