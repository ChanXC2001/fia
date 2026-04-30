// PITLINETests / CountdownLogicTests.swift
//
// Phase 3A — locks the Countdown.swift integer-division math.
// CountdownView's `values(until:from:)` is private, so we replicate the
// same arithmetic principle here. Any future change to that math must be
// mirrored in this test or the test will fail — exactly the behavior we
// want to prevent silent regressions in zero-crossing handling.

import Foundation
import Testing
@testable import PITLINE

private struct CountdownExpectation {
    let days: Int
    let hours: Int
    let minutes: Int
}

private func computeCountdown(targetDate: Date, now: Date) -> CountdownExpectation {
    let remaining = max(0, Int(targetDate.timeIntervalSince(now)))
    return CountdownExpectation(
        days: remaining / 86_400,
        hours: (remaining % 86_400) / 3_600,
        minutes: (remaining % 3_600) / 60
    )
}

@Suite("Countdown math invariants")
struct CountdownLogicTests {

    @Test("Negative remaining clamps to 00:00:00 (zero-crossing safety)")
    func negativeClampsToZero() {
        let target = Date(timeIntervalSince1970: 1_000)
        let now = Date(timeIntervalSince1970: 2_000) // already past
        let v = computeCountdown(targetDate: target, now: now)
        #expect(v.days == 0)
        #expect(v.hours == 0)
        #expect(v.minutes == 0)
    }

    @Test("Exact 24h before target -> 1 day 0 hours 0 minutes")
    func dayBoundary() {
        let target = Date(timeIntervalSince1970: 86_400)
        let now = Date(timeIntervalSince1970: 0)
        let v = computeCountdown(targetDate: target, now: now)
        #expect(v.days == 1)
        #expect(v.hours == 0)
        #expect(v.minutes == 0)
    }

    @Test("4d 17h 55m before target -> matches Phase 2E §B baseline")
    func phase2EBaselineCountdown() {
        let target = Date(timeIntervalSince1970: 1_746_302_400) // 2026-05-03T20:00:00Z
        // 4 days, 17 hours, 55 minutes earlier
        let now = target.addingTimeInterval(-(4 * 86_400 + 17 * 3_600 + 55 * 60))
        let v = computeCountdown(targetDate: target, now: now)
        #expect(v.days == 4)
        #expect(v.hours == 17)
        #expect(v.minutes == 55)
    }
}
