import SwiftUI

struct StandingsSeasonSelector: View {
    var years: [Int]
    var selectedYear: Int
    @Binding var selectedMode: StandingsBattleMode
    var onSelectYear: (Int) -> Void

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Menu {
                ForEach(years, id: \.self) { year in
                    Button {
                        onSelectYear(year)
                    } label: {
                        StandingsMenuItemLabel(
                            title: "\(PitlineDisplayLocalizer.year(year)) 赛季",
                            isSelected: year == selectedYear
                        )
                    }
                }
            } label: {
                StandingsGlassTrigger(title: "\(PitlineDisplayLocalizer.year(selectedYear)) 赛季")
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(verbatim: "选择赛季，当前 \(PitlineDisplayLocalizer.year(selectedYear)) 赛季"))

            StandingsModeSegmentedControl(selectedMode: $selectedMode)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(verbatim: "切换榜单类型，当前 \(selectedMode.segmentTitle)"))
        }
        .padding(.vertical, 2)
    }
}

private struct StandingsGlassTrigger: View {
    var title: String

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Text(verbatim: title)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .layoutPriority(1)

            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .center)
        .contentShape(Capsule())
        .standingsGlassCapsule()
    }
}

private struct StandingsModeSegmentedControl: View {
    @Binding var selectedMode: StandingsBattleMode

    var body: some View {
        HStack(spacing: 2) {
            ForEach(StandingsBattleMode.allCases, id: \.self) { mode in
                Button {
                    select(mode)
                } label: {
                    Text(mode.segmentTitle)
                        .font(PTFont.caption)
                        .foregroundStyle(mode == selectedMode ? .white : PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(
                            Capsule()
                                .fill(mode == selectedMode ? PTColor.primary : .clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .standingsGlassCapsule()
    }

    private func select(_ mode: StandingsBattleMode) {
        guard mode != selectedMode else { return }
        withAnimation(Motion.smooth) {
            selectedMode = mode
        }
    }
}

private extension View {
    @ViewBuilder
    func standingsGlassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(PTColor.primary.opacity(0.07))
                        .interactive(),
                    in: .rect(cornerRadius: PTRadius.pill)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.46), lineWidth: 0.6)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.46), lineWidth: 0.6)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
                .elevation(1)
        }
    }
}

struct StandingsLeaderHeroCard: View {
    var leader: StandingsLeader
    var mode: StandingsBattleMode
    var onOpen: () -> Void

    private var teamColor: Color {
        Color(hexString: leader.team.color) ?? PTColor.primary
    }

    private var leadText: String {
        guard let delta = leader.deltaToSecond else { return "领先待定" }
        return delta == 0 ? "并列榜首" : "领先 P2 \(delta) 分"
    }

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: PTSpacing.lg) {
                HStack(alignment: .top, spacing: PTSpacing.sm) {
                    VStack(alignment: .leading, spacing: PTSpacing.xs) {
                        HStack(spacing: PTSpacing.xs) {
                            Text(mode == .drivers ? "冠军态势" : "车队态势")
                                .font(PTFont.caption)
                                .foregroundStyle(PTColor.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(PTColor.primarySoft.opacity(0.54), in: Capsule())

                            Text(leader.rankLabel)
                                .font(PTFont.caption.monospacedDigit())
                                .foregroundStyle(PTColor.textSecondary)
                        }

                        Text(leader.title)
                            .font(PTFont.heroTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)

                        Text(leader.subtitle)
                            .font(PTFont.footnote)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(2)
                    }
                    .layoutPriority(1)

                    Spacer(minLength: PTSpacing.xs)

                    ZStack {
                        leaderVisual
                            .frame(width: 108, height: 108)

                        Image(systemName: "crown.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(PTColor.primary, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .offset(x: 44, y: -35)
                            .accessibilityHidden(true)
                    }
                    .frame(width: 128, height: 114)
                }

                HStack(alignment: .lastTextBaseline, spacing: PTSpacing.xs) {
                    Text("\(leader.points)")
                        .font(.system(size: 42, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text("分")
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textSecondary)
                    Spacer(minLength: PTSpacing.sm)
                    StandingsLeaderLeadPill(text: leadText)
                }

                HStack(spacing: PTSpacing.xs) {
                    StandingsLeaderStatPill(title: "胜场", value: "\(leader.wins)")
                    StandingsLeaderStatPill(title: "领奖台", value: "\(leader.podiums)")
                    StandingsLeaderStatPill(title: "积分优势", value: leader.deltaToSecond.map { "+\($0)" } ?? "--")
                }
            }
            .padding(PTSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                teamColor.opacity(0.12),
                                PTColor.primarySoft.opacity(0.16),
                                PTColor.background
                            ],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                    .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
            )
            .elevation(2)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(leader.title)，\(leader.rankLabel)，\(leader.points) 分，\(leadText)，\(leader.wins) 胜，\(leader.podiums) 次领奖台")
    }

    @ViewBuilder
    private var leaderVisual: some View {
        switch leader.kind {
        case .driver:
            DriverAsset(team: leader.team, driver: leader.drivers.first, size: .large)
        case .team:
            TeamAsset(team: leader.team, size: .large)
        }
    }
}

