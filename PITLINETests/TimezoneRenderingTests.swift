// PITLINETests / TimezoneRenderingTests.swift
//
// Phase 3A — locks Phase 2E timezone matrix.
// Same Miami absolute instant (2026-05-03T20:00:00Z) renders five different
// strings in five typical user time zones. This is the test that supersedes
// the simctl screenshot matrix as the source of truth.

import Foundation
import Testing
@testable import PITLINE

@Suite("Phase 2E timezone matrix lock-in", .serialized)
struct TimezoneRenderingTests {

    @Test(
        "Miami raceStartAt renders correctly per device timezone",
        arguments: [
            ("Asia/Shanghai",        "05/04 正赛 04:00"),
            ("America/Los_Angeles",  "05/03 正赛 13:00"),
            ("Europe/London",        "05/03 正赛 21:00"),
            ("Pacific/Auckland",     "05/04 正赛 08:00"),
            ("America/New_York",     "05/03 正赛 16:00"),
        ]
    )
    func miamiPerTimeZone(timeZone: String, expected: String) {
        withTimeZone(timeZone) {
            let race = TestFixtures.miami()
            #expect(race.displayLocalStart == expected,
                    "TZ \(timeZone) should render '\(expected)'")
        }
    }
}

/// Wraps a closure with a temporary `TZ` environment override.
/// `NSTimeZone.resetSystemTimeZone()` flushes Foundation's cached system
/// time zone so the next access to `TimeZone.current` honours the new TZ.
nonisolated func withTimeZone<T>(_ identifier: String, _ body: () -> T) -> T {
    let previous = ProcessInfo.processInfo.environment["TZ"]
    setenv("TZ", identifier, 1)
    NSTimeZone.resetSystemTimeZone()
    defer {
        if let previous {
            setenv("TZ", previous, 1)
        } else {
            unsetenv("TZ")
        }
        NSTimeZone.resetSystemTimeZone()
    }
    return body()
}
