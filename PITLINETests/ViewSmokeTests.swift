// PITLINETests / ViewSmokeTests.swift
//
// Phase 3C — Path C UI test net.
// Force-lays out each top-level screen via UIHostingController and
// asserts the hosting controller produces a non-zero fitted size.
// This catches the class of regression that pure model/repository
// tests miss: SwiftUI body crashes, missing Environment values, type
// mismatches, conditional branches that compile but blow up at
// runtime, and `body` returning an empty `EmptyView`.
//
// We use Apple's UIHostingController + sizeThatFits only — no
// third-party snapshot library. Per Phase 0 protocol the project is
// "无第三方依赖". Pixel-snapshot suites would need
// pointfreeco/swift-snapshot-testing or ViewInspector; both violate
// that protocol and are deliberately not adopted.

import Testing
import SwiftUI
import UIKit
@testable import PITLINE

@Suite("View instantiation + layout smoke (Path C)", .serialized)
@MainActor
struct ViewSmokeTests {

    /// Hosts a SwiftUI view, sizes the host to iPhone 17 Pro portrait,
    /// forces a layout pass, and returns the SwiftUI-derived fitted size.
    /// If the view body returns nothing or crashes, fitted height is 0
    /// (or we never get here because of an exception).
    private func fittedSize<V: View>(_ view: V) -> CGSize {
        let host = UIHostingController(rootView: view)
        host.loadViewIfNeeded()
        host.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        host.view.layoutIfNeeded()
        return host.sizeThatFits(in: CGSize(width: 393, height: CGFloat.greatestFiniteMagnitude))
    }

    @Test("DashboardScreen lays out for the live current season")
    func dashboardScreen_liveSeason() {
        let store = AppStore()
        let size = fittedSize(DashboardScreen()
            .environment(store)
            .environment(PitlineLiveStore(client: nil)))
        #expect(size.height > 0, "Dashboard body must produce non-empty content")
    }

    @Test("DashboardScreen lays out for an archive season (Phase 3D-1 + D-3 paths)")
    func dashboardScreen_archiveSeason() {
        let store = AppStore()
        store.switchSeason(2024)
        let size = fittedSize(DashboardScreen()
            .environment(store)
            .environment(PitlineLiveStore(client: nil)))
        #expect(size.height > 0, "Archive Dashboard must still render shelves even with LiveRaceEntry hidden")
    }

    @Test("ScheduleScreen lays out")
    func scheduleScreen() {
        let store = AppStore()
        let size = fittedSize(ScheduleScreen()
            .environment(store)
            .environment(PitlineLiveStore(client: nil)))
        #expect(size.height > 0)
    }

    @Test("SeasonOverviewScreen lays out for the current season")
    func seasonOverviewScreen_currentSeason() {
        let store = AppStore()
        let size = fittedSize(SeasonOverviewScreen(year: store.selectedSeason)
            .environment(store))
        #expect(size.height > 0)
    }

    @Test("SeasonOverviewScreen lays out for an archive season")
    func seasonOverviewScreen_archiveSeason() {
        let store = AppStore()
        let size = fittedSize(SeasonOverviewScreen(year: 2024)
            .environment(store))
        #expect(size.height > 0)
    }

    @Test("StandingsScreen lays out as championship battle hub")
    func standingsScreen() {
        let store = AppStore()
        let size = fittedSize(StandingsScreen().environment(store))
        #expect(size.height > 0)
    }

    @Test("StandingsScreen lays out for an archive season")
    func standingsScreen_archiveSeason() {
        let store = AppStore()
        store.switchSeason(2024)
        let size = fittedSize(StandingsScreen().environment(store))
        #expect(size.height > 0)
    }

    @Test("DriverDetailScreen lays out as a profile center")
    func driverDetailScreen_profileCenter() {
        let store = AppStore()
        let size = fittedSize(DriverDetailScreen(driverId: store.snapshot.user.favoriteDriverId)
            .environment(store))
        #expect(size.height > 0)
    }

    @Test("TeamDetailScreen lays out as a profile center")
    func teamDetailScreen_profileCenter() {
        let store = AppStore()
        let size = fittedSize(TeamDetailScreen(teamId: store.snapshot.user.favoriteTeamId)
            .environment(store))
        #expect(size.height > 0)
    }

    @Test("WidgetsScreen lays out (Phase 3D-1 W-1 grouping path)")
    func widgetsScreen() {
        let store = AppStore()
        let size = fittedSize(WidgetsScreen().environment(store))
        #expect(size.height > 0,
                "WidgetsScreen body must classify the bundled templates and render shelves")
    }

    @Test("RaceDetailScreen lays out for the bundled Miami race")
    func raceDetailScreen_miami() {
        let store = AppStore()
        let size = fittedSize(RaceDetailScreen(raceId: "miami").environment(store))
        #expect(size.height > 0)
    }

    @Test("RaceDetailScreen lays out for an upcoming race intelligence hub")
    func raceDetailScreen_upcomingRace() {
        let store = AppStore()
        let size = fittedSize(RaceDetailScreen(raceId: "canada").environment(store))
        #expect(size.height > 0)
    }

    @Test("RaceDetailScreen lays out OpenF1 session intelligence for a completed race")
    func raceDetailScreen_openF1SessionIntelligence() {
        let store = AppStore()
        let size = fittedSize(RaceDetailScreen(raceId: "australia").environment(store))
        #expect(size.height > 0)
    }

    @Test("LiveRaceScreen lays out for the live current season")
    func liveRaceScreen() {
        let store = AppStore()
        let size = fittedSize(LiveRaceScreen()
            .environment(store)
            .environment(PitlineLiveStore(client: nil)))
        #expect(size.height > 0)
    }

    @Test("LiveRaceScreen lays out for a race-scoped completed race")
    func liveRaceScreen_scopedCompletedRace() {
        let store = AppStore()
        let size = fittedSize(LiveRaceScreen(raceId: "australia")
            .environment(store)
            .environment(PitlineLiveStore(client: nil)))
        #expect(size.height > 0)
    }
}
