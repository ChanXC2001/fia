import SwiftUI

/// Tyre compound chip (S / M / H / I / W).
/// Color follows the F1 official tyre legend.
struct TyreBadge: View {
    var compound: String   // "S" / "M" / "H" / "I" / "W"

    var body: some View {
        Text(compound)
            .font(.system(size: 13, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(color, in: Circle())
            .overlay(
                Circle().strokeBorder(Color.white.opacity(0.65), lineWidth: 1.5)
            )
    }

    private var color: Color {
        switch compound.uppercased() {
        case "S": return PTColor.danger
        case "M": return PTColor.amber
        case "H": return PTColor.textPrimary
        case "I": return PTColor.success
        case "W": return PTColor.primary
        default:  return PTColor.textSecondary
        }
    }
}
