import SwiftUI

/// Team profile center: identity poster, current form, career record, history, roster contribution, and related routes.
struct TeamDetailScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openTab) private var openTab
    @State private var detailData: TeamDetailData?
    @State private var didLoad = false

    var teamId: String

    private var loadKey: String {
        "\(teamId)-\(store.selectedSeason)"
    }

    var body: some View {
        Group {
            if let detailData {
                TeamDetailContent(
                    data: detailData,
                    onOpenDriver: { openDestination(.driver($0)) },
                    onOpenRelated: openRelatedEntry
                )
            } else {
                EmptyStateView(
                    title: didLoad ? "车队不存在" : "正在加载车队档案",
                    message: didLoad ? "当前数据快照中没有找到这支车队。" : "正在整理赛季、阵容与历史数据。"
                )
                .padding(PTSpacing.screenEdge)
                .pitlineBackground()
            }
        }
        .navigationTitle("车队详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let detailData {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "PITLINE · \(detailData.displayName) · \(detailData.currentSeason.positionLabel)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享\(detailData.displayName)")
                }
            }
        }
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .task(id: loadKey) {
            loadDetailData()
        }
    }

    @MainActor
    private func loadDetailData() {
        detailData = TeamDetailData.make(
            teamId: teamId,
            repository: store.repository,
            season: store.snapshot.season
        )
        didLoad = true
    }

    private func openRelatedEntry(_ kind: TeamDetailRelatedEntry.Kind) {
        guard let detailData else { return }
        switch kind {
        case .schedule:
            openTab(.schedule)
        case .season:
            openDestination(.seasonOverview(year: detailData.season.year))
        }
    }
}

private struct TeamDetailContent: View {
    var data: TeamDetailData
    var onOpenDriver: (String) -> Void
    var onOpenRelated: (TeamDetailRelatedEntry.Kind) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: PTSpacing.lg) {
                TeamProfileHeroCard(data: data)
                TeamCurrentSeasonCard(data: data)
                TeamRosterContributionCard(data: data, onOpenDriver: onOpenDriver)
                TeamHistoryTrajectoryCard(
                    history: data.history,
                    career: data.career,
                    dataCoverage: data.dataCoverage
                )
                TeamHistoryRecentFormCard(
                    history: data.history,
                    rows: data.seasonRows
                )
                TeamIdentityCard(rows: data.identityRows)
                TeamRelatedEntriesCard(entries: data.relatedEntries, onOpen: onOpenRelated)
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.safeBottom + 112)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }
}

private struct TeamProfileHeroCard: View {
    var data: TeamDetailData

    private var palette: TeamPalette {
        TeamPalette(team: data.team)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            TeamPosterBackdrop(code: data.team.code, palette: palette)

            VStack(alignment: .leading, spacing: PTSpacing.md) {
                HStack(alignment: .top, spacing: PTSpacing.md) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Text("车队档案")
                                .font(PTFont.caption)
                                .foregroundStyle(palette.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .teamDetailGlassCapsule(tint: palette.primary.opacity(0.10))
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(data.team.shortName.uppercased())
                                .font(.system(size: 34, weight: .black, design: .rounded))
                                .foregroundStyle(PTColor.textPrimary)
                                .lineLimit(2)
                                .minimumScaleFactor(0.62)

                            Text(data.displayName)
                                .font(.system(.title3, design: .rounded).weight(.bold))
                                .foregroundStyle(PTColor.textSecondary)
                                .lineLimit(1)
                        }

                        HStack(spacing: 8) {
                            TeamDetailBadge(text: data.team.code, systemImage: "number", tint: palette.primary)
                            TeamDetailBadge(text: data.countryName, systemImage: "flag.fill", tint: palette.primary)
                        }

                        TeamHeroFactLine(data: data, tint: palette.primary)
                            .padding(.top, 2)
                    }

                    Spacer(minLength: 0)

                    TeamPosterVisual(team: data.team)
                        .frame(width: 112, height: 116)
                }
            }
            .padding(PTSpacing.md)
        }
        .background(PTMaterial.card, in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .background(PTColor.surfaceElevated.opacity(0.70), in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .specularRim(cornerRadius: PTRadius.hero)
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(palette.primary.opacity(0.18), lineWidth: 0.9)
        )
        .elevation(2)
    }
}

private struct TeamHeroFactLine: View {
    var data: TeamDetailData
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let base = data.profile.baseLocation {
                TeamHeroInlineFact(systemImage: "mappin.and.ellipse", text: base, tint: tint)
            }
            if let principal = data.profile.teamPrincipal {
                TeamHeroInlineFact(systemImage: "person.crop.circle.badge.checkmark", text: principal, tint: tint)
            }
        }
    }
}

private struct TeamHeroInlineFact: View {
    var systemImage: String
    var text: String
    var tint: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 18, height: 18)
            Text(text)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
    }
}

private struct TeamPosterBackdrop: View {
    var code: String
    var palette: TeamPalette

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    palette.primary.opacity(0.055),
                    PTColor.primarySoft.opacity(0.28),
                    PTColor.surfaceElevated.opacity(0.72)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Text(code)
                .font(.system(size: 92, weight: .black, design: .rounded))
                .foregroundStyle(palette.primary.opacity(0.022))
                .tracking(2)
                .offset(x: 48, y: -30)

