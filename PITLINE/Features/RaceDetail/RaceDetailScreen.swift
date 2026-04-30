import SwiftUI

/// Detail page for a single race — App Store-style identity header + stats + sections.
struct RaceDetailScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openLiveRace) private var openLive
    var raceId: String

    var body: some View {
        Group {
            if let race = store.repository.findRace(raceId) {
                content(for: race)
            } else {
                EmptyStateView(title: "赛站不存在", message: "当前官方数据快照中没有找到这个赛站。")
                    .padding()
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let race = store.repository.findRace(raceId) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "PITLINE · \(race.name) · \(race.dateRange)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享\(race.name)")
                }
            }
        }
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }

    @ViewBuilder
    private func content(for race: Race) -> some View {
        let meta = store.repository.raceStatusMeta(race.status)
        let stats = race.stats.isEmpty ? Self.placeholderStats : race.stats
        let length = stats.first(where: { $0.label == "赛道长度" })
        let laps = stats.first(where: { $0.label == "比赛圈数" })

        ScrollView {
            VStack(spacing: PTSpacing.xl) {
                AppDetailHeader(
                    meta: "第 \(String(format: "%02d", race.round)) 轮 · \(meta.label)",
                    title: race.name,
                    subtitle: "\(race.circuit)\n\(race.city), \(race.country) · \(race.dateRange)",
                    actionTitle: "实时模拟",
                    action: { openLive() }
                ) {
                    RaceDetailVisual(race: race)
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                HorizontalStatsStrip(items: [
                    .init(label: "状态", value: meta.label, footnote: "Race"),
                    .init(label: "轮次", value: "R\(race.round)", footnote: "\(store.snapshot.season.year)"),
                    .init(label: "长度", value: length?.value ?? "--", footnote: length?.unit),
                    .init(label: "圈数", value: laps?.value ?? "--", footnote: "Laps")
                ])

                DetailSectionCard(title: "赛站信息", meta: race.displayTimeReference) {
                    DetailInfoRow(
                        systemImage: "calendar",
                        title: race.dateRange,
                        subtitle: race.displayLocalStart,
                        trailing: meta.label
                    )
                    Divider().padding(.leading, 50)
                    DetailInfoRow(
                        systemImage: "mappin.and.ellipse",
                        title: race.circuit,
                        subtitle: "\(race.city), \(race.country)",
                        trailing: CountryFlag.emoji(for: race.countryFlag)
                    )
                    Divider().padding(.leading, 50)
                    DetailInfoRow(
                        systemImage: "cloud.sun.fill",
                        title: race.weather,
                        subtitle: "比赛周末天气参考",
                        trailing: race.displayTimeReference
                    )
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                DetailSectionCard(title: "比赛周末", meta: "\(race.sessions.count) 场") {
                    if race.sessions.isEmpty {
                        EmptyStateView(
                            title: "周末时间待公布",
                            message: "该赛站已保留官方赛历、赛道与日期，完整 session 时间会在官方页面更新后接入。"
                        )
                    } else {
                        ForEach(race.sessions, id: \.type) { session in
                            RaceSessionDetailRow(session: session)

                            if session.type != race.sessions.last?.type {
                                Divider().padding(.leading, 50)
                            }
                        }
                    }
                }
                .padding(.horizontal, PTSpacing.screenEdge)

                if race.stats.isEmpty {
                    DetailSectionCard(title: "数据说明") {
                        DetailInfoRow(
                            systemImage: "info.circle.fill",
                            title: "赛道统计待补齐",
                            subtitle: "当前赛站暂未补齐官方赛道统计，界面不会回退到旧模拟赛站数据。"
                        )
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }
            }
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.xl)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }

    static let placeholderStats: [RaceStat] = [
        RaceStat(label: "赛道长度", value: "--", unit: "km"),
        RaceStat(label: "首次办赛", value: "--", unit: ""),
        RaceStat(label: "比赛圈数", value: "--", unit: "圈"),
        RaceStat(label: "最快圈速", value: "--", unit: "")
    ]
}

private struct RaceDetailVisual: View {
    var race: Race

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTColor.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )

            CircuitAsset(race: race, size: .medium)
        }
        .frame(width: 112, height: 112)
        .accessibilityLabel("\(race.name) 赛道图")
    }
}

private struct RaceSessionDetailRow: View {
    @Environment(AppStore.self) private var store
    var session: Session

    var body: some View {
        let meta = store.repository.sessionStatusMeta(session.status)

        HStack(spacing: PTSpacing.sm) {
            Text(session.type)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 42, height: 30)
                .background(typeBackground, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(session.name)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(session.displayDate)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: PTSpacing.sm)

            VStack(alignment: .trailing, spacing: 4) {
                Text(session.displayTime)
                    .font(PTFont.mono)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                StatusBadge(label: meta.label, tone: meta.tone)
            }
        }
        .padding(.vertical, 10)
    }

    private var typeBackground: Color {
        switch session.type {
        case "RACE": return PTColor.danger
        case "Q": return PTColor.purple
        case "SPR", "SQ": return PTColor.coral
        default: return PTColor.primary
        }
    }
}

#Preview("Race Detail") {
    NavigationStack {
        RaceDetailScreen(raceId: "miami")
            .environment(AppStore())
    }
}
