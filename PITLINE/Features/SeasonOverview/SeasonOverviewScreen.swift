import SwiftUI

struct SeasonOverviewScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination

    @State private var selectedYear: Int
    @State private var selectedRound: Int = 0
    @State private var timelineMode: SeasonOverviewTimelineMode = .drivers
    @State private var dataCache: [Int: SeasonOverviewData] = [:]

    init(year: Int) {
        _selectedYear = State(initialValue: year)
    }

    private var availableYears: [Int] {
        let years = store.availableSeasons.isEmpty ? [store.snapshot.season.year] : store.availableSeasons
        return Array(Set(years + [store.snapshot.season.year])).sorted(by: >)
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: PTSpacing.md) {
                if let data = dataCache[selectedYear] {
                    let effectiveRound = selectedRound == 0
                        ? data.defaultRound
                        : min(max(selectedRound, 1), max(data.totalRounds, 1))
                    let roundSnapshot = data.snapshot(for: effectiveRound) ?? data.latestSnapshot

                    SeasonOverviewHeroCard(data: data)

                    SeasonOverviewYearSelector(
                        years: availableYears,
                        selectedYear: $selectedYear
                    )

                    SeasonRoundScrubberCard(
                        data: data,
                        snapshot: roundSnapshot,
                        selectedRound: Binding(
                            get: { effectiveRound },
                            set: { selectedRound = $0 }
                        )
                    )

                    SeasonTimelineCard(
                        snapshot: roundSnapshot,
                        mode: $timelineMode
                    )

                    SeasonGapImpactGrid(snapshot: roundSnapshot, mode: timelineMode)

                    SeasonStatsCard(stats: data.seasonStats)

                    SeasonInsightGrid(snapshot: roundSnapshot)

                    SeasonFeaturedRacesCard(year: data.year, featuredRaces: data.featuredRaces) { race in
                        openDestination(.seasonRace(year: selectedYear, raceId: race.raceId))
                    }
                } else {
                    SeasonOverviewLoadingCard()
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.safeBottom + PTSpacing.lg)
        }
        .background(ScreenBackground())
        .navigationTitle("赛季总览")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .task(id: selectedYear) {
            loadDataIfNeeded(for: selectedYear)
        }
        .onChange(of: selectedYear) { _, year in
            selectedRound = 0
            timelineMode = .drivers
            loadDataIfNeeded(for: year)
        }
    }

    private func loadDataIfNeeded(for year: Int) {
        guard dataCache[year] == nil else { return }
        dataCache[year] = makeData(for: year)
    }

    private func makeData(for year: Int) -> SeasonOverviewData {
        let repository: PitlineRepositoryProtocol = year == store.selectedSeason
            ? store.repository
            : LocalRepository(targetYear: year)
        return SeasonOverviewData(snapshot: repository.snapshot(), repository: repository)
    }
}

private struct SeasonOverviewHeroCard: View {
    var data: SeasonOverviewData

    var body: some View {
        let snapshot = data.latestSnapshot

        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .top, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: PTSpacing.sm) {
                    HStack(spacing: 8) {
                        Text(data.phaseBadge)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(PTColor.primarySoft.opacity(0.80), in: Capsule())

                        Text(data.progressRoundLabel)
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }

                    Text(verbatim: "\(data.year) F1")
                        .font(.system(size: 34, weight: .black, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)

                    SeasonLeaderSummaryLine(
                        title: "车手榜首",
                        value: driverLeaderValue(from: snapshot),
                        systemImage: "trophy.fill"
                    )
                    SeasonLeaderSummaryLine(
                        title: "车队榜首",
                        value: constructorLeaderValue(from: snapshot),
                        systemImage: "shield.fill"
                    )
                }

                Spacer(minLength: PTSpacing.sm)

                SeasonHeroProgressMark(data: data)
            }

            SeasonHeroProgressRail(data: data)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(radius: PTRadius.hero, fill: PTColor.background, stroke: PTColor.primary.opacity(0.13), elevation: 2)
        .accessibilityElement(children: .combine)
    }

    private func driverLeaderValue(from snapshot: SeasonRoundSnapshot) -> String {
        guard let row = snapshot.driverRows.first else { return "--" }
        return "\(SeasonOverviewNameLocalizer.compactDriverName(row.title)) · \(row.valueLabel)"
    }

    private func constructorLeaderValue(from snapshot: SeasonRoundSnapshot) -> String {
        guard let row = snapshot.teamRows.first else { return "--" }
        return "\(row.title) · \(row.valueLabel)"
    }
}

private struct SeasonHeroProgressRail: View {
    var data: SeasonOverviewData

    var body: some View {
        VStack(spacing: 9) {
            HStack {
                Text(data.completedRacesLabel)
                    .font(PTFont.footnoteMedium.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
                Spacer()
                Text("\(Int((data.progressFraction * 100).rounded()))%")
                    .font(PTFont.footnoteMedium.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .contentTransition(.numericText(value: data.progressFraction))
            }

            SeasonAppleProgressMeter(ratio: data.progressFraction)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.34),
                    PTColor.background.opacity(0.86)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(.white.opacity(0.72), lineWidth: 0.7)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.8)
        )
    }
}