            TeamSpeedLines()
                .stroke(palette.primary.opacity(0.035), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                .padding(.horizontal, 18)
        }
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
    }
}

private struct TeamPosterVisual: View {
    var team: Team

    private var palette: TeamPalette {
        TeamPalette(team: team)
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Circle()
                .fill(palette.primary.opacity(0.12))
                .overlay(Circle().strokeBorder(palette.primary.opacity(0.18), lineWidth: 1))

            TeamAsset(team: team, size: .large)
                .padding(18)
                .background(PTColor.surfaceElevated.opacity(0.68), in: Circle())

            Text(team.code)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(palette.primary, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.55), lineWidth: 0.8))
                .offset(x: 2, y: -12)
        }
        .accessibilityLabel(team.name)
    }
}

private struct TeamSpeedLines: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let rows: [CGFloat] = [0.26, 0.48, 0.70, 0.88]
        for row in rows {
            let y = rect.minY + rect.height * row
            path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: y))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.14, y: y - rect.height * 0.04))
        }
        return path
    }
}

private struct TeamCurrentSeasonCard: View {
    var data: TeamDetailData

    private var items: [TeamStatListItem] {
        [
            .init(title: "胜场", subtitle: "分站冠军", value: "\(data.currentSeason.wins) 胜", systemImage: "trophy.fill"),
            .init(title: "领奖台", subtitle: "前三完赛", value: "\(data.currentSeason.podiums) 次", systemImage: "medal.fill"),
            .init(title: "杆位", subtitle: "排位第一", value: "\(data.currentSeason.poles) 次", systemImage: "flag.checkered"),
            .init(title: "最快圈", subtitle: "正赛统计", value: "\(data.currentSeason.fastestLaps) 次", systemImage: "stopwatch.fill")
        ]
    }

    var body: some View {
        let accent = PTColor.primary
        TeamDetailCard {
            TeamSectionHeader(
                title: "\(data.season.year) 赛季战况",
                meta: "当前赛季",
                systemImage: "chart.line.uptrend.xyaxis"
            )
            TeamSeasonScorePanel(data: data, tint: accent)
            if let comparison = data.seasonComparison {
                TeamSeasonComparisonMeter(
                    teamPoints: data.currentStanding.points,
                    comparison: comparison,
                    tint: accent
                )
            }
            TeamSeasonMetricGrid(items: items, tint: accent)
        }
    }
}

private struct TeamSeasonScorePanel: View {
    var data: TeamDetailData
    var tint: Color

    var body: some View {
        HStack(alignment: .center, spacing: PTSpacing.md) {
            VStack(alignment: .leading, spacing: 8) {
                Text("当前席位")
                    .font(.system(.subheadline, design: .rounded).weight(.black))
                    .foregroundStyle(PTColor.textSecondary)
                Text(data.currentSeason.positionLabel)
                    .font(.system(size: 48, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .monospacedDigit()
                Text("车队榜 · \(data.displayName)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }

            Spacer(minLength: PTSpacing.sm)

            VStack(alignment: .trailing, spacing: 8) {
                Text(data.currentSeason.raceCountLabel)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PTColor.primarySoft.opacity(0.74), in: Capsule())
                Text(data.currentStanding.points > 0 ? data.currentSeason.pointsLabel : "-")
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text("年度积分")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textTertiary)
            }
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [tint.opacity(0.10), PTColor.surfaceElevated.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(tint.opacity(0.14), lineWidth: 0.8)
        )
    }
}

private struct TeamSeasonMetricGrid: View {
    var items: [TeamStatListItem]
    var tint: Color

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            ForEach(items) { item in
                TeamSeasonMetricTile(item: item, tint: tint)
            }
        }
    }
}

private struct TeamSeasonMetricTile: View {
    var item: TeamStatListItem
    var tint: Color

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: item.systemImage)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(spacing: 2) {
                Text(item.title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(item.value)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .padding(.vertical, 8)
        .background(PTColor.surfaceElevated.opacity(0.48), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamSeasonComparisonMeter: View {
    var teamPoints: Double
    var comparison: TeamDetailSeasonComparison
    var tint: Color

    private var gapBadgeText: String {
        let sign = comparison.isLeading ? "+" : "-"
        return "\(sign)\(comparison.gapPointsLabel)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("冠军差距")
                        .font(.system(.headline, design: .rounded).weight(.black))
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                    Text(comparison.isLeading ? "领先 \(comparison.rivalPositionLabel) · \(comparison.rivalCode)" : "追赶 \(comparison.rivalPositionLabel) · \(comparison.rivalCode)")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(PTColor.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(gapBadgeText)
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PTColor.primarySoft.opacity(0.78), in: Capsule())
            }

            TeamCylinderProgressBar(
                current: teamPoints,
                rival: comparison.rivalPoints,
                tint: tint,
                markerLabel: comparison.rivalCode
            )
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [PTColor.primarySoft.opacity(0.48), PTColor.surfaceElevated.opacity(0.72)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primarySoft.opacity(0.82), lineWidth: 0.8)
        )
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamCylinderProgressBar: View {
    var current: Double
    var rival: Double
    var tint: Color
    var markerLabel: String

    private var maxValue: Double {
        max(current, rival, 1)
    }

    private var currentRatio: Double {
        min(max(current / maxValue, 0), 1)
    }

    private var rivalRatio: Double {
        min(max(rival / maxValue, 0), 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.width, 1)
            let fillWidth = max(18, width * currentRatio)
            let markerX = min(max(width * rivalRatio, 12), width - 12)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [PTColor.primarySoft.opacity(0.88), PTColor.primarySoft.opacity(0.44)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(Capsule().strokeBorder(.white.opacity(0.74), lineWidth: 0.8))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [PTColor.primaryStrong.opacity(0.92), tint, PTColor.primary.opacity(0.62)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fillWidth)
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(.white.opacity(0.30))
                            .frame(height: 5)
                            .padding(.horizontal, 5)
                            .padding(.top, 2)
                    }

                VStack(spacing: 2) {
                    Text(markerLabel)
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.textPrimary)
                    Capsule()
                        .fill(PTColor.textPrimary)
                        .frame(width: 3, height: 20)
                        .shadow(color: tint.opacity(0.24), radius: 5, y: 2)
                }
                .offset(x: markerX - 12, y: -14)
            }
        }
        .frame(height: 22)
        .padding(.top, 14)
        .padding(.bottom, 2)
    }
}

private struct TeamHistoryTrajectoryCard: View {
    var history: TeamDetailHistoryTrajectory
    var career: TeamDetailCareerSummary
    var dataCoverage: TeamDetailDataCoverage

