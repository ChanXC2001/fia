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

    init(points: [SIMD2<Double>]) { self.points = points }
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
