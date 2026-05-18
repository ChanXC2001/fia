import SwiftUI

/// Tab 3 · Standings — Championship Battle Hub for drivers and constructors.
struct StandingsScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination

    @State private var mode: StandingsBattleMode = .drivers

    private var battle: StandingsBattleData {
        StandingsBattleData(
            snapshot: store.snapshot,
            repository: store.repository,
            mode: mode
        )
    }

    private var historicalYears: [Int] {
        let years = store.availableSeasons.isEmpty
            ? [store.snapshot.season.year]
            : store.availableSeasons
        return Array(Set(years + [store.snapshot.season.year])).sorted(by: >)
    }

    var body: some View {
        ScrollAwareScreen(tab: .standings) {
            VStack(spacing: PTSpacing.md) {
                StandingsSeasonSelector(
                    years: historicalYears,
                    selectedYear: store.selectedSeason,
                    selectedMode: $mode,
                    onSelectYear: selectYear
                )

                if let leader = battle.leader {
                    StandingsLeaderHeroCard(
                        leader: leader,
                        mode: mode,
                        onOpen: { open(leader.kind, id: leader.sourceId) }
                    )
                }

                StandingsTopThreeCard(
                    title: mode.topThreeTitle,
                    entries: battle.topThree,
                    onOpen: { open($0.kind, id: $0.sourceId) }
                )

                switch mode {
                case .drivers:
                    StandingsGapToLeaderCard(rows: battle.gapRows) {
                        open(.driver, id: $0.sourceId)
                    }
                case .teams:
                    if let contribution = battle.teamContribution {
                        StandingsDriverContributionCard(contribution: contribution) {
                            open(.driver, id: $0.sourceId)
                        }
                    }
                }

                StandingsFullListCard(
                    title: mode.fullListTitle,
                    rows: battle.fullRows,
                    onOpen: { open($0.kind, id: $0.sourceId) }
                )

                StandingsFavoritesCard(items: battle.favorites) {
                    open($0.kind, id: $0.sourceId)
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.bottom, PTSpacing.safeBottom)
        }
    }

    private func selectYear(_ year: Int) {
        guard year != store.selectedSeason else { return }
        withAnimation(Motion.smooth) {
            store.switchSeason(year)
        }
    }

    private func open(_ kind: StandingsEntryKind, id: String) {
        switch kind {
        case .driver:
            openDestination(.driver(id))
        case .team:
            openDestination(.team(id))
        }
    }
}

#Preview("Standings") {
    StandingsScreen()
        .environment(AppStore())
}
