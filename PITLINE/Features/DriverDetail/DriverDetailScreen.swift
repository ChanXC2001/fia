import SwiftUI

/// Driver profile center: identity, current form, career record, career timeline, team context, and related routes.
struct DriverDetailScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openTab) private var openTab
    @State private var detailData: DriverDetailData?
    @State private var didLoad = false

    var driverId: String

    private var loadKey: String {
        "\(driverId)-\(store.selectedSeason)"
    }

    var body: some View {
        Group {
            if let detailData {
                DriverDetailContent(data: detailData, onOpenRelated: openRelatedEntry)
            } else {
                EmptyStateView(
                    title: didLoad ? "车手不存在" : "正在加载车手档案",
                    message: didLoad ? "当前数据快照中没有找到这位车手。" : "正在整理赛季、车队与生涯数据。"
                )
                .padding(PTSpacing.screenEdge)
                .pitlineBackground()
            }
        }
        .navigationTitle("车手详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let detailData {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: "PITLINE · \(detailData.driver.name) · \(detailData.currentSeason.positionLabel)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享\(detailData.driver.name)")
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
        detailData = DriverDetailData.make(
            driverId: driverId,
            repository: store.repository,
            season: store.snapshot.season
        )
        didLoad = true
    }

    private func openRelatedEntry(_ kind: DriverDetailRelatedEntry.Kind) {
        guard let detailData else { return }
        switch kind {
        case .schedule:
            openTab(.schedule)
        case .season:
            openDestination(.seasonOverview(year: detailData.season.year))
        }
    }
}

private struct DriverDetailContent: View {
    var data: DriverDetailData
    var onOpenRelated: (DriverDetailRelatedEntry.Kind) -> Void

    private var isCurrentSeasonComplete: Bool {
        data.season.completedRounds >= data.season.totalRounds || data.season.phase != "赛季进行中"
    }

    private var completedSeasonRows: [DriverDetailSeasonRow] {
        isCurrentSeasonComplete
            ? data.seasonRows
            : data.seasonRows.filter { $0.year != data.season.year }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: PTSpacing.md) {
                DriverProfileHeroCard(data: data)
                DriverCurrentSeasonCard(data: data)
                if let headToHead = data.headToHead {
                    DriverHeadToHeadCard(headToHead: headToHead)
                }
                DriverCareerStatsCard(career: data.career, completedSeasonRows: completedSeasonRows)
                DriverSeasonResultsCard(rows: completedSeasonRows)
                DriverTeamContextCard(data: data)
                DriverCareerTimelineCard(highlights: data.highlights)
                DriverProfileInfoCard(data: data)
                DriverRelatedEntriesCard(entries: data.relatedEntries, onOpen: onOpenRelated)
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.safeBottom + PTSpacing.lg)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }
}

private struct DriverProfileHeroCard: View {
    var data: DriverDetailData

    private var palette: TeamPalette {
        TeamPalette(team: data.team)
    }

    private var posterMetrics: [DriverPosterMetric] {
        [
            .init(title: "排名", value: data.currentSeason.positionLabel, footnote: "车手榜", systemImage: "list.number"),
            .init(title: "积分", value: data.currentSeason.pointsLabel, footnote: PitlineDisplayLocalizer.seasonLabel(data.season.year), systemImage: "chart.bar.fill"),
            .init(title: "贡献", value: data.teamContext.contributionLabel, footnote: "队内积分", systemImage: "person.2.fill")
        ]
    }

    private var driverNumberLabel: String? {
        data.driver.driverNumberDisplay ?? DriverPermanentNumberCatalog.label(for: data.driver.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .center, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text("车手档案")
                            .font(PTFont.caption)
                            .foregroundStyle(palette.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .driverDetailGlassCapsule(tint: palette.primary.opacity(0.10))

                        if let driverNumberLabel {
                            DriverHeroNumberPill(number: driverNumberLabel, tint: palette.primary)
                        }

                        Text(data.currentSeason.positionLabel)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundStyle(palette.primary)
                            .lineLimit(1)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .driverDetailGlassCapsule(tint: palette.primary.opacity(0.08))
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(data.driver.latinName.uppercased())
                            .font(.system(size: 29, weight: .black, design: .rounded))
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.62)

                        Text(data.driver.name)
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 8) {
                        DriverDetailBadge(text: data.driver.code, systemImage: "person.fill", tint: palette.primary)
                        DriverDetailBadge(text: data.nationalityName, systemImage: "flag.fill", tint: palette.primary)
                    }
                }