private struct SeasonAppleProgressMeter: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var ratio: Double

    private var normalizedRatio: Double {
        min(max(ratio, 0), 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let trackHeight: CGFloat = 16
            let knobSize: CGFloat = 21
            let width = max(proxy.size.width, 1)
            let rawFillWidth = width * normalizedRatio
            let fillWidth = normalizedRatio <= 0 ? 0 : max(trackHeight, rawFillWidth)
            let knobX = min(max(rawFillWidth, knobSize / 2), width - knobSize / 2)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                PTColor.primarySoft.opacity(0.70),
                                PTColor.primarySoft.opacity(0.34)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(.white.opacity(0.76), lineWidth: 0.8)
                    )
                    .frame(height: trackHeight)
                    .shadow(color: .white.opacity(0.82), radius: 5, x: 0, y: -2)
                    .shadow(color: PTColor.primary.opacity(0.08), radius: 8, x: 0, y: 4)

                if normalizedRatio > 0 {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.18, green: 0.50, blue: 1.00),
                                    Color(red: 0.08, green: 0.42, blue: 0.98),
                                    Color(red: 0.33, green: 0.66, blue: 1.00)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(alignment: .top) {
                            Capsule()
                                .fill(.white.opacity(0.34))
                                .frame(height: 5)
                                .padding(.horizontal, 4)
                                .padding(.top, 2)
                        }
                        .overlay(
                            Capsule()
                                .strokeBorder(.white.opacity(0.42), lineWidth: 0.7)
                        )
                        .frame(width: fillWidth, height: trackHeight)
                        .shadow(color: PTColor.primary.opacity(0.28), radius: 7, x: 0, y: 4)
                        .animation(reduceMotion ? nil : Motion.liveFill, value: normalizedRatio)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    .white.opacity(0.96),
                                    Color(red: 0.42, green: 0.70, blue: 1.00),
                                    PTColor.primary
                                ],
                                center: .topLeading,
                                startRadius: 2,
                                endRadius: 16
                            )
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(.white.opacity(0.92), lineWidth: 1.2)
                        )
                        .shadow(color: PTColor.primary.opacity(0.28), radius: 8, x: 0, y: 4)
                        .frame(width: knobSize, height: knobSize)
                        .position(x: knobX, y: proxy.size.height / 2)
                        .animation(reduceMotion ? nil : Motion.spring, value: normalizedRatio)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 23)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("赛季完成度 \(Int((normalizedRatio * 100).rounded()))%")
    }
}

private struct SeasonOverviewLoadingCard: View {
    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            ProgressView()
                .tint(PTColor.primary)

            VStack(alignment: .leading, spacing: 4) {
                Text("正在整理赛季数据")
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text("车手、车队与分站走势即将载入。")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
            }

            Spacer(minLength: 0)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct SeasonHeroProgressMark: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var data: SeasonOverviewData

    var body: some View {
        let progress = data.progressFraction
        let percent = Int((progress * 100).rounded())

        ZStack {
            Circle()
                .stroke(PTColor.primarySoft.opacity(0.82), lineWidth: 8)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(PTColor.primary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : Motion.liveFill, value: progress)

            VStack(spacing: 1) {
                Text(data.progressRingLabel)
                    .font(PTFont.footnoteMedium.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                Text("\(percent)%")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .contentTransition(.numericText(value: Double(percent)))
                    .animation(reduceMotion ? nil : Motion.smooth, value: percent)
            }
        }
        .frame(width: 74, height: 74)
        .overlay(alignment: .topTrailing) {
            if let race = data.progressRace {
                Text(CountryFlag.emoji(for: race.countryFlag))
                    .font(.system(size: 17))
                    .padding(4)
                    .background(PTColor.background.opacity(0.92), in: Circle())
                    .offset(x: 5, y: -5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("赛季进度 \(percent)%，当前 \(data.progressRingLabel)")
    }
}

private struct SeasonLeaderSummaryLine: View {
    var title: String
    var value: String
    var systemImage: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 24, height: 24)
                .background(PTColor.primarySoft.opacity(0.70), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                Text(value)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
        }
    }
}

private struct SeasonHeroMetric: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(value)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(PTColor.controlFill.opacity(0.52), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}

private struct SeasonOverviewYearSelector: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var years: [Int]
    @Binding var selectedYear: Int
    @Namespace private var yearNamespace

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color.white.opacity(0.001))
                .seasonOverviewYearGlassTrack()

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    selectorContent
                }
                .scrollIndicators(.hidden)
                .clipShape(Capsule())
                .onAppear {
                    DispatchQueue.main.async {
                        center(selectedYear, proxy: proxy, animated: false)
                    }
                }
                .onChange(of: selectedYear) { _, year in
                    center(year, proxy: proxy, animated: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .clipShape(Capsule())
        .sensoryFeedback(.selection, trigger: selectedYear)
    }

    private var selectorContent: some View {
        HStack(spacing: 4) {
            ForEach(years, id: \.self) { year in
                SeasonOverviewYearChip(
                    year: year,
                    isSelected: year == selectedYear,
                    namespace: yearNamespace
                ) {
                    select(year)
                }
                .id(year)
            }
        }
        .padding(5)
    }

    private func select(_ year: Int) {
        guard year != selectedYear else { return }
        if reduceMotion {
            selectedYear = year
        } else {
            withAnimation(Motion.spring) {
                selectedYear = year
            }
        }
    }

    private func center(_ year: Int, proxy: ScrollViewProxy, animated: Bool) {
        if reduceMotion || !animated {
            proxy.scrollTo(year, anchor: .center)
        } else {
            withAnimation(Motion.smooth) {
                proxy.scrollTo(year, anchor: .center)
            }
        }
    }
}

