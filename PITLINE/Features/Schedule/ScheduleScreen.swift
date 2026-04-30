import SwiftUI

/// Tab 2 · Schedule — App Store-style category flow for the season calendar.
struct ScheduleScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination
    @State private var activeFilter = "all"

    private let filters: [CategoryChipItem] = [
        .init("all", label: "全部", systemImage: "calendar"),
        .init("next", label: "下一站", systemImage: "flag.checkered"),
        .init("upcoming", label: "未开始", systemImage: "clock"),
        .init("done", label: "已结束", systemImage: "checkmark.circle")
    ]

    private var filteredRaces: [Race] {
        switch activeFilter {
        case "next":
            return store.snapshot.races.filter { $0.status == .next }
        case "upcoming":
            return store.snapshot.races.filter { $0.status == .upcoming }
        case "done":
            return store.snapshot.races.filter { $0.status == .done }
        default:
            return store.snapshot.races
        }
    }

    var body: some View {
        ScrollAwareScreen(tab: .schedule) {
            VStack(spacing: PTSpacing.lg) {
                CategoryChipStrip(items: filters, selection: $activeFilter)

                if let race = store.nextRace {
                    ScheduleFeaturedRace(race: race) {
                        openDestination(.race(race.id))
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                SeasonRaceList(
                    year: store.snapshot.season.year,
                    races: filteredRaces
                ) { race in
                    openDestination(.race(race.id))
                }
            }
        }
    }
}

private struct ScheduleFeaturedRace: View {
    @Environment(AppStore.self) private var store
    var race: Race
    var onOpen: () -> Void

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.status)
        let length = race.stats.first(where: { $0.label == "赛道长度" })
        let laps = race.stats.first(where: { $0.label == "比赛圈数" })

        FeaturedHeroCard(
            eyebrow: "下一站大奖赛",
            title: race.name,
            subtitle: "\(race.englishName)\n\(race.city), \(race.country)",
            actionTitle: "查看赛站",
            action: onOpen
        ) {
            CircuitAsset(race: race, size: .medium)
        } footer: {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                HStack(spacing: PTSpacing.xs) {
                    StatusBadge(label: meta.label, tone: meta.tone)
                    Text(race.dateRange)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }

                CountdownView(fixture: race.countdown, compact: false)
                    .frame(maxWidth: .infinity)

                HStack(spacing: PTSpacing.xs) {
                    ScheduleInfoPill(
                        icon: "clock.fill",
                        label: "正赛",
                        value: race.displayLocalStart
                    )
                    if let length, let laps {
                        ScheduleInfoPill(
                            icon: "point.topleft.down.curvedto.point.bottomright.up",
                            label: "赛道",
                            value: "\(length.value)\(length.unit) · \(laps.value) 圈"
                        )
                    }
                }
            }
        }
    }
}

private struct ScheduleInfoPill: View {
    var icon: String
    var label: String
    var value: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(PTColor.primary)
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                Text(value)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
    }
}

private struct SeasonRaceList: View {
    var year: Int
    var races: [Race]
    var onOpen: (Race) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: "\(year) 赛季赛程", meta: "\(races.count) 站")

            if races.isEmpty {
                EmptyStateView(
                    title: "暂无比赛",
                    message: "切换分类查看其他赛程。"
                )
                .padding(.horizontal, PTSpacing.screenEdge)
            } else {
                VStack(spacing: 0) {
                    ForEach(races) { race in
                        ScheduleRaceListRow(race: race) {
                            onOpen(race)
                        }

                        if race.id != races.last?.id {
                            Divider()
                                .padding(.leading, 82)
                        }
                    }
                }
                .padding(.horizontal, PTSpacing.md)
                .background(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .fill(PTColor.surfaceElevated)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )
                .elevation(1)
                .padding(.horizontal, PTSpacing.screenEdge)
            }
        }
    }
}

private struct ScheduleRaceListRow: View {
    @Environment(AppStore.self) private var store
    var race: Race
    var onOpen: () -> Void

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.status)

        Button(action: onOpen) {
            HStack(spacing: PTSpacing.sm) {
                ScheduleDateTile(race: race)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(CountryFlag.emoji(for: race.countryFlag))
                            .font(.system(size: 16))
                        Text(race.name)
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                    }

                    Text("\(race.circuit) · \(race.city)")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Text("Round \(race.round)")
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textTertiary)
                        Text(race.displayLocalStart)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textTertiary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: PTSpacing.xs)

                VStack(alignment: .trailing, spacing: 6) {
                    StatusBadge(label: meta.label, tone: meta.tone)
                    CapsuleCTALabel(title: "查看", style: .secondary)
                }
            }
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

private struct ScheduleDateTile: View {
    var race: Race

    var body: some View {
        VStack(spacing: 2) {
            Text("R\(race.round)")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.primary)
            Text(race.dateRange.replacingOccurrences(of: " - ", with: "\n"))
                .font(.system(.caption, design: .rounded).weight(.bold).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
        .frame(width: 62, height: 62)
        .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}

#Preview("Schedule") {
    ScheduleScreen()
        .environment(AppStore())
}
