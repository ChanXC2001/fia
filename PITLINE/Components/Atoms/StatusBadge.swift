import SwiftUI

/// Status pill — small label like "下一站 / 已结束 / 进行中".
/// Tone strings come from `Repository.raceStatusMeta(_:)`.
struct StatusBadge: View {
    var label: String
    var tone: String = "neutral"

    var body: some View {
        Text(label)
            .font(PTFont.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(background, in: Capsule())
            .foregroundStyle(foreground)
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.4), lineWidth: 0.5))
    }

    private var background: Color {
        switch tone {
        case "blue": return PTColor.primary.opacity(0.14)
        case "red", "live": return PTColor.danger.opacity(0.14)
        case "muted": return Color.white.opacity(0.55)
        case "soon": return PTColor.orange.opacity(0.14)
        case "done": return PTColor.success.opacity(0.14)
        default: return Color.white.opacity(0.7)
        }
    }

    private var foreground: Color {
        switch tone {
        case "blue": return PTColor.primaryStrong
        case "red", "live": return PTColor.danger
        case "muted": return PTColor.textSecondary
        case "soon": return PTColor.orange
        case "done": return PTColor.success
        default: return PTColor.textSecondary
        }
    }
}