private struct SeasonOverviewYearChip: View {
    var year: Int
    var isSelected: Bool
    var namespace: Namespace.ID
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: "\(year)")
                .font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(isSelected ? .white : PTColor.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.86)
                .frame(width: 78, height: 36)
                .background {
                    ZStack {
                        Capsule()
                            .fill(Color.white.opacity(0.001))

                        if isSelected {
                            SeasonOverviewYearSelectionCapsule()
                                .matchedGeometryEffect(id: "seasonOverviewYearSelection", in: namespace)
                        }
                    }
                }
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text(verbatim: "\(year)"))
        .accessibilityHint(isSelected ? "当前已选中" : "切换赛季")
    }
}

private struct SeasonOverviewYearSelectionCapsule: View {
    var body: some View {
        Capsule()
            .fill(PTColor.primary.opacity(0.82))
            .frame(width: 78, height: 36)
            .seasonOverviewYearSelectionSurface()
            .shadow(color: PTColor.primary.opacity(0.22), radius: 14, x: 0, y: 7)
            .shadow(color: .black.opacity(0.08), radius: 10, x: 0, y: 5)
    }
}

private extension View {
    @ViewBuilder
    func seasonOverviewYearGlassTrack() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(PTColor.primary.opacity(0.05)),
                    in: .rect(cornerRadius: PTRadius.pill)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.58), lineWidth: 0.7)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.055), radius: 18, x: 0, y: 8)
                .shadow(color: PTColor.primary.opacity(0.07), radius: 12, x: 0, y: 3)
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .background(PTColor.controlFill.opacity(0.44), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.54), lineWidth: 0.7)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.045), radius: 12, x: 0, y: 5)
        }
    }

    @ViewBuilder
    func seasonOverviewYearSelectionSurface() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(PTColor.primary.opacity(0.64))
                        .interactive(),
                    in: .rect(cornerRadius: PTRadius.pill)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.56), lineWidth: 0.8)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.22), lineWidth: 0.8)
                )
        } else {
            self
                .background(PTColor.primary.opacity(0.88), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.52), lineWidth: 0.8)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.20), lineWidth: 0.8)
                )
        }
    }
}

private struct SeasonRoundScrubberCard: View {
    var data: SeasonOverviewData
    var snapshot: SeasonRoundSnapshot
    @Binding var selectedRound: Int

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: PTSpacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("赛季时间轴")
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(snapshot.timelineContextLabel)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                Spacer(minLength: PTSpacing.sm)

                Label(snapshot.timelineStatusLabel, systemImage: snapshot.timelineStatusSystemImage)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(PTColor.primarySoft.opacity(0.62), in: Capsule())
            }

            SeasonRoundTimelinePicker(
                totalRounds: data.totalRounds,
                completedRounds: data.completedRounds,
                selectedRound: $selectedRound
            )
        }
        .padding(.horizontal, PTSpacing.md)
        .padding(.vertical, 12)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct SeasonTimelineCard: View {
    var snapshot: SeasonRoundSnapshot
    @Binding var mode: SeasonOverviewTimelineMode

    private var rows: [SeasonRankingBarItem] {
        switch mode {
        case .drivers: return snapshot.driverRows
        case .teams: return snapshot.teamRows
        case .wins: return snapshot.winRows
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("当前轮积分榜")
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(snapshot.timelineContextLabel)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                Spacer()

                Text(snapshot.roundLabel)
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(PTColor.primarySoft.opacity(0.62), in: Capsule())
            }

            SeasonTimelineModeSelector(selection: $mode)

            if rows.isEmpty {
                SeasonOverviewEmptyInline(title: "等待赛季数据", message: "该轮次尚未形成可展示的积分走势。")
            } else {
                SeasonTimelineScopeNote(text: "\(mode.label) · \(rowsSummary) · \(snapshot.timelineStatusDetail)")

                SeasonRankingFocusPanel(
                    title: focusTitle,
                    rows: focusRows,
                    maxValue: maxValue
                )

                if !remainingRows.isEmpty {
                    SeasonCompactRosterPanel(
                        title: compactTitle,
                        rows: remainingRows,
                        maxValue: maxValue
                    )
                }
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }

    private var maxValue: Double {
        max(rows.map(\.value).max() ?? 1, 1)
    }

    private var focusRows: [SeasonRankingBarItem] {
        Array(rows.prefix(3))
    }

    private var remainingRows: [SeasonRankingBarItem] {
        Array(rows.dropFirst(focusRows.count))
    }

    private var focusTitle: String {
        switch mode {
        case .drivers: return "争冠焦点"
        case .teams: return "车队头部"
        case .wins: return "胜场焦点"
        }
    }

    private var compactTitle: String {
        guard let first = remainingRows.first, let last = remainingRows.last else {
            return "其余排名"
        }
        return "其余排名 · P\(first.rank)-P\(last.rank)"
    }

    private var rowsSummary: String {
        switch mode {
        case .drivers:
            return "全部 \(rows.count) 位车手"
        case .teams:
            return "全部 \(rows.count) 支车队"
        case .wins:
            return "全部 \(rows.count) 位车手"
        }
    }
}

private struct SeasonTimelineModeSelector: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var selection: SeasonOverviewTimelineMode
    @Namespace private var namespace

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color.white.opacity(0.001))
                .seasonOverviewYearGlassTrack()

            HStack(spacing: 4) {
                ForEach(SeasonOverviewTimelineMode.allCases, id: \.self) { mode in
                    SeasonTimelineModeChip(
                        mode: mode,
                        isSelected: mode == selection,
                        namespace: namespace
                    ) {
                        select(mode)
                    }
                }
            }
            .padding(5)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .clipShape(Capsule())
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func select(_ mode: SeasonOverviewTimelineMode) {
        guard mode != selection else { return }
        if reduceMotion {
            selection = mode
        } else {
            withAnimation(Motion.spring) {
                selection = mode
            }
        }
    }
}

