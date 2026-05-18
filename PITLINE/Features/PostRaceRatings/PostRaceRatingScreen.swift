import SwiftUI

struct PostRaceRatingScreen: View {
    @Environment(AppStore.self) private var store

    var raceId: String
    var seasonYear: Int? = nil

    @State private var ratingStore = PostRaceRatingLocalStore()
    @State private var picksStore = PicksLocalStore()
    @State private var data: PostRaceRatingData?
    @State private var loadedKey: String?
    @State private var didLoad = false
    @State private var scores: [PostRaceRatingMetric: Int] = [:]
    @State private var selectedTags: Set<PostRaceRatingTag> = []
    @State private var bestDriverId: String?
    @State private var didSubmit = false
    @State private var isEditingSubmittedRating = false

    private var loadKey: String {
        "\(raceId)|season=\(seasonYear ?? store.selectedSeason)"
    }

    private var currentScore: RaceExperienceRating {
        RaceExperienceRating(scores: scores)
    }

    private var canSubmit: Bool {
        currentScore.isComplete && bestDriverId != nil
    }

    var body: some View {
        Group {
            if loadedKey == loadKey, let data {
                content(data)
            } else {
                EmptyStateView(
                    title: loadedKey == loadKey && didLoad ? "评分赛站不存在" : "正在加载 Fan Review",
                    message: loadedKey == loadKey && didLoad
                        ? "当前本地数据快照中没有找到这个赛站。"
                        : "正在读取本地赛果、领奖台与车手数据。"
                )
                .padding()
                .pitlineBackground()
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: loadKey) {
            loadData(for: loadKey)
        }
        .onAppear {
            ratingStore.reload()
            picksStore.reload()
            if let data {
                syncDraft(data: data)
            }
        }
    }

    @ViewBuilder
    private func content(_ data: PostRaceRatingData) -> some View {
        let racePrediction = picksStore.prediction(seasonYear: data.seasonYear, raceId: data.race.id)
        let hasSubmitted = didSubmit || ratingStore.rating(seasonYear: data.seasonYear, raceId: data.race.id) != nil
        let bestDriver = data.candidate(for: bestDriverId)
        let communityPreview = PostRaceCommunityPreviewData.make(
            candidates: data.candidates,
            bestDriver: bestDriver,
            racePrediction: racePrediction
        )

        ScrollView {
            VStack(spacing: PTSpacing.md) {
                PostRaceContextHeader(data: data)

                VStack(alignment: .leading, spacing: PTSpacing.xs) {
                    Text("本站评价")
                        .font(PTFont.sectionTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("为已经结束的比赛打分，并选择你认为本站表现最好的车手。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if !data.canRate {
                    PostRaceUnavailableCard()
                } else {
                    PostRacePodiumRecapCard(data: data)
                    PostRacePredictionReviewCard(
                        data: data,
                        prediction: racePrediction
                    )

                    if hasSubmitted {
                        PostRaceSubmittedCard(
                            score: currentScore,
                            bestDriver: bestDriver,
                            selectedTags: orderedSelectedTags,
                            previewData: communityPreview,
                            isEditing: isEditingSubmittedRating,
                            onEdit: toggleSubmittedEditing
                        )
                    }

                    if !hasSubmitted || isEditingSubmittedRating {
                        PostRaceScoreEditorCard(scores: $scores)
                        PostRaceTagSelectorCard(selectedTags: $selectedTags)
                        PostRaceBestDriverCard(
                            candidates: data.candidates,
                            selection: $bestDriverId
                        )

                        Button(action: { saveRating(data: data) }) {
                            HStack(spacing: PTSpacing.xs) {
                                Image(systemName: canSubmit ? "checkmark.seal.fill" : "star.slash")
                                Text(canSubmit ? "提交评价" : "完成评分与最佳车手选择后提交")
                            }
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(canSubmit ? .white : PTColor.textTertiary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(
                                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                                    .fill(canSubmit ? PTColor.primary : PTColor.controlFill)
                            )
                        }
                        .buttonStyle(.pressable)
                        .disabled(!canSubmit)
                    }
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.safeBottom + PTSpacing.lg)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }

    private var orderedSelectedTags: [PostRaceRatingTag] {
        PostRaceRatingTag.allCases.filter { selectedTags.contains($0) }
    }

    @MainActor
    private func loadData(for key: String) {
        didLoad = false
        let repository = makeRepository()
        guard let race = repository.findRace(raceId) else {
            data = nil
            loadedKey = key
            didLoad = true
            return
        }

        let detail = RaceDetailData(
            race: race,
            snapshot: repository.snapshot(),
            repository: repository
        )
        let ratingData = PostRaceRatingData(detail: detail, repository: repository)
        data = ratingData
        loadedKey = key
        didLoad = true
        ratingStore.reload()
        picksStore.reload()
        syncDraft(data: ratingData)
    }

    private func makeRepository() -> PitlineRepositoryProtocol {
        let year = seasonYear ?? store.selectedSeason
        if year == store.snapshot.season.year {
            return store.repository
        }
        return LocalRepository(targetYear: year)
    }

    private func syncDraft(data: PostRaceRatingData) {
        guard let saved = ratingStore.rating(seasonYear: data.seasonYear, raceId: data.race.id) else {
            scores = [:]
            selectedTags = []
            bestDriverId = data.candidates.first?.id
            didSubmit = false
            isEditingSubmittedRating = false
            return
        }

        scores = saved.raceScore.scores
        selectedTags = Set(saved.selectedTags)
        bestDriverId = saved.bestDriverId
        didSubmit = true
        isEditingSubmittedRating = false
    }

    private func saveRating(data: PostRaceRatingData) {
        guard canSubmit else { return }
        let didSave = ratingStore.save(
            raceScore: currentScore,
            bestDriverId: bestDriverId,
            selectedTags: orderedSelectedTags,
            seasonYear: data.seasonYear,
            raceId: data.race.id
        )
        if didSave {
            didSubmit = true
            isEditingSubmittedRating = false
            ratingStore.reload()
        }
    }

    private func toggleSubmittedEditing() {
        withAnimation(Motion.smooth) {
            isEditingSubmittedRating.toggle()
        }
    }
}

private struct PostRaceContextHeader: View {
    var data: PostRaceRatingData

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 7) {
                        Image(systemName: "flag.checkered.circle.fill")
                            .foregroundStyle(PTColor.primary)
                        Text(data.raceName)
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.74)
                    }

                    Text("\(data.roundLabel) · \(data.dateRange)")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(data.circuitName)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: PTSpacing.sm)

                VStack(spacing: 4) {
                    Text(data.statusLabel)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                    Text(data.canRate ? "可评价" : "未开放")
                        .font(PTFont.statSmall)
                        .foregroundStyle(data.canRate ? PTColor.primary : PTColor.textTertiary)
                        .monospacedDigit()
                }
                .padding(.horizontal, PTSpacing.md)
                .padding(.vertical, 12)
                .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )
            }
        }
        .padding(PTSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct PostRaceUnavailableCard: View {
    var body: some View {
        DetailSectionCard(title: "暂不可评价", meta: "本地模式") {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: "clock.badge.exclamationmark", accent: PTColor.textSecondary)
                VStack(alignment: .leading, spacing: 4) {
                    Text("赛后评分会在比赛结束并存在本地赛果后开放。")
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("当前不会生成社区分数，也不会使用真实在线数据。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                }
            }
            .padding(.vertical, 10)
        }
    }
}

private struct PostRacePodiumRecapCard: View {
    var data: PostRaceRatingData

    var body: some View {
        DetailSectionCard(title: "本站回顾", meta: "本地赛果") {
            VStack(spacing: PTSpacing.sm) {
                if podiumItems.isEmpty {
                    Text("当前本地档案暂无领奖台数据。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                } else {
                    PitlinePodiumView(items: podiumItems, style: .compact)
                }

                HStack(spacing: PTSpacing.xs) {
                    PostRaceMiniStat(title: "天气", value: data.weather.title)
                    PostRaceMiniStat(title: "赛会事件", value: "\(data.controlEventCount)")
                    PostRaceMiniStat(title: "候选车手", value: "\(data.candidates.count)")
                }
            }
            .padding(.vertical, 10)
        }
    }

    private var podiumItems: [PodiumDisplayItem] {
        data.podium.map {
            PodiumDisplayItem(
                position: $0.position,
                code: $0.driverCode,
                name: $0.driverName,
                points: $0.points,
                driver: $0.driver,
                team: $0.team
            )
        }
    }
}

private struct PostRacePredictionReviewCard: View {
    var data: PostRaceRatingData
    var prediction: PicksPrediction?

    var body: some View {
        DetailSectionCard(title: "赛前预测联动", meta: "本地记录") {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                if let prediction {
                    let raceSelection = prediction.prediction(for: .race)?.selection
                    HStack(alignment: .center, spacing: PTSpacing.md) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("你的正赛预测")
                                .font(PTFont.bodyMedium)
                                .foregroundStyle(PTColor.textPrimary)
                            VStack(alignment: .leading, spacing: 5) {
                                predictionRow(slot: .p1, driverId: raceSelection?.p1DriverId)
                                predictionRow(slot: .p2, driverId: raceSelection?.p2DriverId)
                                predictionRow(slot: .p3, driverId: raceSelection?.p3DriverId)
                            }
                        }
                        Spacer(minLength: PTSpacing.sm)
                        VStack(spacing: 2) {
                            Text("\(prediction.sessionPredictions.count)")
                                .font(PTFont.statMedium)
                                .foregroundStyle(PTColor.textPrimary)
                            Text("场次")
                                .font(PTFont.caption)
                                .foregroundStyle(PTColor.textTertiary)
                        }
                        .frame(width: 76)
                    }
                } else {
                    HStack(alignment: .top, spacing: PTSpacing.sm) {
                        HomeIconBadge(systemImage: "checklist.unchecked", accent: PTColor.textSecondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("这一站没有本地赛前预测记录。")
                                .font(PTFont.bodyMedium)
                                .foregroundStyle(PTColor.textPrimary)
                            Text("后续版本可把赛前预测命中情况与赛后评分放在同一张复盘卡里。")
                                .font(PTFont.footnote)
                                .foregroundStyle(PTColor.textSecondary)
                        }
                    }
                }
            }
            .padding(.vertical, 10)
        }
    }

