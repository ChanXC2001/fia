import Foundation
import Observation

@Observable
final class PicksLocalStore {
    static let defaultStorageKey = "pitline.picks.predictions.v1"

    private let defaults: UserDefaults
    private let storageKey: String

    private(set) var predictions: [PicksPrediction]

    init(defaults: UserDefaults = .standard, storageKey: String = PicksLocalStore.defaultStorageKey) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.predictions = Self.loadPredictions(defaults: defaults, key: storageKey)
    }

    func reload() {
        predictions = Self.loadPredictions(defaults: defaults, key: storageKey)
    }

    func prediction(seasonYear: Int, raceId: String) -> PicksPrediction? {
        predictions.first { $0.seasonYear == seasonYear && $0.raceId == raceId }
    }

    func selection(
        seasonYear: Int,
        raceId: String,
        kind: PicksSessionKind
    ) -> PicksSessionSelection {
        prediction(seasonYear: seasonYear, raceId: raceId)?
            .prediction(for: kind)?
            .selection ?? .empty
    }

    @discardableResult
    func saveSelection(
        _ selection: PicksSessionSelection,
        seasonYear: Int,
        raceId: String,
        kind: PicksSessionKind,
        lockDate: Date? = nil,
        now: Date = Date()
    ) -> Bool {
        guard canSaveSelection(selection, lockDate: lockDate, now: now) else { return false }

        let existingIndex = predictions.firstIndex {
            $0.seasonYear == seasonYear && $0.raceId == raceId
        }
        var racePrediction = existingIndex.map { predictions[$0] } ?? PicksPrediction(
            seasonYear: seasonYear,
            raceId: raceId,
            sessionPredictions: [:],
            createdAt: now,
            updatedAt: now
        )
        let existingSession = racePrediction.sessionPredictions[kind]
        racePrediction.sessionPredictions[kind] = PicksSessionPrediction(
            kind: kind,
            selection: selection,
            submittedAt: existingSession?.submittedAt ?? now,
            updatedAt: now
        )
        racePrediction.updatedAt = now

        if let existingIndex {
            predictions[existingIndex] = racePrediction
        } else {
            predictions.append(racePrediction)
        }
        predictions.sort { $0.updatedAt > $1.updatedAt }
        persist()
        return true
    }

    func canSaveSelection(
        _ selection: PicksSessionSelection,
        lockDate: Date?,
        now: Date = Date()
    ) -> Bool {
        selection.isValid && !Self.isLocked(lockDate: lockDate, now: now)
    }

    static func isLocked(lockDate: Date?, now: Date = Date()) -> Bool {
        guard let lockDate else { return false }
        return now >= lockDate
    }

    var participatedRaceCount: Int {
        predictions.filter { !$0.sessionPredictions.isEmpty }.count
    }

    var latestPrediction: PicksPrediction? {
        predictions.sorted { $0.updatedAt > $1.updatedAt }.first
    }

    func recentPredictions(limit: Int = 3) -> [PicksPrediction] {
        Array(predictions.sorted { $0.updatedAt > $1.updatedAt }.prefix(limit))
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(predictions) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private static func loadPredictions(defaults: UserDefaults, key: String) -> [PicksPrediction] {
        guard let data = defaults.data(forKey: key) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([PicksPrediction].self, from: data)) ?? []
    }
}
