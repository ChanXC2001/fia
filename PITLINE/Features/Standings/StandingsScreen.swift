import SwiftUI

/// Tab 3 · Standings — App Store-style ranking page for drivers and teams.
struct StandingsScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination

    enum Mode: String, Hashable { case drivers, teams }
    @State private var mode: Mode = .drivers

    var body: some View {
        ScrollAwareScreen(tab: .standings) {
            VStack(spacing: PTSpacing.lg) {
                HStack {
                    PitlineSegmentedControl(
                        options: [
                            .init(value: Mode.drivers, label: "车手"),
                            .init(value: Mode.teams, label: "车队")
                        ],
                        selection: $mode
                    )
                    .frame(width: 168)

                    Spacer()
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                if mode == .drivers {
                    if let leader = store.snapshot.drivers.first,
                       let team = store.repository.findTeam(leader.teamId) {
                        DriverLeaderFeature(driver: leader, team: team) {
                            openDestination(.driver(leader.id))
                        }
                        .padding(.horizontal, PTSpacing.screenEdge)
                    }

                    DriverRankingList(drivers: store.snapshot.drivers) { driver in
                        openDestination(.driver(driver.id))
                    }
                } else {
                    if let team = store.snapshot.teams.first {
                        TeamLeaderFeature(
                            team: team,
                            drivers: store.repository.driversByTeam(team.id)
                        ) {
                            openDestination(.team(team.id))
                        }
                        .padding(.horizontal, PTSpacing.screenEdge)
                    }

                    TeamRankingList(teams: store.snapshot.teams) { team in
                        openDestination(.team(team.id))
                    }
                }
            }
        }
    }
}

private struct DriverLeaderFeature: View {
    var driver: Driver
    var team: Team
    var onOpen: () -> Void

    var body: some View {
        FeaturedHeroCard(
            eyebrow: "当前领跑者",
            title: driver.name,
            subtitle: "\(team.shortName) · \(driver.nationality)\n车号 \(driver.number) · \(driver.code)",
            actionTitle: "查看车手",
            accent: Color(hexString: team.color) ?? PTColor.primary,
            action: onOpen
        ) {
            DriverAsset(team: team, size: .large)
        } footer: {
            LeaderMetricStrip(items: [
                .init(label: "积分", value: "\(driver.points)", footnote: "P1"),
                .init(label: "胜场", value: "\(driver.wins)", footnote: "Wins"),
                .init(label: "领奖台", value: "\(driver.podiums)", footnote: "Podiums")
            ])
        }
    }
}

private struct TeamLeaderFeature: View {
    var team: Team
    var drivers: [Driver]
    var onOpen: () -> Void

    private var driverCodes: String {
        drivers.map(\.code).joined(separator: " / ")
    }

    var body: some View {
        FeaturedHeroCard(
            eyebrow: "车队领跑者",
            title: team.name,
            subtitle: "\(team.country)\n\(driverCodes)",
            actionTitle: "查看车队",
            accent: Color(hexString: team.color) ?? PTColor.primary,
            action: onOpen
        ) {
            TeamAsset(team: team, size: .large)
        } footer: {
            LeaderMetricStrip(items: [
                .init(label: "积分", value: "\(team.points)", footnote: "P1"),
                .init(label: "胜场", value: "\(team.wins)", footnote: "Wins"),
                .init(label: "领奖台", value: "\(team.podiums)", footnote: "Podiums")
            ])
        }
    }
}

private struct LeaderMetricStrip: View {
    var items: [Item]

    struct Item: Identifiable, Hashable {
        var id: String { label }
        var label: String
        var value: String
        var footnote: String
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                VStack(spacing: 3) {
                    Text(item.label)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                    Text(item.value)
                        .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(item.footnote)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)

                if item.id != items.last?.id {
                    Divider()
                        .frame(height: 42)
                }
            }
        }
        .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
    }
}

private struct DriverRankingList: View {
    @Environment(AppStore.self) private var store
    var drivers: [Driver]
    var onOpen: (Driver) -> Void

    var body: some View {
        RankingCard(title: "车手榜", meta: "\(drivers.count) 位") {
            ForEach(drivers) { driver in
                if let team = store.repository.findTeam(driver.teamId) {
                    StoreListRow(
                        title: driver.name,
                        subtitle: "\(team.shortName) · #\(driver.number) · \(driver.code)",
                        meta: rankingMeta(rank: driver.rank, trend: driver.trend, recent: driver.recent),
                        trailingTitle: "\(driver.points) 分",
                        action: { onOpen(driver) }
                    ) {
                        RankingDriverIcon(driver: driver, team: team)
                    }

                    if driver.id != drivers.last?.id {
                        Divider()
                            .padding(.leading, 70)
                    }
                }
            }
        }
    }

    private func rankingMeta(rank: Int, trend: Int, recent: [String]) -> String {
        let trendText: String
        if trend > 0 {
            trendText = "+\(trend)"
        } else if trend < 0 {
            trendText = "\(trend)"
        } else {
            trendText = "持平"
        }

        let form = recent.prefix(3).joined(separator: " ")
        return "P\(rank) · \(trendText) · \(form)"
    }
}

private struct TeamRankingList: View {
    @Environment(AppStore.self) private var store
    var teams: [Team]
    var onOpen: (Team) -> Void

    var body: some View {
        RankingCard(title: "车队榜", meta: "\(teams.count) 支") {
            ForEach(teams) { team in
                StoreListRow(
                    title: team.name,
                    subtitle: driverCodes(for: team),
                    meta: "P\(team.rank) · \(team.wins) 胜 · \(team.podiums) 台",
                    trailingTitle: "\(team.points) 分",
                    action: { onOpen(team) }
                ) {
                    RankingTeamIcon(team: team)
                }

                if team.id != teams.last?.id {
                    Divider()
                        .padding(.leading, 70)
                }
            }
        }
    }

    private func driverCodes(for team: Team) -> String {
        let drivers = store.repository.driversByTeam(team.id)
        return drivers.map(\.code).joined(separator: " / ")
    }
}

private struct RankingCard<Content: View>: View {
    var title: String
    var meta: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: title, meta: meta)

            VStack(spacing: 0) {
                content()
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

private struct RankingDriverIcon: View {
    var driver: Driver
    var team: Team

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .fill(PTColor.controlFill)
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )

            DriverAsset(team: team, size: .small)

            Text("\(driver.rank)")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(PTColor.primary, in: Capsule())
                .padding(5)
        }
    }
}

private struct RankingTeamIcon: View {
    var team: Team

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TeamAsset(team: team, size: .medium)

            Text("\(team.rank)")
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(PTColor.primary, in: Capsule())
                .padding(3)
        }
    }
}

#Preview("Standings") {
    StandingsScreen()
        .environment(AppStore())
}