private struct StandingsLeaderLeadPill: View {
    var text: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 11, weight: .bold))
                .accessibilityHidden(true)
            Text(text)
                .font(PTFont.caption.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .foregroundStyle(PTColor.primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(PTColor.primarySoft.opacity(0.58), in: Capsule())
    }
}

private struct StandingsLeaderStatPill: View {
    var title: String
    var value: String

    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(PTFont.label)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, PTSpacing.xs)
        .background(PTColor.background.opacity(0.72), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
        )
        .accessibilityElement(children: .combine)
    }
}

struct StandingsTopThreeCard: View {
    var title: String
    var entries: [StandingsTopEntry]
    var onOpen: (StandingsTopEntry) -> Void

    var body: some View {
        StandingsCard(title: title, meta: isConstructorPodium ? "车队领奖台" : "真实领奖台") {
            if isConstructorPodium {
                StandingsConstructorPodiumView(entries: podiumOrder, onSelect: onOpen)
            } else {
                PitlinePodiumView(items: podiumItems, style: .card) { item in
                    if let entry = entries.first(where: { $0.rank == item.position }) {
                        onOpen(entry)
                    }
                }
            }
        }
    }

    private var isConstructorPodium: Bool {
        !entries.isEmpty && entries.allSatisfy { $0.kind == .team }
    }

    private var podiumItems: [PodiumDisplayItem] {
        podiumOrder.map { entry in
            PodiumDisplayItem(
                position: entry.rank,
                code: entry.code,
                name: entry.title,
                points: "\(entry.points) 分",
                driver: entry.driver,
                team: entry.team
            )
        }
    }

    private var podiumOrder: [StandingsTopEntry] {
        let sorted = entries.sorted { $0.rank < $1.rank }
        guard sorted.count >= 3 else { return sorted }
        return [sorted[1], sorted[0], sorted[2]]
    }
}

private struct StandingsConstructorPodiumView: View {
    var entries: [StandingsTopEntry]
    var onSelect: (StandingsTopEntry) -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(entries) { entry in
                Button {
                    onSelect(entry)
                } label: {
                    StandingsConstructorPodiumColumn(entry: entry)
                }
                .buttonStyle(.pressable)
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 16)
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .frame(minHeight: 224, alignment: .bottom)
        .background(
            LinearGradient(
                colors: [
                    PTColor.background.opacity(0.80),
                    PTColor.primarySoft.opacity(0.30),
                    PTColor.background.opacity(0.76)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
        )
        .accessibilityElement(children: .contain)
    }
}

private struct StandingsConstructorPodiumColumn: View {
    var entry: StandingsTopEntry

    private var isLeader: Bool { entry.rank == 1 }
    private var teamColor: Color { Color(hexString: entry.team.color) ?? PTColor.primary }
    private var accentColor: Color {
        switch entry.rank {
        case 1: return PTColor.amber
        case 2: return PTColor.textSecondary
        case 3: return PTColor.orange
        default: return PTColor.textTertiary
        }
    }

