import SwiftUI

/// Stat tile — circuit length, lap count, etc.
struct MetricCard: View {
    var label: String
    var value: String
    var unit: String

    var body: some View {
        DetailMetricSurface {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(value)
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                    if !unit.isEmpty {
                        Text(unit)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(unit.isEmpty ? "\(label)，\(value)" : "\(label)，\(value)\(unit)")
    }
}

struct InfoCell: View {
    var icon: String
    var label: String
    var value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(PTColor.primary)
                .frame(width: 36, height: 36)
                .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(PTFont.caption).foregroundStyle(PTColor.textSecondary)
                Text(value).font(PTFont.bodyMedium).foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(PTSpacing.sm)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label)，\(value)")
    }
}

struct InfoCardTile: View {
    var label: String
    var value: String
    var supporting: String

    var body: some View {
        DetailMetricSurface {
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(PTFont.caption).foregroundStyle(PTColor.textSecondary)
                Text(value).font(PTFont.cardTitle).foregroundStyle(PTColor.textPrimary).lineLimit(1)
                Text(supporting).font(PTFont.caption).foregroundStyle(PTColor.textTertiary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label)，\(value)，\(supporting)")
    }
}

private struct DetailMetricSurface<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(PTSpacing.sm)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
    }
}
