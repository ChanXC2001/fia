import SwiftUI

/// Tab 2 · Schedule — season timeline browser backed by local archive data.
struct ScheduleScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination

    @State private var selectedYear = 2026
    @State private var selectedStatus: ScheduleTimelineStatus = .all
    @State private var archiveRepositories: [Int: LocalRepository] = [:]

    private var scheduleYears: [Int] {
        let years = store.availableSeasons.isEmpty
            ? [store.snapshot.season.year]
            : store.availableSeasons
        return Array(Set(years + [store.snapshot.season.year])).sorted(by: >)
    }

    private var data: ScheduleTimelineData {
        ScheduleTimelineData.current(
            snapshot: selectedSnapshot,
            repository: selectedRepository,
            years: scheduleYears
        )
    }

    private var selectedRepository: PitlineRepositoryProtocol {
        if selectedYear == store.snapshot.season.year {
            return store.repository
        }
        return archiveRepositories[selectedYear] ?? store.repository
    }

    private var selectedSnapshot: PitlineSnapshot {
        selectedRepository.snapshot()
    }

    private var season: ScheduleSeasonData {
        data.season(for: selectedYear)
    }

    var body: some View {
        ScrollAwareScreen(tab: .schedule) {
            VStack(spacing: PTSpacing.md) {
                // Phase 6B — Mini globe hero. Shown only for the current
                // (live) season because archive years are tiny snapshots
                // where the timeline list is enough on its own.
                if selectedYear == store.snapshot.season.year,
                   !store.snapshot.races.isEmpty {
                    MiniSeasonGlobe(
                        races: store.snapshot.races,
                        repository: store.repository,
                        drivers: store.snapshot.drivers,
                        year: store.snapshot.season.year
                    )
                }

                ScheduleFilterBar(
                    years: data.years,
                    selectedYear: $selectedYear,
                    selectedStatus: $selectedStatus
                )

                if !season.isArchive {
                    ScheduleRoundRail(
                        progress: season.progress,
                        onOpenOverview: { openDestination(.seasonOverview(year: selectedYear)) }
                    )
                }

                if let summary = season.archiveSummary {
                    ScheduleArchiveSummaryCard(
                        summary: summary,
                        onOpen: { openDestination(.seasonOverview(year: selectedYear)) }
                    )
                } else if shouldShowNextRaceHero, let nextRace = season.nextRace {
                    ScheduleNextRaceHeroCard(
                        info: nextRace,
                        onOpenRace: { openDestination(.race(nextRace.raceId)) },
                        onRemind: { openDestination(.featurePlaceholder(.raceReminder)) }
                    )

                    ScheduleWeekendSessionStrip(
                        sessions: nextRace.sessions,
                        onOpenRace: { openDestination(.race(nextRace.raceId)) }
                    )
                }

                ScheduleTimelineList(
                    season: season,
                    status: selectedStatus,
                    onOpenRace: openRace,
                    onRemind: { _ in openDestination(.featurePlaceholder(.raceReminder)) }
                )
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.bottom, PTSpacing.safeBottom)
        }
        .onAppear {
            selectedYear = store.snapshot.season.year
            cacheArchiveRepositoryIfNeeded(for: selectedYear)
            if selectedStatus == .live {
                selectedStatus = .all
            }
        }
        .onChange(of: selectedYear) { _, year in
            selectedStatus = .all
            cacheArchiveRepositoryIfNeeded(for: year)
        }
        .onChange(of: store.selectedSeason) { _, _ in
            selectedYear = store.selectedSeason
        }
    }

    private var shouldShowNextRaceHero: Bool {
        selectedStatus == .all
    }

    private func openRace(_ race: ScheduleRaceCardData) {
        if season.isArchive {
            openDestination(.seasonRace(year: selectedYear, raceId: race.id))
        } else {
            openDestination(.race(race.id))
        }
    }

    private func cacheArchiveRepositoryIfNeeded(for year: Int) {
        guard year != store.snapshot.season.year,
              archiveRepositories[year] == nil else {
            return
        }
        archiveRepositories[year] = LocalRepository(targetYear: year)
    }
}

#Preview("Schedule") {
    ScheduleScreen()
        .environment(AppStore())
}
