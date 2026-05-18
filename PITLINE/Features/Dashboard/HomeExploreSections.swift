import SwiftUI

struct ChampionshipPulseSection: View {
    var standings: HomeStandingsPreview
    var onOpenStandings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeSectionTitle("冠军脉冲", actionTitle: "完整榜单", action: onOpenStandings)

            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                ChampionshipPulseGroup(
                    title: "车手冠军差距",
                    subtitle: "R05 当前积分格局",
                    items: standings.drivers,
                    kind: .driver
                )

                ChampionshipPulseGroup(
                    title: "车队贡献",
                    subtitle: "车队积分贡献",
                    items: standings.teams,
                    kind: .team
                )
            }
        }
    }
}

private enum ChampionshipPulseKind {
    case driver
    case team

    var icon: String {
        switch self {
        case .driver: return "person.crop.circle"
        case .team: return "flag.checkered"
        }
    }
}

private struct ChampionshipPulseGroup: View {
    var title: String
    var subtitle: String
    var items: [HomeStandingItem]
    var kind: ChampionshipPulseKind

    private var leader: HomeStandingItem? {
        items.first
    }

    private var leaderScore: String {
        leader.map { "P1 \($0.points)" } ?? "P1 --"
    }

    private var maxPoints: Int {
        max(leader?.pointsValue ?? 1, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(spacing: PTSpacing.xs) {
                Image(systemName: kind.icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 28, height: 28)
                    .background(PTColor.primarySoft.opacity(0.58), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(PTFont.label)
                        .foregroundStyle(PTColor.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: PTSpacing.xs)

                Text(leaderScore)
                    .font(PTFont.label.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(PTColor.primarySoft.opacity(0.62), in: Capsule())
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.top, PTSpacing.md)

            VStack(spacing: PTSpacing.xs) {
                ForEach(items.prefix(3)) { item in
                    ChampionshipPulseRow(item: item, leader: leader, maxPoints: maxPoints, kind: kind)
                }
            }
            .padding(.horizontal, PTSpacing.sm)
            .padding(.bottom, PTSpacing.sm)
        }
        .background(
            LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.26),
                    PTColor.background.opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.8)
        )
    }
}

private struct ChampionshipPulseRow: View {
    var item: HomeStandingItem
    var leader: HomeStandingItem?
    var maxPoints: Int
    var kind: ChampionshipPulseKind

    private var gapText: String {
        guard let leader, item.rank != leader.rank else { return "领先" }
        let gap = leader.pointsValue - item.pointsValue
        return gap > 0 ? "-\(gap) 分" : "同分"
    }

    private var progress: Double {
        min(1, max(0.08, Double(item.pointsValue) / Double(maxPoints)))
    }

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Text("\(item.rank)")
                .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(item.rank == 1 ? .white : PTColor.primary)
                .frame(width: 27, height: 27)
                .background(item.rank == 1 ? PTColor.primary : PTColor.primarySoft.opacity(0.68), in: Capsule())

            ChampionshipPulseVisual(item: item, kind: kind)

            VStack(alignment: .leading, spacing: 5) {
                Text(item.name)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
                    .allowsTightening(true)

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(PTColor.primarySoft.opacity(0.46))
                        Capsule()
                            .fill(item.rank == 1 ? PTColor.primary : PTColor.primary.opacity(0.42))
                            .frame(width: proxy.size.width * progress)
                    }
                }
                .frame(height: 5)
            }
                .layoutPriority(1)

            Spacer(minLength: PTSpacing.xs)

            VStack(alignment: .trailing, spacing: 3) {
                Text(item.points)
                    .font(PTFont.label.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)

                Text(gapText)
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(item.rank == 1 ? PTColor.success : PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 54, alignment: .trailing)
        }
        .padding(.horizontal, PTSpacing.xs)
        .padding(.vertical, 8)
        .background(item.rank == 1 ? PTColor.background.opacity(0.92) : PTColor.background.opacity(0.62), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("第 \(item.rank)，\(item.name)，\(item.points)，\(gapText)")
    }
}

private struct ChampionshipPulseVisual: View {
    var item: HomeStandingItem
    var kind: ChampionshipPulseKind

    var body: some View {
        switch kind {
        case .driver:
            if let team = item.team {
                DriverAsset(team: team, driver: item.driver, size: .small)
            } else {
                fallback(systemImage: "person.fill")
            }
        case .team:
            if let team = item.team {
                TeamAsset(team: team, size: .small)
            } else {
                fallback(systemImage: "flag.checkered")
            }
        }
    }

    private func fallback(systemImage: String) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(PTColor.primary)
            .frame(width: 38, height: 38)
            .background(PTColor.primarySoft.opacity(0.6), in: Circle())
            .accessibilityHidden(true)
    }
}

struct TopStandingsPreviewSection: View {
    var standings: HomeStandingsPreview
    var onOpenStandings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeSectionTitle("榜单预览", actionTitle: "完整榜单", action: onOpenStandings)

            HStack(alignment: .top, spacing: PTSpacing.sm) {
                StandingPreviewCard(title: standings.driverTitle, items: standings.drivers, onOpen: onOpenStandings)
                StandingPreviewCard(title: standings.teamTitle, items: standings.teams, onOpen: onOpenStandings)
            }
        }
    }
}

private struct StandingPreviewCard: View {
    var title: String
    var items: [HomeStandingItem]
    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                Text(title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                    .lineLimit(1)

                VStack(spacing: PTSpacing.xs) {
                    ForEach(items) { item in
                        HStack(spacing: PTSpacing.xs) {
                            Text("\(item.rank)")
                                .font(PTFont.footnoteMedium.monospacedDigit())
                                .foregroundStyle(PTColor.primary)
                                .frame(width: 16, alignment: .leading)
                            Text(item.name)
                                .font(.system(size: 12, weight: .semibold, design: .default))
                                .foregroundStyle(PTColor.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.58)
                                .allowsTightening(true)
                                .layoutPriority(1)
                            Spacer(minLength: PTSpacing.xs)
                            Text(item.points)
                                .font(PTFont.caption)
                                .foregroundStyle(PTColor.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
            }
            .padding(PTSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .homeCardSurface(fill: PTColor.background)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(title)，点击查看完整榜单")
    }
}

struct WidgetsWallpapersCard: View {
    var preview: HomeWidgetsWallpapersPreview
    var onOpenWidgets: () -> Void
    var onOpenWallpapers: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: "square.grid.2x2")

                VStack(alignment: .leading, spacing: 2) {
                    Text(preview.title)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                    Text(preview.subtitle)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: PTSpacing.xs)
            }

            HStack(spacing: PTSpacing.sm) {
                Button(action: onOpenWidgets) {
                    HomeBottomEntryButtonLabel(title: "小组件", systemImage: "square.grid.2x2")
                }
                .buttonStyle(.pressable)

                Button(action: onOpenWallpapers) {
                    HomeBottomEntryButtonLabel(title: "壁纸", systemImage: "photo")
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct HomeBottomEntryButtonLabel: View {
    var title: String
    var systemImage: String

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
            Text(title)
                .font(PTFont.footnoteMedium)
        }
        .foregroundStyle(PTColor.primary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(PTColor.primarySoft.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}
