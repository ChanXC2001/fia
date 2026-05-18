import Foundation

struct PostRaceRatingData: Hashable {
    var race: Race
    var seasonYear: Int
    var state: RaceDetailState
    var statusLabel: String
    var raceName: String
    var roundLabel: String
    var dateRange: String
    var circuitName: String
    var weather: RaceDetailWeatherSummary
    var podium: [RaceDetailPodiumItem]
    var candidates: [PostRaceBestDriverCandidate]
    var controlEventCount: Int

    var canRate: Bool {
        state.isResultState && !candidates.isEmpty
    }

    init(detail: RaceDetailData, repository: PitlineRepositoryProtocol) {
        self.race = detail.race
        self.seasonYear = detail.seasonYear
        self.state = detail.state
        self.statusLabel = detail.statusLabel
        self.raceName = detail.race.name
        self.roundLabel = "Round \(detail.race.round)"
        self.dateRange = detail.race.dateRange
        self.circuitName = detail.race.circuit
        self.weather = detail.weather
        self.podium = detail.podium
        self.controlEventCount = detail.controlEvents.count
        self.candidates = Self.makeCandidates(
            detail: detail,
            repository: repository
        )
    }

    func candidate(for driverId: String?) -> PostRaceBestDriverCandidate? {
        guard let driverId else { return nil }
        return candidates.first { $0.id == driverId }
    }

    private static func makeCandidates(
        detail: RaceDetailData,
        repository: PitlineRepositoryProtocol
    ) -> [PostRaceBestDriverCandidate] {
        if let classification = repository.raceClassification(
            year: detail.seasonYear,
            raceId: detail.race.id
        ) {
            let candidates = classification.results
                .sorted { lhs, rhs in
                    (lhs.classifiedPosition ?? Int.max) < (rhs.classifiedPosition ?? Int.max)
                }
                .prefix(10)
                .map { result in
                    candidate(from: result, repository: repository)
                }
            if !candidates.isEmpty {
                return Array(candidates)
            }
        }

        let rowCandidates = detail.rows(for: .race)
            .prefix(10)
            .enumerated()
            .map { index, row in
                fallbackCandidate(from: row, position: index + 1, repository: repository)
            }
        if !rowCandidates.isEmpty {
            return Array(rowCandidates)
        }

        return repository.snapshot().drivers
            .sorted { $0.rank < $1.rank }
            .prefix(10)
            .compactMap { driver in
                guard let team = repository.findTeam(driver.teamId) else { return nil }
                return PostRaceBestDriverCandidate(
                    id: driver.id,
                    driver: driver,
                    team: team,
                    displayName: driver.name,
                    displayCode: driver.code,
                    teamName: team.shortName,
                    positionLabel: "P\(driver.rank)",
                    pointsLabel: "\(driver.points) 分",
                    reason: "赛季车手榜参考"
                )
            }
    }

    private static func candidate(
        from result: ArchiveRaceResult,
        repository: PitlineRepositoryProtocol
    ) -> PostRaceBestDriverCandidate {
        let driver = repository.findDriver(result.driverId)
        let team = repository.findTeam(result.teamId) ?? driver.flatMap { repository.findTeam($0.teamId) }
        return PostRaceBestDriverCandidate(
            id: driver?.id ?? result.driverId,
            driver: driver,
            team: team,
            displayName: driver?.name ?? result.driverName,
            displayCode: driver?.code ?? codeFromDriverName(result.driverName),
            teamName: team?.shortName ?? result.teamName,
            positionLabel: result.positionLabel,
            pointsLabel: pointsLabel(result.points),
            reason: reasonLabel(from: result)
        )
    }

    private static func fallbackCandidate(
        from row: RaceDetailResultRow,
        position: Int,
        repository: PitlineRepositoryProtocol
    ) -> PostRaceBestDriverCandidate {
        let driver = repository.snapshot().drivers.first {
            $0.code.caseInsensitiveCompare(row.driverCode) == .orderedSame ||
            $0.name.caseInsensitiveCompare(row.driverName) == .orderedSame
        }
        let team = driver.flatMap { repository.findTeam($0.teamId) } ??
            repository.snapshot().teams.first { $0.shortName.caseInsensitiveCompare(row.teamName) == .orderedSame }
        return PostRaceBestDriverCandidate(
            id: driver?.id ?? row.id,
            driver: driver,
            team: team,
            displayName: driver?.name ?? row.driverName,
            displayCode: driver?.code ?? row.driverCode,
            teamName: team?.shortName ?? row.teamName,
            positionLabel: "P\(position)",
            pointsLabel: row.points.map { "\($0) 分" } ?? "--",
            reason: "本地赛果参考"
        )
    }

