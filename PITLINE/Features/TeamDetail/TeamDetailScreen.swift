import SwiftUI

/// Detail page for a team — App Store-style identity header + roster sections.
struct TeamDetailScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openTab) private var openTab
    var teamId: String

    var body: some View {
        Group {
            if let team = store.repository.findTeam(teamId) {
                content(team: team)
            } else {
                EmptyStateView(title: "车队不存在", message: "当前官方数据快照中没有找到这个车队。")
                    .padding()
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let team = store.repository.findTeam(teamId) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "PITLINE · \(team.name) · P\(team.rank)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享\(team.name)")
                }
            }
        }
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    @ViewBuilder
    private func content(team: Team) -> some View {
        let palette = TeamPalette(team: team)
        let drivers = store.repository.driversByTeam(team.id)
        let driverCodes = drivers.map(\.code).joined(separator: " / ")

        ScrollView {
            VStack(spacing: PTSpacing.xl) {
                AppDetailHeader(
                    meta: "车队 P\(team.rank)",
                    title: team.name,
                    subtitle: "\(team.country)\n\(driverCodes)",
                    actionTitle: "查看榜单",
                    accent: palette.primary,
                    action: { openTab(.standings) }
                ) {
                    TeamDetailVisual(team: team)
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                HorizontalStatsStrip(items: [
                    .init(label: "排名", value: "P\(team.rank)", footnote: "Constructor"),
                    .init(label: "积分", value: "\(team.points)", footnote: "Points"),
                    .init(label: "胜场", value: "\(team.wins)", footnote: "Wins"),
                    .init(label: "领奖台", value: "\(team.podiums)", footnote: "Podiums"),
                    .init(label: "趋势", value: trendText(team.trend), footnote: "Trend")
                ])

                DetailSectionCard(title: "车手阵容", meta: "\(drivers.count) 位") {
                    ForEach(drivers) { driver in
                        StoreListRow(
                            title: driver.name,
                            subtitle: "\(driver.nationality) · #\(driver.number) · \(driver.code)",
                            meta: "车手榜 P\(driver.rank) · \(driver.points) 分",
                            trailingTitle: "查看",
                            action: { openDestination(.driver(driver.id)) }
                        ) {
                            DriverAsset(team: team, size: .medium)
                        }

                        if driver.id != drivers.last?.id {
                            Divider().padding(.leading, 70)
                        }
                    }
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                DetailSectionCard(title: "车队资料") {
                    DetailInfoRow(
                        systemImage: "flag.fill",
                        title: "注册国家",
                        subtitle: team.country,
                        trailing: team.code,
                        accent: palette.primary
                    )
                    Divider().padding(.leading, 50)
                    DetailInfoRow(
                        systemImage: "person.2.fill",
                        title: "当前阵容",
                        subtitle: drivers.map(\.name).joined(separator: " · "),
                        trailing: driverCodes,
                        accent: palette.primary
                    )
                    Divider().padding(.leading, 50)
                    DetailInfoRow(
                        systemImage: "chart.line.uptrend.xyaxis",
                        title: "排名趋势",
                        subtitle: team.trend == 0 ? "本轮排名保持稳定" : "本轮排名变化 \(trendText(team.trend))",
                        trailing: "P\(team.rank)",
                        accent: palette.primary
                    )
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                DetailSectionCard(title: "近 5 站表现") {
                    HStack(spacing: PTSpacing.xs) {
                        ForEach(team.recent.indices, id: \.self) { index in
                            ResultChip(value: team.recent[index])
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, PTSpacing.md)
                }
                .padding(.horizontal, PTSpacing.screenEdge)
            }
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.xl)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }

    private func trendText(_ value: Int) -> String {
        if value > 0 { return "+\(value)" }
        if value < 0 { return "\(value)" }
        return "持平"
    }
}

private struct TeamDetailVisual: View {
    var team: Team

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            TeamAsset(team: team, size: .large)

            Text(team.code)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(PTColor.primary, in: Capsule())
                .padding(4)
        }
        .frame(width: 112, height: 112)
        .accessibilityLabel(team.name)
    }
}

#Preview("Team Detail") {
    NavigationStack {
        TeamDetailScreen(teamId: "mercedes")
            .environment(AppStore())
    }
}
