import SwiftUI

/// Small result tag — used in team form rows and recent-results strips.
/// Mirrors F11 `.result-chip`.
struct ResultChip: View {
    var value: String   // "W" / "P1" / "DNF" / "3" / "P2" ...

    var body: some View {
        Text(value)
            .font(PTFont.label)
            .foregroundStyle(foreground)
            .frame(minWidth: 32, minHeight: 26)
            .padding(.horizontal, 8)
            .background(background, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5)
            )
    }

    private var tone: Tone {
        if value == "W" { return .win }
        if value.hasPrefix("P") { return .pole }
        if value == "DNF" || value == "DNS" || value == "NC" { return .dnf }
        if let n = Int(value), n <= 3 { return .podium }
        return .neutral
    }

    private enum Tone { case win, pole, podium, neutral, dnf }

    private var foreground: Color {
        switch tone {
        case .win:    return PTColor.success
        case .pole:   return PTColor.purple
        case .podium: return PTColor.primaryStrong
        case .dnf:    return PTColor.danger
        case .neutral: return PTColor.textSecondary
        }
    }

    private var background: Color {
        switch tone {
        case .win:    return PTColor.success.opacity(0.14)
        case .pole:   return PTColor.purple.opacity(0.14)
        case .podium: return PTColor.primary.opacity(0.14)
        case .dnf:    return PTColor.danger.opacity(0.12)
        case .neutral: return Color.white.opacity(0.7)
        }
    }
}

/// Trend indicator (↑↓-) — for ranking change columns.
struct TrendValue: View {
    var value: Int

    var body: some View {
        if value == 0 {
            Text("-").font(PTFont.footnote).foregroundStyle(PTColor.textTertiary)
        } else {
            HStack(spacing: 2) {
                Image(systemName: value > 0 ? "arrow.up" : "arrow.down")
                Text("\(abs(value))")
            }
            .font(PTFont.footnoteMedium)
            .foregroundStyle(value > 0 ? PTColor.success : PTColor.danger)
        }
    }
}
