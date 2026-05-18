// PITLINETests / PitlineModelsTests.swift
//
// Phase 3A — model layer lock-in.
// Locks Phase 2D's PitlineInstant decoder + Race/Session display wrappers
// so future refactors cannot silently break the structured-time contract.

import Foundation
import Testing
@testable import PITLINE

@MainActor
@Suite("PitlineInstant decoder")
struct PitlineInstantDecoderTests {
    @Test("Z suffix decodes as UTC absolute instant")
    func decodesZSuffix() throws {
        let decoder = JSONDecoder()
        let json = #""2026-05-03T20:00:00Z""#.data(using: .utf8)!
        let instant = try decoder.decode(PitlineInstant.self, from: json)
        #expect(instant.iso8601 == "2026-05-03T20:00:00Z")
        #expect(instant.timeZoneIdentifier == nil)
        // 1777838400 is the unix timestamp for 2026-05-03T20:00:00Z
        #expect(Int((instant.date?.timeIntervalSince1970 ?? -1)) == 1777838400)
    }

    @Test("Fractional seconds decode")
    func decodesFractionalSeconds() throws {
        let decoder = JSONDecoder()
        let json = #""2026-05-03T20:00:00.500Z""#.data(using: .utf8)!
        let instant = try decoder.decode(PitlineInstant.self, from: json)
        #expect((instant.date?.timeIntervalSince1970 ?? -1) > 1777838400)
        #expect((instant.date?.timeIntervalSince1970 ?? -1) < 1777838401)
    }

    @Test("Object form with timeZoneIdentifier decodes")
    func decodesObjectFormWithTimeZone() throws {
        let decoder = JSONDecoder()
        let json = #"{"iso8601":"2026-05-03T20:00:00Z","timeZoneIdentifier":"America/New_York"}"#
            .data(using: .utf8)!
        let instant = try decoder.decode(PitlineInstant.self, from: json)
        #expect(instant.iso8601 == "2026-05-03T20:00:00Z")
        #expect(instant.timeZoneIdentifier == "America/New_York")
    }
}

@Suite("Race.displayTimeReference branches")
struct DisplayTimeReferenceTests {
    @Test("Modern branch: structured raceStartAt -> 设备本地时间")
    func modernBranchReturnsDeviceLocal() {
        let race = TestFixtures.miami()
        #expect(race.displayTimeReference == "设备本地时间")
    }

    @Test("Legacy branch: nil raceStartAt -> falls back to legacy timezone string")
    func legacyBranchReturnsTimezoneString() {
        var race = TestFixtures.miami()
        race.raceStartAt = nil
        #expect(race.displayTimeReference == race.timezone)
    }
}

@Suite("Race.displayLocalStart fallback")
struct DisplayLocalStartFallbackTests {
    @Test("Falls back to localStart string when raceStartAt is nil")
    func fallsBackWhenNoStructuredTime() {
        var race = TestFixtures.miami()
        race.raceStartAt = nil
        #expect(race.displayLocalStart == race.localStart)
    }
}

@Suite("Session display wrappers")
struct SessionDisplayTests {
    @Test("Session with startAt+endAt produces formatted date and time range")
    func sessionWithStructuredTime() {
        let session = TestFixtures.qualifyingSession()
        // endDate is 2026-05-02T22:00:00Z; in any timezone the date label is non-empty
        #expect(!session.displayDate.isEmpty)
        #expect(session.displayTime.contains(" - "))
    }

    @Test("Session without startAt falls back to legacy date+time strings")
    func sessionFallback() {
        var session = TestFixtures.qualifyingSession()
        session.startAt = nil
        session.endAt = nil
        #expect(session.displayDate == session.date)
        #expect(session.displayTime == session.time)
    }
}