    var body: some View {
        VStack(spacing: isLeader ? 8 : 7) {
            rankMark

            teamMark

            VStack(spacing: 2) {
                Text(entry.code)
                    .font(.system(size: isLeader ? 24 : 21, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .monospaced()

                Text(entry.title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.66)

                Text("\(entry.points) 分")
                    .font(.system(size: isLeader ? 17 : 15, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(isLeader ? PTColor.primary : PTColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(minHeight: 58, alignment: .top)

            podiumBase
        }
        .frame(minHeight: isLeader ? 194 : 168, alignment: .bottom)
        .contentShape(RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.title)，P\(entry.rank)，\(entry.points) 分")
    }

    @ViewBuilder
    private var rankMark: some View {
        if isLeader {
            ChampionCrest(size: 35)
                .padding(.bottom, -2)
        } else {
            Text("P\(entry.rank)")
                .font(.system(size: 16, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(accentColor)
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(accentColor.opacity(0.10), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(accentColor.opacity(0.18), lineWidth: 0.8)
                )
        }
    }

    private var teamMark: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            teamColor.opacity(isLeader ? 0.18 : 0.10),
                            PTColor.background.opacity(0.82)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(accentColor.opacity(isLeader ? 0.20 : 0.10), lineWidth: 0.8)
                )

            TeamAsset(team: entry.team, size: isLeader ? .medium : .small)
        }
        .frame(width: isLeader ? 78 : 62, height: isLeader ? 78 : 62)
        .shadow(color: teamColor.opacity(isLeader ? 0.16 : 0.08), radius: isLeader ? 10 : 5, y: 4)
    }

    private var podiumBase: some View {
        HStack(spacing: 5) {
            if isLeader {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 12, weight: .black))
                    .accessibilityHidden(true)
            }

            Text("\(entry.rank)")
                .font(.system(size: isLeader ? 21 : 19, weight: .black, design: .rounded).monospacedDigit())
        }
        .foregroundStyle(accentColor)
        .frame(maxWidth: .infinity)
        .frame(height: baseHeight)
        .background(baseGradient, in: UnevenRoundedRectangle(
            topLeadingRadius: 12,
            bottomLeadingRadius: 9,
            bottomTrailingRadius: 9,
            topTrailingRadius: 12,
            style: .continuous
        ))
        .overlay(
            UnevenRoundedRectangle(
                topLeadingRadius: 12,
                bottomLeadingRadius: 9,
                bottomTrailingRadius: 9,
                topTrailingRadius: 12,
                style: .continuous
            )
            .strokeBorder(accentColor.opacity(isLeader ? 0.18 : 0.10), lineWidth: 0.8)
        )
        .shadow(color: accentColor.opacity(isLeader ? 0.14 : 0.05), radius: isLeader ? 9 : 4, y: 4)
    }

    private var baseHeight: CGFloat {
        switch entry.rank {
        case 1: return 58
        case 2: return 46
        case 3: return 42
        default: return 34
        }
    }

    private var baseGradient: LinearGradient {
        switch entry.rank {
        case 1:
            return LinearGradient(
                colors: [PTColor.primarySoft.opacity(0.92), PTColor.amber.opacity(0.12)],
                startPoint: .top,
                endPoint: .bottom
            )
        case 2:
            return LinearGradient(
                colors: [PTColor.controlFill.opacity(0.86), PTColor.controlFill.opacity(0.62)],
                startPoint: .top,
                endPoint: .bottom
            )
        case 3:
            return LinearGradient(
                colors: [PTColor.orange.opacity(0.18), PTColor.orange.opacity(0.08)],
                startPoint: .top,
                endPoint: .bottom
            )
        default:
            return LinearGradient(
                colors: [PTColor.controlFill.opacity(0.66), PTColor.controlFill.opacity(0.42)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}

struct StandingsGapToLeaderCard: View {
    var rows: [StandingsGapRow]
    var onOpen: (StandingsGapRow) -> Void

    private var maxBehind: Int {
        max(rows.map(\.pointsBehind).max() ?? 0, 1)
    }

    var body: some View {
        StandingsCard(title: "距榜首差距", meta: "追赶者分差") {
            VStack(spacing: PTSpacing.sm) {
                ForEach(rows) { row in
                    Button {
                        onOpen(row)
                    } label: {
                        StandingsGapBarRow(row: row, maxBehind: maxBehind)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(row.title)，第 \(row.rank)，落后 \(row.pointsBehind) 分")
                }
            }
        }
    }
}

private struct StandingsGapBarRow: View {
    var row: StandingsGapRow
    var maxBehind: Int

    private var progress: Double {
        let adjustedMax = Double(maxBehind + 12)
        return max(0.18, 1 - (Double(row.pointsBehind) / adjustedMax))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: PTSpacing.sm) {
                Text("P\(row.rank)")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 34, alignment: .leading)

                Text(row.title)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Spacer(minLength: PTSpacing.sm)

                Text("\(row.points) 分 · -\(row.pointsBehind)")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(PTColor.primarySoft.opacity(0.42))
                    Capsule()
                        .fill(PTColor.primary)
                        .frame(width: max(18, proxy.size.width * progress))
                }
            }
            .frame(height: 7)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 10)
        .background(PTColor.primarySoft.opacity(0.16), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
        )
        .contentShape(RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
    }
}

struct StandingsDriverContributionCard: View {
    var contribution: StandingsTeamContribution
    var onOpenDriver: (StandingsContributionDriver) -> Void

    var body: some View {
        StandingsCard(title: "双车手贡献", meta: contribution.team.shortName) {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                HStack(alignment: .center, spacing: PTSpacing.sm) {
                    TeamAsset(team: contribution.team, size: .small)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(contribution.team.name) 积分构成")
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                        Text("\(contribution.totalPoints) 分 · 双车手贡献")
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                    }

                    Spacer(minLength: PTSpacing.sm)

                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(contribution.totalPoints)")
                            .font(.system(size: 22, weight: .black, design: .rounded).monospacedDigit())
                            .foregroundStyle(PTColor.primary)
                        Text("车队分")
                            .font(PTFont.label)
                            .foregroundStyle(PTColor.textTertiary)
                    }
                }

                VStack(spacing: PTSpacing.sm) {
                    ForEach(contribution.drivers) { driver in
                        Button {
                            onOpenDriver(driver)
                        } label: {
                            StandingsContributionRow(driver: driver)
                        }
                        .buttonStyle(.pressable)
                    }
                }

                if contribution.extraPoints > 0 {
                    Text("另有 \(contribution.extraPoints) 分来自赛季替补或历史阵容。")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct StandingsFavoritesCard: View {
    var items: [StandingsFavoriteItem]
    var onOpen: (StandingsFavoriteItem) -> Void

    var body: some View {
        StandingsCard(title: "我的关注", meta: "关注对象") {
            if items.isEmpty {
                Text("当前赛季暂无关注对象。")
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: PTSpacing.sm),
                    GridItem(.flexible(), spacing: PTSpacing.sm)
                ], spacing: PTSpacing.sm) {
                    ForEach(items) { item in
                        Button {
                            onOpen(item)
                        } label: {
                            StandingsFavoriteTile(item: item)
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }
        }
    }
}

struct StandingsFullListCard: View {
    var title: String
    var rows: [StandingsListItem]
    var onOpen: (StandingsListItem) -> Void

    var body: some View {
        StandingsCard(title: title, meta: "\(rows.count) 项") {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    Button {
                        onOpen(row)
                    } label: {
                        StandingsCompactStandingRow(row: row)
                    }
                    .buttonStyle(.pressable)

                    if row.id != rows.last?.id {
                        Divider()
                    }
                }
            }
        }
    }
}

private struct StandingsCard<Content: View>: View {
    var title: String
    var meta: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Spacer(minLength: PTSpacing.sm)
                if let meta {
                    Text(meta)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
            }

            content()
        }
        .padding(PTSpacing.md)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
    }
}

private struct StandingsHeroMetric: View {
    var title: String
    var value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct StandingsHeroDivider: View {
    var body: some View {
        Divider()
            .frame(height: 44)
    }
}

private struct StandingsContributionRow: View {
    var driver: StandingsContributionDriver

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: PTSpacing.sm) {
                DriverAsset(team: driver.team, driver: driver.driver, size: .small)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(driver.name)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.74)
                    Text(driver.code)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: PTSpacing.sm)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(driver.points) 分")
                        .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(Self.percent(driver.share))
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
            }

            ProgressView(value: driver.share)
                .tint(PTColor.primary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 11)
        .background(PTColor.primarySoft.opacity(0.20), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(driver.name)，贡献 \(driver.points) 分，占比 \(Self.percent(driver.share))")
    }

    private static func percent(_ share: Double) -> String {
        "\(Int((share * 100).rounded()))%"
    }
}

private struct StandingsFavoriteTile: View {
    var item: StandingsFavoriteItem

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            HStack(alignment: .top) {
                favoriteVisual
                Spacer(minLength: PTSpacing.xs)
                Image(systemName: "heart.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PTColor.danger)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.74)
                Text(item.meta)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(item.rankLabel)
                    .font(PTFont.statSmall)
                    .foregroundStyle(PTColor.primary)
                Spacer(minLength: PTSpacing.xs)
                Text("\(item.points) 分")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
            }
        }
        .padding(PTSpacing.sm)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .background(PTColor.primarySoft.opacity(0.16), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title)，\(item.meta)，\(item.rankLabel)，\(item.points) 分")
    }