    private func predictionRow(slot: PicksPodiumSlot, driverId: String?) -> some View {
        HStack(spacing: 8) {
            Text(slot.label)
                .font(PTFont.label.monospacedDigit())
                .foregroundStyle(PTColor.primary)
                .frame(width: 32, height: 24)
                .background(PTColor.primarySoft.opacity(0.7), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(driverName(driverId))
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private func driverName(_ driverId: String?) -> String {
        guard let driverId else { return "未选择" }
        if let candidate = data.candidate(for: driverId) {
            return candidate.displayName
        }
        return driverId
    }
}

private struct PostRaceScoreEditorCard: View {
    @Binding var scores: [PostRaceRatingMetric: Int]

    var body: some View {
        DetailSectionCard(title: "本站评价", meta: "每项 10 分") {
            VStack(spacing: 0) {
                ForEach(PostRaceRatingMetric.allCases) { metric in
                    PostRaceScoreRow(
                        metric: metric,
                        score: Binding(
                            get: { scores[metric, default: 0] },
                            set: { scores[metric] = $0 }
                        )
                    )

                    if metric != PostRaceRatingMetric.allCases.last {
                        Divider().padding(.leading, 48)
                    }
                }
            }
        }
    }
}

private struct PostRaceScoreRow: View {
    var metric: PostRaceRatingMetric
    @Binding var score: Int

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            HStack(spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: metric.systemImage, accent: PTColor.primary)

                VStack(alignment: .leading, spacing: 2) {
                    Text(metric.title)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(metric.subtitle)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }

                Spacer(minLength: PTSpacing.sm)

                Text(score > 0 ? "\(score)/10" : "--/10")
                    .font(PTFont.bodyMedium.monospacedDigit())
                    .foregroundStyle(score > 0 ? PTColor.primary : PTColor.textTertiary)
                    .frame(width: 58, alignment: .trailing)
            }

            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        score = star * 2
                    } label: {
                        Image(systemName: score >= star * 2 ? "star.fill" : "star")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(score >= star * 2 ? PTColor.primary : PTColor.textTertiary.opacity(0.55))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(metric.title) \(star * 2) 分")
                }
            }
            .padding(.leading, 48)
        }
        .padding(.vertical, 12)
    }
}

