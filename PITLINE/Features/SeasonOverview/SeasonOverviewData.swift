import Foundation

enum SeasonOverviewTimelineMode: String, CaseIterable, Hashable {
    case drivers
    case teams
    case wins

    var label: String {
        switch self {
        case .drivers: return "车手积分"
        case .teams: return "车队积分"
        case .wins: return "胜场"
        }
    }
}

struct SeasonOverviewData: Hashable {
    var year: Int
    var phaseLabel: String
    var currentRound: Int
    var completedRounds: Int
    var totalRounds: Int
    var races: [Race]
    var roundSnapshots: [SeasonRoundSnapshot]
    var seasonStats: [SeasonOverviewStat]
    var featuredRaces: [SeasonFeaturedRace]

    init(snapshot: PitlineSnapshot, repository: PitlineRepositoryProtocol) {
        let races = snapshot.races.sorted { $0.round < $1.round }
        self.year = snapshot.season.year
        self.phaseLabel = snapshot.season.phase.capitalized
        self.currentRound = snapshot.season.currentRound
        self.completedRounds = snapshot.season.completedRounds
        self.totalRounds = max(snapshot.season.totalRounds, races.count)
        self.races = races

        let builder = SeasonTimelineBuilder(snapshot: snapshot, repository: repository)
        let builtSnapshots = builder.makeSnapshots()
        let hasTimelineData = builtSnapshots.contains {
            $0.hasResults
                || $0.driverRows.contains { $0.value > 0 }
                || $0.teamRows.contains { $0.value > 0 }
                || $0.winRows.contains { $0.value > 0 }
        }
        let resolvedSnapshots = builtSnapshots.isEmpty || !hasTimelineData
            ? [SeasonRoundSnapshot.fallback(snapshot: snapshot)]
            : builtSnapshots
        self.roundSnapshots = resolvedSnapshots
        let statsRound = snapshot.season.completedRounds > 0
            ? snapshot.season.completedRounds
            : max(snapshot.season.currentRound, 1)
        self.seasonStats = Self.makeStats(from: resolvedSnapshots, round: statsRound)
        self.featuredRaces = Self.makeFeaturedRaces(from: resolvedSnapshots, year: snapshot.season.year)
    }

    var isArchive: Bool {
        completedRounds >= totalRounds || phaseLabel.lowercased().contains("archive")
    }

    var phaseBadge: String {
        isArchive ? "归档赛季" : "当前赛季"
    }

    var progressFraction: Double {
        guard totalRounds > 0 else { return 0 }
        return min(max(Double(completedRounds) / Double(totalRounds), 0), 1)
    }

    var progressRound: Int {
        if isArchive { return max(totalRounds, 1) }
        if currentRound > 0 { return min(max(currentRound, 1), max(totalRounds, 1)) }
        return defaultRound
    }

    var progressRoundLabel: String {
        "第 \(String(format: "%02d", progressRound)) / \(totalRounds) 站"
    }

    var progressRingLabel: String {
        "R\(String(format: "%02d", progressRound))"
    }

    var completedRacesLabel: String {
        "已完成 \(completedRounds) 场"
    }

    var progressRace: Race? {
        races.first { $0.round == progressRound }
    }

    var defaultRound: Int {
        if completedRounds > 0 { return completedRounds }
        if currentRound > 0 { return min(currentRound, totalRounds) }
        return roundSnapshots.last?.round ?? 1
    }

    var latestSnapshot: SeasonRoundSnapshot {
        snapshot(for: defaultRound) ?? roundSnapshots.last ?? .fallback(year: year)
    }

    func snapshot(for round: Int) -> SeasonRoundSnapshot? {
        roundSnapshots.last { $0.round <= round } ?? roundSnapshots.first
    }

