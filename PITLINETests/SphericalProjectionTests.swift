import Testing
import CoreGraphics
import Foundation
@testable import PITLINE

/// Phase 6A.3 — Locks the math behind the Season Globe so that subsequent
/// renderer / interaction work cannot silently break projection.
@Suite("SphericalProjection")
struct SphericalProjectionTests {

    // MARK: - unitVector

    @Test("equator at lng=0 maps to +Z axis")
    func equatorPrimeMeridian() {
        let v = SphericalProjection.unitVector(latitudeDegrees: 0, longitudeDegrees: 0)
        #expect(abs(v.x - 0) < 1e-9)
        #expect(abs(v.y - 0) < 1e-9)
        #expect(abs(v.z - 1) < 1e-9)
    }

    @Test("north pole maps to +Y axis")
    func northPole() {
        let v = SphericalProjection.unitVector(latitudeDegrees: 90, longitudeDegrees: 0)
        #expect(abs(v.x - 0) < 1e-9)
        #expect(abs(v.y - 1) < 1e-9)
        #expect(abs(v.z - 0) < 1e-9)
    }

    @Test("south pole maps to -Y axis")
    func southPole() {
        let v = SphericalProjection.unitVector(latitudeDegrees: -90, longitudeDegrees: 0)
        #expect(abs(v.x - 0) < 1e-9)
        #expect(abs(v.y - -1) < 1e-9)
        #expect(abs(v.z - 0) < 1e-9)
    }

    @Test("equator at lng=90 maps to +X axis")
    func equatorEast() {
        let v = SphericalProjection.unitVector(latitudeDegrees: 0, longitudeDegrees: 90)
        #expect(abs(v.x - 1) < 1e-9)
        #expect(abs(v.y - 0) < 1e-9)
        #expect(abs(v.z - 0) < 1e-9)
    }

    @Test("equator at lng=180 maps to -Z axis (anti-meridian)")
    func antiMeridian() {
        let v = SphericalProjection.unitVector(latitudeDegrees: 0, longitudeDegrees: 180)
        #expect(abs(v.z - -1) < 1e-9)
    }

    // MARK: - rotate

    @Test("rotating equator point by yaw=π places it on -Z (back of globe)")
    func yawHalfTurn() {
        let v = SphericalProjection.unitVector(latitudeDegrees: 0, longitudeDegrees: 0)
        let r = SphericalProjection.rotate(v, yaw: .pi, pitch: 0)
        #expect(abs(r.z - -1) < 1e-9)
    }

    @Test("rotating by zero yaw/pitch is identity")
    func zeroRotation() {
        let v = SphericalProjection.unitVector(latitudeDegrees: 30, longitudeDegrees: 60)
        let r = SphericalProjection.rotate(v, yaw: 0, pitch: 0)
        #expect(abs(r.x - v.x) < 1e-12)
        #expect(abs(r.y - v.y) < 1e-12)
        #expect(abs(r.z - v.z) < 1e-12)
    }

    // MARK: - screenPoint pipeline

    @Test("front-of-globe equator point projects to canvas centre")
    func projectsToCenter() {
        let result = SphericalProjection.screenPoint(
            latitudeDegrees: 0, longitudeDegrees: 0,
            yawRadians: 0, pitchRadians: 0,
            center: CGPoint(x: 100, y: 100),
            radius: 50
        )
        let unwrapped = try? #require(result)
        if let unwrapped {
            #expect(abs(unwrapped.point.x - 100) < 1e-6)
            #expect(abs(unwrapped.point.y - 100) < 1e-6)
            #expect(unwrapped.depth > 0)
        }
    }

    @Test("backside point is culled (returns nil) by default")
    func backsideCulled() {
        // Equator at lng=180 is on the back of the globe when no rotation.
        let result = SphericalProjection.screenPoint(
            latitudeDegrees: 0, longitudeDegrees: 180,
            yawRadians: 0, pitchRadians: 0,
            center: CGPoint(x: 100, y: 100),
            radius: 50
        )
        #expect(result == nil)
    }

    @Test("backside point returned when cullBackface=false")
    func backsideNotCulled() {
        let result = SphericalProjection.screenPoint(
            latitudeDegrees: 0, longitudeDegrees: 180,
            yawRadians: 0, pitchRadians: 0,
            center: CGPoint(x: 100, y: 100),
            radius: 50,
            cullBackface: false
        )
        #expect(result != nil)
        if let result {
            #expect(result.depth < 0)  // back hemisphere
        }
    }