private struct PostRaceTagSelectorCard: View {
    @Binding var selectedTags: Set<PostRaceRatingTag>

    private let columns = [
        GridItem(.flexible(), spacing: PTSpacing.xs),
        GridItem(.flexible(), spacing: PTSpacing.xs)
    ]

    var body: some View {
        DetailSectionCard(title: "比赛标签", meta: "可多选") {
            LazyVGrid(columns: columns, spacing: PTSpacing.xs) {
                ForEach(PostRaceRatingTag.allCases) { tag in
                    Button {
                        toggle(tag)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: tag.systemImage)
                                .font(.system(size: 13, weight: .semibold))
                            Text(tag.label)
                                .font(PTFont.footnoteMedium)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(selectedTags.contains(tag) ? PTColor.primary : PTColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                                .fill(selectedTags.contains(tag) ? PTColor.primarySoft.opacity(0.82) : PTColor.controlFill.opacity(0.52))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                                .strokeBorder(selectedTags.contains(tag) ? PTColor.primary.opacity(0.35) : PTColor.cardStroke, lineWidth: 0.7)
                        )
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.vertical, 10)
        }
    }

    private func toggle(_ tag: PostRaceRatingTag) {
        if selectedTags.contains(tag) {
            selectedTags.remove(tag)
        } else {
            selectedTags.insert(tag)
        }
    }
}

private struct PostRaceBestDriverCard: View {
    var candidates: [PostRaceBestDriverCandidate]
    @Binding var selection: String?

