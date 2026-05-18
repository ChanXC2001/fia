import SwiftUI

struct RaceSessionIntelligenceContainer: View {
    var race: Race
    var detail: ArchiveRaceSessionDetail?

    var body: some View {
        if let detail, detail.hasOpenF1Payload {
            RaceSessionIntelligenceSection(detail: detail)
        } else {
            RaceSessionIntelligenceUnavailableCard(race: race)
        }
    }
}

private struct RaceSessionIntelligenceSection: View {
    var detail: ArchiveRaceSessionDetail
    @State private var selection: RaceSessionIntelligenceTab = .overview

    private var options: [PitlineSegmentedControl<RaceSessionIntelligenceTab>.Option] {
        RaceSessionIntelligenceTab.allCases.map {
            .init(value: $0, label: $0.label)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: "赛况档案", meta: "OpenF1 本地归档")

            VStack(alignment: .leading, spacing: PTSpacing.md) {
                RaceSessionIntelligenceHero(detail: detail)

                PitlineSegmentedControl(options: options, selection: $selection)

                Group {
                    switch selection {
                    case .overview:
                        RaceSessionOverviewPane(detail: detail)
                    case .grid:
                        RaceStartingGridPane(positions: detail.startingGrid)
                    case .results:
                        RaceSessionResultsPane(results: detail.results)
                    case .events:
                        RaceControlTimelinePane(events: detail.significantRaceControlEvents)
                    }
                }
                .animation(.snappy(duration: 0.22), value: selection)
            }
            .padding(PTSpacing.md)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
    }
}

private enum RaceSessionIntelligenceTab: String, CaseIterable, Hashable {
    case overview
    case grid
    case results
    case events

    var label: String {
        switch self {
        case .overview: return "摘要"
        case .grid: return "发车格"
        case .results: return "正赛"
        case .events: return "事件"
        }
    }
}