    @Test("north pole sits above centre when pitch=0", arguments: [0.0, -0.18, 0.18])
    func northPoleAbove(pitch: Double) {
        // For any small pitch in [-0.18, +0.18], the north pole's screen y
        // should be above (smaller than) the centre.
        let result = SphericalProjection.screenPoint(
            latitudeDegrees: 90, longitudeDegrees: 0,
            yawRadians: 0, pitchRadians: pitch,
            center: CGPoint(x: 100, y: 100),
            radius: 50,
            cullBackface: false
        )
        if let result {
            #expect(result.point.y < 100)
        }
    }
}

/// Phase 6A.3 — Behaviour of the viewport state object.
@Suite("GlobeViewport")
struct GlobeViewportTests {

    @Test("init sets default yaw=0 and slight pitch")
    func initialState() {
        let vp = GlobeViewport()
        #expect(vp.yaw == 0)
        #expect(vp.pitch < 0)  // default tilt toward camera
        #expect(vp.autoSpin == true)
    }

    @Test("pitch clamps to ±70°")
    func pitchClamp() {
        let vp = GlobeViewport(initialYaw: 0, initialPitch: 0)
        vp.pitch = 3.0
        #expect(vp.pitch <= GlobeViewport.maxPitch + 1e-9)
        vp.pitch = -3.0
        #expect(vp.pitch >= -GlobeViewport.maxPitch - 1e-9)
    }

    @Test("advance with autoSpin off does nothing")
    func advanceWhenPaused() {
        let vp = GlobeViewport(autoSpin: false)
        let before = vp.yaw
        vp.advance(by: 1.0)
        #expect(vp.yaw == before)
    }

    @Test("advance with autoSpin advances yaw by dt*speed")
    func advanceWhenRunning() {
        let vp = GlobeViewport()
        let before = vp.yaw
        vp.advance(by: 0.5)
        #expect(abs((vp.yaw - before) - 0.5 * vp.spinSpeed) < 1e-9)
    }

    @Test("yaw wraps to (-π, π] after many advances")
    func yawWraps() {
        let vp = GlobeViewport(initialYaw: 3.0, initialPitch: 0)
        vp.advance(by: 100)
        #expect(vp.yaw > -Double.pi)
        #expect(vp.yaw <= Double.pi)
    }

    @Test("focus places (lat, lng) at centre")
    func focusTarget() {
        // Lng -73.5 (Montreal) → target yaw should equal +73.5° in radians.
        let target = GlobeViewport.focus(latitudeDegrees: 45.5, longitudeDegrees: -73.5)
        #expect(abs(target.yaw - (73.5 * .pi / 180)) < 1e-9)
        #expect(abs(target.pitch - (45.5 * .pi / 180)) < 1e-9)
    }

    @Test("focus respects pitch clamp")
    func focusPitchClamp() {
        let target = GlobeViewport.focus(latitudeDegrees: 85, longitudeDegrees: 0)
        #expect(target.pitch <= GlobeViewport.maxPitch + 1e-9)
    }

    @Test("applyDrag adjusts yaw and pitch with negative width")
    func dragRight() {
        let vp = GlobeViewport(initialYaw: 0, initialPitch: 0)
        vp.applyDrag(translation: CGSize(width: 100, height: 0))
        // 100pt × 0.0087 = 0.87 rad subtracted from yaw
        #expect(vp.yaw < 0)
    }
}

/// Phase 6A.3 — `GlobeRaceMarker` weekend label parsing locks the F1
/// dateRange copy.
@Suite("GlobeRaceMarker")
struct GlobeRaceMarkerTests {

    @Test("parses single-month range '06 - 08 Mar'")
    func singleMonth() {
        let label = GlobeRaceMarker.weekendLabelEn(from: "06 - 08 Mar")
        #expect(label == "MAR 06–08")
    }

    @Test("parses cross-month range '30 Oct - 01 Nov'")
    func crossMonth() {
        let label = GlobeRaceMarker.weekendLabelEn(from: "30 Oct - 01 Nov")
        #expect(label == "OCT 30–NOV 01")
    }

    @Test("zh label for single month")
    func zhSingleMonth() {
        let label = GlobeRaceMarker.weekendLabelZh(from: "06 - 08 Mar")
        #expect(label == "3月6–8日")
    }

    @Test("zh label for cross month")
    func zhCrossMonth() {
        let label = GlobeRaceMarker.weekendLabelZh(from: "30 Oct - 01 Nov")
        #expect(label == "10月30日–11月1日")
    }