private struct SeasonTimelineModeChip: View {
    var mode: SeasonOverviewTimelineMode
    var isSelected: Bool
    var namespace: Namespace.ID
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(mode.label)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(isSelected ? .white : PTColor.primary.opacity(0.82))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, minHeight: 38, maxHeight: 38)
                .background {
                    ZStack {
                        Capsule()
                            .fill(Color.white.opacity(0.001))

                        if isSelected {
                            Capsule()
                                .fill(PTColor.primary.opacity(0.82))
                                .seasonOverviewYearSelectionSurface()
                                .shadow(color: PTColor.primary.opacity(0.20), radius: 14, x: 0, y: 7)
                                .shadow(color: .black.opacity(0.07), radius: 10, x: 0, y: 5)
                                .matchedGeometryEffect(id: "seasonTimelineModeSelection", in: namespace)
                        }
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(mode.label)
        .accessibilityHint(isSelected ? "当前已选中" : "切换时间线")
    }
}

private struct SeasonRankingFocusPanel: View {
    var title: String
    var rows: [SeasonRankingBarItem]
    var maxValue: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label(title, systemImage: "chart.bar.xaxis")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                Spacer()
                Text("前 \(rows.count)")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
            }

            VStack(spacing: 8) {
                ForEach(rows) { row in
                    SeasonRankingBarRow(row: row, maxValue: maxValue)
                }
            }
        }
        .padding(10)
        .background(PTColor.primarySoft.opacity(0.18), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
        )
    }
}

private struct SeasonCompactRosterPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false

    var title: String
    var rows: [SeasonRankingBarItem]
    var maxValue: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                Spacer()
                Text("\(rows.count)")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PTColor.primarySoft.opacity(0.62), in: Capsule())
            }

            VStack(spacing: 6) {
                ForEach(visibleRows) { row in
                    SeasonCompactRankingRow(row: row, maxValue: maxValue)
                }
            }

            if canToggleRows {
                Button {
                    toggleRows()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text(isExpanded ? "收起排名" : "展开全部 \(rows.count) 项")
                            .font(PTFont.caption)
                    }
                    .foregroundStyle(PTColor.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(PTColor.primarySoft.opacity(0.48), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(10)
        .background(PTColor.controlFill.opacity(0.28), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
    }

    private var collapsedLimit: Int {
        6
    }

    private var visibleRows: [SeasonRankingBarItem] {
        isExpanded ? rows : Array(rows.prefix(collapsedLimit))
    }

    private var canToggleRows: Bool {
        rows.count > collapsedLimit
    }

    private func toggleRows() {
        if reduceMotion {
            isExpanded.toggle()
        } else {
            withAnimation(Motion.smooth) {
                isExpanded.toggle()
            }
        }
    }
}

private struct SeasonCompactRankingRow: View {
    var row: SeasonRankingBarItem
    var maxValue: Double

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 8) {
                Text("P\(row.rank)")
                    .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
                    .frame(width: 32, alignment: .leading)

                VStack(alignment: .leading, spacing: 1) {
                    Text(row.title)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text(row.subtitle)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(PTColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                Spacer(minLength: 6)

                Text(row.valueLabel)
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            SeasonInlineProgressBar(ratio: barRatio, height: 3, fill: PTColor.primary.opacity(0.28), track: PTColor.primarySoft.opacity(0.62))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(PTColor.background.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.rank)，\(row.title)，\(row.valueLabel)")
    }

    private var barRatio: Double {
        guard maxValue > 0 else { return 0 }
        return min(max(row.value / maxValue, 0), 1)
    }
}

private struct SeasonTimelineScopeNote: View {
    var text: String

    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(PTFont.caption)
            .foregroundStyle(PTColor.textSecondary)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(PTColor.primarySoft.opacity(0.32), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}

private struct SeasonInlineProgressBar: View {
    var ratio: Double
    var height: CGFloat
    var fill: Color
    var track: Color

    var body: some View {
        Capsule()
            .fill(track)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(fill)
                    .scaleEffect(x: CGFloat(min(max(ratio, 0), 1)), y: 1, anchor: .leading)
            }
            .frame(height: height)
    }
}

private struct SeasonRoundTimelinePicker: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var totalRounds: Int
    var completedRounds: Int
    @Binding var selectedRound: Int

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    ForEach(1...max(totalRounds, 1), id: \.self) { round in
                        Button {
                            select(round)
                        } label: {
                            VStack(spacing: 5) {
                                Capsule()
                                    .fill(color(for: round))
                                    .frame(width: round == selectedRound ? 42 : 28, height: 8)
                                    .overlay {
                                        if round == selectedRound {
                                            Text(String(format: "%02d", round))
                                                .font(.system(size: 8, weight: .bold, design: .rounded).monospacedDigit())
                                                .foregroundStyle(.white)
                                                .contentTransition(.numericText(value: Double(round)))
                                        }
                                    }

                                Text("R\(round)")
                                    .font(.system(size: 9, weight: round == selectedRound ? .bold : .medium, design: .rounded).monospacedDigit())
                                    .foregroundStyle(round == selectedRound ? PTColor.primary : PTColor.textSecondary)
                            }
                            .frame(width: 42)
                        }
                        .buttonStyle(.pressable)
                        .id(round)
                        .accessibilityLabel("第 \(round) 轮")
                    }
                }
                .padding(.horizontal, 2)
            }
            .scrollIndicators(.hidden)
            .onAppear {
                DispatchQueue.main.async {
                    center(selectedRound, proxy: proxy, animated: false)
                }
            }
            .onChange(of: selectedRound) { _, round in
                center(round, proxy: proxy, animated: true)
            }
        }
        .sensoryFeedback(.selection, trigger: selectedRound)
    }

    private func color(for round: Int) -> Color {
        if round == selectedRound { return PTColor.primary }
        if round <= completedRounds { return PTColor.primary.opacity(0.42) }
        return PTColor.primarySoft.opacity(0.82)
    }

    private func select(_ round: Int) {
        guard round != selectedRound else { return }
        if reduceMotion {
            selectedRound = round
        } else {
            withAnimation(Motion.spring) {
                selectedRound = round
            }
        }
    }

    private func center(_ round: Int, proxy: ScrollViewProxy, animated: Bool) {
        if reduceMotion || !animated {
            proxy.scrollTo(round, anchor: .center)
        } else {
            withAnimation(Motion.smooth) {
                proxy.scrollTo(round, anchor: .center)
            }
        }
    }
}