                Spacer(minLength: 0)

                DriverPosterVisual(driver: data.driver, team: data.team)
                    .frame(width: 118, height: 136)
            }

            DriverPosterMetricGrid(metrics: posterMetrics, tint: palette.primary)
        }
        .padding(PTSpacing.md)
        .background(PTMaterial.card, in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .background(PTColor.surfaceElevated.opacity(0.70), in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .specularRim(cornerRadius: PTRadius.hero)
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(palette.primary.opacity(0.18), lineWidth: 0.9)
        )
        .elevation(2)
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(data.driver.name)，\(driverNumberLabel ?? "车号未知")，\(data.currentSeason.positionLabel)，\(data.currentSeason.pointsLabel)，\(data.teamDisplayName)")
    }
}

private struct DriverHeroNumberPill: View {
    var number: String
    var tint: Color

    var body: some View {
        Text(number)
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundStyle(.white)
            .monospacedDigit()
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                LinearGradient(
                    colors: [tint, tint.opacity(0.72)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
            )
            .shadow(color: tint.opacity(0.18), radius: 8, y: 3)
            .accessibilityLabel("车号 \(number)")
    }
}

private struct DriverPosterVisual: View {
    var driver: Driver
    var team: Team

    var body: some View {
        DriverAsset(team: team, driver: driver, size: .hero)
            .frame(width: 126, height: 126)
            .offset(y: 3)
        .accessibilityLabel("\(driver.name) 头像")
    }
}

private struct DriverPosterMetric: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var value: String
    var footnote: String
    var systemImage: String
}

private struct DriverPosterMetricGrid: View {
    var metrics: [DriverPosterMetric]
    var tint: Color

    var body: some View {
        HStack(spacing: 8) {
            ForEach(metrics) { metric in
                DriverPosterMetricTile(metric: metric, tint: tint)
            }
        }
    }
}

private struct DriverPosterMetricTile: View {
    var metric: DriverPosterMetric
    var tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: metric.systemImage)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 21, height: 21)
                    .background(tint.opacity(0.10), in: Circle())

                Text(metric.title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Text(metric.value)
                .font(.system(size: 19, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .monospacedDigit()

            Text(metric.footnote)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.60)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(PTColor.surfaceElevated.opacity(0.42), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.52), lineWidth: 0.7)
        )
    }
}

private struct DriverProfileInfoCard: View {
    var data: DriverDetailData

    private var columns: [GridItem] {
        [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10)
        ]
    }

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "个人信息", meta: "基础资料")

                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(data.profileItems) { item in
                        DriverProfileInfoTile(item: item)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct DriverProfileInfoTile: View {
    var item: DriverDetailProfileItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: item.systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 31, height: 31)
                .background(PTColor.primarySoft.opacity(0.56), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)

                Text(item.value)
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)

                Text(item.footnote)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .topLeading)
        .padding(12)
        .background(PTColor.surfaceElevated.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.58), lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title)，\(item.value)，\(item.footnote)")
    }
}

private struct DriverCurrentSeasonCard: View {
    var data: DriverDetailData

    private var metrics: [DriverStatListItem] {
        [
            .init(title: "胜场", subtitle: "分站胜利", value: "\(data.currentSeason.wins)", systemImage: "trophy.fill"),
            .init(title: "领奖台", subtitle: "前三完赛", value: "\(data.currentSeason.podiums)", systemImage: "medal.fill"),
            .init(title: "杆位", subtitle: "排位第一", value: "\(data.currentSeason.poles)", systemImage: "flag.2.crossed.fill"),
            .init(title: "退赛", subtitle: "完赛风险", value: "\(data.currentSeason.dnfs)", systemImage: "exclamationmark.triangle.fill")
        ]
    }

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: 12) {
                DriverSectionHeader(title: "当前赛季表现", meta: "\(PitlineDisplayLocalizer.year(data.season.year)) · \(data.currentSeason.teamName)")
                DriverSeasonScorePanel(data: data, metrics: metrics)

                if !data.currentSeason.recent.isEmpty {
                    DriverRecentFormStrip(results: data.currentSeason.recent)
                }
            }
        }
    }
}