    private static func makeStats(from snapshots: [SeasonRoundSnapshot], round: Int) -> [SeasonOverviewStat] {
        let snapshot = snapshots.last { $0.round <= round } ?? snapshots.last
        let mostWins = snapshot?.winRows.first { $0.value > 0 }
        let mostPodiums = snapshot?.podiumRows.first { $0.value > 0 }
        let mostPoles = snapshot?.poleRows.first { $0.value > 0 }
        let winnerCount = snapshot?.winRows.filter { $0.value > 0 }.count ?? 0
        return [
            SeasonOverviewStat(systemImage: "laurel.leading", title: "胜场最多", value: SeasonOverviewNameLocalizer.compactDriverName(mostWins?.title ?? "--"), detail: mostWins?.valueLabel ?? "0 胜"),
            SeasonOverviewStat(systemImage: "trophy", title: "领奖台最多", value: SeasonOverviewNameLocalizer.compactDriverName(mostPodiums?.title ?? "--"), detail: mostPodiums?.valueLabel ?? "0 次"),
            SeasonOverviewStat(systemImage: "flag.checkered", title: "杆位最多", value: SeasonOverviewNameLocalizer.compactDriverName(mostPoles?.title ?? "--"), detail: mostPoles?.valueLabel ?? "0 次"),
            SeasonOverviewStat(systemImage: "person.2.fill", title: "获胜车手", value: "\(winnerCount)", detail: "位")
        ]
    }

    private static func makeFeaturedRaces(from snapshots: [SeasonRoundSnapshot], year: Int) -> [SeasonFeaturedRace] {
        let completed = snapshots.filter(\.hasResults)
        guard !completed.isEmpty else { return [] }

        let snapshotsByRaceId = Dictionary(uniqueKeysWithValues: completed.map { ($0.raceId, $0) })
        return SeasonFeaturedRaceCatalog.entries(for: year).compactMap { entry -> SeasonFeaturedRace? in
            guard let snapshot = snapshotsByRaceId[entry.raceId] else { return nil }
            return SeasonFeaturedRace(
                id: "featured-\(entry.year)-\(entry.raceId)",
                year: entry.year,
                rank: entry.rank,
                rating: entry.rating,
                raceId: snapshot.raceId,
                roundLabel: snapshot.roundLabel,
                raceName: snapshot.shortRaceName,
                countryFlag: snapshot.countryFlag,
                winner: SeasonOverviewNameLocalizer.localizedText(entry.winner),
                headline: SeasonOverviewNameLocalizer.localizedText(entry.headline),
                detail: SeasonOverviewNameLocalizer.localizedText(entry.detail),
                sourceLabel: entry.sourceLabel,
                sourceURL: entry.sourceURL,
                tags: entry.tags
            )
        }
    }
}

struct SeasonRoundSnapshot: Hashable, Identifiable {
    var id: Int { round }
    var round: Int
    var raceId: String
    var raceName: String
    var shortRaceName: String
    var countryFlag: String
    var hasResults: Bool
    var driverRows: [SeasonRankingBarItem]
    var teamRows: [SeasonRankingBarItem]
    var winRows: [SeasonRankingBarItem]
    var podiumRows: [SeasonRankingBarItem]
    var poleRows: [SeasonRankingBarItem]
    var driverGapRows: [SeasonGapRow]
    var teamGapRows: [SeasonGapRow]
    var impact: SeasonRoundImpact
    var teamImpact: SeasonRoundImpact
    var teamContribution: SeasonTeamContribution?
    var winsDistribution: [SeasonDistributionItem]

    var roundLabel: String {
        "R\(String(format: "%02d", round))"
    }

    var leaderCode: String {
        driverRows.first?.code ?? "--"
    }

    var leaderPointsLabel: String {
        driverRows.first?.valueLabel ?? "--"
    }

    var leaderGap: Double? {
        driverGapRows.first?.gap
    }

    var leaderGapLabel: String {
        leaderGap.map { "\(formatPoints($0)) 分" } ?? "--"
    }

    var timelineContextLabel: String {
        let suffix = shortRaceName.isEmpty ? raceName : shortRaceName
        return hasResults ? "\(roundLabel) 后 · \(suffix)" : "\(roundLabel) 前 · \(suffix)"
    }

    var timelineStatusLabel: String {
        hasResults ? "已计入" : "待更新"
    }

    var timelineStatusSystemImage: String {
        hasResults ? "checkmark.circle.fill" : "clock"
    }

    var timelineStatusDetail: String {
        hasResults ? "分站结果已写入累计" : "该轮未完赛，榜单沿用上一站累计"
    }

    var firstChaserGap: SeasonGapRow? {
        driverGapRows.first
    }

