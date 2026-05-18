import SwiftUI

struct ScheduleTimelineList: View {
    var season: ScheduleSeasonData
    var status: ScheduleTimelineStatus
    var onOpenRace: (ScheduleRaceCardData) -> Void
    var onRemind: (ScheduleRaceCardData) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.lg) {
            let groups = raceGroups
            if groups.isEmpty {
                ScheduleEmptyStatusCard(
                    title: emptyTitle,
                    message: emptyMessage
                )
            } else {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: PTSpacing.sm) {
                        ScheduleTimelineSectionHeader(
                            title: group.title
                        )

                        VStack(spacing: 0) {
                            ForEach(Array(group.races.enumerated()), id: \.element.id) { index, race in
                                ScheduleRaceCard(
                                    race: race,
                                    onOpen: { onOpenRace(race) },
                                    onRemind: { onRemind(race) }
                                )

                                if index < group.races.count - 1 {
                                    Divider()
                                        .padding(.leading, 68)
                                }
                            }
                        }
                        .homeCardSurface(fill: PTColor.background)
                    }
                }
            }
        }
    }

    private var raceGroups: [ScheduleRaceGroup] {
        switch status {
        case .all:
            let completed = sortedRaces(season.races.filter { $0.status == .completed }, newestFirst: true)
            let upcoming = sortedRaces(season.races.filter { $0.status == .upcoming }, newestFirst: false)
            return [
                ScheduleRaceGroup(title: "已结束", races: completed),
                ScheduleRaceGroup(title: "即将到来", races: upcoming)
            ].filter { !$0.races.isEmpty }
        case .upcoming:
            let races = sortedRaces(
                season.races.filter { $0.status == .next || $0.status == .upcoming },
                newestFirst: false
            )
            return races.isEmpty ? [] : [ScheduleRaceGroup(title: "即将到来", races: races)]
        case .completed:
            let races = sortedRaces(season.races.filter { $0.status == .completed }, newestFirst: true)
            return races.isEmpty ? [] : [ScheduleRaceGroup(title: "已结束", races: races)]
        case .live:
            let races = season.races.filter { $0.status == .live }
            return races.isEmpty ? [] : [ScheduleRaceGroup(title: "进行中", races: races)]
        }
    }

    private func sortedRaces(_ races: [ScheduleRaceCardData], newestFirst: Bool) -> [ScheduleRaceCardData] {
        races.sorted { newestFirst ? $0.round > $1.round : $0.round < $1.round }
    }

    private var emptyTitle: String {
        switch status {
        case .live: return "当前暂无进行中比赛"
        case .upcoming: return "暂无即将到来比赛"
        case .completed: return "暂无已结束比赛"
        case .all: return "暂无赛程"
        }
    }

    private var emptyMessage: String {
        switch status {
        case .live:
            return "比赛周时这里会出现正在进行的 session。"
        default:
            return "切换年份或筛选器查看其他赛程状态。"
        }
    }
}

private struct ScheduleRaceGroup: Identifiable {
    var id: String { title }
    var title: String
    var races: [ScheduleRaceCardData]
}

private struct ScheduleTimelineSectionHeader: View {
    var title: String

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Text(title)
                .font(PTFont.sectionTitle)
                .foregroundStyle(PTColor.textPrimary)

            Spacer()
        }
    }
}

private struct ScheduleRaceCard: View {
    var race: ScheduleRaceCardData
    var onOpen: () -> Void
    var onRemind: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: PTSpacing.sm) {
            ScheduleRaceTrackThumb(race: race.race)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(CountryFlag.emoji(for: race.countryCode))
                        .font(.system(size: 16))
                    Text(race.chineseName)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                Text(race.circuitDisplayName)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.64)

                HStack(spacing: 7) {
                    Text(race.roundLabel)
                    Text(race.dateRange)
                    if !race.chips.isEmpty {
                        ForEach(race.chips, id: \.self) { chip in
                            ScheduleSmallChip(title: chip, systemImage: "bolt.fill", accent: PTColor.primary)
                        }
                    }
                }
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.60)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 6)

            trailingContent
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 15)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var trailingContent: some View {
        if race.status == .completed {
            ScheduleResultSummary(items: race.podium)
        } else {
            ScheduleReminderSummary(status: race.status, onRemind: onRemind)
        }
    }

}

private struct ScheduleRaceTrackThumb: View {
    var race: Race

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTColor.primarySoft.opacity(0.18))

            CircuitAsset(race: race, size: .mini, showsFlag: false)
                .scaleEffect(0.92)
        }
        .frame(width: 58, height: 52)
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
        )
        .accessibilityHidden(true)
    }
}