private struct SeasonRankingBarRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var row: SeasonRankingBarItem
    var maxValue: Double

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 1) {
                Text("P")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textSecondary)
                Text(String(format: "%02d", row.rank))
                    .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(row.rank <= 3 ? PTColor.primary : PTColor.textPrimary)
            }
            .frame(width: 34, height: 42)
            .background(rankFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                Text(row.title)
                    .font(row.rank <= 3 ? PTFont.bodyMedium : PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer()
                Text(row.valueLabel)
                    .font(row.rank <= 3 ? PTFont.footnoteMedium.monospacedDigit() : PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                        .contentTransition(.numericText(value: row.value))
                        .animation(reduceMotion ? nil : Motion.smooth, value: row.value)
                }

                SeasonInlineProgressBar(
                    ratio: barRatio,
                    height: 8,
                    fill: row.rank == 1 ? PTColor.primary : PTColor.primary.opacity(0.36),
                    track: PTColor.primarySoft.opacity(0.72)
                )
                .animation(reduceMotion ? nil : Motion.liveFill, value: barRatio)

                Text(row.subtitle)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .background(PTColor.background.opacity(row.rank == 1 ? 0.90 : 0.76), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(row.rank == 1 ? PTColor.primary.opacity(0.10) : PTColor.cardStroke.opacity(0.60), lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.rank)，\(row.title)，\(row.valueLabel)")
    }

    private var barRatio: Double {
        guard maxValue > 0 else { return 0 }
        return min(max(row.value / maxValue, 0), 1)
    }

    private var rankFill: Color {
        row.rank <= 3 ? PTColor.primarySoft.opacity(0.86) : PTColor.controlFill.opacity(0.70)
    }
}

private struct SeasonGapImpactGrid: View {
    var snapshot: SeasonRoundSnapshot
    var mode: SeasonOverviewTimelineMode

    var body: some View {
        SeasonGapImpactCard(context: SeasonGapDisplayContext(snapshot: snapshot, mode: mode))
    }
}

private struct SeasonGapImpactCard: View {
    var context: SeasonGapDisplayContext

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .center, spacing: PTSpacing.sm) {
                HomeSectionTitle("冠军差距")

                Spacer(minLength: PTSpacing.sm)

                Label(context.roundLabel, systemImage: "flag.checkered")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(PTColor.primarySoft.opacity(0.66), in: Capsule())
            }

            HStack(alignment: .top, spacing: PTSpacing.sm) {
                SeasonGapLeaderTile(context: context)
                SeasonRoundImpactTile(title: context.impactTitle, impact: context.impact)
            }

            if context.rows.isEmpty {
                SeasonOverviewEmptyInline(title: "暂无分差", message: context.emptyMessage)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Label(context.chaserTitle, systemImage: "chart.bar.xaxis")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)

                    VStack(spacing: 8) {
                        ForEach(context.visibleRows) { row in
                            SeasonGapBarRow(row: row, maxGap: context.maxGap, unit: context.unit)
                        }
                        if context.rows.count > context.visibleRows.count {
                            SeasonGapSummaryRow(
                                hiddenCount: context.rows.count - context.visibleRows.count,
                                hiddenUnit: context.hiddenUnit,
                                maxTailGap: context.rows.last?.gap ?? 0,
                                unit: context.unit
                            )
                        }
                    }
                }
                .padding(12)
                .background(PTColor.controlFill.opacity(0.28), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                        .strokeBorder(PTColor.cardStroke.opacity(0.72), lineWidth: 0.7)
                )
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct SeasonGapLeaderTile: View {
    var context: SeasonGapDisplayContext

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(context.metricTitle, systemImage: "arrow.left.and.right")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

            Text(context.leaderGapLabel)
                .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Text(gapDetail)
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.76)

            Spacer(minLength: 0)

                Text(context.leaderCaption)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 154, maxHeight: 154, alignment: .topLeading)
        .background(PTColor.primarySoft.opacity(0.30), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
        )
    }

    private var gapDetail: String {
        guard let chaser = context.firstChaser else {
            return "\(context.leaderName) 暂无可计算追赶差距"
        }
        return "P\(chaser.rank) \(chaser.title) 距 \(context.leaderName)"
    }
}

