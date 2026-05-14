import Foundation

/// Phase 6A.1 — Static catalog of 2026 circuit geography, sourced from
/// Wikipedia. Loaded once from `Resources/PitlineGeoCatalog.json` and used by
/// the Season Globe to enrich `Race` entities with Chinese city names,
/// Wikipedia links, and (where Race lacks them) flag emoji + sprint flag.
///
/// The catalog never replaces fields already present on `Race`; it is a
/// supplement keyed by `circuitId`. If a circuit id is missing from the
/// catalog the globe falls back to the underlying `Race` fields.
struct GeoCatalogEntry: Decodable, Hashable, Sendable {
    let round: Int
    let grandPrixNameZh: String
    let grandPrixShortEn: String
    let circuitNameZh: String
    let circuitNameEn: String
    let cityZh: String
    let cityEn: String
    let countryZh: String
    let countryEn: String
    let countryCode: String
    let flagEmoji: String
    let latitude: Double
    let longitude: Double
    let timeZoneIdentifier: String
    let isSprint: Bool
    let wikipediaPage: URL?
}

struct GeoCatalog: Sendable {
    let schemaVersion: Int
    let year: Int
    let circuits: [String: GeoCatalogEntry]

    func entry(for circuitId: String) -> GeoCatalogEntry? {
        circuits[circuitId]
    }
}

extension GeoCatalog {
    private struct Wire: Decodable {
        let schemaVersion: Int
        let year: Int
        let circuits: [String: GeoCatalogEntry]
    }

    /// Load the bundled catalog. Returns an empty catalog on failure so the
    /// globe can fall back to bare `Race` fields without crashing.
    static func loadBundled(bundle: Bundle = .main) -> GeoCatalog {
        guard let url = bundle.url(forResource: "PitlineGeoCatalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let wire = try? JSONDecoder().decode(Wire.self, from: data) else {
            return GeoCatalog(schemaVersion: 0, year: 0, circuits: [:])
        }
        return GeoCatalog(schemaVersion: wire.schemaVersion, year: wire.year, circuits: wire.circuits)
    }

    /// Process-wide shared instance. Lazy and thread-safe via `let`.
    static let shared: GeoCatalog = .loadBundled()
}
