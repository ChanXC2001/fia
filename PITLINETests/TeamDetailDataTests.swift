import Foundation
import Testing
@testable import PITLINE

@Suite("Team detail profile data", .serialized)
@MainActor
struct TeamDetailDataTests {

    @Test("team detail data aggregates archive seasons, roster contribution, and related routes")
    func aggregatesArchiveSeasonsAndRoster() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let teamId = snapshot.user.favoriteTeamId
        let data = try #require(TeamDetailData.make(
            teamId: teamId,
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.team.id == teamId)
        #expect(data.currentSeason.year == snapshot.season.year)
        #expect(data.currentStanding.position > 0)
        #expect(data.seasonRows.isEmpty == false)
        #expect(data.pointsTrend.count == data.seasonRows.count)
        #expect(data.roster.isEmpty == false)
        #expect(data.identityRows.isEmpty == false)
        #expect(data.relatedEntries.map(\.kind) == [.schedule, .season])
    }

    @Test("team detail keeps current roster contribution in team context")
    func currentRosterContributionUsesTeamPoints() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(TeamDetailData.make(
            teamId: snapshot.user.favoriteTeamId,
            repository: repository,
            season: snapshot.season
        ))

        let contributionSum = data.roster.reduce(0) { $0 + $1.contributionRatio }
        #expect(contributionSum > 0)
        #expect(contributionSum <= 1.05)
        #expect(data.roster.allSatisfy { $0.pointsLabel.hasSuffix("分") })
    }

    @Test("team detail exposes official profile facts from real local data")
    func exposesOfficialProfileFacts() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(TeamDetailData.make(
            teamId: "ferrari",
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.profile.fullName == "Scuderia Ferrari HP")
        #expect(data.profile.baseLocation == "Maranello, Italy")
        #expect(data.profile.teamPrincipal == "Frédéric Vasseur")
        #expect(data.profile.technicalChief == "Loic Serra / Enrico Gualtieri")
        #expect(data.profile.chassisName == "SF-26")
        #expect(data.profile.engineName == "Ferrari")
        #expect(data.profile.firstTeamEntry == 1950)
        #expect(data.dataCoverage.yearRangeLabel == "1950-2026")
        #expect(data.seasonRows.contains { $0.year == 1950 })
        #expect(data.seasonRows.contains { $0.year == 1958 && $0.position == 2 })
        #expect(data.seasonRows.contains { $0.year == 2019 && ($0.entrantName?.contains("Ferrari") ?? false) })
        #expect(data.career.firstEntryYear == 1950)
        #expect(data.identityRows.contains { $0.title == "技术负责人" && $0.value == "Loic Serra / Enrico Gualtieri" })
        #expect(data.identityRows.contains { $0.title == "队史覆盖" && $0.value == "1950-2026" })
        #expect(data.identityRows.contains { $0.title == "数据来源" && $0.value.contains("Formula 1 官方") })
    }

    @Test("team detail excludes in-progress current season from championship count")
    func excludesInProgressCurrentSeasonFromTitles() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(TeamDetailData.make(
            teamId: snapshot.user.favoriteTeamId,
            repository: repository,
            season: snapshot.season
        ))

        if snapshot.season.phase == "赛季进行中",
           data.currentStanding.position == 1 {
            #expect(data.career.championships == data.seasonRows.filter { $0.year != snapshot.season.year && $0.position == 1 }.count)
        }
    }

    @Test("team detail history trajectory turns Mercedes archive rows into eras and key seasons")
    func historyTrajectoryHighlightsMercedesDynasty() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(TeamDetailData.make(
            teamId: "mercedes",
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.history.title == "8 次车队总冠军")
        #expect(data.history.currentSeasonNote?.contains("进行中") == true)
        #expect(data.history.eras.contains { era in
            era.kind == .dynasty
                && era.yearRangeLabel == "2014-2021"
                && era.subtitle.contains("连续 8 个赛季")
        })
        #expect(data.history.keySeasons.contains { $0.year == 2014 && $0.title.contains("王朝") })
        #expect(data.history.keySeasons.contains { $0.year == 2021 && $0.title.contains("最后") })
        #expect(data.history.keySeasons.contains { $0.year == snapshot.season.year && $0.isCurrentSeason })
        #expect(data.history.recentRows.count <= 5)
        #expect(data.history.trendItems.count <= 8)
    }

    @Test("team detail keeps McLaren archive history instead of current-season-only fallback")
    func mclarenHistoryUsesArchiveSeasons() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(TeamDetailData.make(
            teamId: "mclaren",
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.seasonRows.count > 10)
        #expect(data.dataCoverage.yearRangeLabel == "1966-2026")
        #expect(data.seasonRows.contains { $0.year == 2025 && $0.position == 1 })
        #expect(data.seasonRows.contains { $0.year == 1998 && $0.position == 1 })
        #expect(data.history.recentRows.count == 5)
        #expect(data.history.trendItems.count == 8)
    }
}