private struct DriverSeasonScorePanel: View {
    var data: DriverDetailData
    var metrics: [DriverStatListItem]

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("赛季席位")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                    Text(data.currentSeason.positionLabel)
                        .font(.system(size: 42, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                    Text("\(data.currentSeason.pointsLabel) · \(data.teamDisplayName)")
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 6) {
                    Label("起步", systemImage: "flag.checkered")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                    Text("\(data.currentSeason.starts)")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(PTColor.primary)
                        .monospacedDigit()
                    Text("已计入分站")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                }
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.vertical, 14)

            Divider()
                .padding(.horizontal, PTSpacing.md)

            VStack(spacing: 0) {
                ForEach(metrics.indices, id: \.self) { index in
                    DriverSeasonMetricRow(item: metrics[index])
                    if index != metrics.indices.last {
                        Divider()
                            .padding(.leading, 54)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
        }
        .background(
            LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.58),
                    PTColor.surfaceElevated.opacity(0.92)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
        )
    }
}

private struct DriverSeasonMetricRow: View {
    var item: DriverStatListItem

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: item.systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 30, height: 30)
                .background(PTColor.primarySoft.opacity(0.66), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(item.subtitle)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 12)

            Text(item.value)
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(minHeight: 46)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title)，\(item.value)，\(item.subtitle)")
    }
}

private struct DriverRecentFormStrip: View {
    var results: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("近期状态", systemImage: "waveform.path.ecg")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                Spacer(minLength: 8)
                Text("近 \(results.count) 站")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(PTColor.primarySoft.opacity(0.70), in: Capsule())
            }

            HStack(spacing: 8) {
                ForEach(Array(results.enumerated()), id: \.offset) { index, result in
                    DriverRecentFormPill(result: result, index: index)
                }
            }
        }
        .padding(12)
        .background(
            LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.44),
                    PTColor.surfaceElevated.opacity(0.88)
                ],
                startPoint: .leading,
                endPoint: .trailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("近期成绩，\(results.joined(separator: "，"))")
    }
}

private struct DriverRecentFormPill: View {
    var result: String
    var index: Int

    private var isStrongResult: Bool {
        let normalized = result.uppercased()
        return normalized == "P1" || normalized == "1" || normalized.contains("胜")
    }

    var body: some View {
        VStack(spacing: 2) {
            Text("R\(index + 1)")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(isStrongResult ? Color.white.opacity(0.70) : PTColor.textTertiary)
            Text(result)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(isStrongResult ? Color.white : PTColor.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
        }
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(
            LinearGradient(
                colors: isStrongResult
                    ? [PTColor.primary, PTColor.primary.opacity(0.74)]
                    : [PTColor.surfaceElevated.opacity(0.94), PTColor.primarySoft.opacity(0.32)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(isStrongResult ? Color.white.opacity(0.16) : PTColor.primary.opacity(0.14), lineWidth: 0.8)
        )
        .shadow(color: isStrongResult ? PTColor.primary.opacity(0.16) : .clear, radius: 8, y: 3)
    }
}

private struct DriverCareerStatsCard: View {
    var career: DriverDetailCareerSummary
    var completedSeasonRows: [DriverDetailSeasonRow]

    private var championYears: [Int] {
        completedSeasonRows
            .filter { $0.position == 1 }
            .map(\.year)
            .sorted()
    }

    private var rows: [DriverStatListItem] {
        [
            .init(title: "比赛场次", subtitle: "正赛起步", value: "\(career.raceStarts)", systemImage: "flag.checkered"),
            .init(title: "分站冠军", subtitle: "分站胜利", value: "\(career.wins)", systemImage: "trophy.fill"),
            .init(title: "领奖台", subtitle: "前三完赛", value: "\(career.podiums)", systemImage: "medal.fill"),
            .init(title: "杆位", subtitle: "排位第一", value: "\(career.poles)", systemImage: "flag.2.crossed.fill"),
            .init(title: "最快圈速", subtitle: "单圈最快", value: "\(career.fastestLaps)", systemImage: "timer"),
            .init(title: "积分", subtitle: "生涯总分", value: PointsFormatterView.number(career.points), systemImage: "sum"),
            .init(title: "车手总冠军", subtitle: "年度冠军", value: "\(career.championships)", systemImage: "crown.fill")
        ]
    }

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "生涯统计", meta: "累计数据")
                DriverChampionshipLaurelGrid(years: championYears)
                DriverFirstRaceRibbon(firstRace: career.firstRace)
                DriverCareerStatsGrid(rows: rows)

                Label("含当前赛季已计入结果", systemImage: "info.circle")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                    .padding(.horizontal, 4)
            }
        }
    }
}