    private var metricItems: [TeamStatListItem] {
        [
            .init(title: "冠军", subtitle: "车队总冠军", value: "\(career.championships)", systemImage: "crown.fill"),
            .init(title: "胜场", subtitle: "分站冠军", value: "\(career.wins)", systemImage: "flag.checkered"),
            .init(title: "领奖台", subtitle: "前三完赛", value: "\(career.podiums)", systemImage: "medal.fill"),
            .init(title: "赛季", subtitle: dataCoverage.yearRangeLabel, value: "\(career.seasons)", systemImage: "calendar")
        ]
    }

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "队史轨迹", meta: dataCoverage.seasonCountLabel, systemImage: "point.topleft.down.curvedto.point.bottomright.up")
            TeamHistorySummaryPanel(history: history)
            TeamHistoryRecordStrip(items: metricItems)
            if history.eras.isEmpty == false {
                TeamHistorySubheader(title: "时代分段", meta: "历史阶段")
                TeamHistoryEraTimeline(eras: history.eras)
            }
            if history.keySeasons.isEmpty == false {
                TeamHistorySubheader(title: "关键赛季", meta: "节点")
                TeamHistoryKeySeasonList(seasons: history.keySeasons)
            }
        }
    }
}

private struct TeamHistoryRecentFormCard: View {
    private static let initialSeasonCount = 5
    private static let expansionStep = 10

    var history: TeamDetailHistoryTrajectory
    var rows: [TeamDetailSeasonRow]

    @State private var visibleSeasonCount = initialSeasonCount

    private var visibleRows: [TeamDetailSeasonRow] {
        Array(rows.prefix(min(visibleSeasonCount, rows.count)))
    }

    private var remainingSeasonCount: Int {
        max(rows.count - visibleRows.count, 0)
    }

    private var nextExpansionCount: Int {
        min(Self.expansionStep, remainingSeasonCount)
    }

    private var maxPoints: Double {
        max(rows.map(\.points).max() ?? 1, 1)
    }

    private var rowYears: [Int] {
        rows.map(\.year)
    }

    var body: some View {
        Group {
            if visibleRows.isEmpty == false || history.trendItems.isEmpty == false {
                TeamDetailCard {
                    if visibleRows.isEmpty == false {
                        TeamHistorySubheader(title: "最近赛季", meta: "已显示 \(visibleRows.count) / \(rows.count)")
                        TeamHistoryRecentSeasonPanel(
                            rows: visibleRows,
                            maxPoints: maxPoints,
                            remainingCount: remainingSeasonCount,
                            nextCount: nextExpansionCount,
                            onExpand: expandSeasons
                        )
                    }

                    if history.trendItems.isEmpty == false {
                        TeamHistorySubheader(title: "积分趋势", meta: "近 \(history.trendItems.count) 个赛季")
                            .padding(.top, visibleRows.isEmpty ? 0 : PTSpacing.sm)
                        TeamPointsTrendBarChart(
                            items: history.trendItems,
                            maxPoints: max(history.trendItems.map(\.points).max() ?? 1, 1)
                        )
                    }
                }
            }
        }
        .onChange(of: rowYears) { _, _ in
            visibleSeasonCount = Self.initialSeasonCount
        }
    }

    private func expandSeasons() {
        withAnimation(Motion.smooth) {
            visibleSeasonCount = min(visibleSeasonCount + Self.expansionStep, rows.count)
        }
    }
}