    private static func reasonLabel(from result: ArchiveRaceResult) -> String {
        var parts: [String] = []
        if let grid = result.gridPosition,
           let finish = result.classifiedPosition {
            let gained = grid - finish
            if gained > 0 {
                parts.append("从第 \(grid) 位提升 \(gained) 位")
            } else if gained == 0 {
                parts.append("守住第 \(finish) 位")
            }
        }
        if let position = result.classifiedPosition, position <= 3 {
            parts.append("领奖台")
        }
        if result.fastestLapRank == 1 {
            parts.append("最快圈")
        }
        if parts.isEmpty {
            if result.points > 0 {
                parts.append("拿到积分")
            } else {
                parts.append(result.status ?? "完赛记录")
            }
        }
        return parts.prefix(2).joined(separator: " · ")
    }

    private static func pointsLabel(_ points: Double) -> String {
        if points.rounded() == points {
            return "\(Int(points)) 分"
        }
        return String(format: "%.1f 分", points)
    }

    private static func codeFromDriverName(_ name: String) -> String {
        let surname = name
            .replacingOccurrences(of: ".", with: " ")
            .split(separator: " ")
            .last
            .map(String.init) ?? name
        let letters = surname
            .uppercased()
            .filter { $0 >= "A" && $0 <= "Z" }
        return String(letters.prefix(3))
    }
}

struct PostRaceBestDriverCandidate: Identifiable, Hashable {
    var id: String
    var driver: Driver?
    var team: Team?
    var displayName: String
    var displayCode: String
    var teamName: String
    var positionLabel: String
    var pointsLabel: String
    var reason: String
}

enum PostRaceCommunityPreviewSource: Hashable {
    case uiPreview

    var label: String {
        switch self {
        case .uiPreview: return "UI 预览"
        }
    }

    var disclaimer: String {
        switch self {
        case .uiPreview:
            return "社区数据为 PITLINE 用户提交后的 UI 预览样本，不代表任何官方结果。"
        }
    }
}

struct PostRaceCommunityPreviewData: Hashable {
    var source: PostRaceCommunityPreviewSource
    var averageScoreText: String
    var sampleCountText: String
    var scoreRows: [PostRaceScoreDistributionRow]
    var bestDriverRows: [PostRaceBestDriverShareRow]
    var preRaceCandidate: PostRaceBestDriverCandidate?
    var postRaceCandidate: PostRaceBestDriverCandidate?

    static func make(
        candidates: [PostRaceBestDriverCandidate],
        bestDriver: PostRaceBestDriverCandidate?,
        racePrediction: PicksPrediction?
    ) -> PostRaceCommunityPreviewData {
        let orderedCandidates = orderedCandidates(candidates: candidates, bestDriver: bestDriver)
        let percentages = [34, 27, 18, 12, 6]
        let bestRows = Array(zip(orderedCandidates, percentages)).map {
            PostRaceBestDriverShareRow(candidate: $0.0, percent: $0.1)
        }

        return PostRaceCommunityPreviewData(
            source: .uiPreview,
            averageScoreText: "8.2",
            sampleCountText: "示例样本 1,248 份评分",
            scoreRows: [
                PostRaceScoreDistributionRow(score: 10, percent: 38),
                PostRaceScoreDistributionRow(score: 8, percent: 31),
                PostRaceScoreDistributionRow(score: 6, percent: 18),
                PostRaceScoreDistributionRow(score: 4, percent: 9),
                PostRaceScoreDistributionRow(score: 2, percent: 4)
            ],
            bestDriverRows: bestRows,
            preRaceCandidate: preRaceCandidate(candidates: candidates, bestDriver: bestDriver, racePrediction: racePrediction),
            postRaceCandidate: bestDriver ?? bestRows.first?.candidate
        )
    }

    private static func orderedCandidates(
        candidates: [PostRaceBestDriverCandidate],
        bestDriver: PostRaceBestDriverCandidate?
    ) -> [PostRaceBestDriverCandidate] {
        var rows: [PostRaceBestDriverCandidate] = []
        if let bestDriver {
            rows.append(bestDriver)
        }
        rows.append(contentsOf: candidates.filter { $0.id != bestDriver?.id })
        return Array(rows.prefix(5))
    }

    private static func preRaceCandidate(
        candidates: [PostRaceBestDriverCandidate],
        bestDriver: PostRaceBestDriverCandidate?,
        racePrediction: PicksPrediction?
    ) -> PostRaceBestDriverCandidate? {
        let p1DriverId = racePrediction?
            .prediction(for: .race)?
            .selection
            .p1DriverId
        if let p1DriverId,
           let candidate = candidates.first(where: { $0.id == p1DriverId }) {
            return candidate
        }
        return candidates.first { $0.id != bestDriver?.id } ?? candidates.first
    }
}

struct PostRaceScoreDistributionRow: Identifiable, Hashable {
    var score: Int
    var percent: Int

    var id: Int { score }
    var title: String { "\(score) 分" }
}

struct PostRaceBestDriverShareRow: Identifiable, Hashable {
    var candidate: PostRaceBestDriverCandidate
    var percent: Int

    var id: String { candidate.id }
}