    @ViewBuilder
    private var favoriteVisual: some View {
        if let driver = item.driver {
            DriverAsset(team: item.team, driver: driver, size: .medium)
                .frame(width: 44, height: 44)
        } else {
            TeamAsset(team: item.team, size: .small)
        }
    }
}

private struct StandingsCompactStandingRow: View {
    var row: StandingsListItem

    private var isPodium: Bool {
        row.rank <= 3
    }

    private var isConstructorRow: Bool {
        row.kind == .team
    }

    var body: some View {
        if isConstructorRow {
            StandingsConstructorRankingRow(row: row)
        } else {
            driverRow
        }
    }

    private var driverRow: some View {
        HStack(spacing: PTSpacing.sm) {
            rankView

            TeamAsset(team: row.team, size: .xSmall)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(row.subtitle)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: PTSpacing.sm)

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(row.points) 分")
                    .font(.system(size: isPodium ? 18 : 17, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(isPodium ? PTColor.primary : PTColor.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    trendIcon
                    Text(row.gapText)
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                }
            }
            .frame(width: 72, alignment: .trailing)
        }
        .padding(.horizontal, isPodium ? 10 : 0)
        .padding(.vertical, isPodium ? 12 : 11)
        .background(rowBackground, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.title)，第 \(row.rank)，\(row.points) 分，\(row.gapText)")
    }