private struct SeasonRoundImpactTile: View {
    var title: String
    var impact: SeasonRoundImpact

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Label(title, systemImage: "chart.line.uptrend.xyaxis")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            Text(impact.value)
                .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
                .contentTransition(.numericText())

            Text(impact.title)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.76)

            Text(impact.detail)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 154, maxHeight: 154, alignment: .topLeading)
        .background(PTColor.controlFill.opacity(0.34), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}

private struct SeasonGapBarRow: View {
    var row: SeasonGapRow
    var maxGap: Double
    var unit: String

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text("P\(row.rank)")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
                    .frame(width: 30, alignment: .leading)
                Text(row.title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Spacer()
                Text("-\(formatPoints(row.gap)) \(unit)")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
            }

            SeasonInlineProgressBar(
                ratio: gapRatio,
                height: 6,
                fill: PTColor.primary.opacity(0.46),
                track: PTColor.primarySoft.opacity(0.62)
            )
        }
    }

    private var gapRatio: Double {
        min(max(row.gap / maxGap, 0), 1)
    }
}

private struct SeasonGapSummaryRow: View {
    var hiddenCount: Int
    var hiddenUnit: String
    var maxTailGap: Double
    var unit: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "ellipsis")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 28, height: 22)
                .background(PTColor.primarySoft.opacity(0.56), in: Capsule())

            Text("后续 \(hiddenCount) \(hiddenUnit)")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

            Spacer()

            Text("最大 -\(formatPoints(maxTailGap)) \(unit)")
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
        }
        .padding(.top, 2)
    }
}

private struct SeasonGapDisplayContext: Hashable {
    var roundLabel: String
    var leader: SeasonRankingBarItem?
    var rows: [SeasonGapRow]
    var impact: SeasonRoundImpact
    var metricTitle: String
    var impactTitle: String
    var chaserTitle: String
    var emptyMessage: String
    var hiddenUnit: String
    var unit: String

    init(snapshot: SeasonRoundSnapshot, mode: SeasonOverviewTimelineMode) {
        roundLabel = snapshot.roundLabel
        switch mode {
        case .drivers:
            leader = snapshot.driverRows.first
            rows = snapshot.driverGapRows
            impact = snapshot.impact
            metricTitle = "距车手榜首"
            impactTitle = "车手榜影响"
            chaserTitle = "追赶车手"
            emptyMessage = "需要至少两名车手有积分。"
            hiddenUnit = "位"
            unit = "分"
        case .teams:
            leader = snapshot.teamRows.first
            rows = snapshot.teamGapRows
            impact = snapshot.teamImpact
            metricTitle = "距车队榜首"
            impactTitle = "车队榜影响"
            chaserTitle = "追赶车队"
            emptyMessage = "需要至少两支车队有积分。"
            hiddenUnit = "支"
            unit = "分"
        case .wins:
            let winRows = snapshot.winRows.filter { $0.value > 0 }
            leader = winRows.first
            rows = SeasonRoundSnapshot.makeGaps(from: winRows)
            impact = SeasonRoundImpact(
                title: "胜场走势",
                detail: "按当前轮次累计分站胜场比较。",
                value: winRows.first?.valueLabel ?? "--"
            )
            metricTitle = "距胜场榜首"
            impactTitle = "胜场榜影响"
            chaserTitle = "追赶车手"
            emptyMessage = "需要至少两名车手有分站胜场。"
            hiddenUnit = "位"
            unit = "胜"
        }
    }

    var visibleRows: [SeasonGapRow] {
        Array(rows.prefix(4))
    }

    var maxGap: Double {
        max(rows.map(\.gap).max() ?? 1, 1)
    }

    var firstChaser: SeasonGapRow? {
        rows.first
    }

    var leaderName: String {
        leader?.title ?? leader?.code ?? "--"
    }

    var leaderGapLabel: String {
        firstChaser.map { "\(formatPoints($0.gap)) \(unit)" } ?? "--"
    }

    var leaderCaption: String {
        guard let leader else { return "榜首 --" }
        return "榜首 \(leader.title)"
    }
}

private struct SeasonStatsCard: View {
    var stats: [SeasonOverviewStat]

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HomeSectionTitle("赛季表现统计")
            if let primaryStat = stats.first {
                SeasonStatHeroTile(stat: primaryStat)
            }
            if !pairedStats.isEmpty {
                LazyVGrid(columns: bentoColumns, spacing: PTSpacing.sm) {
                    ForEach(pairedStats) { stat in
                        SeasonStatBentoTile(stat: stat)
                    }
                }
            }
            ForEach(trailingStats) { stat in
                SeasonStatWideTile(stat: stat)
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }

