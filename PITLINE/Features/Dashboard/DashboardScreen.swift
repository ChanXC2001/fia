import SwiftUI

/// Tab 1 · Today — App Store-style content flow for race-weekend context.
struct DashboardScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openLiveRace) private var openLive
    @Environment(\.openTab) private var openTab
    @Environment(\.openDestination) private var openDestination

    @State private var activeCategory = "today"

    private let categories: [CategoryChipItem] = [
        .init("today", label: "今日", systemImage: "sparkles"),
        .init("race", label: "下一站", systemImage: "flag.checkered"),
        .init("follow", label: "关注", systemImage: "person.crop.circle"),
        .init("live", label: "实时", systemImage: "dot.radiowaves.left.and.right")
    ]

    var body: some View {
        ScrollAwareScreen(tab: .home) {
            VStack(spacing: PTSpacing.lg) {
                CategoryChipStrip(items: categories, selection: $activeCategory)

                if let race = store.nextRace {
                    TodayRaceHero(race: race) {
                        openDestination(.race(race.id))
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                FeaturedRaceShelf(
                    races: featuredRaces,
                    onOpen: { openDestination(.race($0)) }
                )

                StandingsPreview(
                    drivers: Array(store.snapshot.drivers.prefix(5)),
                    teamForDriver: { store.repository.findTeam($0.teamId) },
                    onOpenDriver: { openDestination(.driver($0)) },
                    onOpenStandings: { openTab(.standings) }
                )

                // Phase 3D.1 fix D-3: live-race entry is meaningless in archive
                // seasons — its target race may not exist in the year the user
                // selected, and even if it does, the LiveRace fixture is the
                // current-season mock. Hide entirely in archive mode.
                if store.snapshot.season.phase == "赛季进行中" {
                    LiveRaceEntry {
                        openLive()
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }
            }
        }
    }

    private var featuredRaces: [Race] {
        let upcoming = store.snapshot.races.filter { $0.status == .next || $0.status == .upcoming }
        return Array((upcoming.isEmpty ? store.snapshot.races : upcoming).prefix(6))
    }
}

private struct TodayRaceHero: View {
    @Environment(AppStore.self) private var store

    var race: Race
    var onOpen: () -> Void

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.status)
        let length = race.stats.first(where: { $0.label == "赛道长度" })
        let laps = race.stats.first(where: { $0.label == "比赛圈数" })
        // Phase 3D.1 fix D-1: archive-mode eyebrow copy. The "下一站大奖赛"
        // string only makes sense on the live current season; in archive
        // seasons it contradicts the `已结束` status badge in the footer.
        let isLiveSeason = store.snapshot.season.phase == "赛季进行中"
        let eyebrow = isLiveSeason ? "下一站大奖赛" : "归档赛季首站"

        FeaturedHeroCard(
            eyebrow: eyebrow,
            title: race.name,
            subtitle: race.englishName,
            actionTitle: "查看赛站",
            accent: PTColor.primary,
            action: onOpen
        ) {
            CircuitAsset(race: race, size: .medium)
                .padding(8)
                .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )
        } footer: {
            VStack(spacing: PTSpacing.md) {
                // Phase 2E fix 2E-DT-3: displayLocalStart on its own line so it
                // never shares lineLimit budget with englishName at AX1 sizes.
                Text(race.displayLocalStart)
                    .font(PTFont.cardTitle.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(race.displayLocalStart)

                HStack(spacing: PTSpacing.sm) {
                    StatusBadge(label: meta.label, tone: meta.tone)
                    Text(race.dateRange)
                        .font(PTFont.footnoteMedium.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer()
                }

                CountdownView(fixture: race.countdown, compact: false)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 10) {
                    HeroInfoPill(label: "城市", value: race.city)
                    if let length, let laps {
                        HeroInfoPill(label: "赛道", value: "\(length.value)\(length.unit) · \(laps.value) 圈")
                    }
                }
            }
        }
    }
}

private struct HeroInfoPill: View {
    var label: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            // Phase 2E fix 2E-DT-2: scale before truncating so AX sizes still
            // show meaningful values rather than "Miami Gard…".
            Text(value)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(PTColor.controlFill.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label)，\(value)")
    }
}

private struct FeaturedRaceShelf: View {
    var races: [Race]
    var onOpen: (String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            SectionHeader(title: "精选赛事", meta: "\(races.count) 场")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(races, id: \.id) { race in
                        RaceFeatureCard(race: race) {
                            onOpen(race.id)
                        }
                    }
                }
                .padding(.horizontal, PTSpacing.screenEdge)
                .padding(.bottom, 4)
            }
            .scrollClipDisabled()
        }
    }
}

private struct RaceFeatureCard: View {
    @Environment(AppStore.self) private var store

    var race: Race
    var onOpen: () -> Void

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.status)

        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(CountryFlag.emoji(for: race.countryFlag))
                        .font(.system(size: 24))
                    Spacer()
                    StatusBadge(label: meta.label, tone: meta.tone)
                }

                CircuitAsset(race: race, size: .mini)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 6)

                VStack(alignment: .leading, spacing: 3) {
                    Text(race.name)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(race.displayLocalStart)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
            }
            .padding(PTSpacing.md)
            .frame(width: 220, height: 180, alignment: .leading)
            .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
        .buttonStyle(.pressable)
    }
}

private struct StandingsPreview: View {
    var drivers: [Driver]
    var teamForDriver: (Driver) -> Team?
    var onOpenDriver: (String) -> Void
    var onOpenStandings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SectionHeader(title: "榜单预览", action: "完整榜单", onAction: onOpenStandings)

            VStack(spacing: 0) {
                ForEach(drivers, id: \.id) { driver in
                    if let team = teamForDriver(driver) {
                        StoreListRow(
                            title: driver.name,
                            subtitle: "\(team.shortName) · P\(String(format: "%02d", driver.rank))",
                            meta: "\(driver.wins) 胜 · \(driver.podiums) 次领奖台",
                            trailingTitle: "\(driver.points) 分",
                            trailingStyle: .subtle,
                            action: { onOpenDriver(driver.id) }
                        ) {
                            DriverAsset(team: team, size: .medium)
                        }

                        if driver.id != drivers.last?.id {
                            Divider()
                                .padding(.leading, 86)
                        }
                    }
                }
            }
            .padding(.horizontal, PTSpacing.md)
            .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
            .padding(.horizontal, PTSpacing.screenEdge)
        }
    }
}

private struct LiveRaceEntry: View {
    @Environment(AppStore.self) private var store

    var onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                        .fill(PTColor.danger.opacity(0.12))
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(PTColor.danger)
                }
                .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 3) {
                    Text("实时比赛中心")
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("\(store.snapshot.liveRace.status) · LAP \(store.snapshot.liveRace.lap)/\(store.snapshot.liveRace.totalLaps)")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer()
                CapsuleCTALabel(title: "打开", style: .secondary)
            }
            .padding(PTSpacing.md)
            .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
        .buttonStyle(.pressable)
    }
}

#Preview("Dashboard") {
    DashboardScreen()
        .environment(AppStore())
}