private struct TeamHistorySummaryPanel: View {
    var history: TeamDetailHistoryTrajectory

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(history.title)
                .font(.system(.title2, design: .rounded).weight(.black))
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.76)

            Text(history.subtitle)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(2)

            if let note = history.currentSeasonNote {
                HStack(spacing: 6) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 10, weight: .black))
                    Text(note)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.primary)
            }
        }
        .padding(.leading, PTSpacing.md)
        .padding(.vertical, PTSpacing.xs)
        .overlay(
            Capsule()
                .fill(PTColor.primary)
                .frame(width: 4),
            alignment: .leading
        )
    }
}

private struct TeamHistoryRecordStrip: View {
    var items: [TeamStatListItem]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                TeamHistoryRecordItem(item: item)
                if item.id != items.last?.id {
                    Divider()
                        .frame(height: 36)
                        .opacity(0.45)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(PTColor.surfaceElevated.opacity(0.42), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamHistoryRecordItem: View {
    var item: TeamStatListItem

    var body: some View {
        VStack(spacing: 3) {
            Text(item.value)
                .font(.system(size: 21, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.68)
            Text(item.title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("\(item.title) \(item.value)")
    }
}

private struct TeamHistorySubheader: View {
    var title: String
    var meta: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.black))
                .foregroundStyle(PTColor.textPrimary)
            Spacer(minLength: 0)
            Text(meta)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textTertiary)
        }
        .padding(.top, PTSpacing.xs)
    }
}

private struct TeamHistoryEraTimeline: View {
    var eras: [TeamDetailHistoryEra]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(eras) { era in
                TeamHistoryEraRow(era: era)
                if era.id != eras.last?.id {
                    Divider()
                        .padding(.leading, 46)
                        .opacity(0.50)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(PTColor.surfaceElevated.opacity(0.34), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamHistoryEraRow: View {
    var era: TeamDetailHistoryEra

    private var symbolName: String {
        switch era.kind {
        case .foundation:
            return "arrow.up.right"
        case .dynasty:
            return "crown.fill"
        case .contender:
            return "scope"
        case .rebuild:
            return "wrench.and.screwdriver.fill"
        case .current:
            return "dot.radiowaves.left.and.right"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 26, height: 26)
                .background(PTColor.primarySoft.opacity(0.44), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(era.yearRangeLabel)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.primary)
                        .monospacedDigit()
                        .lineLimit(1)
                    Text(era.title)
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                }
                Text(era.subtitle)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .accessibilityLabel("\(era.yearRangeLabel) \(era.title) \(era.subtitle)")
    }
}

private struct TeamHistoryKeySeasonList: View {
    var seasons: [TeamDetailKeySeason]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(seasons) { season in
                TeamHistoryKeySeasonRow(season: season)
                if season.id != seasons.last?.id {
                    Divider()
                        .padding(.leading, 66)
                        .opacity(0.50)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(PTColor.surfaceElevated.opacity(0.34), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamHistoryKeySeasonRow: View {
    var season: TeamDetailKeySeason

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: PitlineDisplayLocalizer.year(season.year))
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                TeamSeasonPositionBadge(
                    label: season.isChampion ? "冠军" : season.positionLabel,
                    isChampion: season.isChampion
                )
            }
            .frame(width: 66, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text(season.title)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(season.subtitle)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(season.pointsLabel)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(season.isCurrentSeason ? PTColor.primary : PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                .frame(width: 66, alignment: .trailing)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 2)
        .background(
            season.isChampion ? PTColor.primarySoft.opacity(0.18) : Color.clear,
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .accessibilityLabel("\(season.year) \(season.title) \(season.subtitle) \(season.pointsLabel)")
    }
}

private struct TeamHistoryRecentSeasonPanel: View {
    var rows: [TeamDetailSeasonRow]
    var maxPoints: Double
    var remainingCount: Int
    var nextCount: Int
    var onExpand: () -> Void

    var body: some View {
        VStack(spacing: PTSpacing.xs) {
            TeamHistoryRecentSeasonList(rows: rows, maxPoints: maxPoints)
            if remainingCount > 0 {
                Divider()
                    .opacity(0.38)
                TeamHistorySeasonExpandButton(
                    remainingCount: remainingCount,
                    nextCount: nextCount,
                    action: onExpand
                )
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PTColor.surface.opacity(0.30), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.92), lineWidth: 0.7)
        )
    }
}

private struct TeamHistoryRecentSeasonList: View {
    var rows: [TeamDetailSeasonRow]
    var maxPoints: Double

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                TeamHistoryRecentSeasonRow(row: row, maxPoints: maxPoints)
                if row.id != rows.last?.id {
                    Divider()
                        .opacity(0.44)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TeamHistorySeasonExpandButton: View {
    var remainingCount: Int
    var nextCount: Int
    var action: () -> Void

    private var title: String {
        nextCount >= remainingCount
            ? "展开剩余 \(remainingCount) 个赛季"
            : "展开下 \(nextCount) 个赛季"
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                HStack {
                    Spacer(minLength: 0)
                    Text("剩余 \(remainingCount)")
                        .foregroundStyle(PTColor.textTertiary)
                }

                HStack(spacing: 7) {
                    Image(systemName: "chevron.down.circle.fill")
                        .font(.system(size: 13, weight: .black))
                    Text(title)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .font(.system(size: 12, weight: .black, design: .rounded))
            .foregroundStyle(PTColor.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(PTColor.primarySoft.opacity(0.32), in: RoundedRectangle(cornerRadius: PTRadius.card - 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card - 2, style: .continuous)
                    .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)，剩余 \(remainingCount) 个赛季")
    }
}

private struct TeamHistoryRecentSeasonRow: View {
    private static let yearColumnWidth: CGFloat = 70
    private static let pointsColumnWidth: CGFloat = 72

    var row: TeamDetailSeasonRow
    var maxPoints: Double

    private var ratio: Double {
        min(max(row.points / maxPoints, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: PTSpacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: PitlineDisplayLocalizer.year(row.year))
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.primary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text(row.position == 1 ? "冠军" : row.positionLabel)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
                .frame(width: Self.yearColumnWidth, alignment: .leading)

                TeamThinProgressBar(ratio: ratio, tint: PTColor.primary)
                    .frame(maxWidth: .infinity, alignment: .center)

                Text(row.pointsLabel)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.66)
                    .frame(width: Self.pointsColumnWidth, alignment: .trailing)
            }

            HStack(spacing: 6) {
                TeamHistorySeasonMetric(title: "胜场", value: "\(row.wins)")
                Divider()
                    .frame(height: 14)
                    .opacity(0.36)
                TeamHistorySeasonMetric(title: "领奖台", value: "\(row.podiums)")
                Divider()
                    .frame(height: 14)
                    .opacity(0.36)
                TeamHistorySeasonMetric(title: "杆位", value: "\(row.poles)")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(PTColor.surfaceElevated.opacity(0.48), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .accessibilityLabel("\(row.year) \(row.positionLabel) \(row.pointsLabel) \(row.wins) 个胜场 \(row.podiums) 次领奖台 \(row.poles) 个杆位")
    }
}

private struct TeamHistorySeasonMetric: View {
    var title: String
    var value: String

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
                .foregroundStyle(PTColor.textSecondary)
            Text(value)
                .foregroundStyle(PTColor.primary)
                .monospacedDigit()
        }
        .font(.system(size: 10, weight: .bold, design: .rounded))
        .lineLimit(1)
        .minimumScaleFactor(0.78)
        .frame(maxWidth: .infinity)
    }
}

private struct TeamCareerStatsCard: View {
    var career: TeamDetailCareerSummary
    var dataCoverage: TeamDetailDataCoverage
    var completedSeasonRows: [TeamDetailSeasonRow]

    private var championYears: [Int] {
        completedSeasonRows
            .filter { $0.position == 1 }
            .map(\.year)
            .sorted()
    }

    private var items: [TeamStatListItem] {
        [
            .init(title: "分站冠军", subtitle: "分站胜利", value: "\(career.wins)", systemImage: "flag.checkered"),
            .init(title: "领奖台", subtitle: "前三完赛", value: "\(career.podiums)", systemImage: "medal.fill"),
            .init(title: "杆位", subtitle: "排位第一", value: "\(career.poles)", systemImage: "timer"),
            .init(title: "最快圈速", subtitle: "单圈最快", value: "\(career.fastestLaps)", systemImage: "stopwatch.fill"),
            .init(title: "参赛赛季", subtitle: "完整赛季", value: "\(career.seasons)", systemImage: "calendar"),
            .init(title: "累计积分", subtitle: "队史总分", value: TeamDetailDisplay.points(career.points), systemImage: "number.square.fill")
        ]
    }

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "生涯统计", meta: "累计数据", systemImage: "trophy.fill")
            if championYears.isEmpty == false {
                TeamChampionshipTimeline(
                    years: championYears,
                    championshipCount: career.championships,
                    bestFinishLabel: career.bestFinishLabel
                )
                    .padding(.bottom, PTSpacing.sm)
            }
            TeamCareerStatsGrid(items: items, tint: PTColor.primary)
            Text("覆盖 \(dataCoverage.yearRangeLabel) 赛季，赛事指标按归档赛果累计。")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(PTColor.textTertiary)
                .padding(.top, PTSpacing.xs)
        }
    }
}

private struct TeamChampionshipTimeline: View {
    var years: [Int]
    var championshipCount: Int
    var bestFinishLabel: String

    private var rangeLabel: String {
        guard let first = years.first, let last = years.last else { return "冠军年份" }
        return first == last ? "\(first) 冠军" : "\(first)-\(last) 冠军年份"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "crown.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 44, height: 44)
                    .background(PTColor.surfaceElevated.opacity(0.78), in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.72), lineWidth: 0.8))

                VStack(alignment: .leading, spacing: 3) {
                    Text("\(championshipCount) 次车队总冠军")
                        .font(.system(.title3, design: .rounded).weight(.black))
                        .foregroundStyle(PTColor.textPrimary)
                    Text(rangeLabel)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(PTColor.textSecondary)
                }
                Spacer(minLength: PTSpacing.xs)
                Text(bestFinishLabel)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(PTColor.primarySoft.opacity(0.70), in: Capsule())
            }

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(years, id: \.self) { year in
                        TeamChampionshipYearChip(year: year)
                    }
                }
                .padding(.vertical, 1)
            }
            .scrollIndicators(.hidden)
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [PTColor.primarySoft.opacity(0.74), PTColor.surfaceElevated.opacity(0.56)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.12), lineWidth: 0.8)
        )
    }
}