private struct DriverCareerStatsGrid: View {
    var rows: [DriverStatListItem]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                DriverCareerStatRow(item: rows[index])
                if index != rows.indices.last {
                    Divider()
                        .padding(.leading, 52)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            LinearGradient(
                colors: [
                    PTColor.surfaceElevated.opacity(0.94),
                    PTColor.primarySoft.opacity(0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.70), lineWidth: 0.7)
        )
    }
}

private struct DriverCareerStatRow: View {
    var item: DriverStatListItem

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: item.systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 32, height: 32)
                .background(PTColor.primarySoft.opacity(0.64), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Text(item.subtitle)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 12)

            Text(item.value)
                .font(.system(size: 25, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.62)
        }
        .frame(minHeight: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title)，\(item.value)，\(item.subtitle)")
    }
}

private struct DriverStatListItem: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var subtitle: String
    var value: String
    var systemImage: String
}

private struct DriverChampionshipLaurelGrid: View {
    var years: [Int]

    private var latestYear: Int? {
        years.max()
    }

    private var sortedYears: [Int] {
        years.sorted(by: >)
    }

    var body: some View {
        if years.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(
                            LinearGradient(
                                colors: [PTColor.primary, PTColor.primary.opacity(0.66)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
                        )
                        .shadow(color: PTColor.primary.opacity(0.18), radius: 10, y: 4)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("世界冠军")
                            .font(.system(.headline, design: .rounded).weight(.black))
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)

                        Text("\(years.count) 次车手总冠军")
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    if let latestYear {
                        DriverChampionshipLaurelBadge(year: latestYear)
                    }
                }

                if sortedYears.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(sortedYears, id: \.self) { year in
                                DriverChampionshipYearChip(year: year)
                            }
                        }
                    }
                }
            }
            .padding(14)
            .background(
                LinearGradient(
                    colors: [
                        PTColor.primarySoft.opacity(0.40),
                        PTColor.surfaceElevated.opacity(0.92)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.primary.opacity(0.16), lineWidth: 0.8)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("世界冠军年份，\(years.map(String.init).joined(separator: "，"))")
        }
    }
}

private struct DriverFirstRaceRibbon: View {
    var firstRace: DriverDetailFirstRace?

    var body: some View {
        if let firstRace {
            HStack(spacing: 10) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 30, height: 30)
                    .background(PTColor.primarySoft.opacity(0.70), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("F1 首站")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                    Text(firstRace.raceName)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }

                Spacer(minLength: 8)

                Text(firstRace.label)
                    .font(.system(.footnote, design: .rounded).weight(.black))
                    .foregroundStyle(PTColor.primary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(PTColor.primarySoft.opacity(0.24), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke.opacity(0.72), lineWidth: 0.7)
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("F1 首站，\(firstRace.raceName)，\(firstRace.label)")
        }
    }
}

private struct DriverChampionshipLaurelBadge: View {
    var year: Int

    var body: some View {
        VStack(spacing: 0) {
            Text("最近一次")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textSecondary)

            HStack(spacing: 0) {
                Image(systemName: "laurel.leading")
                    .font(.system(size: 30, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 18, height: 36)
                    .accessibilityHidden(true)

                Text(verbatim: "\(year)")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.primary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.92)
                    .fixedSize(horizontal: true, vertical: false)

                Image(systemName: "laurel.trailing")
                    .font(.system(size: 30, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 18, height: 36)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: 106, height: 58)
        .background(PTColor.surfaceElevated.opacity(0.70), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.7)
        )
    }
}

