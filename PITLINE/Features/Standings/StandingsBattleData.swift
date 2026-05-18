import Foundation

enum StandingsBattleMode: String, CaseIterable, Hashable {
    case drivers
    case teams

    var segmentTitle: String {
        switch self {
        case .drivers: return "车手榜"
        case .teams: return "车队榜"
        }
    }

    var topThreeTitle: String {
        switch self {
        case .drivers: return "前三车手"
        case .teams: return "前三车队"
        }
    }

    var fullListTitle: String {
        switch self {
        case .drivers: return "完整车手榜"
        case .teams: return "完整车队榜"
        }
    }
}

enum StandingsEntryKind: Hashable {
    case driver
    case team
}

struct StandingsBattleData {
    var mode: StandingsBattleMode
    var season: Season
    var dataSource: StandingsDataSourceSummary
    var leader: StandingsLeader?
    var topThree: [StandingsTopEntry]
    var gapRows: [StandingsGapRow]
    var teamContribution: StandingsTeamContribution?
    var favorites: [StandingsFavoriteItem]
    var fullRows: [StandingsListItem]

    init(snapshot: PitlineSnapshot,
         repository: PitlineRepositoryProtocol,
         mode: StandingsBattleMode) {
        self.mode = mode
        self.season = snapshot.season
        self.dataSource = StandingsDataSourceSummary(source: snapshot.source)

        switch mode {
        case .drivers:
            let drivers = snapshot.drivers.sorted { $0.rank < $1.rank }
            self.leader = Self.driverLeader(from: drivers.first, repository: repository)
            self.topThree = drivers.prefix(3).compactMap { driver in
                guard let team = repository.findTeam(driver.teamId) else { return nil }
                return StandingsTopEntry(driver: driver, team: team)
            }
            self.gapRows = Self.driverGaps(from: drivers)
            self.teamContribution = nil
            self.fullRows = drivers.compactMap { driver in
                guard let team = repository.findTeam(driver.teamId) else { return nil }
                return StandingsListItem(driver: driver, team: team, leaderPoints: drivers.first?.points)
            }

        case .teams:
            let teams = snapshot.teams.sorted { $0.rank < $1.rank }
            self.leader = Self.teamLeader(from: teams.first, repository: repository)
            self.topThree = teams.prefix(3).map { team in
                StandingsTopEntry(team: team)
            }
            self.gapRows = []
            self.teamContribution = teams.first.map { team in
                StandingsTeamContribution(team: team, drivers: repository.driversByTeam(team.id))
            }
            self.fullRows = teams.map { team in
                let drivers = repository.driversByTeam(team.id)
                return StandingsListItem(team: team, drivers: drivers, leaderPoints: teams.first?.points)
            }
        }

        self.favorites = Self.favoriteItems(snapshot: snapshot, repository: repository)
    }

    private static func driverLeader(from driver: Driver?,
                                     repository: PitlineRepositoryProtocol) -> StandingsLeader? {
        guard let driver,
              let team = repository.findTeam(driver.teamId) else { return nil }
        let pursuer = repository.snapshot().drivers.sorted { $0.rank < $1.rank }.dropFirst().first
        return StandingsLeader(
            kind: .driver,
            sourceId: driver.id,
            title: driver.name,
            subtitle: "\(team.shortName) · \(driver.code) · \(driver.nationality)",
            rankLabel: "P\(driver.rank)",
            points: driver.points,
            deltaToSecond: pursuer.map { max(0, driver.points - $0.points) },
            wins: driver.wins,
            podiums: driver.podiums,
            team: team,
            drivers: [driver]
        )
    }