    static func fallback(snapshot: PitlineSnapshot) -> SeasonRoundSnapshot {
        let drivers = snapshot.drivers.sorted { $0.rank < $1.rank }
        let teams = snapshot.teams.sorted { $0.rank < $1.rank }
        let teamsById = Dictionary(uniqueKeysWithValues: teams.map { ($0.id, $0) })
        let driverRows = drivers.map {
            SeasonRankingBarItem(
                sourceId: $0.id,
                rank: $0.rank,
                code: $0.code,
                title: SeasonOverviewNameLocalizer.localizedText($0.name),
                subtitle: SeasonOverviewNameLocalizer.localizedText(teamsById[$0.teamId]?.name ?? $0.teamId),
                value: Double($0.points),
                valueLabel: "\($0.points) 分"
            )
        }
        let teamRows = teams.map {
            SeasonRankingBarItem(
                sourceId: $0.id,
                rank: $0.rank,
                code: $0.code,
                title: PitlineDisplayLocalizer.teamName(id: $0.id, name: $0.name) ?? SeasonOverviewNameLocalizer.localizedText($0.name),
                subtitle: PitlineDisplayLocalizer.country($0.country)
                    ?? PitlineDisplayLocalizer.teamCountry(teamId: $0.id)
                    ?? "车队",
                value: Double($0.points),
                valueLabel: "\($0.points) 分"
            )
        }
        let wins = drivers.sorted {
            if $0.wins == $1.wins { return $0.rank < $1.rank }
            return $0.wins > $1.wins
        }.map {
            SeasonRankingBarItem(
                sourceId: $0.id,
                rank: $0.rank,
                code: $0.code,
                title: SeasonOverviewNameLocalizer.localizedText($0.name),
                subtitle: SeasonOverviewNameLocalizer.localizedText(teamsById[$0.teamId]?.name ?? $0.teamId),
                value: Double($0.wins),
                valueLabel: "\($0.wins) 胜"
            )
        }
        let podiums = drivers.sorted {
            if $0.podiums == $1.podiums { return $0.rank < $1.rank }
            return $0.podiums > $1.podiums
        }.map {
            SeasonRankingBarItem(
                sourceId: $0.id,
                rank: $0.rank,
                code: $0.code,
                title: SeasonOverviewNameLocalizer.localizedText($0.name),
                subtitle: SeasonOverviewNameLocalizer.localizedText(teamsById[$0.teamId]?.name ?? $0.teamId),
                value: Double($0.podiums),
                valueLabel: "\($0.podiums) 次"
            )
        }
        let poles = drivers.sorted {
            if $0.poles == $1.poles { return $0.rank < $1.rank }
            return $0.poles > $1.poles
        }.map {
            SeasonRankingBarItem(
                sourceId: $0.id,
                rank: $0.rank,
                code: $0.code,
                title: SeasonOverviewNameLocalizer.localizedText($0.name),
                subtitle: SeasonOverviewNameLocalizer.localizedText(teamsById[$0.teamId]?.name ?? $0.teamId),
                value: Double($0.poles),
                valueLabel: "\($0.poles) 次"
            )
        }
        let driverGaps = Self.makeGaps(from: driverRows)
        let teamGaps = Self.makeGaps(from: teamRows)
        return SeasonRoundSnapshot(
            round: snapshot.season.completedRounds,
            raceId: "season-\(snapshot.season.year)",
            raceName: "\(PitlineDisplayLocalizer.year(snapshot.season.year)) 赛季",
            shortRaceName: "Season",
            countryFlag: "",
            hasResults: !driverRows.isEmpty,
            driverRows: driverRows,
            teamRows: teamRows,
            winRows: wins,
            podiumRows: podiums,
            poleRows: poles,
            driverGapRows: driverGaps,
            teamGapRows: teamGaps,
            impact: SeasonRoundImpact(title: "赛季快照", detail: "使用最终积分榜生成赛季总览。", value: "--"),
            teamImpact: SeasonRoundImpact(title: "赛季快照", detail: "使用最终车队积分榜生成赛季总览。", value: "--"),
            teamContribution: nil,
            winsDistribution: Self.makeDistribution(from: wins)
        )
    }