private struct DriverChampionshipYearChip: View {
    var year: Int

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "star.fill")
                .font(.system(size: 10, weight: .black))
            Text(verbatim: "\(year)")
                .monospacedDigit()
        }
        .font(.system(size: 12, weight: .black, design: .rounded))
        .foregroundStyle(PTColor.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(PTColor.surfaceElevated.opacity(0.68), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(PTColor.primary.opacity(0.12), lineWidth: 0.7)
            )
    }
}

private struct DriverStatList: View {
    var rows: [DriverStatListItem]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows.indices, id: \.self) { index in
                DriverStatListRow(item: rows[index])
                if index != rows.indices.last {
                    Divider()
                        .padding(.leading, 48)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            PTColor.surfaceElevated.opacity(0.94),
                            PTColor.primarySoft.opacity(0.20),
                            PTColor.surfaceElevated.opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.74), lineWidth: 0.7)
        )
    }
}

private struct DriverStatListRow: View {
    var item: DriverStatListItem

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: item.systemImage)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 34, height: 34)
                .background(PTColor.primarySoft.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Text(item.subtitle)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                    .textCase(.uppercase)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
            }

            Spacer(minLength: 12)

            Text(item.value)
                .font(.system(size: 30, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .frame(minHeight: 58)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.title)，\(item.value)")
    }
}

private struct DriverSeasonResultsCard: View {
    private enum DisplayMode: Hashable {
        case chart
        case table
    }

    var rows: [DriverDetailSeasonRow]
    @State private var displayMode: DisplayMode = .chart

    private var options: [PitlineSegmentedControl<DisplayMode>.Option] {
        [
            .init(value: .chart, label: "柱形图"),
            .init(value: .table, label: "明细")
        ]
    }

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "历史赛季成绩", meta: "\(rows.count) 个赛季")

                if rows.isEmpty {
                    DriverSeasonEmptyHistory()
                } else {
                    PitlineSegmentedControl(options: options, selection: $displayMode)

                    switch displayMode {
                    case .chart:
                        DriverSeasonPointsChart(rows: rows)
                    case .table:
                        DriverSeasonResultsTable(rows: rows.sorted { $0.year < $1.year })
                    }
                }
            }
        }
    }
}

private struct DriverSeasonEmptyHistory: View {
    var body: some View {
        Label("暂无已完成历史赛季，当前赛季数据由上方模块展示。", systemImage: "calendar.badge.clock")
            .font(PTFont.footnote)
            .foregroundStyle(PTColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PTSpacing.md)
            .background(PTColor.controlFill.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
    }
}

private struct DriverSeasonResultsTable: View {
    var rows: [DriverDetailSeasonRow]

    var body: some View {
        VStack(spacing: 0) {
            DriverSeasonResultsHeader()

            ForEach(rows) { row in
                Divider()
                    .padding(.leading, 44)
                DriverSeasonResultsTableRow(row: row)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            PTColor.surfaceElevated.opacity(0.96),
                            PTColor.primarySoft.opacity(0.16),
                            PTColor.surfaceElevated.opacity(0.90)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.72), lineWidth: 0.7)
        )
    }
}

private struct DriverSeasonResultsHeader: View {
    var body: some View {
        HStack(spacing: 6) {
            DriverSeasonColumnText("赛季", width: 48, alignment: .leading)
            DriverSeasonColumnText("车队", width: 42, alignment: .center)
            DriverSeasonColumnText("总排名", width: 42, alignment: .trailing)
            DriverSeasonColumnText("冠军", width: 36, alignment: .trailing)
            DriverSeasonColumnText("杆位", width: 34, alignment: .trailing)
            DriverSeasonColumnText("积分", width: 54, alignment: .trailing)
        }
        .font(.system(size: 11, weight: .bold, design: .rounded))
        .foregroundStyle(PTColor.textSecondary)
        .frame(minHeight: 28)
    }
}

private struct DriverSeasonResultsTableRow: View {
    var row: DriverDetailSeasonRow