private struct TeamChampionshipYearChip: View {
    var year: Int

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "laurel.leading")
                .font(.system(size: 14, weight: .bold))
            Text(verbatim: PitlineDisplayLocalizer.year(year))
                .font(.system(size: 15, weight: .black, design: .rounded))
                .monospacedDigit()
            Image(systemName: "laurel.trailing")
                .font(.system(size: 14, weight: .bold))
        }
        .foregroundStyle(PTColor.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(PTColor.surfaceElevated.opacity(0.72), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.72), lineWidth: 0.8))
    }
}

private struct TeamCareerStatsGrid: View {
    var items: [TeamStatListItem]
    var tint: Color

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                TeamCareerStatLine(item: item, tint: tint)
                if item.id != items.last?.id {
                    Divider()
                        .padding(.leading, 48)
                        .opacity(0.55)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(PTColor.surfaceElevated.opacity(0.50), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamCareerStatLine: View {
    var item: TeamStatListItem
    var tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                Text(item.subtitle)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: PTSpacing.xs)

            Text(item.value)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.64)
        }
        .padding(.vertical, 10)
    }
}

private struct TeamSeasonResultsCard: View {
    var rows: [TeamDetailSeasonRow]

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "历史赛季成绩", meta: "\(rows.count) 个赛季", systemImage: "tablecells")
            if rows.isEmpty {
                TeamSeasonEmptyHistory()
            } else {
                TeamSeasonResultsList(rows: rows)
            }
        }
    }
}

