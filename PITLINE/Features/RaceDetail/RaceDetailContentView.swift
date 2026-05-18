import SwiftUI

struct RaceDetailContentView: View {
    var data: RaceDetailData
    @Binding var selectedResultKind: RaceDetailResultKind
    var onRemind: () -> Void
    var onOpenResults: () -> Void
    var onOpenPrediction: () -> Void
    var onOpenRatings: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: PTSpacing.md) {
                if data.state.isResultState {
                    RaceDetailFinishedLayout(
                        data: data,
                        selectedResultKind: $selectedResultKind,
                        onOpenResults: onOpenResults,
                        onRate: onOpenRatings,
                        onPrediction: onOpenPrediction
                    )
                } else {
                    RaceDetailUpcomingLayout(
                        data: data,
                        onRemind: onRemind,
                        onOpenPrediction: onOpenPrediction
                    )
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.safeBottom + PTSpacing.lg)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
    }
}

private struct RaceDetailUpcomingLayout: View {
    var data: RaceDetailData
    var onRemind: () -> Void
    var onOpenPrediction: () -> Void

    var body: some View {
        VStack(spacing: PTSpacing.md) {
            RaceDetailUpcomingHeroCard(
                data: data,
                onRemind: onRemind
            )

            RaceDetailWeekendScheduleCard(sessions: data.sessions)
            RaceDetailCircuitOverviewCard(data: data)
            RaceDetailWeatherPreviewCard(
                title: "Weather / Track Condition",
                weather: data.weather
            )
            RaceDetailPredictionCard(data: data, onOpen: onOpenPrediction)
        }
    }
}

private struct RaceDetailFinishedLayout: View {
    var data: RaceDetailData
    @Binding var selectedResultKind: RaceDetailResultKind
    var onOpenResults: () -> Void
    var onRate: () -> Void
    var onPrediction: () -> Void

    var body: some View {
        VStack(spacing: PTSpacing.md) {
            RaceDetailFinishedHeroCard(
                data: data,
                onOpenResults: onOpenResults,
                onRate: onRate
            )

            RaceDetailResultsCard(data: data, selection: $selectedResultKind)
            RaceDetailWeatherPreviewCard(
                title: "Race Conditions",
                weather: data.weather
            )
            RaceDetailCircuitOverviewCard(data: data)
            RaceDetailPostRaceActionsCard(data: data, onRate: onRate, onPrediction: onPrediction)
        }
    }
}