    private var secondaryStats: [SeasonOverviewStat] {
        Array(stats.dropFirst())
    }

    private var pairedStats: [SeasonOverviewStat] {
        secondaryStats.count > 2 ? Array(secondaryStats.prefix(2)) : secondaryStats
    }

    private var trailingStats: [SeasonOverviewStat] {
        Array(secondaryStats.dropFirst(pairedStats.count))
    }

    private var bentoColumns: [GridItem] {
        [
            GridItem(.flexible(), spacing: PTSpacing.sm),
            GridItem(.flexible(), spacing: PTSpacing.sm)
        ]
    }
}

private struct SeasonInsightGrid: View {
    var snapshot: SeasonRoundSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            SeasonTeamContributionCard(contribution: snapshot.teamContribution)
            SeasonWinsDistributionCard(items: snapshot.winsDistribution)
        }
    }
}

private struct SeasonStatWideTile: View {
    var stat: SeasonOverviewStat

    var body: some View {
        HStack(alignment: .center, spacing: PTSpacing.sm) {
            Image(systemName: stat.systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 34, height: 34)
                .background(PTColor.primarySoft.opacity(0.64), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(stat.title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                Text(displayCaption)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }

            Spacer(minLength: PTSpacing.sm)

            Text(displayValue)
                .font(.system(size: 20, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(PTColor.controlFill.opacity(0.30), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.64), lineWidth: 0.7)
        )
    }

    private var displayValue: String {
        stat.detail == "分" ? "\(stat.value) 分" : "\(stat.value) \(stat.detail)"
    }

    private var displayCaption: String {
        if stat.title == "获胜车手" {
            return "不同分站冠军"
        }
        return "赛季统计"
    }
}

private struct SeasonStatHeroTile: View {
    var stat: SeasonOverviewStat

    var body: some View {
        HStack(alignment: .center, spacing: PTSpacing.md) {
            Image(systemName: stat.systemImage)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 42, height: 42)
                .background(PTColor.primarySoft.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(stat.title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                Text(displayValue)
                    .font(.system(size: 28, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
            }

            Spacer(minLength: PTSpacing.sm)

            Text(displayDetail)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(PTColor.primarySoft.opacity(0.62), in: Capsule())
        }
        .padding(12)
        .background(PTColor.primarySoft.opacity(0.20), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
        )
    }

    private var displayValue: String {
        stat.detail == "分" ? "\(stat.value) 分" : stat.value
    }

    private var displayDetail: String {
        stat.detail == "分" ? "赛季累计" : stat.detail
    }
}

private struct SeasonStatBentoTile: View {
    var stat: SeasonOverviewStat

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(stat.title, systemImage: stat.systemImage)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            Text(displayValue)
                .font(.system(size: 23, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Spacer(minLength: 0)

            Text(displayDetail)
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 118, maxHeight: 118, alignment: .topLeading)
        .background(PTColor.controlFill.opacity(0.34), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.72), lineWidth: 0.7)
        )
    }

    private var displayValue: String {
        stat.detail == "分" ? "\(stat.value) 分" : stat.value
    }

    private var displayDetail: String {
        stat.detail == "分" ? "赛季累计" : stat.detail
    }
}

private struct SeasonTeamContributionCard: View {
    var contribution: SeasonTeamContribution?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("车队贡献", systemImage: "person.2.fill")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

            if let contribution {
                Text(contribution.teamName)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)

                ForEach(contribution.drivers.prefix(3)) { driver in
                    SeasonShareRow(title: SeasonOverviewNameLocalizer.compactDriverName(driver.name), value: "\(formatPoints(driver.points)) 分", share: driver.share)
                }

                Spacer(minLength: 0)

                Text("合计 \(formatPoints(contribution.totalPoints)) 分")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
            } else {
                SeasonOverviewEmptyInline(title: "等待贡献数据", message: "该轮次暂无车队积分贡献。")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: SeasonInsightLayout.minCardHeight, alignment: .topLeading)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
    }
}

private struct SeasonWinsDistributionCard: View {
    var items: [SeasonDistributionItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("胜场分布", systemImage: "flag.checkered")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

            if items.isEmpty {
                SeasonOverviewEmptyInline(title: "暂无胜场", message: "完赛后将显示胜场分布。")
            } else {
                ForEach(visibleItems) { item in
                    SeasonShareRow(title: SeasonOverviewNameLocalizer.compactDriverName(item.title), value: "\(item.value) 胜", share: item.share)
                }
                if hiddenItemCount > 0 {
                    Text("其余 \(hiddenItemCount) 位获胜车手")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }
                Spacer(minLength: 0)
                Text("合计 \(totalWins) 胜")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: SeasonInsightLayout.minCardHeight, alignment: .topLeading)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
    }

    private var visibleItems: [SeasonDistributionItem] {
        Array(items.prefix(4))
    }

    private var hiddenItemCount: Int {
        max(items.count - visibleItems.count, 0)
    }

    private var totalWins: Int {
        items.reduce(0) { $0 + $1.value }
    }
}

private enum SeasonInsightLayout {
    static let minCardHeight: CGFloat = 188
}

