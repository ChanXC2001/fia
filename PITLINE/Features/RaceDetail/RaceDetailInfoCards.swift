import SwiftUI

struct RaceDetailCircuitOverviewCard: View {
    var data: RaceDetailData

    var body: some View {
        RaceDetailCard(title: "Circuit Brief", meta: data.race.circuitId) {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                HStack(alignment: .center, spacing: PTSpacing.md) {
                    RaceDetailTrackTile(race: data.race, size: .large)
                        .frame(width: 136, height: 104)

                    VStack(alignment: .leading, spacing: 7) {
                        Text(data.race.circuit)
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)

                        Text(data.race.displayLocation)
                            .font(PTFont.footnote)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.76)

                        if let url = data.race.circuitWikipediaUrl, !url.isEmpty {
                            Label("Circuit profile available", systemImage: "link")
                                .font(PTFont.label)
                                .foregroundStyle(PTColor.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: PTSpacing.xs), count: 2), spacing: PTSpacing.xs) {
                    ForEach(data.circuitMetrics) { metric in
                        RaceDetailMiniMetric(metric: metric)
                    }
                }
            }
        }
    }
}

struct RaceDetailWeatherPreviewCard: View {
    var title: String = "Weather Preview"
    var weather: RaceDetailWeatherSummary

    var body: some View {
        RaceDetailCard(title: title, meta: weather.subtitle) {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                Label(weather.title, systemImage: weather.title.contains("雨") ? "cloud.rain.fill" : "cloud.sun.fill")
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)

                if weather.metrics.isEmpty {
                    Text("当前本地快照没有可展示的详细天气采样。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: PTSpacing.xs), count: 2), spacing: PTSpacing.xs) {
                        ForEach(weather.metrics) { metric in
                            RaceDetailMiniMetric(metric: metric)
                        }
                    }
                }
            }
        }
    }
}

struct RaceDetailPredictionCard: View {
    var data: RaceDetailData
    var onOpen: () -> Void
    @State private var picksStore = PicksLocalStore()

    var body: some View {
        let summary = PicksRacePredictionSummary.make(
            sessions: sessions,
            prediction: picksStore.prediction(seasonYear: data.seasonYear, raceId: data.race.id)
        )

        RaceDetailCard(title: "我的赛前预测", meta: "PITLINE Picks") {
            HStack(spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: "checkmark.seal")

                VStack(alignment: .leading, spacing: 3) {
                    Text(summary.status.title)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("开赛前 5 分钟锁定，可在锁定前修改。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(summary.submittedSessionCount) / \(summary.totalSessionCount) 个 Session 已提交")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button(action: onOpen) {
                    Text(summary.status.title)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .padding(.horizontal, PTSpacing.sm)
                        .frame(minHeight: 34)
                        .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .onAppear {
            picksStore.reload()
        }
    }

    private var sessions: [PicksSessionContext] {
        let sessionByKind = Dictionary(
            data.race.sessions.compactMap { session -> (PicksSessionKind, Session)? in
                guard let kind = PicksSessionKind.kind(for: session) else { return nil }
                return (kind, session)
            },
            uniquingKeysWith: { first, _ in first }
        )
        return PicksSessionKind.weekendKinds(for: data.race)
            .map { PicksSessionContext(kind: $0, session: sessionByKind[$0], race: data.race) }
    }
}