    private static func teamLeader(from team: Team?,
                                   repository: PitlineRepositoryProtocol) -> StandingsLeader? {
        guard let team else { return nil }
        let teams = repository.snapshot().teams.sorted { $0.rank < $1.rank }
        let pursuer = teams.dropFirst().first
        let drivers = repository.driversByTeam(team.id).sorted { $0.points > $1.points }
        let subtitle = drivers.prefix(2).map(\.code).joined(separator: " / ")
        return StandingsLeader(
            kind: .team,
            sourceId: team.id,
            title: team.name,
            subtitle: subtitle.isEmpty ? team.displayCountryAndCode : "\(team.displayCountry) · \(subtitle)",
            rankLabel: "P\(team.rank)",
            points: team.points,
            deltaToSecond: pursuer.map { max(0, team.points - $0.points) },
            wins: team.wins,
            podiums: team.podiums,
            team: team,
            drivers: drivers
        )
    }

    private static func driverGaps(from drivers: [Driver]) -> [StandingsGapRow] {
        guard let leader = drivers.first else { return [] }
        return drivers.dropFirst().prefix(5).map { driver in
            StandingsGapRow(
                sourceId: driver.id,
                rank: driver.rank,
                title: driver.name,
                code: driver.code,
                points: driver.points,
                pointsBehind: max(0, leader.points - driver.points),
                trend: driver.trend
            )
        }
    }

    private static func favoriteItems(snapshot: PitlineSnapshot,
                                      repository: PitlineRepositoryProtocol) -> [StandingsFavoriteItem] {
        var items: [StandingsFavoriteItem] = []
        if let driver = repository.findDriver(snapshot.user.favoriteDriverId),
           let team = repository.findTeam(driver.teamId) {
            items.append(StandingsFavoriteItem(driver: driver, team: team))
        }
        if let team = repository.findTeam(snapshot.user.favoriteTeamId) {
            items.append(StandingsFavoriteItem(team: team, drivers: repository.driversByTeam(team.id)))
        }
        return items
    }
}

struct StandingsDataSourceSummary: Hashable {
    var title: String
    var detail: String
    var updatedAt: String
    var linkCount: Int

    init(source: DataSource) {
        self.updatedAt = source.updatedAt
        self.linkCount = source.links.count

        let normalizedLabel = source.label.lowercased()
        let isArchiveBacked = normalizedLabel.contains("sqlite") || normalizedLabel.contains("archive")
        let hasOfficialLinks = source.links.contains { link in
            link.localizedCaseInsensitiveContains("formula1.com")
        }
        let hasOpenF1ChampionshipLinks = source.links.contains { link in
            link.localizedCaseInsensitiveContains("api.openf1.org/v1/championship")
        }

        self.title = isArchiveBacked ? "本地归档库" : "本地快照"
        if hasOpenF1ChampionshipLinks {
            self.detail = "OpenF1 冠军榜同步"
        } else if hasOfficialLinks {
            self.detail = "F1 官方结果页同步"
        } else {
            self.detail = source.label
        }
    }

    var compactText: String {
        "\(title) · \(updatedAt)"
    }

    var auditText: String {
        linkCount > 0 ? "\(detail) · \(linkCount) 个来源" : detail
    }
}

struct StandingsLeader: Identifiable, Hashable {
    var id: String { "\(kind)-\(sourceId)" }
    var kind: StandingsEntryKind
    var sourceId: String
    var title: String
    var subtitle: String
    var rankLabel: String
    var points: Int
    var deltaToSecond: Int?
    var wins: Int
    var podiums: Int
    var team: Team
    var drivers: [Driver]
}

struct StandingsTopEntry: Identifiable, Hashable {
    var id: String { "\(kind)-\(sourceId)" }
    var kind: StandingsEntryKind
    var sourceId: String
    var rank: Int
    var title: String
    var code: String
    var points: Int
    var team: Team
    var driver: Driver?

    init(driver: Driver, team: Team) {
        self.kind = .driver
        self.sourceId = driver.id
        self.rank = driver.rank
        self.title = driver.name
        self.code = driver.code
        self.points = driver.points
        self.team = team
        self.driver = driver
    }

    init(team: Team) {
        self.kind = .team
        self.sourceId = team.id
        self.rank = team.rank
        self.title = team.name
        self.code = team.code
        self.points = team.points
        self.team = team
        self.driver = nil
    }
}