private struct TeamSeasonEmptyHistory: View {
    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: "tray")
                .foregroundStyle(PTColor.primary)
            Text("暂无已完结赛季数据。")
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(PTSpacing.md)
        .background(PTColor.surface.opacity(0.62), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
    }
}

private struct TeamSeasonResultsList: View {
    var rows: [TeamDetailSeasonRow]

    private var visibleRows: ArraySlice<TeamDetailSeasonRow> {
        rows.prefix(6)
    }

    private var maxPoints: Double {
        max(rows.map(\.points).max() ?? 1, 1)
    }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(visibleRows)) { row in
                TeamSeasonResultListRow(row: row, maxPoints: maxPoints)
            }

            if rows.count > visibleRows.count {
                HStack {
                    Image(systemName: "chevron.down.circle.fill")
                    Text("已展示近 \(visibleRows.count) 个赛季 · 共 \(rows.count) 个赛季")
                    Spacer(minLength: 0)
                }
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.primary)
                .padding(.top, 2)
                .padding(.horizontal, PTSpacing.sm)
            }
        }
        .padding(.top, 2)
    }
}

private struct TeamSeasonResultListRow: View {
    var row: TeamDetailSeasonRow
    var maxPoints: Double

    private var ratio: Double {
        min(max(row.points / maxPoints, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: PTSpacing.sm) {
                HStack(alignment: .center, spacing: 8) {
                    Text(verbatim: PitlineDisplayLocalizer.year(row.year))
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.primary)
                        .monospacedDigit()

                    TeamSeasonPositionBadge(label: row.position == 1 ? "冠军" : row.positionLabel, isChampion: row.position == 1)
                }

                Spacer(minLength: PTSpacing.xs)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(TeamDetailDisplay.points(row.points))
                        .font(.system(size: 25, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text("分")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.textTertiary)
                }
            }

            TeamThinProgressBar(ratio: ratio, tint: PTColor.primary)

            TeamSeasonResultFactGrid(row: row)
        }
        .padding(12)
        .background(
            row.position == 1 ? PTColor.primarySoft.opacity(0.42) : PTColor.surfaceElevated.opacity(0.48),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(row.position == 1 ? PTColor.primary.opacity(0.13) : PTColor.primarySoft.opacity(0.42), lineWidth: 0.7)
        )
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamSeasonPositionBadge: View {
    var label: String
    var isChampion: Bool

    var body: some View {
        HStack(spacing: 4) {
            if isChampion {
                Image(systemName: "crown.fill")
                    .font(.system(size: 9, weight: .black))
            }
            Text(label)
                .lineLimit(1)
        }
        .font(.system(size: 11, weight: .black, design: .rounded))
        .foregroundStyle(isChampion ? PTColor.primary : PTColor.textSecondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            isChampion ? PTColor.surfaceElevated.opacity(0.76) : PTColor.surface.opacity(0.72),
            in: Capsule()
        )
        .overlay(Capsule().strokeBorder(isChampion ? PTColor.primary.opacity(0.16) : Color.white.opacity(0.42), lineWidth: 0.6))
    }
}

private struct TeamSeasonResultFactGrid: View {
    var row: TeamDetailSeasonRow

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                TeamSeasonFactPill(title: "分站冠军", value: "\(row.wins)")
                TeamSeasonFactPill(title: "领奖台", value: "\(row.podiums)")
            }
            HStack(spacing: 6) {
                TeamSeasonFactPill(title: "杆位", value: "\(row.poles)")
                TeamSeasonFactPill(title: "最快圈", value: "\(row.fastestLaps)")
            }
        }
    }
}

