import SwiftUI

/// Detail page for a driver — App Store-style identity header + season sections.
struct DriverDetailScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination
    var driverId: String

    var body: some View {
        Group {
            if let driver = store.repository.findDriver(driverId),
               let team = store.repository.findTeam(driver.teamId) {
                content(driver: driver, team: team)
            } else {
                EmptyStateView(title: "车手不存在", message: "当前官方数据快照中没有找到这个车手。")
                    .padding()
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let driver = store.repository.findDriver(driverId) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "PITLINE · \(driver.name) · P\(driver.rank)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享\(driver.name)")
                }
            }
        }
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    @ViewBuilder
    private func content(driver: Driver, team: Team) -> some View {
        let palette = TeamPalette(team: team)

        ScrollView {
            VStack(spacing: PTSpacing.xl) {
                AppDetailHeader(
                    meta: "车手 #\(driver.number) · P\(driver.rank)",
                    title: driver.name,
                    subtitle: "\(driver.latinName)\n\(team.shortName) · \(driver.nationality)",
                    actionTitle: "查看车队",
                    accent: palette.primary,
                    action: { openDestination(.team(team.id)) }
                ) {
                    DriverDetailVisual(driver: driver, team: team)
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                HorizontalStatsStrip(items: [
                    .init(label: "积分", value: "\(driver.points)", footnote: "Points"),
                    .init(label: "排名", value: "P\(driver.rank)", footnote: "Driver"),
                    .init(label: "胜场", value: "\(driver.wins)", footnote: "Wins"),
                    .init(label: "领奖台", value: "\(driver.podiums)", footnote: "Podiums"),
                    .init(label: "杆位", value: "\(driver.poles)", footnote: "Poles"),
                    .init(label: "DNF", value: "\(driver.dnfs)", footnote: "Retirements")
                ])

                DetailSectionCard(title: "赛季走势", meta: "\(store.snapshot.season.year) 赛季") {
                    BarChartView(values: driver.seasonPoints, teamColor: palette.primary)
                        .padding(.vertical, PTSpacing.sm)
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                DetailSectionCard(title: "车手资料") {
                    DetailInfoRow(
                        systemImage: "number",
                        title: "车手代码",
                        subtitle: driver.code,
                        trailing: "#\(driver.number)",
                        accent: palette.primary
                    )
                    Divider().padding(.leading, 50)
                    DetailInfoRow(
                        systemImage: "flag.fill",
                        title: "国籍",
                        subtitle: driver.nationality,
                        trailing: "P\(driver.rank)",
                        accent: palette.primary
                    )
                    Divider().padding(.leading, 50)
                    DetailInfoRow(
                        systemImage: "person.2.fill",
                        title: "所属车队",
                        subtitle: team.name,
                        trailing: team.shortName,
                        accent: palette.primary
                    )
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                DetailSectionCard(title: "近期表现", meta: "近 \(driver.recent.count) 场") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PTSpacing.xs) {
                            ForEach(driver.recent.indices, id: \.self) { index in
                                DriverRecentResult(result: driver.recent[index], index: index)
                            }
                        }
                        .padding(.vertical, PTSpacing.sm)
                    }
                    .scrollClipDisabled()
                }
                .padding(.horizontal, PTSpacing.screenEdge)
            }
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.xl)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }
}

private struct DriverDetailVisual: View {
    var driver: Driver
    var team: Team

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTColor.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )

            DriverAsset(team: team, size: .large)

            Text(driver.code)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(PTColor.primary, in: Capsule())
                .padding(8)
        }
        .frame(width: 112, height: 112)
        .accessibilityLabel("\(driver.name) 头盔")
    }
}

private struct DriverRecentResult: View {
    var result: String
    var index: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("第 \(index + 1) 站")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
            ResultChip(value: result)
        }
        .frame(width: 86, alignment: .leading)
        .padding(PTSpacing.sm)
        .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}

#Preview("Driver Detail") {
    NavigationStack {
        DriverDetailScreen(driverId: "kimi-antonelli")
            .environment(AppStore())
    }
}
