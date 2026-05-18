// PITLINETests / PitlineLiveAPITests.swift
//
// Phase 5F - locks the Swift-side pitline-live-api-v0 contract.

import Foundation
import Testing
@testable import PITLINE

@MainActor
@Suite("Pitline live API model")
struct PitlineLiveAPIModelTests {
    @Test("Decodes Phase 5E-C app-facing sample")
    func decodesAppFacingSample() throws {
        let state = try decodeSample()

        #expect(state.schemaVersion == "pitline-live-api-v0")
        #expect(state.source.kind == "pitline-live-api-adapter")
        #expect(state.source.openF1Direct == false)
        #expect(state.race.raceId == "japan")
        #expect(state.race.status == .archiveReplay)
        #expect(state.clock.state == .running)
        #expect(state.clock.flagState == .yellow)
        #expect(state.clock.lap == 12)
        #expect(state.clock.totalLaps == 53)
        #expect(state.leader?.driverNumber == 12)
        #expect(state.topStandings.count == 5)
        #expect(state.topStandings.first?.driverName == "Kimi ANTONELLI")
        #expect(state.topStandings.first?.stintNumber == 1)
        #expect(state.topStandings.first?.stintLapStart == 1)
        #expect(state.topStandings.first?.tyreAgeLaps == 12)
        #expect(state.topStandings[2].stintNumber == 2)
        #expect(state.topStandings[2].tyreAgeLaps == 2)
        #expect(state.topStandings[2].lastPitLap == 11)
        #expect(state.topStandings[2].lastPitStopDuration == 2.74)
        #expect(state.topStandings[2].lastPitLaneDuration == 22.41)
        #expect(state.latestEvent?.tone == .warning)
        #expect(state.recentEvents?.count == 2)
        #expect(state.recentEvents?.contains { $0.type == "pit" && $0.message.contains("lane 22.41s") } == true)
        #expect(state.recentEvents?.last?.sector == 2)
        #expect(state.weather?.pressure == 1011.9)
        #expect(state.weather?.windDirection == 126)
        #expect(state.weather?.firstSampleAt != nil)
        #expect(state.capabilities.polling)
        #expect(state.capabilities.serverSentEvents)
        #expect(state.capabilities.activityKitReadyShape)
    }

    @Test("Builds ActivityKit-ready summary without parsing display strings")
    func buildsActivitySummary() throws {
        let summary = try decodeSample().activitySummary

        #expect(summary.raceName == "日本大奖赛")
        #expect(summary.lapLabel == "LAP 12/53")
        #expect(summary.leaderName == "Kimi ANTONELLI")
        #expect(summary.flagLabel == "YELLOW")
        #expect(summary.latestEventText == "YELLOW FLAG IN SECTOR 2")
        #expect(summary.freshnessSeconds == 52)
    }

    @Test("File repository loads the app-facing sample")
    func fileRepositoryLoadsSample() async throws {
        let repository = PitlineLiveFileRepository(fileURL: sampleURL())
        let state = try await repository.currentLiveState()

        #expect(state.schemaVersion == "pitline-live-api-v0")
        #expect(state.source.openF1Direct == false)
        #expect(state.topStandings.map(\.driverNumber) == [12, 81, 16, 63, 1])
    }

