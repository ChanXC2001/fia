// PITLINETests / ArchiveSeasonIntegrationTests.swift
//
// Phase 3C — Path C UI test net.
// Locks the season-phase localization that the Phase 3D.1 D-1 / D-3
// view conditionals rely on. Both fixes pivot on
// `season.phase == "赛季进行中"`; if `localizePhase` ever drifts, the
// archive eyebrow / hidden LiveRaceEntry behaviour silently inverts.
// These are integration tests that exercise the full
// `LocalRepository(targetYear:)` -> SQLite overlay path, so they catch
// loader regressions too.

import Foundation
import Testing
@testable import PITLINE

@Suite("Archive-season phase localization (Path C)", .serialized)
@MainActor
struct ArchiveSeasonIntegrationTests {

    @Test("Default live season reports 赛季进行中")
    func liveSeason_defaultPhase() {
        let store = AppStore()
        #expect(store.snapshot.season.phase == "赛季进行中",
                "Default season (live) must localize phase to 赛季进行中 — Phase 3D.1 fixes D-1 + D-3 depend on this exact string")
    }

    @Test("Switching to 2024 archive season reports 赛季已结束")
    func archiveSeason_2024_completedPhase() {
        let store = AppStore()
        store.switchSeason(2024)
        #expect(store.snapshot.season.phase == "赛季已结束",
                "2024 archive must localize phase to 赛季已结束 — anything else breaks D-3 LiveRaceEntry hiding")
    }

    @Test("Phase 3D-1 D-3 condition distinguishes live from archive")
    func d3Condition_distinguishesLiveFromArchive() {
        // The LiveRaceEntry visibility condition in DashboardScreen reads:
        //     if store.snapshot.season.phase == "赛季进行中" { ... }
        // Verify the condition fires for live and not for archive.
        let store = AppStore()
        let liveActive = store.snapshot.season.phase == "赛季进行中"
        #expect(liveActive == true)

        store.switchSeason(2024)
        let archiveActive = store.snapshot.season.phase == "赛季进行中"
        #expect(archiveActive == false,
                "Archive seasons must fail the 赛季进行中 check so LiveRaceEntry hides")
    }
}
