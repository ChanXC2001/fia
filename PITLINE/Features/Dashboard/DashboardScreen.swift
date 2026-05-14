import SwiftUI

/// Tab 1 · Today — race-weekend home backed by the local season snapshot.
struct DashboardScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(PitlineLiveStore.self) private var liveStore
    @Environment(\.openLiveRace) private var openLive
    @Environment(\.openTab) private var openTab
    @Environment(\.openDestination) private var openDestination

    var body: some View {
        let data = homeData
        let nextRace = heroRace(for: data)

        ScrollAwareScreen(tab: .home) {
            VStack(spacing: PTSpacing.xl) {
                HomeRaceWeekendCommandCard(
                    race: nextRace,
                    info: data.nextRace,
                    progress: data.seasonProgress,
                    onOpenRace: { openNextRace(data.nextRace.raceId) },
                    onOpenSchedule: { openTab(.schedule) },
                    onOpenOverview: { openDestination(.seasonOverview(year: store.selectedSeason)) }
                )

                FavoritesSection(
                    driver: data.favoriteDriver,
                    team: data.favoriteTeam,
                    onOpenDriver: openFavoriteDriver,
                    onOpenTeam: openFavoriteTeam
                )

                // Phase 6C — Cross-tab Globe punctuation between personal
                // stats and action items. Tap any marker → RaceDetail.
                // "展开" pill in the header jumps to the 更多 tab.
                if !store.snapshot.races.isEmpty {
                    MiniSeasonGlobe(
                        races: store.snapshot.races,
                        repository: store.repository,
                        drivers: store.snapshot.drivers,
                        year: store.snapshot.season.year
                    )
                }

                HomeWeekendActionsSection(
                    actions: data.weekendActions,
                    prediction: data.predictions,
                    onSelect: handleAction
                )

                CustomPKSection(
                    driverComparison: data.driverPK,
                    teamComparison: data.teamPK,
                    onOpen: { openDestination(.featurePlaceholder(.customPK)) }
                )

                ChampionshipPulseSection(
                    standings: data.standings,
                    onOpenStandings: { openTab(.standings) }
                )

                WidgetsWallpapersCard(
                    preview: data.widgetsWallpapers,
                    onOpenWidgets: { openTab(.widgets) },
                    onOpenWallpapers: { openDestination(.featurePlaceholder(.wallpapers)) }
                )
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.bottom, PTSpacing.safeBottom)
        }
    }

    private var homeData: HomeDashboardData {
        HomeDashboardData.current(
            snapshot: store.snapshot,
            repository: store.repository,
            liveActionSubtitle: liveActionSubtitle
        )
    }

    private func heroRace(for data: HomeDashboardData) -> Race? {
        store.repository.findRace(data.nextRace.raceId) ?? store.nextRace
    }

    private var liveActionSubtitle: String {
        liveStore.statusTitle
    }

    private func openNextRace(_ raceId: String) {
        openDestination(.race(raceId))
    }

    private func openFavoriteDriver() {
        if let driver = store.favoriteDriver {
            openDestination(.driver(driver.id))
        } else {
            openDestination(.featurePlaceholder(.favoriteDriver))
        }
    }

    private func openFavoriteTeam() {
        if let team = store.favoriteTeam {
            openDestination(.team(team.id))
        } else {
            openDestination(.featurePlaceholder(.favoriteTeam))
        }
    }

    private func handleAction(_ action: HomeActionEntry) {
        switch action.destination {
        case .schedule:
            openTab(.schedule)
        case .standings:
            openTab(.standings)
        case .widgets:
            openTab(.widgets)
        case .liveCenter:
            openLive(nil)
        case .placeholder(let feature):
            if feature == .predictions {
                openPicks()
            } else {
                openDestination(.featurePlaceholder(feature))
            }
        }
    }

    private func openPicks() {
        guard let race = store.nextRace else {
            openDestination(.featurePlaceholder(.predictions))
            return
        }
        openDestination(.picksPrediction(year: store.selectedSeason, raceId: race.id))
    }
}

#Preview("Dashboard") {
    DashboardScreen()
        .environment(AppStore())
        .environment(PitlineLiveStore(client: nil))
}