    static func fallback(year: Int) -> SeasonRoundSnapshot {
        SeasonRoundSnapshot(
            round: 1,
            raceId: "season-\(year)",
            raceName: "\(PitlineDisplayLocalizer.year(year)) 赛季",
            shortRaceName: "Season",
            countryFlag: "",
            hasResults: false,
            driverRows: [],
            teamRows: [],
            winRows: [],
            podiumRows: [],
            poleRows: [],
            driverGapRows: [],
            teamGapRows: [],
            impact: SeasonRoundImpact(title: "等待数据", detail: "该赛季暂未写入可累计的分站数据。", value: "--"),
            teamImpact: SeasonRoundImpact(title: "等待数据", detail: "该赛季暂未写入可累计的车队数据。", value: "--"),
            teamContribution: nil,
            winsDistribution: []
        )
    }

    static func makeGaps(from rows: [SeasonRankingBarItem]) -> [SeasonGapRow] {
        guard let leader = rows.first else { return [] }
        return rows.dropFirst().map {
            SeasonGapRow(rank: $0.rank, code: $0.code, title: $0.title, gap: max(0, leader.value - $0.value))
        }
    }

    static func makeDistribution(from rows: [SeasonRankingBarItem]) -> [SeasonDistributionItem] {
        let total = rows.reduce(0) { $0 + $1.value }
        guard total > 0 else { return [] }
        return rows.filter { $0.value > 0 }.map {
            SeasonDistributionItem(code: $0.code, title: $0.title, value: Int($0.value), share: $0.value / total)
        }
    }
}

struct SeasonRankingBarItem: Hashable, Identifiable {
    var id: String { "\(rank)-\(sourceId)-\(code)" }
    var sourceId: String
    var rank: Int
    var code: String
    var title: String
    var subtitle: String
    var value: Double
    var valueLabel: String
}

struct SeasonGapRow: Hashable, Identifiable {
    var id: String { "\(rank)-\(code)" }
    var rank: Int
    var code: String
    var title: String
    var gap: Double
}

struct SeasonRoundImpact: Hashable {
    var title: String
    var detail: String
    var value: String
}

struct SeasonOverviewStat: Hashable, Identifiable {
    var id: String { title }
    var systemImage: String
    var title: String
    var value: String
    var detail: String
}

struct SeasonTeamContribution: Hashable {
    var teamName: String
    var totalPoints: Double
    var drivers: [SeasonTeamContributionDriver]
}

struct SeasonTeamContributionDriver: Hashable, Identifiable {
    var id: String { code }
    var code: String
    var name: String
    var points: Double
    var share: Double
}

struct SeasonDistributionItem: Hashable, Identifiable {
    var id: String { code }
    var code: String
    var title: String
    var value: Int
    var share: Double
}

struct SeasonFeaturedRace: Hashable, Identifiable {
    var id: String
    var year: Int
    var rank: Int
    var rating: String
    var raceId: String
    var roundLabel: String
    var raceName: String
    var countryFlag: String
    var winner: String
    var headline: String
    var detail: String
    var sourceLabel: String
    var sourceURL: URL
    var tags: [String]
}