    @ViewBuilder
    private var rankView: some View {
        if isPodium {
            Text("P\(row.rank)")
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(row.rank == 1 ? PTColor.amber : PTColor.primary)
                .frame(width: 36, height: 28)
                .background(rankTint, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(rankStroke, lineWidth: 0.7)
                )
        } else {
            Text(String(format: "%02d", row.rank))
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 36, alignment: .leading)
        }
    }

    @ViewBuilder
    private var trendIcon: some View {
        if row.trend > 0 {
            Image(systemName: "arrow.up")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(PTColor.success)
        } else if row.trend < 0 {
            Image(systemName: "arrow.down")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(PTColor.danger)
        }
    }

    private var rowBackground: Color {
        isPodium ? PTColor.primarySoft.opacity(row.rank == 1 ? 0.24 : 0.14) : .clear
    }

    private var rankTint: Color {
        row.rank == 1 ? PTColor.amber.opacity(0.14) : PTColor.primarySoft.opacity(0.54)
    }

    private var rankStroke: Color {
        row.rank == 1 ? PTColor.amber.opacity(0.20) : PTColor.primary.opacity(0.12)
    }
}

private struct StandingsConstructorRankingRow: View {
    var row: StandingsListItem

    private var isPodium: Bool { row.rank <= 3 }
    private var teamColor: Color { Color(hexString: row.team.color) ?? PTColor.primary }
    private var accentColor: Color {
        switch row.rank {
        case 1: return PTColor.amber
        case 2: return PTColor.primary
        case 3: return PTColor.orange
        default: return PTColor.textSecondary
        }
    }

