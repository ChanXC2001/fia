import SwiftUI

struct FavoritesSection: View {
    var driver: HomeFavoriteDriver
    var team: HomeFavoriteTeam
    var onOpenDriver: () -> Void
    var onOpenTeam: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeSectionTitle("我的关注")

            HStack(alignment: .top, spacing: PTSpacing.sm) {
                FavoriteDriverCard(driver: driver, onOpen: onOpenDriver)
                FavoriteTeamCard(team: team, onOpen: onOpenTeam)
            }
        }
    }
}

private struct FavoriteDriverCard: View {
    var driver: HomeFavoriteDriver
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                FavoriteCardHeader(title: driver.title)

                HStack(alignment: .center, spacing: PTSpacing.xs) {
                    FavoriteIdentityBlock(primary: driver.name, secondary: driver.team)

                    Spacer(minLength: 0)

                    FavoriteDriverPortrait(driver: driver.visualDriver, team: driver.visualTeam)
                }
                .frame(height: 64)

                FavoriteStandingSummary(label: driver.standing, points: driver.points)
            }
            .padding(PTSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
            .homeCardSurface(fill: PTColor.background)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(driver.title)，\(driver.name)，\(driver.team)，\(driver.standing)，\(driver.points)")
    }
}

private struct FavoriteDriverPortrait: View {
    var driver: Driver?
    var team: Team?

    var body: some View {
        if let team {
            DriverAsset(team: team, driver: driver, size: .medium)
        } else {
            DriverFavoriteVisual()
        }
    }
}

private struct FavoriteTeamCard: View {
    var team: HomeFavoriteTeam
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                FavoriteCardHeader(title: team.title)

                HStack(alignment: .center, spacing: PTSpacing.xs) {
                    FavoriteIdentityBlock(primary: team.name, secondary: team.drivers)

                    Spacer(minLength: 0)

                    if let team = team.visualTeam {
                        TeamAsset(team: team, size: .small)
                    } else {
                        TeamFavoriteVisual()
                            .frame(width: 50, height: 36)
                    }
                }
                .frame(height: 56)

                FavoriteStandingSummary(label: team.standing, points: team.points)
            }
            .padding(PTSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
            .homeCardSurface(fill: PTColor.background)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(team.title)，\(team.name)，\(team.drivers)，\(team.standing)，\(team.points)")
    }
}

private struct FavoriteIdentityBlock: View {
    var primary: String
    var secondary: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(primary)
                .font(PTFont.cardTitle)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .allowsTightening(true)
                .layoutPriority(1)
            Text(secondary)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .allowsTightening(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .layoutPriority(1)
    }
}

private struct FavoriteStandingSummary: View {
    var label: String
    var points: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .allowsTightening(true)
            Text(points)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
    }
}

private struct FavoriteCardHeader: View {
    var title: String

    var body: some View {
        HStack {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)

            Spacer()

            Image(systemName: "heart.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(red: 0.95, green: 0.25, blue: 0.48))
        }
    }
}

private struct DriverFavoriteVisual: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(PTColor.primarySoft.opacity(0.62))
            Image(systemName: "person.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(PTColor.primary)
        }
        .frame(width: 48, height: 48)
        .overlay(Circle().strokeBorder(PTColor.primary.opacity(0.16), lineWidth: 0.8))
        .accessibilityHidden(true)
    }
}

