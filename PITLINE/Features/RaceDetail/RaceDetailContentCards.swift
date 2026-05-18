import SwiftUI

struct RaceDetailCard<Content: View>: View {
    var title: String
    var meta: String?
    @ViewBuilder var content: () -> Content

    init(title: String, meta: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.meta = meta
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: title, meta: meta)

            content()
                .padding(PTSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .homeCardSurface(fill: PTColor.background)
        }
    }
}

struct RaceDetailMiniMetric: View {
    var metric: RaceDetailMetric

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(metric.title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
            Text(metric.value)
                .font(metric.value.count > 6 ? PTFont.footnoteMedium.monospacedDigit() : PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.64)
            if !metric.unit.isEmpty {
                Text(metric.unit)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, PTSpacing.xs)
        .padding(.horizontal, PTSpacing.sm)
        .background(PTColor.controlFill.opacity(0.42), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}
