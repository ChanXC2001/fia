import Foundation

enum PostRaceRatingMetric: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case overall
    case racing
    case strategy
    case suspense
    case rhythm

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overall: return "总体评分"
        case .racing: return "赛道对抗"
        case .strategy: return "策略博弈"
        case .suspense: return "悬念张力"
        case .rhythm: return "观赛节奏"
        }
    }

    var subtitle: String {
        switch self {
        case .overall: return "这一站整体观感"
        case .racing: return "攻防、超车与轮对轮"
        case .strategy: return "进站、轮胎与战术变化"
        case .suspense: return "胜负与领奖台悬念"
        case .rhythm: return "安全车、长距离节奏与收官"
        }
    }

    var systemImage: String {
        switch self {
        case .overall: return "star.fill"
        case .racing: return "flag.checkered"
        case .strategy: return "point.3.connected.trianglepath.dotted"
        case .suspense: return "bolt.fill"
        case .rhythm: return "waveform.path.ecg"
        }
    }
}

enum PostRaceRatingTag: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case greatOvertakes
    case smartStrategy
    case safetyCarChangedRace
    case comebackDrive
    case cleanExecution
    case chaoticRace

    var id: String { rawValue }

    var label: String {
        switch self {
        case .greatOvertakes: return "精彩超车"
        case .smartStrategy: return "策略拉满"
        case .safetyCarChangedRace: return "安全车改变比赛"
        case .comebackDrive: return "逆袭表现"
        case .cleanExecution: return "执行稳定"
        case .chaoticRace: return "剧情丰富"
        }
    }

    var systemImage: String {
        switch self {
        case .greatOvertakes: return "arrow.triangle.swap"
        case .smartStrategy: return "checkerboard.shield"
        case .safetyCarChangedRace: return "car.fill"
        case .comebackDrive: return "arrow.up.forward.circle.fill"
        case .cleanExecution: return "checkmark.seal.fill"
        case .chaoticRace: return "sparkles"
        }
    }
}

struct RaceExperienceRating: Codable, Hashable, Sendable {
    var scores: [PostRaceRatingMetric: Int]

    static let empty = RaceExperienceRating(scores: [:])

    func score(for metric: PostRaceRatingMetric) -> Int {
        scores[metric, default: 0]
    }

    mutating func setScore(_ score: Int, for metric: PostRaceRatingMetric) {
        scores[metric] = min(max(score, 0), 10)
    }

    var isComplete: Bool {
        PostRaceRatingMetric.allCases.allSatisfy { score(for: $0) > 0 }
    }

    var averageScore: Double {
        let values = PostRaceRatingMetric.allCases.map { Double(score(for: $0)) }
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    var averageScoreText: String {
        guard averageScore > 0 else { return "--" }
        let rounded = (averageScore * 10).rounded() / 10
        if rounded.rounded() == rounded {
            return "\(Int(rounded))"
        }
        return String(format: "%.1f", rounded)
    }

    var averageScoreLabel: String {
        "\(averageScoreText)/10"
    }
}

struct PostRaceRating: Identifiable, Codable, Hashable, Sendable {
    var seasonYear: Int
    var raceId: String
    var raceScore: RaceExperienceRating
    var bestDriverId: String?
    var selectedTags: [PostRaceRatingTag]
    var createdAt: Date
    var updatedAt: Date

    var id: String { "\(seasonYear)-\(raceId)" }

    var isComplete: Bool {
        raceScore.isComplete && bestDriverId != nil
    }
}
