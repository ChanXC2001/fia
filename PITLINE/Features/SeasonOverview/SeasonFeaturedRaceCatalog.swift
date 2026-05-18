import Foundation

struct SeasonFeaturedRaceCatalogEntry: Decodable, Hashable {
    var year: Int
    var rank: Int
    var rating: String
    var raceId: String
    var raceName: String
    var circuit: String
    var winner: String
    var tags: [String]
    var headline: String
    var detail: String
    var sourceLabel: String
    var sourceURL: URL
}

enum SeasonFeaturedRaceCatalog {
    private static let resourceName = "FeaturedRaces.2020-2026"

    static func entries(for year: Int) -> [SeasonFeaturedRaceCatalogEntry] {
        allEntries
            .filter { $0.year == year }
            .sorted { lhs, rhs in
                if lhs.rank == rhs.rank { return lhs.raceId < rhs.raceId }
                return lhs.rank < rhs.rank
            }
    }

    private static let allEntries: [SeasonFeaturedRaceCatalogEntry] = loadEntries()

    private static func loadEntries() -> [SeasonFeaturedRaceCatalogEntry] {
        guard let url = resourceURL() else {
            assertionFailure("Missing \(resourceName).json in app bundle")
            return []
        }

        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode([SeasonFeaturedRaceCatalogEntry].self, from: data)
        } catch {
            assertionFailure("Failed to decode \(resourceName).json: \(error)")
            return []
        }
    }

    private static func resourceURL() -> URL? {
        Bundle.main.url(forResource: resourceName, withExtension: "json")
            ?? Bundle(for: SeasonFeaturedRaceCatalogBundleMarker.self).url(forResource: resourceName, withExtension: "json")
    }
}

private final class SeasonFeaturedRaceCatalogBundleMarker {}
