// PITLINETests / ArchiveGraphTests.swift
//
// Phase 4B — locks the archive graph read model. These tests prove that
// driver, team, race, circuit, and season records can be traversed from the
// bundled SQLite archive through the repository boundary.

import Foundation
import Testing
@testable import PITLINE

@Suite("Phase 4B archive graph queries", .serialized)
struct ArchiveGraphTests {

    @Test("driverSeason links a driver to standings, teams, and race results")
    func driverSeasonLinksDriverTeamAndRaceResults() {
        let repo = LocalRepository()

        guard let season = repo.driverSeason(driverId: "lewis-hamilton", year: 2026) else {
            Issue.record("Missing Lewis Hamilton 2026 archive season")
            return
        }

        #expect(season.driverId == "lewis-hamilton")
        #expect(season.standing?.position == 5)
        #expect(season.teamStints.contains { $0.teamId == "ferrari" })

        let japan = season.raceResults.first { $0.raceId == "japan" }
        #expect(japan?.teamId == "ferrari")
        #expect(japan?.classifiedPosition == 6)
        #expect(japan?.points == 8)
    }

    @Test("driverCareer spans Mercedes and Ferrari eras")
    func driverCareerSpansMercedesAndFerrari() {
        let repo = LocalRepository()

        guard let career = repo.driverCareer("lewis-hamilton") else {
            Issue.record("Missing Lewis Hamilton archive career")
            return
        }

        let mercedesYears = career.seasons.filter { season in
            season.teamStints.contains { $0.teamId == "mercedes" }
        }.map(\.year)
        let ferrariYears = career.seasons.filter { season in
            season.teamStints.contains { $0.teamId == "ferrari" }
        }.map(\.year)

        #expect(mercedesYears.contains(2020))
        #expect(mercedesYears.contains(2024))
        #expect(ferrariYears.contains(2025))
        #expect(ferrariYears.contains(2026))
    }