    private var positionText: String {
        guard let position = row.position else { return "-" }
        return position == 1 ? "(1)" : "\(position)"
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(verbatim: PitlineDisplayLocalizer.year(row.year))
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.primary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.74)
                .frame(width: 48, alignment: .leading)

            DriverSeasonTeamLogo(team: row.team, fallbackName: row.teamName)
                .frame(width: 42, height: 32)

            Text(positionText)
                .font(.system(size: 15, weight: row.position == 1 ? .black : .semibold, design: .rounded))
                .foregroundStyle(row.position == 1 ? PTColor.primary : PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(width: 42, alignment: .trailing)

            Text(verbatim: "\(row.wins)")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(row.wins > 0 ? PTColor.primary : PTColor.textPrimary)
                .monospacedDigit()
                .frame(width: 36, alignment: .trailing)

            Text(verbatim: "\(row.poles)")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(row.poles > 0 ? PTColor.primary : PTColor.textPrimary)
                .monospacedDigit()
                .frame(width: 34, alignment: .trailing)

            Text(PointsFormatterView.number(row.points))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .frame(width: 54, alignment: .trailing)
        }
        .frame(minHeight: 30)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(PitlineDisplayLocalizer.year(row.year))，\(row.teamName)，总排名 \(positionText)，\(row.wins) 胜，\(row.poles) 杆位，\(row.pointsLabel)"))
    }
}

struct DriverSeasonTeamLogo: View {
    var team: Team?
    var fallbackName: String

    var body: some View {
        Group {
            if let team {
                TeamAsset(team: team, size: .xSmall)
            } else {
                Text(fallbackCode)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.58)
                    .frame(width: 30, height: 30)
                    .background(PTColor.primarySoft.opacity(0.72), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(PTColor.cardStroke.opacity(0.70), lineWidth: 0.7)
                    )
            }
        }
        .accessibilityLabel(fallbackName)
    }

    private var fallbackCode: String {
        let trimmed = fallbackName.trimmingCharacters(in: .whitespacesAndNewlines)
        let words = trimmed
            .split { $0 == " " || $0 == "·" || $0 == "-" }
            .map(String.init)
        let raw = words.count >= 2
            ? words.prefix(3).compactMap { $0.first }.map(String.init).joined()
            : String(trimmed.prefix(3))
        return raw.uppercased()
    }
}

private struct DriverSeasonColumnText: View {
    var title: String
    var width: CGFloat
    var alignment: Alignment

    init(_ title: String, width: CGFloat, alignment: Alignment) {
        self.title = title
        self.width = width
        self.alignment = alignment
    }

    var body: some View {
        Text(title)
            .lineLimit(1)
            .minimumScaleFactor(0.70)
            .frame(width: width, alignment: alignment)
    }
}

private struct DriverCareerTimelineCard: View {
    var highlights: [DriverDetailHighlight]

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "生涯时间线", meta: "\(highlights.count) 个节点")

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(highlights.indices, id: \.self) { index in
                        DriverCareerTimelineRow(
                            highlight: highlights[index],
                            isLast: index == highlights.indices.last
                        )
                    }
                }
            }
        }
    }
}

private struct DriverCareerTimelineRow: View {
    var highlight: DriverDetailHighlight
    var isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.md) {
            VStack(spacing: 0) {
                Image(systemName: highlight.systemImage)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(PTColor.primary, in: Circle())

                if !isLast {
                    Rectangle()
                        .fill(PTColor.primarySoft)
                        .frame(width: 2, height: 34)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: PitlineDisplayLocalizer.year(highlight.year))
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                Text(highlight.title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                Text(highlight.subtitle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
            }
            .padding(.bottom, isLast ? 0 : PTSpacing.md)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(PitlineDisplayLocalizer.year(highlight.year))，\(highlight.title)，\(highlight.subtitle)"))
    }
}

private struct DriverTeamContextCard: View {
    var data: DriverDetailData

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "车队关系", meta: data.teamContext.roleLabel)

                HStack(alignment: .center, spacing: PTSpacing.md) {
                    DriverAsset(team: data.team, driver: data.driver, size: .medium)
                        .frame(width: 70, height: 70)
                        .background(PTColor.primarySoft.opacity(0.50), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))

                    VStack(alignment: .leading, spacing: 5) {
                        Text(data.teamContext.teamName)
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                        Text("当前效力车队 · \(PitlineDisplayLocalizer.seasonLabel(data.season.year))")
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(2)
                        if let teammateName = data.teamContext.teammateName {
                            Text("队友 · \(teammateName)")
                                .font(PTFont.footnote)
                                .foregroundStyle(PTColor.primary)
                        }
                    }

                    Spacer(minLength: 0)
                }

                DriverContributionBar(
                    title: "车队积分贡献",
                    value: data.teamContext.contributionRatio,
                    leading: data.driver.name,
                    trailing: data.teamContext.teamPointsLabel,
                    valueLabel: data.teamContext.contributionLabel
                )
            }
        }
    }
}