    var body: some View {
        DetailSectionCard(title: "本站最佳车手", meta: "本地选择") {
            VStack(spacing: 0) {
                ForEach(candidates) { candidate in
                    PostRaceBestDriverRow(
                        candidate: candidate,
                        isSelected: selection == candidate.id
                    ) {
                        selection = candidate.id
                    }

                    if candidate.id != candidates.last?.id {
                        Divider().padding(.leading, 62)
                    }
                }
            }
        }
    }
}

private struct PostRaceBestDriverRow: View {
    var candidate: PostRaceBestDriverCandidate
    var isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PTSpacing.sm) {
                if let team = candidate.team {
                    DriverAsset(team: team, driver: candidate.driver, size: .medium)
                        .frame(width: 50, height: 50)
                } else {
                    HomeIconBadge(systemImage: "person.fill", accent: PTColor.textSecondary)
                        .frame(width: 50, height: 50)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(candidate.displayName)
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(candidate.positionLabel)
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.primary)
                    }

                    Text("\(candidate.teamName) · \(candidate.reason)")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Spacer(minLength: PTSpacing.sm)

                VStack(alignment: .trailing, spacing: 5) {
                    Text(candidate.pointsLabel)
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 23, weight: .semibold))
                        .foregroundStyle(isSelected ? PTColor.primary : PTColor.textTertiary.opacity(0.45))
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(candidate.displayName)，\(candidate.positionLabel)，\(candidate.pointsLabel)")
        .accessibilityValue(isSelected ? "已选择" : "未选择")
    }
}

private struct PostRaceSubmittedCard: View {
    var score: RaceExperienceRating
    var bestDriver: PostRaceBestDriverCandidate?
    var selectedTags: [PostRaceRatingTag]
    var previewData: PostRaceCommunityPreviewData
    var isEditing: Bool
    var onEdit: () -> Void

    var body: some View {
        DetailSectionCard(title: "评价已提交", meta: previewData.source.label) {
            VStack(spacing: PTSpacing.md) {
                PostRaceSubmittedHeader(isEditing: isEditing, onEdit: onEdit)
                PostRaceSubmittedSummaryCard(score: score, bestDriver: bestDriver)
                PostRaceCommunityScoreCard(previewData: previewData)
                PostRaceCommunityInsightGrid(previewData: previewData)

                if !selectedTags.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(selectedTags.prefix(3)) { tag in
                            Text(tag.label)
                                .font(PTFont.caption)
                                .foregroundStyle(PTColor.primary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 8) {
                    Image(systemName: "star.square.fill")
                        .font(.system(size: 30, weight: .bold))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("本场获得 +15 PITLINE Points（预览）")
                            .font(PTFont.bodyMedium)
                        Text("积分将于赛后结算时发放，敬请期待！")
                            .font(PTFont.caption)
                    }
                }
                .foregroundStyle(PTColor.primary)
                .padding(PTSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PTColor.primarySoft.opacity(0.7), in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.18), lineWidth: 0.7)
                )

                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "info.circle")
                    Text(previewData.source.disclaimer)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .padding(PTSpacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PTColor.controlFill.opacity(0.48), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            }
            .padding(.vertical, 10)
        }
    }
}

private struct PostRaceSubmittedHeader: View {
    var isEditing: Bool
    var onEdit: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48, weight: .bold))
                .foregroundStyle(PTColor.success)

            Text("评价已提交")
                .font(PTFont.sectionTitle)
                .foregroundStyle(PTColor.textPrimary)

            Text("感谢你的参与，社区因你而更精彩！")
                .font(PTFont.footnote)
                .foregroundStyle(PTColor.textSecondary)

            Button(action: onEdit) {
                Label(isEditing ? "收起编辑" : "修改评价", systemImage: isEditing ? "chevron.up" : "slider.horizontal.3")
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
            }
            .buttonStyle(.pressable)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }
}

