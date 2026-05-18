import CoreGraphics
import Foundation
import Testing
@testable import PITLINE

@Suite("Season Globe interaction policy")
@MainActor
struct GlobeInteractionTests {
    @Test("Full globe marker taps select only")
    func fullGlobeMarkerTapSelectsOnly() {
        let action = GlobeInteractionPolicy.markerTapAction(
            markerId: "azerbaijan",
            singleTapNavigate: false
        )

        #expect(action == .selectOnly("azerbaijan"))
    }

    @Test("Preview globe marker taps select and navigate")
    func previewGlobeMarkerTapNavigates() {
        let action = GlobeInteractionPolicy.markerTapAction(
            markerId: "canada",
            singleTapNavigate: true
        )

        #expect(action == .selectAndNavigate("canada"))
    }

    @Test("Hit tester returns nearest visible marker")
    func hitTesterReturnsNearestVisibleMarker() {
        let viewport = GlobeViewport(initialYaw: 0, initialPitch: 0, autoSpin: false)
        let id = GlobeMarkerHitTester.nearestMarkerId(
            at: CGPoint(x: 100, y: 100),
            markers: [
                marker(id: "front", latitude: 0, longitude: 0),
                marker(id: "offset", latitude: 35, longitude: 45)
            ],
            viewport: viewport,
            center: CGPoint(x: 100, y: 100),
            radius: 80
        )

        #expect(id == "front")
    }

    @Test("Hit tester ignores back hemisphere markers")
    func hitTesterIgnoresBackHemisphereMarkers() {
        let viewport = GlobeViewport(initialYaw: 0, initialPitch: 0, autoSpin: false)
        let id = GlobeMarkerHitTester.nearestMarkerId(
            at: CGPoint(x: 100, y: 100),
            markers: [
                marker(id: "back", latitude: 0, longitude: 180)
            ],
            viewport: viewport,
            center: CGPoint(x: 100, y: 100),
            radius: 80
        )

        #expect(id == nil)
    }

    private func marker(
        id: String,
        latitude: Double,
        longitude: Double,
        round: Int = 1
    ) -> GlobeRaceMarker {
        GlobeRaceMarker(
            id: id,
            round: round,
            roundLabel: String(format: "R%02d", round),
            weekendLabelEn: "MAR 06-08",
            weekendLabelZh: "Mar 06-08",
            flagEmoji: "F1",
            grandPrixNameZh: "Test Grand Prix",
            grandPrixShortEn: "Test GP",
            circuitDisplayName: "Test Circuit",
            locationDisplay: "Test City",
            countryShortLabel: "Test",
            cityShortLabel: "Test City",
            latitude: latitude,
            longitude: longitude,
            timeZoneIdentifier: "UTC",
            isSprint: false,
            status: .next,
            winnerTeamColorHex: nil,
            winnerDriverCode: nil,
            winnerDriverNameZh: nil
        )
    }
}