    @Test("teamSeason links identity, drivers, standing, and race results")
    func teamSeasonLinksIdentityDriversAndResults() {
        let repo = LocalRepository()

        guard let season = repo.teamSeason(teamId: "ferrari", year: 2026) else {
            Issue.record("Missing Ferrari 2026 archive season")
            return
        }

        #expect(season.standing?.position == 2)
        #expect(season.driverStints.contains { $0.driverId == "charles-leclerc" })
        #expect(season.driverStints.contains { $0.driverId == "lewis-hamilton" })

        let japanResults = season.raceResults.filter { $0.raceId == "japan" }
        #expect(japanResults.contains {
            $0.driverId == "charles-leclerc" && $0.classifiedPosition == 3
        })
        #expect(japanResults.contains {
            $0.driverId == "lewis-hamilton" && $0.classifiedPosition == 6
        })
    }

    @Test("raceClassification links circuit, drivers, teams, and session results")
    func raceClassificationLinksCircuitDriversTeams() {
        let repo = LocalRepository()

        guard let classification = repo.raceClassification(year: 2026, raceId: "japan") else {
            Issue.record("Missing 2026 Japan GP classification")
            return
        }

        #expect(classification.circuitId == "suzuka-circuit")
        #expect(classification.results.first?.driverId == "kimi-antonelli")
        #expect(classification.results.first?.teamId == "mercedes")
        #expect(classification.qualifying.first?.driverId == "kimi-antonelli")
        #expect(classification.results.contains {
            $0.driverId == "lewis-hamilton" && $0.teamId == "ferrari" && $0.classifiedPosition == 6
        })
    }

    @Test("raceSessionDetail links OpenF1 grid, control, weather, and results")
    func raceSessionDetailLinksOpenF1SessionIntelligence() {
        let repo = LocalRepository()

        guard let detail = repo.raceSessionDetail(year: 2023, raceId: "australia", sessionType: "RACE") else {
            Issue.record("Missing 2023 Australia OpenF1 race session detail")
            return
        }

        #expect(detail.sessionKey == "7787")
        #expect(detail.results.count == 20)
        #expect(detail.startingGrid.first?.driverNumber == 1)
        #expect(detail.raceControlEvents.contains {
            ($0.message ?? "").contains("DRS")
        })
        #expect((detail.weatherSummary?.sampleCount ?? 0) > 100)
        #expect(detail.weatherSummary?.rainfallObserved == false)
    }

    @Test("race detail localizes OpenF1 fallback rows and sprint points")
    func raceDetailLocalizesOpenF1FallbackRowsAndSprintPoints() {
        let repo = LocalRepository()
        let snapshot = repo.snapshot()

        guard let race = repo.findRace("miami") else {
            Issue.record("Missing bundled Miami race")
            return
        }

        let data = RaceDetailData(race: race, snapshot: snapshot, repository: repo)
        let sprintRows = data.rows(for: .sprint)
        #expect(sprintRows.count == 22)
        #expect(sprintRows.first?.driverName == "兰多·诺里斯")
        #expect(sprintRows.first?.teamName == "迈凯伦")
        #expect(sprintRows.first?.timeOrGap == "29:15.045")
        #expect(sprintRows.dropFirst().first?.timeOrGap == "+3.766")
        #expect(sprintRows.first?.points == "+8")
        #expect(sprintRows.dropFirst().first?.points == "+7")

        let q1Rows = data.rows(for: .q1)
        #expect(q1Rows.count == 21)
        #expect(q1Rows.first?.driverName == "基米·安东内利")
        #expect(q1Rows.first?.teamName == "梅赛德斯")
        #expect(q1Rows.first?.tyre == "S")
        #expect(q1Rows.first?.points == nil)

        let q2Rows = data.rows(for: .q2)
        #expect(q2Rows.count == 16)
        #expect(q2Rows.first?.driverName.contains(" ") == false)
        #expect(q2Rows.first?.tyre == "S")
        #expect(q2Rows.first?.points == nil)

        let q3Rows = data.rows(for: .q3)
        #expect(q3Rows.count == 10)
        #expect(q3Rows.first?.driverName.contains(" ") == false)
        #expect(q3Rows.first?.timeOrGap == "1:27.798")
        #expect(q3Rows.dropFirst().first?.timeOrGap == "+0.166")
        #expect(q3Rows.first?.tyre == "S")
        #expect(q3Rows.first?.points == nil)

        let sprintQualifyingRows = data.rows(for: .sprintQualifying)
        #expect(sprintQualifyingRows.count == 21)
        #expect(sprintQualifyingRows.first?.driverName.contains(" ") == false)
        #expect(sprintQualifyingRows.first?.timeOrGap == "1:27.869")
        #expect(sprintQualifyingRows.dropFirst().first?.timeOrGap == "+0.222")
        #expect(sprintQualifyingRows.first?.tyre == "S")
        #expect(sprintQualifyingRows.first?.points == nil)

        let fp1Rows = data.rows(for: .fp1)
        #expect(fp1Rows.count == 22)
        #expect(fp1Rows.first?.driverName == "夏尔·勒克莱尔")
        #expect(fp1Rows.first?.teamName == "法拉利")
        #expect(fp1Rows.first?.timeOrGap == "1:29.310")
        #expect(fp1Rows.dropFirst().first?.timeOrGap == "+0.297")
        #expect(fp1Rows.first?.tyre != nil)
        #expect(fp1Rows.first?.points == nil)
    }

    @Test("race detail surfaces local time circuit history and OpenF1 weather")
    func raceDetailSurfacesLocalTimeCircuitHistoryAndOpenF1Weather() {
        let repo = LocalRepository()
        let snapshot = repo.snapshot()

        guard let canada = repo.findRace("canada") else {
            Issue.record("Missing bundled Canada race")
            return
        }

        let canadaData = RaceDetailData(race: canada, snapshot: snapshot, repository: repo)
        #expect(canadaData.circuitRaceStartLabel.contains("05/24 正赛 16:00"))
        #expect(canadaData.circuitRaceStartLabel.contains("UTC-04"))
        #expect(canadaData.circuitMetrics.contains {
            $0.title == "最多胜车手" && $0.value == "刘易斯·汉密尔顿" && $0.unit == "7 胜"
        })
        #expect(canadaData.circuitMetrics.contains {
            $0.title == "最多胜车队" && $0.value == "法拉利" && $0.unit == "11 胜"
        })
        #expect(canadaData.circuitMetrics.contains {
            $0.title == "赛道纪录" && $0.value == "1:13.078" && $0.unit.contains("2019")
        })
        #expect(canadaData.weather.title == "OpenF1 天气待发布")
        #expect(canadaData.weather.metrics.isEmpty)

        guard let miami = repo.findRace("miami") else {
            Issue.record("Missing bundled Miami race")
            return
        }

        let miamiData = RaceDetailData(race: miami, snapshot: snapshot, repository: repo)
        #expect(miamiData.weather.title.contains("OpenF1"))
        #expect(miamiData.weather.subtitle.contains("samples"))
        #expect(miamiData.weather.metrics.count == 6)
        #expect(miamiData.weather.metrics.contains { $0.title == "气压" && $0.value != "--" })
        #expect(miamiData.weather.metrics.contains { $0.title == "降雨" && $0.value == "是" })
    }

    @Test("circuitHistory links years, winners, and poles")
    func circuitHistoryLinksYearsWinnersAndPoles() {
        let repo = LocalRepository()

        guard let history = repo.circuitHistory(circuitId: "suzuka-circuit") else {
            Issue.record("Missing Suzuka archive history")
            return
        }

        #expect(history.races.contains { $0.year == 2022 })
        #expect(history.races.contains { $0.year == 2026 })

        let race2026 = history.races.first { $0.year == 2026 && $0.raceId == "japan" }
        #expect(race2026?.winnerDriverId == "kimi-antonelli")
        #expect(race2026?.winnerTeamId == "mercedes")
        #expect(race2026?.poleDriverId == "kimi-antonelli")
    }
}
