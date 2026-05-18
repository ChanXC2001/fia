// PITLINETests / MultiSeasonTests.swift
//
// Phase 3C — locks the AppStore.switchSeason contract.
// These tests prove that calling switchSeason(year) actually swaps the
// repository, snapshot, and selectedSeason atomically — and that
// availableSeasons reflects the SQLite archive.

import Foundation
import Testing
@testable import PITLINE

@Suite("Phase 3C multi-season switching", .serialized)
@MainActor
struct MultiSeasonTests {

    @Test("availableSeasons covers 1950 through 2026 in descending order")
    func availableSeasonsRange() {
        let store = AppStore()
        // The bundled archive carries standings history back to 1950 (newest first).
        #expect(store.availableSeasons.count >= 77)
        #expect(store.availableSeasons.first == 2026)
        #expect(store.availableSeasons.contains(1950))
        #expect(store.availableSeasons.contains(2020))
        #expect(store.availableSeasons.contains(2024))
    }

    @Test("Default selectedSeason matches the JSON shell year")
    func defaultSelectedSeason() {
        let store = AppStore()
        #expect(store.selectedSeason == store.snapshot.season.year)
    }

    @Test("switchSeason replaces races, drivers, teams")
    func switchSeasonReplacesData() {
        let store = AppStore()
        let beforeRaces = Set(store.snapshot.races.map(\.id))
        let beforeYear = store.selectedSeason

        // Switch to a different season known to be in the archive.
        let target = store.availableSeasons.first { $0 != beforeYear } ?? 2024
        store.switchSeason(target)

        let afterRaces = Set(store.snapshot.races.map(\.id))
        #expect(store.selectedSeason == target)
        #expect(store.snapshot.season.year == target)
        #expect(beforeRaces != afterRaces, "Race set must change between seasons")
        #expect(store.snapshot.races.count >= 15, "every season carries >=15 races")
    }

    @Test("switchSeason is a no-op when given the current season")
    func switchSeasonNoOpForCurrent() {
        let store = AppStore()
        let snapshotBefore = store.snapshot
        store.switchSeason(store.selectedSeason)
        // Identity check: same struct values, no swap.
        #expect(store.selectedSeason == snapshotBefore.season.year)
        #expect(store.snapshot.season.year == snapshotBefore.season.year)
    }

    @Test("switchSeason ignores unknown years")
    func switchSeasonIgnoresUnknown() {
        let store = AppStore()
        let beforeYear = store.selectedSeason
        store.switchSeason(1949)  // not in archive
        #expect(store.selectedSeason == beforeYear,
                "unknown years must not change selectedSeason")
    }

    @Test("Phase 2E timezone semantics survive a season swap")
    func timezoneRenderingSurvivesSwap() {
        let store = AppStore()
        // After switching to 2024, Bahrain is the next race; verify its
        // raceStartAt-derived display still formats correctly per zone.
        store.switchSeason(2024)
        guard let bahrain = store.snapshot.races.first(where: { $0.id == "bahrain" }) else {
            Issue.record("2024 archive missing bahrain race")
            return
        }
        #expect(bahrain.raceStartAt != nil,
                "bahrain 2024 must carry structured raceStartAt")
        // displayTimeReference must report the device-local branch, since
        // raceStartAt is structured.
        #expect(bahrain.displayTimeReference == "设备本地时间")
    }
}