private struct ScheduleResultSummary: View {
    var items: [SchedulePodiumItem]

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            podiumStep(position: "P2")
            podiumStep(position: "P1")
            podiumStep(position: "P3")
        }
        .frame(width: 112, height: 60, alignment: .bottomTrailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正赛领奖台，\(items.map { "\($0.position) \($0.code)" }.joined(separator: "，"))")
    }

    private func podiumStep(position: String) -> some View {
        let item = podiumItem(position)
        let metrics = ScheduleInlinePodiumMetrics(position: position)

        return VStack(spacing: 2) {
            Text(item?.code ?? "--")
                .font(metrics.codeFont)
                .foregroundStyle(metrics.codeColor)
                .lineLimit(1)
                .minimumScaleFactor(0.70)
                .monospaced()

            ZStack(alignment: .bottom) {
                UnevenRoundedRectangle(
                    topLeadingRadius: metrics.topRadius,
                    bottomLeadingRadius: metrics.bottomRadius,
                    bottomTrailingRadius: metrics.bottomRadius,
                    topTrailingRadius: metrics.topRadius,
                    style: .continuous
                )
                .fill(metrics.fill)
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: metrics.topRadius,
                        bottomLeadingRadius: metrics.bottomRadius,
                        bottomTrailingRadius: metrics.bottomRadius,
                        topTrailingRadius: metrics.topRadius,
                        style: .continuous
                    )
                    .strokeBorder(metrics.stroke, lineWidth: 0.7)
                )
                .shadow(color: metrics.shadow, radius: metrics.shadowRadius, y: metrics.shadowY)

                HStack(spacing: 2) {
                    if position == "P1" {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 9, weight: .black))
                    }
                    Text(position.dropFirst())
                        .font(metrics.rankFont)
                        .monospacedDigit()
                }
                .foregroundStyle(metrics.rankColor)
                .padding(.bottom, 5)
            }
            .frame(width: metrics.width, height: metrics.baseHeight)
        }
        .frame(width: metrics.width, height: 60, alignment: .bottom)
    }

    private func podiumItem(_ position: String) -> SchedulePodiumItem? {
        items.first { $0.position == position }
    }
}

private struct ScheduleInlinePodiumMetrics {
    var position: String

    var isWinner: Bool { position == "P1" }

    var width: CGFloat {
        isWinner ? 38 : 32
    }

    var baseHeight: CGFloat {
        switch position {
        case "P1": return 37
        case "P2": return 28
        default: return 24
        }
    }

    var topRadius: CGFloat {
        isWinner ? 9 : 8
    }

    var bottomRadius: CGFloat {
        6
    }

    var codeFont: Font {
        .system(size: isWinner ? 15 : 12.5, weight: isWinner ? .black : .heavy, design: .rounded)
    }

    var rankFont: Font {
        .system(size: isWinner ? 13 : 11, weight: .black, design: .rounded)
    }

    var codeColor: Color {
        isWinner ? PTColor.textPrimary : PTColor.textSecondary
    }

    var rankColor: Color {
        isWinner ? PTColor.primaryStrong : PTColor.textSecondary
    }

    var fill: Color {
        switch position {
        case "P1": return PTColor.primarySoft.opacity(0.92)
        case "P2": return PTColor.controlFill.opacity(0.80)
        default: return PTColor.orange.opacity(0.14)
        }
    }

    var stroke: Color {
        switch position {
        case "P1": return PTColor.primary.opacity(0.18)
        case "P2": return PTColor.textSecondary.opacity(0.10)
        default: return PTColor.orange.opacity(0.16)
        }
    }

    var shadow: Color {
        isWinner ? PTColor.primary.opacity(0.12) : Color.black.opacity(0.03)
    }

    var shadowRadius: CGFloat {
        isWinner ? 6 : 3
    }

    var shadowY: CGFloat {
        isWinner ? 3 : 2
    }
}

private struct ScheduleReminderSummary: View {
    var status: ScheduleRaceStatus
    var onRemind: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 9) {
            Text(status.label)
                .font(PTFont.label)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)

            Button(action: onRemind) {
                Image(systemName: "bell")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 40, height: 34)
                    .background(PTColor.primarySoft.opacity(0.54), in: Capsule())
            }
            .buttonStyle(.pressable)
        }
    }
}

private struct ScheduleSmallChip: View {
    var title: String
    var systemImage: String
    var accent: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 8, weight: .bold))
            Text(title)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .foregroundStyle(accent)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(accent.opacity(0.10), in: Capsule())
    }
}

private struct ScheduleInlineStatusBadge: View {
    var label: String
    var tone: String

    var body: some View {
        Text(label)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(background, in: Capsule())
    }

    private var background: Color {
        switch tone {
        case "done": return PTColor.success.opacity(0.14)
        case "blue": return PTColor.primary.opacity(0.12)
        case "live", "red": return PTColor.danger.opacity(0.12)
        default: return Color.white.opacity(0.72)
        }
    }

    private var foreground: Color {
        switch tone {
        case "done": return PTColor.success
        case "blue": return PTColor.primary
        case "live", "red": return PTColor.danger
        default: return PTColor.textSecondary
        }
    }
}