private struct SeasonShareRow: View {
    var title: String
    var value: String
    var share: Double

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textPrimary)
                Spacer()
                Text(value)
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
            }
            SeasonInlineProgressBar(
                ratio: normalizedShare,
                height: 6,
                fill: PTColor.primary,
                track: PTColor.primarySoft.opacity(0.70)
            )
            Text("\(sharePercent)%")
                .font(.system(size: 9, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var normalizedShare: Double {
        min(max(share, 0), 1)
    }

    private var sharePercent: Int {
        Int((normalizedShare * 100).rounded())
    }
}

private struct SeasonFeaturedRacesCard: View {
    var year: Int
    var featuredRaces: [SeasonFeaturedRace]
    var onOpen: (SeasonFeaturedRace) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .firstTextBaseline, spacing: PTSpacing.sm) {
                Text("年度精彩分站")
                    .font(PTFont.sectionTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Spacer(minLength: PTSpacing.sm)

                Text(summaryLabel)
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
            }

            if featuredRaces.isEmpty {
                SeasonOverviewEmptyInline(title: "等待精彩分站", message: "赛季形成足够报道与结果后，将汇总官方与权威媒体看点。")
            } else {
                VStack(spacing: PTSpacing.sm) {
                    if let leadRace {
                        Button {
                            onOpen(leadRace)
                        } label: {
                            SeasonFeaturedRaceHeroRow(race: leadRace)
                        }
                        .buttonStyle(.pressable)
                    }

                    if !remainingRaces.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(Array(remainingRaces.enumerated()), id: \.element.id) { index, race in
                                Button {
                                    onOpen(race)
                                } label: {
                                    SeasonFeaturedRaceListRow(race: race)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 11)
                                }
                                .buttonStyle(.pressable)

                                if index < remainingRaces.count - 1 {
                                    SeasonListDivider()
                                        .padding(.leading, 72)
                                }
                            }
                        }
                        .background(PTColor.controlFill.opacity(0.22), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                                .strokeBorder(PTColor.cardStroke.opacity(0.60), lineWidth: 0.7)
                        )
                    }
                }
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }

    private var leadRace: SeasonFeaturedRace? {
        featuredRaces.first
    }

    private var remainingRaces: [SeasonFeaturedRace] {
        Array(featuredRaces.dropFirst())
    }

    private var summaryLabel: String {
        guard let first = featuredRaces.first, let last = featuredRaces.last else {
            return "\(year) · 0 场"
        }
        let ratingRange = first.rating == last.rating ? first.rating : "\(first.rating) 至 \(last.rating)"
        return "\(year) · \(featuredRaces.count) 场 · \(ratingRange)"
    }
}

private struct SeasonFeaturedRaceHeroRow: View {
    var race: SeasonFeaturedRace

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.sm) {
            VStack(spacing: 5) {
                Text(race.roundLabel)
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.primary)

                Text(race.rating)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(PTColor.primary, in: Circle())
            }
            .frame(width: 52)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 6) {
                    Text(CountryFlag.emoji(for: race.countryFlag))
                        .frame(width: 22)

                    Text(race.raceName)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Spacer(minLength: 4)

                    Text("第 \(String(format: "%02d", race.rank))")
                        .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textTertiary)
                }

                Text("冠军 \(race.winner)")
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text(race.headline)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)

                Text(race.detail)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    ForEach(Array(race.tags.prefix(2)), id: \.self) { tag in
                        SeasonFeaturedRaceChip(text: tag, isPrimary: true)
                    }
                    Spacer(minLength: 0)
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(PTColor.textTertiary)
                .padding(.top, 5)
        }
        .padding(12)
        .background(PTColor.primarySoft.opacity(0.20), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
        )
        .accessibilityElement(children: .combine)
    }
}

private struct SeasonFeaturedRaceListRow: View {
    var race: SeasonFeaturedRace

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.sm) {
            VStack(spacing: 5) {
                Text(race.roundLabel)
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.primary)

                Text(race.rating)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PTColor.primary, in: Capsule())
            }
            .frame(width: 48)

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .center, spacing: 6) {
                    Text(CountryFlag.emoji(for: race.countryFlag))
                        .frame(width: 22)

                    Text(race.raceName)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)

                    Spacer(minLength: 4)

                    Text("第 \(String(format: "%02d", race.rank))")
                        .font(.system(size: 10, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textTertiary)
                }

                Text("冠军 \(race.winner)")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text(race.detail)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    ForEach(Array(race.tags.prefix(2)), id: \.self) { tag in
                        SeasonFeaturedRaceChip(text: tag, isPrimary: true)
                    }
                    Spacer(minLength: 0)
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(PTColor.textTertiary)
                .padding(.top, 5)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SeasonListDivider: View {
    var body: some View {
        Rectangle()
            .fill(PTColor.cardStroke.opacity(0.72))
            .frame(height: 0.7)
    }
}

private struct SeasonFeaturedRaceChip: View {
    var text: String
    var isPrimary: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(isPrimary ? PTColor.primary : PTColor.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background((isPrimary ? PTColor.primarySoft : PTColor.controlFill).opacity(isPrimary ? 0.72 : 0.56), in: Capsule())
    }
}

private struct SeasonOverviewEmptyInline: View {
    var title: String
    var message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
            Text(message)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview("Season Overview") {
    NavigationStack {
        SeasonOverviewScreen(year: 2026)
            .environment(AppStore())
    }
}