struct StandingsGapRow: Identifiable, Hashable {
    var id: String { sourceId }
    var sourceId: String
    var rank: Int
    var title: String
    var code: String
    var points: Int
    var pointsBehind: Int
    var trend: Int
}

struct StandingsTeamContribution: Hashable {
    var team: Team
    var drivers: [StandingsContributionDriver]
    var extraPoints: Int
    var totalPoints: Int

    init(team: Team, drivers: [Driver]) {
        let sorted = drivers.sorted {
            if $0.points == $1.points { return $0.rank < $1.rank }
            return $0.points > $1.points
        }
        let visible = Array(sorted.prefix(2))
        self.team = team
        self.totalPoints = max(team.points, 0)
        self.drivers = visible.map { driver in
            StandingsContributionDriver(
                sourceId: driver.id,
                driver: driver,
                team: team,
                name: driver.name,
                code: driver.code,
                points: driver.points,
                share: Self.share(points: driver.points, total: team.points)
            )
        }
        let visiblePoints = visible.reduce(0) { $0 + $1.points }
        self.extraPoints = max(0, team.points - visiblePoints)
    }

    private static func share(points: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(points) / Double(total)))
    }
}

struct StandingsContributionDriver: Identifiable, Hashable {
    var id: String { sourceId }
    var sourceId: String
    var driver: Driver
    var team: Team
    var name: String
    var code: String
    var points: Int
    var share: Double
}

struct StandingsFavoriteItem: Identifiable, Hashable {
    var id: String { "\(kind)-\(sourceId)" }
    var kind: StandingsEntryKind
    var sourceId: String
    var title: String
    var subtitle: String
    var meta: String
    var points: Int
    var rankLabel: String
    var team: Team
    var driver: Driver?

    init(driver: Driver, team: Team) {
        self.kind = .driver
        self.sourceId = driver.id
        self.title = driver.name
        self.subtitle = "\(team.shortName) · \(driver.code)"
        self.meta = "车手榜"
        self.points = driver.points
        self.rankLabel = "P\(driver.rank)"
        self.team = team
        self.driver = driver
    }

    init(team: Team, drivers: [Driver]) {
        self.kind = .team
        self.sourceId = team.id
        self.title = team.name
        let driverCodes = drivers.sorted { $0.points > $1.points }.prefix(2).map(\.code).joined(separator: " / ")
        self.subtitle = driverCodes.isEmpty ? team.displayCountryAndCode : driverCodes
        self.meta = "车队榜"
        self.points = team.points
        self.rankLabel = "P\(team.rank)"
        self.team = team
        self.driver = nil
    }
}

struct StandingsListItem: Identifiable, Hashable {
    var id: String { "\(kind)-\(sourceId)" }
    var kind: StandingsEntryKind
    var sourceId: String
    var rank: Int
    var title: String
    var subtitle: String
    var points: Int
    var gapText: String
    var trend: Int
    var team: Team

    init(driver: Driver, team: Team, leaderPoints: Int?) {
        self.kind = .driver
        self.sourceId = driver.id
        self.rank = driver.rank
        self.title = driver.name
        self.subtitle = "\(team.shortName) · \(driver.code)"
        self.points = driver.points
        self.gapText = Self.gapText(points: driver.points, leaderPoints: leaderPoints)
        self.trend = driver.trend
        self.team = team
    }

    init(team: Team, drivers: [Driver], leaderPoints: Int?) {
        self.kind = .team
        self.sourceId = team.id
        self.rank = team.rank
        self.title = team.name
        let driverCodes = drivers.sorted { $0.points > $1.points }.prefix(2).map(\.code).joined(separator: " / ")
        self.subtitle = driverCodes.isEmpty ? team.displayCountryAndCode : driverCodes
        self.points = team.points
        self.gapText = Self.gapText(points: team.points, leaderPoints: leaderPoints)
        self.trend = team.trend
        self.team = team
    }

    private static func gapText(points: Int, leaderPoints: Int?) -> String {
        guard let leaderPoints else { return "=" }
        let delta = leaderPoints - points
        return delta == 0 ? "榜首" : "-\(max(0, delta))"
    }
}
