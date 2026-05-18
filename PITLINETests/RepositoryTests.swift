// PITLINETests / RepositoryTests.swift
//
// Phase 3A — locks LocalRepository's bundled-snapshot loading and O(1)
// id-based lookup contract. These tests run against the in-process bundle
// so they cover the same loading path the live app uses on launch.

import Foundation
import Testing
@testable import PITLINE

@Suite("LocalRepository contract")
struct RepositoryTests {

    @Test("Snapshot loads with the expected season + race count")
    func snapshotLoadsExpectedShape() {
        let repo = LocalRepository()
        let snap = repo.snapshot()
        #expect(snap.season.year >= 2020 && snap.season.year <= 2030)
        #expect(snap.races.count >= 22)
        #expect(!snap.drivers.isEmpty)
        #expect(!snap.teams.isEmpty)
    }

    @Test("Reference Miami race carries structured raceStartAt")
    func referenceRaceHasStructuredTime() {
        let repo = LocalRepository()
        let snap = repo.snapshot()
        let miami = snap.races.first(where: { $0.id.contains("miami") })
        #expect(miami != nil)
        #expect(miami?.raceStartAt != nil)
        #expect(miami?.raceStartAt?.iso8601.hasSuffix("Z") == true)
    }

    @Test("findRace / findDriver / findTeam are O(1) and consistent with snapshot")
    func indexedLookupConsistency() {
        let repo = LocalRepository()
        let snap = repo.snapshot()
        guard let race = snap.races.first,
              let driver = snap.drivers.first,
              let team = snap.teams.first else {
            Issue.record("Snapshot missing baseline rows")
            return
        }
        #expect(repo.findRace(race.id)?.id == race.id)
        #expect(repo.findDriver(driver.id)?.id == driver.id)
        #expect(repo.findTeam(team.id)?.id == team.id)
        // Negative lookups
        #expect(repo.findRace("nonexistent-race-id-xyz") == nil)
        #expect(repo.findDriver("nonexistent-driver-id-xyz") == nil)
        #expect(repo.findTeam("nonexistent-team-id-xyz") == nil)
    }

    @Test("driversByTeam index returns at least one driver for at least one team")
    func driversByTeamIndexPopulated() {
        let repo = LocalRepository()
        let snap = repo.snapshot()
        let teamWithDrivers = snap.teams.first { !repo.driversByTeam($0.id).isEmpty }
        #expect(teamWithDrivers != nil, "Expected at least one team to have a driver roster")
    }

    @Test("2026 current drivers carry local portrait metadata")
    func currentDriversHavePortraitMetadata() {
        let repo = LocalRepository(targetYear: 2026)
        let drivers = repo.snapshot().drivers
        #expect(drivers.count >= 20)

        let missingAsset = drivers.filter { ($0.headshotAsset ?? "").isEmpty }.map(\.id)
        let missingUrl = drivers.filter { ($0.headshotUrl ?? "").isEmpty }.map(\.id)
        #expect(missingAsset.isEmpty, "Missing headshotAsset: \(missingAsset.joined(separator: ", "))")
        #expect(missingUrl.isEmpty, "Missing headshotUrl: \(missingUrl.joined(separator: ", "))")
        #expect(drivers.allSatisfy { $0.headshotUrl?.contains("media.formula1.com") == true })
    }
}

@Suite("AppStore time-zone observation", .serialized)
@MainActor
struct AppStoreTimeZoneObservationTests {

    @Test("Initial timezoneRevision is 0")
    func initialRevisionIsZero() {
        let store = AppStore()
        #expect(store.timezoneRevision == 0)
    }

    @Test("Posting NSSystemTimeZoneDidChange increments timezoneRevision")
    func revisionIncrementsOnNotification() async {
        let store = AppStore()
        // Yield + sleep so the async-for in AppStore's init has time to
        // register its NotificationCenter observer before we post.
        await Task.yield()
        try? await Task.sleep(nanoseconds: 200_000_000) // 200ms
        let before = store.timezoneRevision

        NotificationCenter.default.post(
            name: .NSSystemTimeZoneDidChange,
            object: nil
        )

        // Poll up to 1 s for the increment to land.
        for _ in 0..<20 {
            if store.timezoneRevision > before { break }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        #expect(store.timezoneRevision == before + 1)
    }
}
