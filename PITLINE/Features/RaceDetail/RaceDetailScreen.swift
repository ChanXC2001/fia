import SwiftUI

/// Race detail page, rebuilt as a state-driven race intelligence hub.
struct RaceDetailScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openLiveRace) private var openLiveRace
    @Environment(\.openDestination) private var openDestination

    var raceId: String
    var seasonYear: Int? = nil

    @State private var selectedResultKind: RaceDetailResultKind = .race
    @State private var detailData: RaceDetailData?
    @State private var didLoad = false
    @State private var loadedKey: String?

    private var loadKey: String {
        if let seasonYear {
            return "\(raceId)|season=\(seasonYear)"
        }
        return "\(raceId)|season=\(store.selectedSeason)"
    }

    var body: some View {
        let currentLoadKey = loadKey

        Group {
            if loadedKey == currentLoadKey, let detailData {
                RaceDetailContentView(
                    data: detailData,
                    selectedResultKind: $selectedResultKind,
                    onRemind: openReminder,
                    onOpenResults: openLiveResults,
                    onOpenPrediction: openPrediction,
                    onOpenRatings: openRatings
                )
            } else {
                EmptyStateView(
                    title: loadedKey == currentLoadKey && didLoad ? "赛站不存在" : "正在加载赛站详情",
                    message: loadedKey == currentLoadKey && didLoad
                        ? "当前本地数据快照中没有找到这个赛站。"
                        : "正在读取本地赛季档案与比赛智能数据。"
                )
                    .padding()
                    .pitlineBackground()
            }
        }
        .navigationTitle("赛站详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(action: openReminder) {
                    Image(systemName: "bell")
                }
                .accessibilityLabel("设置比赛提醒")

                if loadedKey == currentLoadKey, let race = detailData?.race {
                    ShareLink(item: "PITLINE · \(race.name) · \(race.dateRange)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享\(race.name)")
                }
            }
        }
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .task(id: currentLoadKey) {
            loadDetailData(for: currentLoadKey)
        }
    }

    private func makeDetailRepository() -> PitlineRepositoryProtocol {
        guard let seasonYear,
              seasonYear != store.snapshot.season.year else {
            return store.repository
        }
        return LocalRepository(targetYear: seasonYear)
    }

    @MainActor
    private func loadDetailData(for key: String) {
        didLoad = false
        let repository = makeDetailRepository()
        guard let race = repository.findRace(raceId) else {
            detailData = nil
            loadedKey = key
            didLoad = true
            return
        }

        detailData = RaceDetailData(
            race: race,
            snapshot: repository.snapshot(),
            repository: repository
        )
        loadedKey = key
        didLoad = true
    }

    private func openReminder() {
        openDestination(.featurePlaceholder(.raceReminder))
    }

    private func openPrediction() {
        guard let detailData else {
            openDestination(.featurePlaceholder(.predictions))
            return
        }
        openDestination(.picksPrediction(year: detailData.seasonYear, raceId: detailData.race.id))
    }

    private func openLiveResults() {
        guard let detailData else { return }
        openLiveRace(detailData.race.id)
    }

    private func openRatings() {
        guard let detailData else {
            openDestination(.featurePlaceholder(.postRaceRatings))
            return
        }
        openDestination(.postRaceRating(year: detailData.seasonYear, raceId: detailData.race.id))
    }
}

#Preview("Upcoming Race Detail") {
    NavigationStack {
        RaceDetailScreen(raceId: "canada")
            .environment(AppStore())
    }
}

#Preview("Finished Race Detail") {
    NavigationStack {
        RaceDetailScreen(raceId: "australia")
            .environment(AppStore())
    }
}