enum SeasonOverviewNameLocalizer {
    private static let replacements: [(String, String)] = [
        ("Kimi Antonelli", "基米·安东内利"),
        ("Lewis Hamilton", "刘易斯·汉密尔顿"),
        ("Max Verstappen", "马克斯·维斯塔潘"),
        ("Lando Norris", "兰多·诺里斯"),
        ("Oscar Piastri", "奥斯卡·皮亚斯特里"),
        ("George Russell", "乔治·拉塞尔"),
        ("Charles Leclerc", "夏尔·勒克莱尔"),
        ("Carlos Sainz", "卡洛斯·塞恩斯"),
        ("Sergio Perez", "塞尔吉奥·佩雷兹"),
        ("Sergio Pérez", "塞尔吉奥·佩雷兹"),
        ("Valtteri Bottas", "瓦尔特利·博塔斯"),
        ("Pierre Gasly", "皮埃尔·加斯利"),
        ("Esteban Ocon", "埃斯特班·奥康"),
        ("Daniel Ricciardo", "丹尼尔·里卡多"),
        ("Nico Hulkenberg", "尼科·霍肯伯格"),
        ("Nico Hülkenberg", "尼科·霍肯伯格"),
        ("Fernando Alonso", "费尔南多·阿隆索"),
        ("Sebastian Vettel", "塞巴斯蒂安·维特尔"),
        ("Lance Stroll", "兰斯·斯托尔"),
        ("Alex Albon", "亚历山大·阿尔本"),
        ("Yuki Tsunoda", "角田裕毅"),
        ("Zhou Guanyu", "周冠宇"),
        ("Hamilton", "汉密尔顿"),
        ("Verstappen", "维斯塔潘"),
        ("Norris", "诺里斯"),
        ("Piastri", "皮亚斯特里"),
        ("Russell", "拉塞尔"),
        ("Leclerc", "勒克莱尔"),
        ("Sainz", "塞恩斯"),
        ("Perez", "佩雷兹"),
        ("Pérez", "佩雷兹"),
        ("Bottas", "博塔斯"),
        ("Gasly", "加斯利"),
        ("Ocon", "奥康"),
        ("Ricciardo", "里卡多"),
        ("Hulkenberg", "霍肯伯格"),
        ("Hülkenberg", "霍肯伯格"),
        ("Alonso", "阿隆索"),
        ("Vettel", "维特尔"),
        ("Stroll", "斯托尔"),
        ("Albon", "阿尔本"),
        ("Antonelli", "安东内利"),
        ("Mercedes", "梅赛德斯"),
        ("Ferrari", "法拉利"),
        ("McLaren", "迈凯伦"),
        ("Red Bull", "红牛"),
        ("Racing Bulls", "小红牛"),
        ("Aston Martin", "阿斯顿·马丁"),
        ("Williams", "威廉姆斯"),
        ("Sauber", "索伯"),
        ("Alpine", "阿尔派"),
        ("Haas", "哈斯"),
        ("Cadillac", "凯迪拉克"),
        ("Audi", "奥迪"),
        ("Bahrain Outer", "巴林外环"),
        ("Istanbul Park", "伊斯坦布尔公园"),
        ("Red Bull Ring", "红牛环"),
        ("Paul Ricard", "保罗·里卡尔"),
        ("Yas Marina", "亚斯码头"),
        ("Marina Bay", "滨海湾"),
        ("Hungaroring", "亨格罗宁"),
        ("Interlagos", "英特拉格斯"),
        ("Silverstone", "银石"),
        ("Mugello", "穆杰罗"),
        ("Montreal", "蒙特利尔"),
        ("Zandvoort", "赞德沃特"),
        ("Suzuka", "铃鹿"),
        ("Jeddah", "吉达"),
        ("Lusail", "卢赛尔"),
        ("Monza", "蒙扎"),
        ("Sochi", "索契"),
        ("Baku", "巴库"),
        ("Spa", "斯帕"),
        ("COTA", "美洲赛道"),
        ("Sprint", "冲刺赛")
    ].sorted { $0.0.count > $1.0.count }

    static func localizedText(_ value: String) -> String {
        replacements.reduce(value) { partial, replacement in
            partial.replacingOccurrences(of: replacement.0, with: replacement.1)
        }
    }

    static func compactDriverName(_ value: String) -> String {
        let localized = localizedText(value)
        guard localized != "--" else { return localized }
        return localized.split(separator: "·").last.map(String.init) ?? localized
    }
}

private struct SeasonTimelineBuilder {
    var snapshot: PitlineSnapshot
    var repository: PitlineRepositoryProtocol

    private var driverLookup: [String: Driver] {
        Dictionary(uniqueKeysWithValues: snapshot.drivers.map { ($0.id, $0) })
    }

    private var teamLookup: [String: Team] {
        Dictionary(uniqueKeysWithValues: snapshot.teams.map { ($0.id, $0) })
    }

