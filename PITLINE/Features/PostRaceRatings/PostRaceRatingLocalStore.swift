import Foundation
import Observation

@Observable
final class PostRaceRatingLocalStore {
    static let defaultStorageKey = "pitline.postRaceRatings.v1"

    private let defaults: UserDefaults
    private let storageKey: String

    private(set) var ratings: [PostRaceRating]

    init(defaults: UserDefaults = .standard, storageKey: String = PostRaceRatingLocalStore.defaultStorageKey) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.ratings = Self.loadRatings(defaults: defaults, key: storageKey)
    }

    func reload() {
        ratings = Self.loadRatings(defaults: defaults, key: storageKey)
    }

    func rating(seasonYear: Int, raceId: String) -> PostRaceRating? {
        ratings.first { $0.seasonYear == seasonYear && $0.raceId == raceId }
    }

    @discardableResult
    func save(
        raceScore: RaceExperienceRating,
        bestDriverId: String?,
        selectedTags: [PostRaceRatingTag],
        seasonYear: Int,
        raceId: String,
        now: Date = Date()
    ) -> Bool {
        guard raceScore.isComplete, bestDriverId != nil else { return false }

        let existingIndex = ratings.firstIndex {
            $0.seasonYear == seasonYear && $0.raceId == raceId
        }
        let existing = existingIndex.map { ratings[$0] }
        let rating = PostRaceRating(
            seasonYear: seasonYear,
            raceId: raceId,
            raceScore: raceScore,
            bestDriverId: bestDriverId,
            selectedTags: selectedTags,
            createdAt: existing?.createdAt ?? now,
            updatedAt: now
        )

        if let existingIndex {
            ratings[existingIndex] = rating
        } else {
            ratings.append(rating)
        }

        ratings.sort { $0.updatedAt > $1.updatedAt }
        persist()
        return true
    }

    var ratedRaceCount: Int {
        ratings.filter(\.isComplete).count
    }

    var latestRating: PostRaceRating? {
        ratings.sorted { $0.updatedAt > $1.updatedAt }.first
    }

    func recentRatings(limit: Int = 3) -> [PostRaceRating] {
        Array(ratings.sorted { $0.updatedAt > $1.updatedAt }.prefix(limit))
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(ratings) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func loadRatings(defaults: UserDefaults, key: String) -> [PostRaceRating] {
        guard let data = defaults.data(forKey: key) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([PostRaceRating].self, from: data)) ?? []
    }
}