    @Test("Maps app-facing live state into current PITLINE UI model")
    func mapsLiveStateIntoDisplayModel() throws {
        let state = try decodeSample()
        let snapshot = LocalRepository().snapshot()
        let live = PitlineLiveDisplayMapper(snapshot: snapshot)
            .liveRace(from: state, fallback: snapshot.liveRace)

        #expect(live.id == "japan-live-api")
        #expect(live.raceId == "japan")
        #expect(live.status == "归档回放")
        #expect(live.lap == 12)
        #expect(live.totalLaps == 53)
        #expect(live.leaderDriverId == "kimi-antonelli")
        #expect(live.leaderTeamId == "mercedes")
        #expect(live.tyre == "M")
        #expect(live.standings.map(\.driverId) == [
            "kimi-antonelli",
            "oscar-piastri",
            "charles-leclerc",
            "george-russell",
            "lando-norris"
        ])
        #expect(live.standings[2].tyreCompound == "HARD")
        #expect(live.standings[2].pitStops == 1)
        #expect(live.standings[2].lastPitLap == 11)
        #expect(live.standings[2].lastPitStopDuration == 2.74)
        #expect(live.eventTypes.map(\.id) == ["all", "pit", "yellow", "weather", "system"])
        #expect(live.events.first?.type == "yellow")
        #expect(live.events.first?.detail == "YELLOW FLAG IN SECTOR 2")
        #expect(live.events.map(\.type).prefix(4) == ["yellow", "pit", "weather", "system"])
        #expect(live.events.contains { $0.type == "pit" && $0.detail.contains("lane 22.41s") })
        #expect(live.events.contains { $0.type == "weather" && $0.detail.contains("1012hPa") })
        #expect(live.events.contains { $0.type == "system" && $0.detail.contains("未直连 OpenF1") })
    }

    @Test("Disabled live store stays on local snapshot mode")
    func disabledLiveStore() {
        let store = PitlineLiveStore(client: nil)
        store.start()

        #expect(store.phase == .disabled)
        #expect(store.transport == .disabled)
        #expect(store.state == nil)
        #expect(store.statusTitle == "Live Replay")
        #expect(store.statusDetail.contains("本地实时样例"))
    }

    @Test("Archive replay builder covers every completed 2026 race")
    func archiveReplayBuilderCoversCompleted2026Races() {
        let repo = LocalRepository()
        let snapshot = repo.snapshot()
        let completedRaces = snapshot.races.filter { $0.status == .done }
        let expectedRaceControlCounts = [
            "australia": 169,
            "china": 88,
            "japan": 49,
            "miami": 178
        ]
        let expectedArchiveEventCounts = [
            "australia": 654,
            "china": 540,
            "japan": 454,
            "miami": 637
        ]

        #expect(completedRaces.map(\.id) == ["australia", "china", "japan", "miami"])

        for race in completedRaces {
            let live = LiveRaceArchiveReplayBuilder(
                race: race,
                year: snapshot.season.year,
                repository: repo,
                fallback: snapshot.liveRace
            ).makeLiveRace()

            #expect(live?.raceId == race.id)
            #expect(live?.status == "正赛回放")
            #expect((live?.standings.count ?? 0) >= 3)
            #expect(live?.events.isEmpty == false)
            #expect(live?.eventTypes.first?.id == "all")
            #expect(live?.eventTypes.contains { $0.id == "weather" } == true)
            #expect(live?.eventTypes.contains { $0.id == "overtake" } == true)
            #expect(live?.eventTypes.contains { $0.id == "pit" } == true)
            #expect(live?.eventTypes.contains { $0.id == "finish" } == true)
            #expect(live?.eventTypes.contains { $0.id == "blue" } == true)
            if race.id == "miami" {
                #expect(live?.eventTypes.contains { $0.id == "stewards" } == true)
                #expect(live?.eventTypes.contains { $0.id == "track-limits" } == true)
                #expect(live?.eventTypes.contains { $0.id == "pit-lane" } == true)
                let leader = live?.standings.first
                #expect(leader?.gap == "Leader")
                #expect(leader?.lapsCompleted == 57)
                #expect(leader?.tyreCompound == "HARD")
                #expect(leader?.pitStops == 1)
                #expect(leader?.lastPitLap == 26)
                #expect(leader?.lastPitStopDuration == 2.2)
                #expect(leader?.lastPitLaneDuration == 22.128)
                #expect(live?.standings.dropFirst().first?.gap == "+3.264s")
            }

            let controlEvents = live?.events.filter { $0.id.contains("-control-") } ?? []
            if let expectedCount = expectedRaceControlCounts[race.id] {
                #expect(controlEvents.count == expectedCount)
            } else {
                Issue.record("Missing expected OpenF1 race-control count for \(race.id)")
            }
            if let expectedCount = expectedArchiveEventCounts[race.id] {
                #expect(live?.events.count == expectedCount)
            } else {
                Issue.record("Missing expected OpenF1 full archive event count for \(race.id)")
            }
        }
    }

    @Test("Archive weather summary renders Track Pulse copy")
    func archiveWeatherSummaryRendersTrackPulseCopy() throws {
        let repo = LocalRepository()
        let detail = try #require(repo.raceSessionDetail(year: 2026, raceId: "japan", sessionType: "RACE"))
        let weather = try #require(detail.weatherSummary)
        let pulse = LiveTrackPulseData(weatherSummary: weather)

        #expect(pulse.summary.contains("[Track Pulse]") == false)
        #expect(pulse.summary.contains("气温"))
        #expect(pulse.summary.contains("赛道"))
        #expect(pulse.summary.contains("湿度"))
        #expect(pulse.summary.contains("气压"))
        #expect(pulse.summary.contains("风"))
        #expect(pulse.summary.contains("风向"))
    }

    @Test("Development client is only configured from PITLINE live API base URL")
    func developmentClientConfiguration() {
        let empty = PitlineLiveAPIConfiguration.developmentClient(environment: [:])
        #expect(empty == nil)

        let client = PitlineLiveAPIConfiguration.developmentClient(environment: [
            PitlineLiveAPIConfiguration.environmentKey: "http://127.0.0.1:8765"
        ])
        #expect(client?.baseURL.absoluteString == "http://127.0.0.1:8765")
    }

    private func decodeSample() throws -> PitlineLiveAPIState {
        let data = try Data(contentsOf: sampleURL())
        return try JSONDecoder().decode(PitlineLiveAPIState.self, from: data)
    }

    private func sampleURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("DataSeeds/openf1/live/samples/PitlineLiveApi.current.sample.json")
    }
}