    func makeSnapshots() -> [SeasonRoundSnapshot] {
        let races = snapshot.races.sorted { $0.round < $1.round }
        let drivers = driverLookup
        let teams = teamLookup
        var driverPoints: [String: Double] = [:]
        var teamPoints: [String: Double] = [:]
        var driverTeamPoints: [String: [String: Double]] = [:]
        var raceWins: [String: Int] = [:]
        var racePodiums: [String: Int] = [:]
        var racePoles: [String: Int] = [:]
        var previousDriverLeaderCode: String?
        var previousDriverLeaderGap: Double?
        var previousTeamLeaderCode: String?
        var previousTeamLeaderGap: Double?
        var snapshots: [SeasonRoundSnapshot] = []

        for race in races {
            let classification = repository.raceClassification(year: snapshot.season.year, raceId: race.id)
            let raceResults = classification?.results ?? []
            let sprintResults = classification?.sprint ?? []
            let qualifyingResults = classification?.qualifying ?? []
            let hasResults = !raceResults.isEmpty || !sprintResults.isEmpty

            for sprint in sprintResults {
                guard sprint.points > 0 else { continue }
                driverPoints[sprint.driverId, default: 0] += sprint.points
                teamPoints[sprint.teamId, default: 0] += sprint.points
                driverTeamPoints[sprint.teamId, default: [:]][sprint.driverId, default: 0] += sprint.points
            }

            for result in raceResults {
                if result.points > 0 {
                    driverPoints[result.driverId, default: 0] += result.points
                    teamPoints[result.teamId, default: 0] += result.points
                    driverTeamPoints[result.teamId, default: [:]][result.driverId, default: 0] += result.points
                }
                if result.classifiedPosition == 1 {
                    raceWins[result.driverId, default: 0] += 1
                }
                if let position = result.classifiedPosition, position <= 3 {
                    racePodiums[result.driverId, default: 0] += 1
                }
            }

            if let pole = qualifyingResults.first(where: { $0.position == 1 }) {
                racePoles[pole.driverId, default: 0] += 1
            }

            let driverRows = makeDriverRows(points: driverPoints, drivers: drivers, raceResults: raceResults)
            let teamRows = makeTeamRows(points: teamPoints, teams: teams, raceResults: raceResults)
            let winRows = makeCountRows(counts: raceWins, unit: "胜", drivers: drivers, raceResults: raceResults)
            let podiumRows = makeCountRows(counts: racePodiums, unit: "次", drivers: drivers, raceResults: raceResults)
            let poleRows = makeCountRows(counts: racePoles, unit: "次", drivers: drivers, raceResults: raceResults)
            let driverGaps = SeasonRoundSnapshot.makeGaps(from: driverRows)
            let teamGaps = SeasonRoundSnapshot.makeGaps(from: teamRows)
            let driverLeader = driverRows.first
            let teamLeader = teamRows.first
            let driverLeaderCode = driverLeader?.code ?? "--"
            let teamLeaderCode = teamLeader?.code ?? "--"
            let driverLeaderGap = driverGaps.first?.gap ?? 0
            let teamLeaderGap = teamGaps.first?.gap ?? 0
            let impact = makeImpact(
                race: race,
                hasResults: hasResults,
                leaderCode: driverLeaderCode,
                leaderName: driverLeader?.title ?? driverLeaderCode,
                leaderGap: driverLeaderGap,
                previousLeaderCode: previousDriverLeaderCode,
                previousLeaderGap: previousDriverLeaderGap
            )
            let teamImpact = makeImpact(
                race: race,
                hasResults: hasResults,
                leaderCode: teamLeaderCode,
                leaderName: teamLeader?.title ?? teamLeaderCode,
                leaderGap: teamLeaderGap,
                previousLeaderCode: previousTeamLeaderCode,
                previousLeaderGap: previousTeamLeaderGap
            )
            let contribution = makeContribution(teamRows: teamRows, driverTeamPoints: driverTeamPoints, drivers: drivers)

            snapshots.append(
                SeasonRoundSnapshot(
                    round: race.round,
                    raceId: race.id,
                    raceName: race.name,
                    shortRaceName: race.name.replacingOccurrences(of: "大奖赛", with: ""),
                    countryFlag: race.countryFlag,
                    hasResults: hasResults,
                    driverRows: driverRows,
                    teamRows: teamRows,
                    winRows: winRows,
                    podiumRows: podiumRows,
                    poleRows: poleRows,
                    driverGapRows: driverGaps,
                    teamGapRows: teamGaps,
                    impact: impact,
                    teamImpact: teamImpact,
                    teamContribution: contribution,
                    winsDistribution: SeasonRoundSnapshot.makeDistribution(from: winRows)
                )
            )

            if hasResults {
                previousDriverLeaderCode = driverLeaderCode
                previousDriverLeaderGap = driverLeaderGap
                previousTeamLeaderCode = teamLeaderCode
                previousTeamLeaderGap = teamLeaderGap
            }
        }

        return snapshots
    }

