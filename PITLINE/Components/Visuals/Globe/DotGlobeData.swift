import Foundation

/// Phase 6A.3 — Bundled "dot continents" point cloud loader.
///
/// Reads `Resources/DotGlobePoints.json` once and exposes the latitude/
/// longitude pairs as plain `SIMD2<Double>` so the renderer can hand them to
/// `SphericalProjection` without intermediate allocation.
///
/// If the resource is missing or fails to decode, the loader returns an empty
/// array — the globe will then show only race markers (degraded but
/// functional), matching PITLINE's offline-first / fallback discipline.
struct DotGlobeData: Sendable {
    /// Each entry is `(latitude, longitude)` in degrees.
    let points: [SIMD2<Double>]
    /// Phase 6E #9 — Pre-projected unit vectors so the renderer doesn't
    /// recompute `sin`/`cos` for ~2 900 points × 60 fps = 174 000 trig ops
    /// per second. Computed once at init; cost: one extra `[SIMD3]` (~67 KB).
    let unitVectors: [SIMD3<Double>]

    init(points: [SIMD2<Double>]) {
        self.points = points
        self.unitVectors = points.map { p in
            let lat = p.x * .pi / 180.0
            let lng = p.y * .pi / 180.0
            return SIMD3(
                cos(lat) * sin(lng),
                sin(lat),
                cos(lat) * cos(lng)
            )
        }
    }
}

extension DotGlobeData {
    private struct Wire: Decodable {
        let schemaVersion: Int
        let points: [[Double]]
    }

    static func loadBundled(bundle: Bundle = .main) -> DotGlobeData {
        guard let url = bundle.url(forResource: "DotGlobePoints", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let wire = try? JSONDecoder().decode(Wire.self, from: data) else {
            return DotGlobeData(points: [])
        }
        let pts: [SIMD2<Double>] = wire.points.compactMap { pair in
            guard pair.count == 2 else { return nil }
            return SIMD2(pair[0], pair[1])
        }
        return DotGlobeData(points: pts)
    }

    static let shared: DotGlobeData = .loadBundled()
}