    @Test("flag emoji conversion for ISO alpha-2 codes",
          arguments: [("AU", "🇦🇺"), ("CN", "🇨🇳"), ("US", "🇺🇸"), ("MC", "🇲🇨")])
    func flagEmoji(input: String, expected: String) {
        #expect(GlobeRaceMarker.flagEmoji(for: input) == expected)
    }

    @Test("flag emoji falls back to 🏁 for invalid codes")
    func flagEmojiFallback() {
        #expect(GlobeRaceMarker.flagEmoji(for: "") == "🏁")
        #expect(GlobeRaceMarker.flagEmoji(for: "USA") == "🏁")
    }

    // MARK: - Phase 6A.9 label priority

    @Test("label priority: live > next > upcoming > done")
    func labelPriorityOrder() {
        #expect(GlobeRaceMarker.Tier.live.labelPriority
                > GlobeRaceMarker.Tier.next.labelPriority)
        #expect(GlobeRaceMarker.Tier.next.labelPriority
                > GlobeRaceMarker.Tier.upcomingLater.labelPriority)
        #expect(GlobeRaceMarker.Tier.upcomingLater.labelPriority
                > GlobeRaceMarker.Tier.done.labelPriority)
    }

    @Test("selected marker always beats any tier in label priority")
    func selectedBeatsAllTiers() {
        let sample = sampleMarker(tier: .done, id: "spain")
        let liveSample = sampleMarker(tier: .live, id: "miami")
        // Selected `.done` (100) outranks unselected `.live` (50).
        #expect(sample.labelPriority(isSelected: true)
                > liveSample.labelPriority(isSelected: false))
    }

    @Test("hero tiers exempt from overlap rejection",
          arguments: [(GlobeRaceMarker.Tier.live, true),
                      (.next, true),
                      (.upcomingLater, false),
                      (.done, false)])
    func heroExemption(tier: GlobeRaceMarker.Tier, expected: Bool) {
        #expect(tier.isLabelHero == expected)
    }

    @Test("done markers carry no label, others do",
          arguments: [(GlobeRaceMarker.Tier.live, true),
                      (.next, true),
                      (.upcomingLater, true),
                      (.done, false)])
    func carriesLabelFlag(tier: GlobeRaceMarker.Tier, expected: Bool) {
        // Build a marker whose `status` produces the given tier.
        let status: RaceStatus
        switch tier {
        case .live: status = .live
        case .next: status = .next
        case .upcomingLater: status = .upcoming
        case .done: status = .done
        }
        var marker = sampleMarker(tier: tier, id: "x")
        marker = GlobeRaceMarker(
            id: marker.id, round: marker.round, roundLabel: marker.roundLabel,
            weekendLabelEn: marker.weekendLabelEn, weekendLabelZh: marker.weekendLabelZh,
            flagEmoji: marker.flagEmoji, grandPrixNameZh: marker.grandPrixNameZh,
            grandPrixShortEn: marker.grandPrixShortEn,
            circuitDisplayName: marker.circuitDisplayName,
            locationDisplay: marker.locationDisplay,
            countryShortLabel: marker.countryShortLabel,
            cityShortLabel: marker.cityShortLabel,
            latitude: marker.latitude, longitude: marker.longitude,
            timeZoneIdentifier: marker.timeZoneIdentifier,
            isSprint: marker.isSprint, status: status,
            winnerTeamColorHex: nil, winnerDriverCode: nil, winnerDriverNameZh: nil
        )
        #expect(marker.carriesLabel == expected)
    }

    // Phase 6A.11 — cluster label formatting (contiguous range vs user copy).
    // These cases lock the behaviour the renderer reads from `LabelPlacement`
    // by exercising the same `displayLabel` helper through a free function
    // that mirrors its math (re-declared here to keep the Tests bundle
    // independent of the private struct).

    @Test("contiguous absorbed rounds collapse to range",
          arguments: [
            ([6, 7, 8, 9, 10], "R06–R10"),
            ([6, 7], "R06–R07"),
            ([1, 2, 3, 4], "R01–R04"),
          ])
    func contiguousRangeFormat(rounds: [Int], expected: String) {
        let label = clusterLabel(primaryRound: rounds.min()!, allRounds: rounds)
        #expect(label == expected)
    }

    @Test("non-contiguous absorbed rounds use user-facing station count",
          arguments: [
            ([6, 8, 10], "R06 等3站"),
            ([5, 7, 12, 14], "R05 等4站"),
          ])
    func nonContiguousStationCount(rounds: [Int], expected: String) {
        let label = clusterLabel(primaryRound: rounds.min()!, allRounds: rounds)
        #expect(label == expected)
    }

    @Test("single round (no absorption) returns the bare label")
    func singleRound() {
        #expect(clusterLabel(primaryRound: 5, allRounds: [5]) == "R05")
    }

    @Test("hero globe label includes short place name")
    func heroLabelIncludesPlace() {
        let marker = sampleMarker(tier: .next, id: "spain")
        #expect(marker.globeHeroLabel == "R07 · 西班牙")
    }

    @Test("semantic clusters expose dense season legs")
    func semanticClustersExposeDenseLegs() {
        let markers = (1...22).map { round in
            sampleMarker(
                tier: .upcomingLater,
                id: "r\(round)",
                round: round,
                country: round <= 14 ? "欧洲" : "美洲",
                latitude: 40 + Double(round % 5),
                longitude: Double(round)
            )
        }
        let clusters = GlobeRegionCluster.semanticClusters(from: markers)
        let europe = clusters.first(where: { $0.id == "europe-leg" })
        #expect(europe?.subtitle == "R06–R14")
        #expect(europe?.stationCountLabel == "9站")
        #expect(europe?.markerIds == (6...14).map { "r\($0)" })
    }

    /// Mirrors `LabelPlacement.displayLabel` so we don't have to expose the
    /// private renderer struct to the test bundle.
    private func clusterLabel(primaryRound: Int, allRounds: [Int]) -> String {
        GlobeRaceMarker.clusterDisplayLabel(primaryRound: primaryRound, allRounds: allRounds)
    }

    private func sampleMarker(tier: GlobeRaceMarker.Tier, id: String) -> GlobeRaceMarker {
        sampleMarker(tier: tier, id: id, round: 7, country: "西班牙",
                     latitude: 40.46, longitude: -3.62)
    }

    private func sampleMarker(tier: GlobeRaceMarker.Tier,
                              id: String,
                              round: Int,
                              country: String,
                              latitude: Double,
                              longitude: Double) -> GlobeRaceMarker {
        let status: RaceStatus = {
            switch tier {
            case .live: return .live
            case .next: return .next
            case .upcomingLater: return .upcoming
            case .done: return .done
            }
        }()
        return GlobeRaceMarker(
            id: id, round: round, roundLabel: String(format: "R%02d", round),
            weekendLabelEn: "JUN 12–14", weekendLabelZh: "6月12–14日",
            flagEmoji: "🇪🇸",
            grandPrixNameZh: "西班牙大奖赛",
            grandPrixShortEn: "Spanish GP",
            circuitDisplayName: "Madring",
            locationDisplay: "Madrid, Spain",
            countryShortLabel: country,
            cityShortLabel: "马德里",
            latitude: latitude, longitude: longitude,
            timeZoneIdentifier: "Europe/Madrid",
            isSprint: false, status: status,
            winnerTeamColorHex: nil, winnerDriverCode: nil, winnerDriverNameZh: nil
        )
    }
}