    private func makeDriverRows(points: [String: Double],
                                drivers: [String: Driver],
                                raceResults: [ArchiveRaceResult]) -> [SeasonRankingBarItem] {
        let resultNames = Dictionary(uniqueKeysWithValues: raceResults.map { ($0.driverId, ($0.driverName, $0.teamName)) })
        let ids = Set(drivers.keys).union(points.keys)
        return ids
            .map { driverId in
                let points = points[driverId, default: 0]
                let driver = drivers[driverId]
                let result = resultNames[driverId]
                return SeasonRankingBarItem(
                    sourceId: driverId,
                    rank: 0,
                    code: driver?.code ?? code(from: result?.0 ?? driverId),
                    title: SeasonOverviewNameLocalizer.localizedText(driver?.name ?? result?.0 ?? driverId),
                    subtitle: SeasonOverviewNameLocalizer.localizedText(driver.flatMap { repository.findTeam($0.teamId)?.name } ?? result?.1 ?? "--"),
                    value: points,
                    valueLabel: "\(formatPoints(points)) 分"
                )
            }
            .sorted { lhs, rhs in
                if lhs.value == rhs.value {
                    let lhsRank = drivers[lhs.sourceId]?.rank ?? Int.max
                    let rhsRank = drivers[rhs.sourceId]?.rank ?? Int.max
                    if lhsRank == rhsRank { return lhs.code < rhs.code }
                    return lhsRank < rhsRank
                }
                return lhs.value > rhs.value
            }
            .enumerated()
            .map { index, item in
                var copy = item
                copy.rank = index + 1
                return copy
            }
    }

    private func makeTeamRows(points: [String: Double],
                              teams: [String: Team],
                              raceResults: [ArchiveRaceResult]) -> [SeasonRankingBarItem] {
        let resultTeams = raceResults.reduce(into: [String: String]()) { partial, result in
            partial[result.teamId] = result.teamName
        }
        let ids = Set(teams.keys).union(points.keys)
        return ids
            .map { teamId in
                let points = points[teamId, default: 0]
                let team = teams[teamId]
                return SeasonRankingBarItem(
                    sourceId: teamId,
                    rank: 0,
                    code: team?.code ?? code(from: resultTeams[teamId] ?? teamId),
                    title: PitlineDisplayLocalizer.teamName(id: teamId, name: team?.name ?? resultTeams[teamId])
                        ?? SeasonOverviewNameLocalizer.localizedText(team?.name ?? resultTeams[teamId] ?? teamId),
                    subtitle: PitlineDisplayLocalizer.country(team?.country)
                        ?? PitlineDisplayLocalizer.teamCountry(teamId: teamId)
                        ?? "车队",
                    value: points,
                    valueLabel: "\(formatPoints(points)) 分"
                )
            }
            .sorted { lhs, rhs in
                if lhs.value == rhs.value {
                    let lhsRank = teams[lhs.sourceId]?.rank ?? Int.max
                    let rhsRank = teams[rhs.sourceId]?.rank ?? Int.max
                    if lhsRank == rhsRank { return lhs.code < rhs.code }
                    return lhsRank < rhsRank
                }
                return lhs.value > rhs.value
            }
            .enumerated()
            .map { index, item in
                var copy = item
                copy.rank = index + 1
                return copy
            }
    }

