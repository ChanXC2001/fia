import SwiftUI

/// Single event in the live race feed (overtake / pit / flag / system).
struct EventTimelineRow: View {
    var event: LiveEvent

    private var tone: Color { Color(hexString: event.tone) ?? PTColor.primary }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle()
                    .fill(tone)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 1.5))
                Rectangle()
                    .fill(PTColor.line)
                    .frame(width: 1.5)
                    .frame(maxHeight: .infinity)
            }
            .frame(width: 12)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(event.time)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(PTColor.textSecondary)
                    Spacer()
                    if !event.position.isEmpty, event.position != "-" {
                        Text(event.position)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(tone)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(tone.opacity(0.14), in: Capsule())
                    }
                }
                Text(event.label)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(event.detail)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, PTSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ResultRecentCard: View {
    var result: String
    var index: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("第 \(index + 1) 站")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
            Text(result)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(result == "DNF" ? PTColor.danger : PTColor.textPrimary)
        }
        .padding(PTSpacing.sm)
        .frame(width: 86, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .specularRim(cornerRadius: PTRadius.small)
    }
}