private struct DriverHeadToHeadCard: View {
    var headToHead: DriverDetailHeadToHead

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "队友对比", meta: headToHead.teamName)

                HStack(spacing: PTSpacing.md) {
                    DriverDuelIdentity(name: headToHead.driverName, code: headToHead.driverCode, number: headToHead.driverNumber, alignment: .leading)
                    Text("VS")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(PTColor.primary, in: Circle())
                        .shadow(color: PTColor.primary.opacity(0.24), radius: 10, y: 4)
                    DriverDuelIdentity(name: headToHead.teammateName, code: headToHead.teammateCode, number: headToHead.teammateNumber, alignment: .trailing)
                }

                DriverContributionBar(
                    title: "队内积分占比",
                    value: headToHead.contributionRatio,
                    leading: headToHead.driverName,
                    trailing: headToHead.teammateName,
                    valueLabel: "\(Int((headToHead.contributionRatio * 100).rounded()))%"
                )

                VStack(spacing: 0) {
                    ForEach(headToHead.metrics) { metric in
                        DriverDuelMetricRow(metric: metric)
                        if metric.id != headToHead.metrics.last?.id {
                            Divider()
                                .padding(.leading, 88)
                        }
                    }
                }
                .padding(.horizontal, PTSpacing.md)
                .padding(.vertical, PTSpacing.xs)
                .background(PTColor.controlFill.opacity(0.56), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            }
        }
    }
}

private struct DriverRelatedEntriesCard: View {
    var entries: [DriverDetailRelatedEntry]
    var onOpen: (DriverDetailRelatedEntry.Kind) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: PTSpacing.sm),
        GridItem(.flexible(), spacing: PTSpacing.sm)
    ]

    var body: some View {
        DriverDetailCard {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                DriverSectionHeader(title: "相关入口", meta: "跳转")

                LazyVGrid(columns: columns, spacing: PTSpacing.sm) {
                    ForEach(entries) { entry in
                        Button {
                            onOpen(entry.kind)
                        } label: {
                            DriverRelatedEntryTile(entry: entry)
                        }
                        .buttonStyle(.pressable)
                    }
                }
            }
        }
    }
}

private struct DriverRelatedEntryTile: View {
    var entry: DriverDetailRelatedEntry

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: entry.systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 34, height: 34)
                .background(PTColor.primarySoft.opacity(0.74), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.80)
                Text(entry.subtitle)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(PTColor.controlFill.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.70), lineWidth: 0.7)
        )
    }
}

struct DriverSectionHeader: View {
    var title: String
    var meta: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(PTFont.cardTitle)
                .foregroundStyle(PTColor.textPrimary)
            Spacer(minLength: 12)
            if let meta {
                Text(meta)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
        }
    }
}

private struct DriverDetailBadge: View {
    var text: String
    var systemImage: String
    var tint: Color

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.system(.caption, design: .rounded).weight(.bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .driverDetailGlassCapsule(tint: tint.opacity(0.10))
    }
}

private struct DriverContributionBar: View {
    var title: String
    var value: Double
    var leading: String
    var trailing: String
    var valueLabel: String

    private var ratio: Double {
        min(max(value, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                Spacer()
                Text(valueLabel)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(PTColor.primary)
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(PTColor.primarySoft.opacity(0.62))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [PTColor.primary, PTColor.primary.opacity(0.70)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, proxy.size.width * ratio))
                }
            }
            .frame(height: 10)

