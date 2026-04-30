import SwiftUI

/// Standings row — driver variant.
/// Compact mode is used on the Dashboard top-3 list.
struct DriverRow: View {
    var driver: Driver
    var team: Team
    var compact: Bool = false
    var onOpen: () -> Void = {}

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Text("\(driver.rank)")
                    .font(.system(size: compact ? 20 : 24, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .frame(width: 30, alignment: .leading)
                DriverAsset(team: team, size: .small)
                VStack(alignment: .leading, spacing: 2) {
                    Text(driver.name)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(team.shortName)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(driver.points)")
                    .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                if !compact {
                    TrendValue(value: driver.trend)
                        .frame(width: 36, alignment: .trailing)
                }
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.vertical, compact ? 10 : 14)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(driver.name)，\(team.shortName)，排名 \(driver.rank)，\(driver.points) 分")
    }
}

struct TeamRow: View {
    var team: Team
    var drivers: [Driver]
    var onOpen: () -> Void = {}

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                Text("\(team.rank)")
                    .font(.system(size: 24, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .frame(width: 30, alignment: .leading)
                TeamAsset(team: team, size: .small)
                VStack(alignment: .leading, spacing: 2) {
                    Text(team.name)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    HStack(spacing: 6) {
                        ForEach(drivers, id: \.id) { d in
                            Text(d.code)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(PTColor.textSecondary)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(PTColor.controlFill, in: Capsule())
                        }
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(team.points)")
                        .font(.system(size: 19, weight: .bold, design: .rounded).monospacedDigit())
                    HStack(spacing: 3) {
                        ForEach(team.recent.prefix(3).indices, id: \.self) { i in
                            ResultChip(value: team.recent[i])
                                .scaleEffect(0.78)
                        }
                    }
                }
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.vertical, 14)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(team.name)，排名 \(team.rank)，\(team.points) 分")
    }
}