private struct TeamFavoriteVisual: View {
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Capsule()
                .fill(PTColor.primarySoft.opacity(0.52))
                .frame(height: 18)
            Path { path in
                path.move(to: CGPoint(x: 3, y: 31))
                path.addCurve(to: CGPoint(x: 73, y: 16), control1: CGPoint(x: 22, y: 4), control2: CGPoint(x: 47, y: 1))
                path.addCurve(to: CGPoint(x: 57, y: 33), control1: CGPoint(x: 69, y: 28), control2: CGPoint(x: 66, y: 35))
                path.addCurve(to: CGPoint(x: 3, y: 31), control1: CGPoint(x: 37, y: 27), control2: CGPoint(x: 22, y: 39))
            }
            .stroke(PTColor.primary.opacity(0.42), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

struct CustomPKSection: View {
    var driverComparison: HomePKComparison
    var teamComparison: HomePKComparison
    var onOpen: () -> Void

    @State private var mode: HomePKMode = .driver

    private var comparison: HomePKComparison {
        mode == .driver ? driverComparison : teamComparison
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeSectionTitle("我的对比", actionTitle: "完整对比", action: onOpen)

            VStack(spacing: PTSpacing.sm) {
                PitlineSegmentedControl(
                    options: HomePKMode.allCases.map {
                        .init(value: $0, label: $0.title)
                    },
                    selection: $mode
                )

                PKDuelHeader(comparison: comparison)

                VStack(spacing: PTSpacing.xs) {
                    ForEach(comparison.dimensions) { dimension in
                        PKMetricRow(dimension: dimension)
                    }
                }

                Button(action: onOpen) {
                    HStack(spacing: 4) {
                        Text("查看完整对比")
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(PTColor.primarySoft.opacity(0.54), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
            .padding(PTSpacing.md)
            .homeCardSurface(fill: PTColor.background)
        }
    }
}

private struct PKDuelHeader: View {
    var comparison: HomePKComparison

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            PTColor.primarySoft.opacity(0.42),
                            PTColor.background,
                            PTColor.primarySoft.opacity(0.36)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            HStack(alignment: .center, spacing: PTSpacing.sm) {
                PKCompetitorColumn(name: comparison.leftName, points: comparison.leftPoints, alignment: .leading)

                PKVSBadge()

                PKCompetitorColumn(name: comparison.rightName, points: comparison.rightPoints, alignment: .trailing)
            }
            .padding(.horizontal, PTSpacing.sm)
            .padding(.vertical, PTSpacing.md)
        }
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
        )
    }
}

private struct PKVSBadge: View {
    var body: some View {
        Text("对比")
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(PTColor.primary, in: Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.72), lineWidth: 1))
            .shadow(color: PTColor.primary.opacity(0.22), radius: 10, y: 5)
            .accessibilityHidden(true)
    }
}

private struct PKCompetitorColumn: View {
    enum AlignmentSide {
        case leading
        case trailing
    }

    var name: String
    var points: String
    var alignment: AlignmentSide

    var body: some View {
        VStack(alignment: alignment == .leading ? .leading : .trailing, spacing: 7) {
            HStack(spacing: 6) {
                if alignment == .leading {
                    PKCompetitorMark(systemImage: "bolt.fill")
                }

                Text(name)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .multilineTextAlignment(alignment == .leading ? .leading : .trailing)

                if alignment == .trailing {
                    PKCompetitorMark(systemImage: "flag.checkered")
                }
            }
            Text(points)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(.white.opacity(0.72), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
}

private struct PKCompetitorMark: View {
    var systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(PTColor.primary)
            .frame(width: 22, height: 22)
            .background(.white.opacity(0.74), in: Circle())
        .accessibilityHidden(true)
    }
}

private struct PKMetricRow: View {
    var dimension: HomePKDimension

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Text(dimension.leftValue)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.primaryStrong)
                .frame(width: 54, alignment: .leading)

            Text(dimension.label)
                .font(.system(size: 11, weight: .semibold, design: .default))
                .foregroundStyle(PTColor.textSecondary)
                .frame(maxWidth: .infinity)

            Text(dimension.rightValue)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.primaryStrong)
                .frame(width: 54, alignment: .trailing)
        }
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 8)
        .background(PTColor.controlFill.opacity(0.58), in: Capsule())
    }
}

struct PredictionsPlaceholderCard: View {
    var preview: HomePredictionsPreview
    var onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top) {
                HStack(spacing: PTSpacing.xs) {
                    HomeIconBadge(systemImage: "checkmark.seal")
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preview.title)
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                        Text(preview.subtitle)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                    }
                }

                Spacer()

                Text(preview.status)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.success)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(PTColor.success.opacity(0.12), in: Capsule())
            }

            HStack(spacing: PTSpacing.sm) {
                ForEach(preview.slots, id: \.self) { slot in
                    PredictionSlot(label: slot)
                }
            }

            Button(action: onSubmit) {
                Text("提交预测")
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(PTColor.primary, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
                    .shadow(color: PTColor.primary.opacity(0.16), radius: 10, y: 5)
            }
            .buttonStyle(.pressable)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct PredictionSlot: View {
    var label: String

    var body: some View {
        VStack(spacing: 8) {
            Text(label)
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)
            ZStack {
                Circle()
                    .fill(PTColor.controlFill)
                Image(systemName: "person.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(PTColor.textTertiary)
            }
            .frame(width: 42, height: 42)
            Text("—")
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, PTSpacing.sm)
        .background(PTColor.primarySoft.opacity(0.22), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}