private struct TeamSeasonFactPill: View {
    var title: String
    var value: String

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
            Text(value)
                .foregroundStyle(PTColor.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .font(.system(size: 11, weight: .black, design: .rounded))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(PTColor.surfaceElevated.opacity(0.72), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(PTColor.primarySoft.opacity(0.46), lineWidth: 0.6)
        )
    }
}

private struct TeamThinProgressBar: View {
    var ratio: Double
    var tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(PTColor.primarySoft.opacity(0.48))
                Capsule()
                    .fill(tint)
                    .frame(width: proxy.size.width * min(max(ratio, 0), 1))
            }
        }
        .frame(height: 7)
    }
}

private struct TeamPointsTrendCard: View {
    var items: [TeamDetailTrendItem]

    private var maxPoints: Double {
        max(items.map(\.points).max() ?? 1, 1)
    }

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "积分趋势", meta: "年度积分", systemImage: "chart.xyaxis.line")
            TeamPointsTrendBarChart(items: Array(items.prefix(8)), maxPoints: maxPoints)
        }
    }
}

private struct TeamPointsTrendBarChart: View {
    var items: [TeamDetailTrendItem]
    var maxPoints: Double

    var body: some View {
        HStack(alignment: .bottom, spacing: 7) {
            ForEach(items) { item in
                TeamTrendColumn(item: item, maxPoints: maxPoints)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 7)
        .padding(.top, 10)
        .padding(.bottom, 9)
        .background(PTColor.surface.opacity(0.30), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.09), lineWidth: 0.7)
        )
    }
}

private struct TeamTrendColumn: View {
    var item: TeamDetailTrendItem
    var maxPoints: Double

    private var ratio: Double {
        min(max(item.points / maxPoints, 0), 1)
    }

    private var compactPointsLabel: String {
        TeamDetailDisplay.points(item.points)
    }

    var body: some View {
        VStack(spacing: 6) {
            Text(compactPointsLabel)
                .font(.system(size: 8, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.60)
                .frame(width: 35)

            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(PTColor.primarySoft.opacity(0.44))
                    .frame(width: 16, height: 98)
                    .overlay(alignment: .top) {
                        Capsule()
                            .fill(.white.opacity(0.44))
                            .frame(width: 9, height: 4)
                            .padding(.top, 3)
                    }

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [PTColor.primary.opacity(0.92), PTColor.primaryStrong],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 16, height: CGFloat(max(10, 98 * ratio)))
                    .shadow(color: PTColor.primary.opacity(0.14), radius: 7, y: 3)
            }

            Text(item.positionLabel)
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textTertiary)
                .monospacedDigit()
                .lineLimit(1)

            Text(verbatim: String(PitlineDisplayLocalizer.year(item.year).suffix(2)))
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("\(item.year) \(item.positionLabel) \(item.pointsLabel)")
    }
}

private struct TeamRosterContributionCard: View {
    var data: TeamDetailData
    var onOpenDriver: (String) -> Void

    private var palette: TeamPalette {
        TeamPalette(team: data.team)
    }

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "当前阵容", meta: "积分构成", systemImage: "person.2.fill")
            VStack(spacing: PTSpacing.sm) {
                ForEach(data.roster) { row in
                    Button {
                        onOpenDriver(row.driver.id)
                    } label: {
                        HStack(spacing: PTSpacing.sm) {
                            DriverAsset(team: data.team, driver: row.driver, size: .small)
                                .frame(width: 42, height: 42)

                            VStack(alignment: .leading, spacing: 7) {
                                HStack(spacing: 8) {
                                    Text(row.name)
                                        .font(.system(.body, design: .rounded).weight(.black))
                                        .foregroundStyle(PTColor.textPrimary)
                                        .lineLimit(1)
                                    Text(row.code)
                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                        .foregroundStyle(palette.primary)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(palette.primary.opacity(0.10), in: Capsule())
                                    Spacer(minLength: 0)
                                    Text(row.pointsLabel)
                                        .font(.system(.body, design: .rounded).weight(.bold))
                                        .foregroundStyle(PTColor.textPrimary)
                                        .monospacedDigit()
                                }

                                TeamContributionBar(value: row.contributionRatio, tint: palette.primary)

                                HStack {
                                    Text(row.rankLabel)
                                    Spacer(minLength: 0)
                                    Text(row.contributionLabel)
                                }
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(PTColor.textTertiary)
                            }
                        }
                        .padding(PTSpacing.sm)
                        .background(PTColor.surfaceElevated.opacity(0.46), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct TeamContributionBar: View {
    var value: Double
    var tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(PTColor.primarySoft.opacity(0.46))
                Capsule()
                    .fill(tint)
                    .frame(width: proxy.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 8)
    }
}

private struct TeamIdentityCard: View {
    var rows: [TeamDetailIdentityRow]

    private var primaryRows: [TeamDetailIdentityRow] {
        rows.filter { row in
            row.title != "当前阵容" && row.title != "数据来源"
        }
    }

    private var sourceRow: TeamDetailIdentityRow? {
        rows.first { $0.title == "数据来源" }
    }

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "车队资料", meta: "基础资料", systemImage: "info.circle.fill")
            VStack(spacing: 0) {
                ForEach(primaryRows) { row in
                    TeamIdentityRowView(row: row)
                    if row.id != primaryRows.last?.id {
                        Divider().padding(.leading, 48)
                    }
                }
            }
            if let sourceRow {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                    Text("\(sourceRow.value) · \(sourceRow.footnote ?? "")")
                }
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textTertiary)
                .padding(.top, PTSpacing.xs)
            }
        }
    }
}