/// Phase 6A.3 — `GeoCatalog` should ship 22 circuits covering rounds 1..22.
@Suite("GeoCatalog")
struct GeoCatalogTests {

    @Test("bundled catalog has 22 circuits, rounds 1..22")
    func completeness() {
        let catalog = GeoCatalog.loadBundled()
        #expect(catalog.circuits.count == 22)
        let rounds = catalog.circuits.values.map(\.round).sorted()
        #expect(rounds == Array(1...22))
    }

    @Test("R07 is Barcelona-Catalunya, R14 is Madring")
    func canonicalRounds() {
        let catalog = GeoCatalog.loadBundled()
        let r07 = catalog.circuits.values.first(where: { $0.round == 7 })
        let r14 = catalog.circuits.values.first(where: { $0.round == 14 })
        #expect(r07?.grandPrixShortEn == "Barcelona-Catalunya GP")
        #expect(r14?.grandPrixShortEn == "Spanish GP")
        #expect(r14?.circuitNameEn == "Madring")
    }

    @Test("every entry has a non-UTC timezone")
    func nonUTCTimezones() {
        let catalog = GeoCatalog.loadBundled()
        for entry in catalog.circuits.values {
            #expect(entry.timeZoneIdentifier != "UTC")
            #expect(!entry.timeZoneIdentifier.isEmpty)
        }
    }
}
