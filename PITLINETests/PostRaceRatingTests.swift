import Foundation
import SwiftUI
import Testing
import UIKit
@testable import PITLINE

@Suite("PITLINE Fan Review model rules")
struct PostRaceRatingTests {

    @Test("Race rating clamps scores and formats the average")
    func raceRatingAverageFormatting() {
        var rating = RaceExperienceRating.empty
        rating.setScore(11, for: .overall)
        rating.setScore(8, for: .racing)
        rating.setScore(7, for: .strategy)
        rating.setScore(6, for: .suspense)
        rating.setScore(-1, for: .rhythm)

        #expect(rating.score(for: .overall) == 10)
        #expect(rating.score(for: .rhythm) == 0)
        #expect(rating.isComplete == false)

        rating.setScore(9, for: .rhythm)
        #expect(rating.isComplete)
        #expect(rating.averageScoreText == "8")
        #expect(rating.averageScoreLabel == "8/10")
    }

    @Test("Local rating store persists and keeps created date on update")
    func localStorePersistsAndUpdatesRating() {
        let suiteName = "PostRaceRatingTests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Unable to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let firstDate = date("2030-05-03T10:00:00Z")
        let secondDate = date("2030-05-03T11:00:00Z")
        let score = completeScore(8)
        let store = PostRaceRatingLocalStore(defaults: defaults, storageKey: "post-race-rating-test")

        #expect(!store.save(
            raceScore: RaceExperienceRating.empty,
            bestDriverId: "norris",
            selectedTags: [],
            seasonYear: 2030,
            raceId: "canada",
            now: firstDate
        ))

        #expect(store.save(
            raceScore: score,
            bestDriverId: "norris",
            selectedTags: [.greatOvertakes],
            seasonYear: 2030,
            raceId: "canada",
            now: firstDate
        ))

        #expect(store.save(
            raceScore: completeScore(9),
            bestDriverId: "piastri",
            selectedTags: [.smartStrategy, .cleanExecution],
            seasonYear: 2030,
            raceId: "canada",
            now: secondDate
        ))

        let reloaded = PostRaceRatingLocalStore(defaults: defaults, storageKey: "post-race-rating-test")
        let rating = reloaded.rating(seasonYear: 2030, raceId: "canada")
        #expect(reloaded.ratedRaceCount == 1)
        #expect(rating?.createdAt == firstDate)
        #expect(rating?.updatedAt == secondDate)
        #expect(rating?.bestDriverId == "piastri")
        #expect(rating?.selectedTags == [.smartStrategy, .cleanExecution])
    }

    @Test("Community preview labels sample data and prioritizes local choices")
    func communityPreviewDataLabelsSampleSource() {
        let norris = candidate(id: "norris", code: "NOR")
        let piastri = candidate(id: "piastri", code: "PIA")
        let verstappen = candidate(id: "verstappen", code: "VER")
        let prediction = PicksPrediction(
            seasonYear: 2030,
            raceId: "canada",
            sessionPredictions: [
                .race: PicksSessionPrediction(
                    kind: .race,
                    selection: PicksSessionSelection(
                        p1DriverId: "piastri",
                        p2DriverId: "norris",
                        p3DriverId: "verstappen"
                    ),
                    submittedAt: date("2030-05-01T10:00:00Z"),
                    updatedAt: date("2030-05-01T10:00:00Z")
                )
            ],
            createdAt: date("2030-05-01T10:00:00Z"),
            updatedAt: date("2030-05-01T10:00:00Z")
        )

        let preview = PostRaceCommunityPreviewData.make(
            candidates: [norris, piastri, verstappen],
            bestDriver: norris,
            racePrediction: prediction
        )

        #expect(preview.source.label == "UI 预览")
        #expect(preview.source.disclaimer.contains("UI 预览样本"))
        #expect(preview.bestDriverRows.first?.candidate.id == "norris")
        #expect(preview.preRaceCandidate?.id == "piastri")
        #expect(preview.postRaceCandidate?.id == "norris")
    }

    private func completeScore(_ value: Int) -> RaceExperienceRating {
        var rating = RaceExperienceRating.empty
        PostRaceRatingMetric.allCases.forEach { rating.setScore(value, for: $0) }
        return rating
    }

    private func candidate(id: String, code: String) -> PostRaceBestDriverCandidate {
        PostRaceBestDriverCandidate(
            id: id,
            driver: nil,
            team: nil,
            displayName: code,
            displayCode: code,
            teamName: "Test Team",
            positionLabel: "P1",
            pointsLabel: "25 分",
            reason: "测试候选"
        )
    }

    private func date(_ value: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: value) ?? Date.distantPast
    }
}

@Suite("PITLINE Fan Review view smoke", .serialized)
@MainActor
struct PostRaceRatingViewSmokeTests {
    private func fittedSize<V: View>(_ view: V) -> CGSize {
        let host = UIHostingController(rootView: view)
        host.loadViewIfNeeded()
        host.view.frame = CGRect(x: 0, y: 0, width: 393, height: 852)
        host.view.layoutIfNeeded()
        return host.sizeThatFits(in: CGSize(width: 393, height: CGFloat.greatestFiniteMagnitude))
    }

    @Test("PostRaceRatingScreen lays out for a completed race")
    func postRaceRatingScreen() {
        let store = AppStore()
        let size = fittedSize(PostRaceRatingScreen(raceId: "australia", seasonYear: 2026).environment(store))
        #expect(size.height > 0)
    }
}