private struct TeamIdentityRowView: View {
    var row: TeamDetailIdentityRow

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: row.systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 34, height: 34)
                .background(PTColor.primarySoft.opacity(0.62), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(PTColor.textSecondary)
                Text(row.value)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
            }

            Spacer(minLength: 0)

            if let footnote = row.footnote {
                Text(footnote)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 12)
    }
}

private struct TeamRelatedEntriesCard: View {
    var entries: [TeamDetailRelatedEntry]
    var onOpen: (TeamDetailRelatedEntry.Kind) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: PTSpacing.sm),
        GridItem(.flexible(), spacing: PTSpacing.sm)
    ]

    var body: some View {
        TeamDetailCard {
            TeamSectionHeader(title: "相关入口", meta: "快速跳转", systemImage: "arrowshape.turn.up.right.fill")
            LazyVGrid(columns: columns, spacing: PTSpacing.sm) {
                ForEach(entries) { entry in
                    Button {
                        onOpen(entry.kind)
                    } label: {
                        HStack(spacing: PTSpacing.sm) {
                            Image(systemName: entry.systemImage)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(PTColor.primary)
                                .frame(width: 34, height: 34)
                                .background(PTColor.primarySoft.opacity(0.72), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title)
                                    .font(.system(.footnote, design: .rounded).weight(.bold))
                                    .foregroundStyle(PTColor.textPrimary)
                                    .lineLimit(1)
                                Text(entry.subtitle)
                                    .font(.system(size: 11, weight: .medium, design: .rounded))
                                    .foregroundStyle(PTColor.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(PTSpacing.sm)
                        .background(PTColor.surfaceElevated.opacity(0.56), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct TeamStatListItem: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var subtitle: String
    var value: String
    var systemImage: String
}

private struct TeamStatList: View {
    var items: [TeamStatListItem]
    var tint: Color

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                TeamStatListRow(item: item, tint: tint)
                if item.id != items.last?.id {
                    Divider().padding(.leading, 48)
                }
            }
        }
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, PTSpacing.xs)
        .background(PTColor.surfaceElevated.opacity(0.44), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim(cornerRadius: PTRadius.card)
    }
}

private struct TeamStatListRow: View {
    var item: TeamStatListItem
    var tint: Color

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: item.systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(PTColor.textPrimary)
                Text(item.subtitle)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textTertiary)
            }

            Spacer(minLength: 0)

            Text(item.value)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundStyle(tint)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.vertical, 12)
    }
}

private struct TeamSectionHeader: View {
    var title: String
    var meta: String
    var systemImage: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PTSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(PTColor.primary)
            Text(title)
                .font(.system(.title2, design: .rounded).weight(.black))
                .foregroundStyle(PTColor.textPrimary)
            Spacer(minLength: 0)
            Text(meta)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
        }
        .padding(.bottom, PTSpacing.sm)
    }
}

private struct TeamDetailBadge: View {
    var text: String
    var systemImage: String
    var tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .bold))
            Text(text)
                .font(.system(.caption, design: .rounded).weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .teamDetailGlassCapsule(tint: tint.opacity(0.10))
    }
}

private struct TeamDetailCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            content()
        }
        .padding(PTSpacing.md)
        .background(PTMaterial.card, in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .background(PTColor.surfaceElevated.opacity(0.86), in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.90), lineWidth: 0.8)
        )
        .specularRim(cornerRadius: PTRadius.hero)
        .elevation(1)
    }
}

private enum TeamDetailDisplay {
    static func points(_ points: Double) -> String {
        let rounded = points.rounded()
        if abs(points - rounded) < 0.001 {
            return "\(Int(rounded))"
        }
        return String(format: "%.1f", points)
    }
}

private extension View {
    func teamDetailGlassCapsule(tint: Color) -> some View {
        self
            .background(PTMaterial.chip, in: Capsule())
            .background(tint, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.46), lineWidth: 0.7))
            .shadow(color: tint.opacity(0.24), radius: 12, y: 5)
    }
}

#Preview("Team Detail") {
    NavigationStack {
        TeamDetailScreen(teamId: "mercedes")
            .environment(AppStore())
    }
}
