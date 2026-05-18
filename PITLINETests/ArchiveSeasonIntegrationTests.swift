// PITLINETests / ArchiveSeasonIntegrationTests.swift
//
// Phase 3C — Path C UI test net.
// Locks the season-phase localization that the Phase 3D.1 D-1 / D-3
// view conditionals rely on. Both fixes pivot on
// `season.phase == "赛季进行中"`; if `localizePhase` ever drifts, the
// archive eyebrow / hidden LiveRaceEntry behaviour silently inverts.
// These are integration tests that exercise the full
// `LocalRepository(targetYear:)` -> SQLite overlay path, so they catch
// loader regressions too.

import Foundation
import Testing
@testable import PITLINE

@Suite("Archive-season phase localization (Path C)", .serialized)
@MainActor
struct ArchiveSeasonIntegrationTests {

    @Test("Default live season reports 赛季进行中")
    func liveSeason_defaultPhase() {
        let store = AppStore()
        #expect(store.snapshot.season.phase == "赛季进行中",
                "Default season (live) must localize phase to 赛季进行中 — Phase 3D.1 fixes D-1 + D-3 depend on this exact string")
    }

    @Test("Switching to 2024 archive season reports 赛季已结束")
    func archiveSeason_2024_completedPhase() {
        let store = AppStore()
        store.switchSeason(2024)
        #expect(store.snapshot.season.phase == "赛季已结束",
                "2024 archive must localize phase to 赛季已结束 — anything else breaks D-3 LiveRaceEntry hiding")
    }

    @Test("Phase 3D-1 D-3 condition distinguishes live from archive")
    func d3Condition_distinguishesLiveFromArchive() {
        // The LiveRaceEntry visibility condition in DashboardScreen reads:
        //     if store.snapshot.season.phase == "赛季进行中" { ... }
        // Verify the condition fires for live and not for archive.
        let store = AppStore()
        let liveActive = store.snapshot.season.phase == "赛季进行中"
        #expect(liveActive == true)

        store.switchSeason(2024)
        let archiveActive = store.snapshot.season.phase == "赛季进行中"
        #expect(archiveActive == false,
                "Archive seasons must fail the 赛季进行中 check so LiveRaceEntry hides")
    }

    @Test("2020-2025 archive seasons expose real bundled schedule races")
    func archiveSeasons_exposeBundledScheduleRaces() {
        let expectedRaceCounts = [
            2020: 17,
            2021: 22,
            2022: 22,
            2023: 22,
            2024: 24,
            2025: 24
        ]

        for (year, expectedCount) in expectedRaceCounts {
            let repository = LocalRepository(targetYear: year)
            let snapshot = repository.snapshot()
            #expect(snapshot.season.year == year)
            #expect(snapshot.races.count == expectedCount)

            let data = ScheduleTimelineData.current(
                snapshot: snapshot,
                repository: repository,
                years: LocalRepository.discoverAvailableSeasons()
            )
            let season = data.season(for: year)
            #expect(season.isArchive == true)
            #expect(season.races.count == expectedCount)
            #expect(season.races.allSatisfy { $0.status == .completed })
        }
    }

    @Test("Season overview exposes complete driver and constructor rows")
    func seasonOverview_exposesCompleteDriverAndConstructorRows() {
        for targetYear in [2026, 2025] {
            let repository = LocalRepository(targetYear: targetYear)
            let snapshot = repository.snapshot()
            let data = SeasonOverviewData(snapshot: snapshot, repository: repository)
            let latest = data.latestSnapshot

            let expectedDrivers = Set(snapshot.drivers.map(\.id))
            let expectedTeams = Set(snapshot.teams.map(\.id))
            let overviewDrivers = Set(latest.driverRows.map(\.sourceId))
            let overviewTeams = Set(latest.teamRows.map(\.sourceId))

            #expect(overviewDrivers.isSuperset(of: expectedDrivers))
            #expect(overviewTeams.isSuperset(of: expectedTeams))
            #expect(latest.driverRows.count >= snapshot.drivers.count)
            #expect(latest.teamRows.count >= snapshot.teams.count)
        }
    }

    @Test("Season overview separates progress round from completed standings snapshot")
    func seasonOverview_currentSeasonUsesCompletedRoundSnapshot() {
        let repository = LocalRepository(targetYear: 2026)
        let data = SeasonOverviewData(snapshot: repository.snapshot(), repository: repository)
        let latest = data.latestSnapshot

        #expect(data.progressRoundLabel == "第 05 / 22 站")
        #expect(data.completedRacesLabel == "已完成 4 场")
        #expect(latest.timelineContextLabel == "R04 后 · 迈阿密")
        #expect(latest.driverRows.first?.code == "ANT")
        #expect(latest.driverRows.first?.value == 100)
        #expect(latest.teamRows.first?.code == "MER")
        #expect(latest.teamRows.first?.value == 180)
        #expect(latest.leaderGapLabel == "20 分")
        #expect(latest.impact.value == "+11 分")
        #expect(latest.teamGapRows.first?.gap ?? 0 > 0)
        #expect(latest.teamImpact.value.hasSuffix("分"))
    }

    @Test("Season overview uses localized display names instead of racing codes")
    func seasonOverview_usesLocalizedDisplayNames() {
        let repository = LocalRepository(targetYear: 2025)
        let data = SeasonOverviewData(snapshot: repository.snapshot(), repository: repository)
        let latest = data.latestSnapshot

        #expect(latest.driverRows.first?.title == "兰多·诺里斯")
        #expect(latest.teamRows.first?.title == "迈凯伦")
        #expect(latest.teamRows.first?.subtitle == "英国")
        #expect(data.seasonStats.first { $0.title == "胜场最多" }?.value == "维斯塔潘")
        #expect(data.seasonStats.first { $0.title == "领奖台最多" }?.value == "诺里斯")
        #expect(data.seasonStats.first { $0.title == "杆位最多" }?.value == "维斯塔潘")
        #expect(latest.teamContribution?.drivers.first?.name == "兰多·诺里斯")
        #expect(latest.winsDistribution.first?.title == "马克斯·维斯塔潘")
    }

    @Test("Season overview exposes sourced featured races")
    func seasonOverview_exposesSourcedFeaturedRaces() {
        let expectedCounts = [
            2020: 6,
            2021: 11,
            2022: 9,
            2023: 8,
            2024: 10,
            2025: 8,
            2026: 3
        ]
        var total = 0

        for year in expectedCounts.keys.sorted() {
            let repository = LocalRepository(targetYear: year)
            let data = SeasonOverviewData(snapshot: repository.snapshot(), repository: repository)
            let expectedCount = expectedCounts[year] ?? 0
            let ranks = data.featuredRaces.map(\.rank)

            total += data.featuredRaces.count
            #expect(data.featuredRaces.count == expectedCount)
            #expect(ranks == Array(1...expectedCount))
            #expect(data.featuredRaces.allSatisfy { $0.year == year })
            #expect(data.featuredRaces.allSatisfy { $0.sourceLabel == "F1 官方" })
            #expect(data.featuredRaces.allSatisfy { $0.sourceURL.absoluteString.contains("formula1.com") })
            #expect(data.featuredRaces.allSatisfy { $0.winner.range(of: "[A-Za-z]", options: .regularExpression) == nil })
            #expect(data.featuredRaces.allSatisfy { $0.headline.contains("Max Verstappen") == false })
            #expect(data.featuredRaces.allSatisfy { $0.detail.contains("Lewis Hamilton") == false })
        }

        #expect(total == 55)

        let repository2026 = LocalRepository(targetYear: 2026)
        let data2026 = SeasonOverviewData(snapshot: repository2026.snapshot(), repository: repository2026)
        let raceIds2026 = data2026.featuredRaces.map(\.raceId)
        #expect(raceIds2026 == ["miami", "australia", "japan"])
        #expect(raceIds2026.contains("china") == false)

        let repository2025 = LocalRepository(targetYear: 2025)
        let data2025 = SeasonOverviewData(snapshot: repository2025.snapshot(), repository: repository2025)
        let raceIds2025 = data2025.featuredRaces.map(\.raceId)
        #expect(raceIds2025.contains("great-britain"))
        #expect(raceIds2025.contains("las-vegas") == false)
    }

    @Test("Archive race detail resolves results from the requested season")
    func archiveRaceDetail_usesRequestedSeasonRepository() {
        let repository = LocalRepository(targetYear: 2025)
        let snapshot = repository.snapshot()
        guard let race = repository.findRace("abu-dhabi") else {
            Issue.record("2025 archive missing Abu Dhabi race")
            return
        }

        let data = RaceDetailData(
            race: race,
            snapshot: snapshot,
            repository: repository
        )

        #expect(data.seasonYear == 2025)
        #expect(data.state == .archived)
        #expect(data.race.round == 24)
        #expect(data.rows(for: .race).count == 20)
        #expect(data.podium.count == 3)
        #expect(data.podium.first?.driverName.isEmpty == false)
    }
}
