import Foundation
import SwiftUI
import Testing
import UIKit
@testable import PITLINE

@Suite("PITLINE Picks model rules")
struct PicksPredictionTests {

    @Test("Ordinary weekends expose qualifying and race picks")
    func ordinaryWeekendKinds() {
        var race = TestFixtures.miami()
        race.sessions = [
            session(type: "FP1", start: "2030-05-01T12:00:00Z"),
            session(type: "Q", start: "2030-05-02T12:00:00Z"),
            session(type: "RACE", start: "2030-05-03T12:00:00Z")
        ]

        #expect(PicksSessionKind.weekendKinds(for: race) == [.qualifying, .race])
    }

    @Test("Sprint weekends expose sprint qualifying, sprint, qualifying, and race")
    func sprintWeekendKinds() {
        var race = TestFixtures.miami()
        race.sessions = [
            session(type: "FP1", start: "2030-05-01T12:00:00Z"),
            session(type: "SQ", start: "2030-05-01T16:00:00Z"),
            session(type: "SPR", start: "2030-05-02T12:00:00Z"),
            session(type: "Q", start: "2030-05-02T16:00:00Z"),
            session(type: "RACE", start: "2030-05-03T12:00:00Z")
        ]

        #expect(PicksSessionKind.weekendKinds(for: race) == [.sprintQualifying, .sprint, .qualifying, .race])
    }

    @Test("Sessions lock five minutes before start")
    func sessionLocksFiveMinutesBeforeStart() {
        let race = TestFixtures.miami()
        let context = PicksSessionContext(
            kind: .qualifying,
            session: session(type: "Q", start: "2030-05-02T12:00:00Z"),
            race: race
        )

        #expect(context.isLocked(now: date("2030-05-02T11:54:59Z")) == false)
        #expect(context.isLocked(now: date("2030-05-02T11:55:00Z")) == true)
    }

    @Test("A session selection must be complete and unique")
    func selectionValidation() {
        let duplicate = PicksSessionSelection(
            p1DriverId: "nor",
            p2DriverId: "nor",
            p3DriverId: "lec"
        )
        let incomplete = PicksSessionSelection(
            p1DriverId: "nor",
            p2DriverId: "ver",
            p3DriverId: nil
        )
        let valid = PicksSessionSelection(
            p1DriverId: "nor",
            p2DriverId: "ver",
            p3DriverId: "lec"
        )

        #expect(duplicate.isValid == false)
        #expect(incomplete.isValid == false)
        #expect(valid.isValid == true)
    }

    @Test("Local store persists a submitted prediction")
    func localStorePersistsPrediction() {
        let suiteName = "PicksPredictionTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Unable to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let selection = PicksSessionSelection(
            p1DriverId: "nor",
            p2DriverId: "ver",
            p3DriverId: "lec"
        )
        let firstStore = PicksLocalStore(defaults: defaults, storageKey: "picks-test")
        #expect(firstStore.saveSelection(
            selection,
            seasonYear: 2030,
            raceId: "canada",
            kind: .race,
            now: date("2030-05-01T12:00:00Z")
        ))

        let secondStore = PicksLocalStore(defaults: defaults, storageKey: "picks-test")
        #expect(secondStore.participatedRaceCount == 1)
        let persistedSelection = secondStore.selection(seasonYear: 2030, raceId: "canada", kind: .race)
        #expect(persistedSelection.p1DriverId == selection.p1DriverId)
        #expect(persistedSelection.p2DriverId == selection.p2DriverId)
        #expect(persistedSelection.p3DriverId == selection.p3DriverId)
    }

    @Test("Local store rejects saves at or after the session lock date")
    func localStoreRejectsLockedPrediction() {
        let suiteName = "PicksPredictionTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Unable to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let selection = PicksSessionSelection(
            p1DriverId: "nor",
            p2DriverId: "ver",
            p3DriverId: "lec"
        )
        let store = PicksLocalStore(defaults: defaults, storageKey: "picks-lock-test")

        #expect(store.saveSelection(
            selection,
            seasonYear: 2030,
            raceId: "canada",
            kind: .race,
            lockDate: date("2030-05-01T11:55:00Z"),
            now: date("2030-05-01T11:54:59Z")
        ))
        #expect(store.participatedRaceCount == 1)

        let lockedStore = PicksLocalStore(defaults: defaults, storageKey: "picks-locked-test")
        #expect(!lockedStore.saveSelection(
            selection,
            seasonYear: 2030,
            raceId: "canada",
            kind: .race,
            lockDate: date("2030-05-01T11:55:00Z"),
            now: date("2030-05-01T11:55:00Z")
        ))
        #expect(lockedStore.participatedRaceCount == 0)
    }

    @MainActor
    @Test("Reference podium driver codes stay Latin abbreviations")
    func referencePodiumCodesStayLatinAbbreviations() {
        let repository = LocalRepository(targetYear: 2026)
        guard let race = repository.findRace("canada") else {
            Issue.record("Unable to load Canada race from local repository")
            return
        }

        let data = PicksPredictionData.make(
            race: race,
            snapshot: repository.snapshot(),
            repository: repository
        )
        let codes = (data.recentRacePodiums.flatMap(\.podium) + data.circuitReference.flatMap(\.podium))
            .map(\.driverCode)

        #expect(!codes.isEmpty)
        #expect(codes.allSatisfy { code in
            let scalars = code.unicodeScalars
            return (2...3).contains(scalars.count)
                && scalars.allSatisfy { (65...90).contains(Int($0.value)) }
        })
    }

    private func session(type: String, start: String) -> Session {
        Session(
            type: type,
            name: type,
            date: "05月02日",
            time: "12:00 - 13:00",
            startAt: .init(iso8601: start),
            endAt: .init(iso8601: "2030-05-02T13:00:00Z"),
            status: .soon
        )
    }

    private func date(_ value: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value) ?? Date.distantPast
    }
}

@Suite("PITLINE Picks view smoke", .serialized)
@MainActor
struct PicksPredictionViewSmokeTests {
    private func fittedSize<V: View>(_ view: V) -> CGSize {
        let host = UIHostingController(rootView: view)
        host.loadViewIfNeeded()
        host.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        host.view.layoutIfNeeded()
        return host.sizeThatFits(in: CGSize(width: 393, height: CGFloat.greatestFiniteMagnitude))
    }

    @Test("PicksPredictionScreen lays out for the next race")
    func picksPredictionScreen() {
        let store = AppStore()
        let size = fittedSize(PicksPredictionScreen(raceId: "canada").environment(store))
        #expect(size.height > 0)
    }
}