            HStack {
                Text(leading)
                Spacer()
                Text(trailing)
            }
            .font(PTFont.caption)
            .foregroundStyle(PTColor.textTertiary)
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.30),
                    PTColor.surfaceElevated.opacity(0.80)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
    }
}

private struct DriverDuelIdentity: View {
    enum Alignment {
        case leading
        case trailing
    }

    var name: String
    var code: String
    var number: String
    var alignment: Alignment

    private var horizontalAlignment: HorizontalAlignment {
        alignment == .leading ? .leading : .trailing
    }

    var body: some View {
        VStack(alignment: horizontalAlignment, spacing: 5) {
            Text(code)
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(name)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            if let numberLabel {
                Text(numberLabel)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PTColor.primarySoft.opacity(0.58), in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }

    private var numberLabel: String? {
        number.driverNumberDisplay
    }
}

private enum DriverPermanentNumberCatalog {
    private static let numbers: [String: String] = [
        "alexander-albon": "23",
        "arvid-lindblad": "41",
        "carlos-sainz": "55",
        "charles-leclerc": "16",
        "esteban-ocon": "31",
        "fernando-alonso": "14",
        "franco-colapinto": "43",
        "gabriel-bortoleto": "5",
        "george-russell": "63",
        "isack-hadjar": "6",
        "kimi-antonelli": "12",
        "lando-norris": "4",
        "lewis-hamilton": "44",
        "liam-lawson": "30",
        "max-verstappen": "1",
        "nico-hulkenberg": "27",
        "oliver-bearman": "87",
        "oscar-piastri": "81",
        "pierre-gasly": "10",
        "yuki-tsunoda": "22"
    ]

    static func label(for driverId: String) -> String? {
        numbers[driverId].map { "#\($0)" }
    }
}

private extension Driver {
    var driverNumberDisplay: String? {
        number.driverNumberDisplay ?? DriverPermanentNumberCatalog.label(for: id)
    }
}

private extension String {
    var driverNumberDisplay: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value != "—", value != "-", value != "0" else {
            return nil
        }
        return "#\(value)"
    }
}

private struct DriverDuelMetricRow: View {
    var metric: DriverDetailHeadToHeadMetric

    var body: some View {
        HStack(spacing: 12) {
            Text(metric.left)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(PTColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(metric.title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 72)

            Text(metric.right)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(PTColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.vertical, 10)
    }
}

struct DriverDetailCard<Content: View>: View {
    var cornerRadius: CGFloat = PTRadius.card
    var elevation: Int = 1
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(PTSpacing.md)
            .background(PTMaterial.card, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .background(PTColor.surfaceElevated.opacity(0.72), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .specularRim(cornerRadius: cornerRadius)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(PTColor.cardStroke.opacity(0.76), lineWidth: 0.7)
            )
            .elevation(elevation)
    }
}

private enum PointsFormatterView {
    static func label(_ points: Double) -> String {
        let rounded = points.rounded()
        if abs(points - rounded) < 0.001 {
            return "\(Int(rounded)) 分"
        }
        return String(format: "%.1f 分", points)
    }

    static func number(_ points: Double) -> String {
        let rounded = points.rounded()
        if abs(points - rounded) < 0.001 {
            return "\(Int(rounded))"
        }
        return String(format: "%.1f", points)
    }
}

private extension View {
    @ViewBuilder
    func driverDetailGlassCapsule(tint: Color, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if interactive {
                self
                    .glassEffect(
                        .regular
                            .tint(tint)
                            .interactive(),
                        in: .rect(cornerRadius: PTRadius.pill)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(.white.opacity(0.48), lineWidth: 0.7)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                    )
            } else {
                self
                    .glassEffect(
                        .regular
                            .tint(tint),
                        in: .rect(cornerRadius: PTRadius.pill)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(.white.opacity(0.48), lineWidth: 0.7)
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                    )
            }
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .background(tint, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.48), lineWidth: 0.7)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
        }
    }
}

#Preview("Driver Detail") {
    NavigationStack {
        DriverDetailScreen(driverId: "kimi-antonelli")
            .environment(AppStore())
    }
}