private struct PostRaceSubmittedSummaryCard: View {
    var score: RaceExperienceRating
    var bestDriver: PostRaceBestDriverCandidate?

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                ratingBlock
                    .frame(maxWidth: .infinity, alignment: .leading)
                verticalDivider
                bestDriverBlock
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, PTSpacing.md)
            }

            VStack(alignment: .leading, spacing: PTSpacing.md) {
                ratingBlock
                Divider()
                bestDriverBlock
            }
        }
        .padding(PTSpacing.md)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }

    private var ratingBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("你的评分")
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(score.averageScoreText)
                    .font(PTFont.largeNumber)
                    .foregroundStyle(PTColor.textPrimary)
                Text("/ 10")
                    .font(PTFont.bodyMedium.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
            }
        }
    }

    private var bestDriverBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("你选择的最佳车手")
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)

            MiniDriverLine(candidate: bestDriver)
        }
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(PTColor.line.opacity(0.55))
            .frame(width: 1, height: 78)
    }
}

private struct PostRaceCommunityScoreCard: View {
    var previewData: PostRaceCommunityPreviewData

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            Text("PITLINE 用户评分")
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: PTSpacing.lg) {
                    averageBlock
                        .frame(width: 128, alignment: .leading)
                    distributionBars
                }

                VStack(alignment: .leading, spacing: PTSpacing.md) {
                    averageBlock
                    distributionBars
                }
            }
        }
        .padding(PTSpacing.md)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }

    private var averageBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("平均分")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(previewData.averageScoreText)
                    .font(PTFont.largeNumber)
                    .foregroundStyle(PTColor.textPrimary)
                Text("/ 10")
                    .font(PTFont.bodyMedium.monospacedDigit())
                    .foregroundStyle(PTColor.textSecondary)
            }

            Text(previewData.sampleCountText)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(2)
        }
    }

    private var distributionBars: some View {
        VStack(spacing: 9) {
            ForEach(previewData.scoreRows) { row in
                PostRacePreviewBarRow(title: row.title, percent: row.percent)
            }
        }
    }
}

private struct PostRaceCommunityInsightGrid: View {
    var previewData: PostRaceCommunityPreviewData

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                bestDriverShareCard
                beforeAfterCard
            }

            VStack(spacing: PTSpacing.sm) {
                bestDriverShareCard
                beforeAfterCard
            }
        }
    }

    private var bestDriverShareCard: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            Text("本站最佳车手")
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)
            Text("票选占比 · \(previewData.source.label)")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

            VStack(spacing: 9) {
                ForEach(previewData.bestDriverRows) { row in
                    PostRaceDriverPreviewRow(row: row)
                }
            }
        }
        .padding(PTSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }

    private var beforeAfterCard: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            Text("赛前 vs 赛后")
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)

            VStack(alignment: .leading, spacing: 5) {
                Text("赛前最被看好")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                MiniDriverLine(candidate: previewData.preRaceCandidate)
            }

            Image(systemName: "arrow.down")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 5) {
                Text("赛后车迷之选")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                MiniDriverLine(candidate: previewData.postRaceCandidate)
            }
        }
        .padding(PTSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}

private struct PostRacePreviewBarRow: View {
    var title: String
    var percent: Int

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 34, alignment: .trailing)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(PTColor.controlFill)
                    Capsule()
                        .fill(PTColor.primary)
                        .frame(width: max(8, proxy.size.width * CGFloat(percent) / 100))
                }
            }
            .frame(height: 7)
            Text("\(percent)%")
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 36, alignment: .trailing)
        }
        .frame(height: 18)
    }
}

private struct PostRaceDriverPreviewRow: View {
    var row: PostRaceBestDriverShareRow

    var body: some View {
        HStack(spacing: 7) {
            if let team = row.candidate.team {
                DriverAsset(team: team, driver: row.candidate.driver, size: .small)
                    .frame(width: 26, height: 26)
            } else {
                Circle()
                    .fill(PTColor.controlFill)
                    .frame(width: 26, height: 26)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PTColor.textSecondary)
                    )
            }

            Text(row.candidate.displayName)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(PTColor.controlFill)
                    Capsule()
                        .fill(PTColor.primary)
                        .frame(width: max(8, proxy.size.width * CGFloat(row.percent) / 100))
                }
            }
            .frame(height: 6)

            Text("\(row.percent)%")
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 34, alignment: .trailing)
        }
        .frame(height: 28)
    }
}

private struct MiniDriverLine: View {
    var candidate: PostRaceBestDriverCandidate?

    var body: some View {
        HStack(spacing: 8) {
            if let team = candidate?.team {
                DriverAsset(team: team, driver: candidate?.driver, size: .small)
                    .frame(width: 30, height: 30)
            } else {
                Circle()
                    .fill(PTColor.controlFill)
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(PTColor.textSecondary)
                    )
            }

            Text(candidate?.displayName ?? "暂无记录")
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.66)
        }
    }
}

private struct PostRaceMiniStat: View {
    var title: String
    var value: String

    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
            Text(value)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(PTColor.controlFill.opacity(0.5), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}
