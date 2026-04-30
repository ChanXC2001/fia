// PITLINETests / TestFixtures.swift
//
// Phase 3A — deterministic test fixtures.
// Constructs Race / Session values without touching the bundled snapshot,
// so model-layer tests stay independent of seed-data changes.

import Foundation
@testable import PITLINE

enum TestFixtures {

    /// The Phase 2E reference race: Miami Grand Prix, 2026-05-03T20:00:00Z.
    static func miami() -> Race {
        Race(
            id: "miami-2026",
            round: 6,
            status: .next,
            countryFlag: "us",
            name: "迈阿密大奖赛",
            englishName: "Miami Grand Prix",
            circuit: "迈阿密国际赛道",
            city: "Miami Gardens",
            country: "美国",
            dateRange: "05.01 - 05.03",
            localStart: "Sat, May 3 · 16:00 EDT",
            timezone: "EDT (UTC-4)",
            timeZoneIdentifier: "America/New_York",
            weekendStartAt: .init(iso8601: "2026-05-01T15:30:00Z"),
            weekendEndAt: .init(iso8601: "2026-05-03T22:00:00Z"),
            raceStartAt: .init(iso8601: "2026-05-03T20:00:00Z"),
            weather: "26°C / 晴",
            countdown: CountdownFixture(
                days: "04",
                hours: "17",
                minutes: "55",
                targetAt: .init(iso8601: "2026-05-03T20:00:00Z")
            ),
            stats: [
                RaceStat(label: "赛道长度", value: "5.412", unit: "km"),
                RaceStat(label: "比赛圈数", value: "57", unit: "圈"),
            ],
            sessions: [qualifyingSession()],
            trackMap: nil
        )
    }

    /// A qualifying session that anchors Saturday afternoon Miami time.
    static func qualifyingSession() -> Session {
        Session(
            type: "qualifying",
            name: "排位赛",
            date: "5月2日",
            time: "17:00 - 18:00",
            startAt: .init(iso8601: "2026-05-02T21:00:00Z"),
            endAt: .init(iso8601: "2026-05-02T22:00:00Z"),
            status: .done
        )
    }
}
