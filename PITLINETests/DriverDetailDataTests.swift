import Foundation
import Testing
@testable import PITLINE

@Suite("Driver detail profile data", .serialized)
@MainActor
struct DriverDetailDataTests {

    @Test("driver detail data aggregates archive career, current season, and related routes")
    func aggregatesArchiveCareerAndRelatedRoutes() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let driverId = snapshot.user.favoriteDriverId
        let data = try #require(DriverDetailData.make(
            driverId: driverId,
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.driver.id == driverId)
        #expect(data.currentSeason.year == snapshot.season.year)
        #expect(data.career.raceStarts > 0)
        #expect(data.seasonRows.isEmpty == false)
        #expect(data.pointsTrend.count == data.seasonRows.count)
        #expect(data.profileItems.contains { $0.title == "国籍" && $0.value == data.nationalityName })
        #expect(data.profileItems.contains { $0.title == "年龄" })
        #expect(data.profileItems.contains { $0.title == "出生日期" })
        if snapshot.season.phase == "赛季进行中",
           data.currentStanding.position == 1 {
            #expect(data.career.championships == 0)
        }
        #expect(data.highlights.isEmpty == false)
        #expect(data.relatedEntries.map(\.kind) == [.schedule, .season])
    }

    @Test("driver detail data keeps head-to-head in driver context")
    func headToHeadUsesDriverContext() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(DriverDetailData.make(
            driverId: snapshot.user.favoriteDriverId,
            repository: repository,
            season: snapshot.season
        ))
        let headToHead = try #require(data.headToHead)

        #expect(headToHead.driverName == data.driver.name)
        #expect(headToHead.teamName == data.teamDisplayName)
        #expect(headToHead.metrics.contains { $0.title == "积分" })
        #expect(headToHead.metrics.contains { $0.title == "排名" })
        #expect(headToHead.metrics.contains { $0.title == "领奖台" })
    }

    @Test("driver detail prefers verified career timeline catalog")
    func prefersVerifiedCareerTimelineCatalog() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(DriverDetailData.make(
            driverId: "charles-leclerc",
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.highlights.map(\.title) == [
            "F2 冠军",
            "首胜时刻",
            "Monza 加冕",
            "Monaco 圆梦",
            "再胜 Monza"
        ])
        #expect(data.highlights.allSatisfy { $0.id.hasPrefix("verified-timeline-charles-leclerc") })
    }

    @Test("legend driver timeline keeps expanded density")
    func legendDriverTimelineKeepsExpandedDensity() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(DriverDetailData.make(
            driverId: "lewis-hamilton",
            repository: repository,
            season: snapshot.season
        ))

        #expect(data.highlights.count >= 8)
        #expect(data.highlights.contains { $0.title == "红色新篇章" })
        #expect(data.highlights.contains { $0.title == "雨中七冠" })
    }

    @Test("runtime driver career archive exposes first race metadata")
    func runtimeArchiveExposesFirstRaceMetadata() throws {
        let url = try #require(Bundle.main.url(forResource: "DriverCareerArchive", withExtension: "json"))
        let store = try #require(DriverCareerArchiveStore(url: url))
        let driver = Driver(
            id: "michael-schumacher",
            rank: 0,
            number: "3",
            name: "迈克尔·舒马赫",
            latinName: "Michael Schumacher",
            code: "MSC",
            nationality: "GER",
            teamId: "ferrari",
            points: 0,
            wins: 0,
            podiums: 0,
            poles: 0,
            dnfs: 0,
            trend: 0,
            seasonPoints: [],
            recent: []
        )

        let career = try #require(store.driverCareer(driver: driver))
        let firstRace = try #require(career.firstRace)

        #expect(firstRace.year == 1991)
        #expect(firstRace.round == 11)
        #expect(firstRace.raceName == "Belgium")
    }

    @Test("historical customer engine names map to constructor identity")
    func historicalCustomerEngineNamesMapToConstructorIdentity() throws {
        let repository = LocalRepository()
        let snapshot = repository.snapshot()
        let data = try #require(DriverDetailData.make(
            driverId: "lewis-hamilton",
            repository: repository,
            season: snapshot.season
        ))

        let mclarenSeason = try #require(data.seasonRows.first { $0.year == 2007 })
        let mercedesSeason = try #require(data.seasonRows.first { $0.year == 2013 })

        #expect(mclarenSeason.team?.id == "mclaren")
        #expect(mercedesSeason.team?.id == "mercedes")
    }
}