    private var progress: Double {
        if row.gapText == "榜首" { return 1 }
        let gap = Int(row.gapText.replacingOccurrences(of: "-", with: "")) ?? 0
        let leaderPoints = row.points + gap
        guard leaderPoints > 0 else { return 0 }
        return max(0.06, min(1, Double(row.points) / Double(leaderPoints)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                rankBadge

                TeamAsset(team: row.team, size: isPodium ? .small : .xSmall)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(row.title)
                        .font(.system(size: isPodium ? 19 : 18, weight: .bold, design: .default))
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.70)

                    Text(row.subtitle)
                        .font(.system(size: 15, weight: .medium, design: .default))
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                .layoutPriority(1)

                Spacer(minLength: PTSpacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(row.points) 分")
                        .font(.system(size: isPodium ? 22 : 19, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(isPodium ? PTColor.primary : PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)

                    Text(row.gapText)
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(row.rank == 1 ? PTColor.textSecondary : PTColor.textTertiary)
                        .lineLimit(1)
                }
                .frame(width: isPodium ? 78 : 68, alignment: .trailing)
            }

            StandingsConstructorProgressBar(
                progress: progress,
                color: PTColor.primary
            )
        }
        .padding(.horizontal, isPodium ? 12 : 0)
        .padding(.vertical, isPodium ? 12 : 11)
        .background(rowBackground, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay {
            if isPodium {
                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                    .strokeBorder(rowStroke, lineWidth: 0.8)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.title)，第 \(row.rank)，\(row.points) 分，\(row.gapText)")
    }

    @ViewBuilder
    private var rankBadge: some View {
        if isPodium {
            Text("P\(row.rank)")
                .font(.system(size: 15, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(accentColor)
                .frame(width: 44, height: 30)
                .background(rankBackground, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(rankStroke, lineWidth: 0.8)
                )
        } else {
            Text(String(format: "%02d", row.rank))
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 36, alignment: .leading)
        }
    }

    private var rowBackground: Color {
        guard isPodium else { return .clear }
        return PTColor.primarySoft.opacity(row.rank == 1 ? 0.24 : 0.14)
    }

    private var rowStroke: Color {
        row.rank == 1 ? PTColor.amber.opacity(0.16) : PTColor.primary.opacity(0.10)
    }

    private var rankBackground: Color {
        switch row.rank {
        case 1: return PTColor.amber.opacity(0.13)
        case 2: return PTColor.primarySoft.opacity(0.58)
        case 3: return PTColor.orange.opacity(0.12)
        default: return PTColor.controlFill
        }
    }

    private var rankStroke: Color {
        switch row.rank {
        case 1: return PTColor.amber.opacity(0.22)
        case 2: return PTColor.primary.opacity(0.16)
        case 3: return PTColor.orange.opacity(0.18)
        default: return PTColor.line
        }
    }
}

private struct StandingsConstructorProgressBar: View {
    var progress: Double
    var color: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(PTColor.line.opacity(0.52))

                Capsule()
                    .fill(color.opacity(0.88))
                    .frame(width: max(18, proxy.size.width * progress))
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

private struct StandingsMenuItemLabel: View {
    var title: String
    var isSelected: Bool

    var body: some View {
        Text(verbatim: "\(isSelected ? "✓" : " ")  \(title)")
            .font(PTFont.footnoteMedium)
            .foregroundStyle(PTColor.textPrimary)
            .frame(minWidth: 108, alignment: .leading)
    }
}

private struct StandingsTrackLineVisual: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.08, y: h * 0.70))
        path.addCurve(
            to: CGPoint(x: w * 0.82, y: h * 0.28),
            control1: CGPoint(x: w * 0.32, y: h * 0.96),
            control2: CGPoint(x: w * 0.56, y: h * 0.08)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.94, y: h * 0.56),
            control1: CGPoint(x: w * 1.03, y: h * 0.48),
            control2: CGPoint(x: w * 0.88, y: h * 0.80)
        )
        path.addCurve(
            to: CGPoint(x: w * 0.22, y: h * 0.52),
            control1: CGPoint(x: w * 0.72, y: h * 0.18),
            control2: CGPoint(x: w * 0.42, y: h * 0.34)
        )
        return path
    }
}

private struct StandingsTrophyLineVisual: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(PTColor.primary.opacity(0.22), lineWidth: 2)
                .frame(width: 42, height: 34)
                .offset(y: -8)

            Path { path in
                path.move(to: CGPoint(x: 37, y: 32))
                path.addLine(to: CGPoint(x: 37, y: 48))
                path.move(to: CGPoint(x: 23, y: 48))
                path.addLine(to: CGPoint(x: 51, y: 48))
                path.move(to: CGPoint(x: 28, y: 56))
                path.addLine(to: CGPoint(x: 46, y: 56))
            }
            .stroke(PTColor.primary.opacity(0.46), style: StrokeStyle(lineWidth: 2, lineCap: .round))

            StandingsTrackLineVisual()
                .stroke(PTColor.primary.opacity(0.18), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .frame(width: 72, height: 44)
                .offset(y: 8)
        }
    }
}