    private func makeCountRows(counts: [String: Int],
                               unit: String,
                               drivers: [String: Driver],
                               raceResults: [ArchiveRaceResult]) -> [SeasonRankingBarItem] {
        let resultNames = Dictionary(uniqueKeysWithValues: raceResults.map { ($0.driverId, ($0.driverName, $0.teamName)) })
        let ids = Set(drivers.keys).union(counts.keys)
        return ids
            .map { driverId in
                let count = counts[driverId, default: 0]
                let driver = drivers[driverId]
                let result = resultNames[driverId]
                return SeasonRankingBarItem(
                    sourceId: driverId,
                    rank: 0,
                    code: driver?.code ?? code(from: result?.0 ?? driverId),
                    title: SeasonOverviewNameLocalizer.localizedText(driver?.name ?? result?.0 ?? driverId),
                    subtitle: SeasonOverviewNameLocalizer.localizedText(driver.flatMap { repository.findTeam($0.teamId)?.name } ?? result?.1 ?? "--"),
                    value: Double(count),
                    valueLabel: "\(count) \(unit)"
                )
            }
            .sorted { lhs, rhs in
                if lhs.value == rhs.value {
                    let lhsRank = drivers[lhs.sourceId]?.rank ?? Int.max
                    let rhsRank = drivers[rhs.sourceId]?.rank ?? Int.max
                    if lhsRank == rhsRank { return lhs.code < rhs.code }
                    return lhsRank < rhsRank
                }
                return lhs.value > rhs.value
            }
            .enumerated()
            .map { index, item in
                var copy = item
                copy.rank = index + 1
                return copy
            }
    }

    private func makeImpact(race: Race,
                            hasResults: Bool,
                            leaderCode: String,
                            leaderName: String,
                            leaderGap: Double,
                            previousLeaderCode: String?,
                            previousLeaderGap: Double?) -> SeasonRoundImpact {
        let raceLabel = compactRaceName(race)
        guard hasResults else {
            return SeasonRoundImpact(
                title: "差距待更新",
                detail: "赛后写入后更新走势。",
                value: "TBA"
            )
        }
        if let previousLeaderCode, previousLeaderCode != leaderCode {
            return SeasonRoundImpact(
                title: "榜首易主",
                detail: "\(raceLabel)后，\(leaderName) 接管榜首。",
                value: "易主"
            )
        }

        guard let previousLeaderGap else {
            return SeasonRoundImpact(
                title: "首个差距",
                detail: "\(raceLabel)后建立领先。",
                value: "\(formatPoints(leaderGap)) 分"
            )
        }

        let delta = leaderGap - previousLeaderGap
        if abs(delta) < 0.1 {
            return SeasonRoundImpact(
                title: "差距持平",
                detail: "对第二名领先保持 \(formatPoints(leaderGap)) 分。",
                value: "0 分"
            )
        }

        let direction = delta > 0 ? "扩大" : "缩小"
        let sign = delta > 0 ? "+" : "-"
        return SeasonRoundImpact(
            title: "差距\(direction)",
            detail: "\(raceLabel)后，对第二名领先\(direction)。",
            value: "\(sign)\(formatPoints(abs(delta))) 分"
        )
    }

    private func compactRaceName(_ race: Race) -> String {
        race.name
            .replacingOccurrences(of: "大奖赛", with: "")
            .replacingOccurrences(of: " Grand Prix", with: "")
    }

    private func makeContribution(teamRows: [SeasonRankingBarItem],
                                  driverTeamPoints: [String: [String: Double]],
                                  drivers: [String: Driver]) -> SeasonTeamContribution? {
        guard let team = teamRows.first,
              let byDriver = driverTeamPoints[team.sourceId],
              team.value > 0 else { return nil }
        let rows = byDriver
            .map { driverId, points in
                let driver = drivers[driverId]
                return SeasonTeamContributionDriver(
                    code: driver?.code ?? code(from: driverId),
                    name: SeasonOverviewNameLocalizer.localizedText(driver?.name ?? driverId),
                    points: points,
                    share: points / team.value
                )
            }
            .sorted { $0.points > $1.points }
        return SeasonTeamContribution(teamName: SeasonOverviewNameLocalizer.localizedText(team.title), totalPoints: team.value, drivers: rows)
    }

    private func code(from value: String) -> String {
        let letters = value
            .split(separator: " ")
            .compactMap(\.first)
        let code = String(letters).uppercased()
        return code.isEmpty ? String(value.prefix(3)).uppercased() : code
    }
}

func formatPoints(_ value: Double) -> String {
    if value.rounded() == value {
        return "\(Int(value))"
    }
    return String(format: "%.1f", value)
}
