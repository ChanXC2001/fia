import Foundation

struct DriverDetailData: Hashable {
    var season: Season
    var driver: Driver
    var team: Team
    var nationalityName: String
    var teamDisplayName: String
    var profileItems: [DriverDetailProfileItem]
    var currentStanding: ArchiveDriverStanding
    var currentSeason: DriverDetailSeasonSnapshot
    var career: DriverDetailCareerSummary
    var seasonRows: [DriverDetailSeasonRow]
    var pointsTrend: [DriverDetailTrendItem]
    var highlights: [DriverDetailHighlight]
    var teamContext: DriverDetailTeamContext
    var headToHead: DriverDetailHeadToHead?
    var relatedEntries: [DriverDetailRelatedEntry]

    static func make(driverId: String, repository: PitlineRepositoryProtocol, season: Season) -> DriverDetailData? {
        guard let driver = repository.findDriver(driverId),
              let team = repository.findTeam(driver.teamId) else {
            return nil
        }

        let currentSeasonArchive = repository.driverSeason(driverId: driverId, year: season.year)
        let currentStanding = currentSeasonArchive?.standing ?? ArchiveDriverStanding(driver: driver)
        let careerArchive = repository.driverCareer(driverId)
        let seasons = makeSeasonRows(
            driver: driver,
            team: team,
            career: careerArchive,
            currentSeason: season,
            currentStanding: currentStanding,
            repository: repository
        )
        let career = makeCareerSummary(
            driver: driver,
            seasons: seasons,
            currentSeason: season,
            currentStanding: currentStanding,
            firstRace: careerArchive?.firstRace
        )
        let teamDrivers = repository.driversByTeam(team.id)
        let teammate = teamDrivers
            .filter { $0.id != driver.id }
            .sorted { lhs, rhs in
                if lhs.rank == rhs.rank { return lhs.points > rhs.points }
                return lhs.rank < rhs.rank
            }
            .first
        let headToHead = teammate.map {
            DriverDetailHeadToHead(driver: driver, teammate: $0, team: team)
        }
        let teamContext = makeTeamContext(
            driver: driver,
            team: team,
            teammate: teammate,
            teamDrivers: teamDrivers
        )
        let currentSeason = makeCurrentSeasonSnapshot(
            season: season,
            driver: driver,
            team: team,
            standing: currentStanding,
            archiveSeason: currentSeasonArchive
        )
        let highlights = makeHighlights(
            driver: driver,
            team: team,
            career: career,
            seasonRows: seasons,
            currentSeasonArchive: currentSeasonArchive,
            repository: repository
        )
        let nationalityName = CountryName.localized(driver.nationality)
        let teamDisplayName = TeamName.localized(team)

        return DriverDetailData(
            season: season,
            driver: driver,
            team: team,
            nationalityName: nationalityName,
            teamDisplayName: teamDisplayName,
            profileItems: makeProfileItems(driver: driver, nationalityName: nationalityName),
            currentStanding: currentStanding,
            currentSeason: currentSeason,
            career: career,
            seasonRows: seasons,
            pointsTrend: seasons.map { DriverDetailTrendItem(season: $0) },
            highlights: highlights,
            teamContext: teamContext,
            headToHead: headToHead,
            relatedEntries: DriverDetailRelatedEntry.defaults(seasonYear: season.year)
        )
    }
}

struct DriverDetailProfileItem: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var value: String
    var footnote: String
    var systemImage: String
}

struct DriverDetailSeasonSnapshot: Hashable {
    var year: Int
    var teamName: String
    var positionLabel: String
    var pointsLabel: String
    var starts: Int
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
    var recent: [String]
}

struct DriverDetailCareerSummary: Hashable {
    var seasons: Int
    var raceStarts: Int
    var points: Double
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
    var championships: Int
    var bestFinish: Int?
    var firstRace: DriverDetailFirstRace?

    var bestFinishLabel: String {
        guard let bestFinish else { return "-" }
        return "P\(bestFinish)"
    }
}

struct DriverDetailFirstRace: Hashable {
    var year: Int
    var round: Int
    var raceName: String

    var label: String {
        "\(year) · R\(String(format: "%02d", round))"
    }
}

struct DriverDetailSeasonRow: Identifiable, Hashable {
    var id: Int { year }
    var year: Int
    var teamName: String
    var team: Team?
    var position: Int?
    var positionLabel: String
    var points: Double
    var pointsLabel: String
    var starts: Int
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
}

struct DriverDetailTrendItem: Identifiable, Hashable {
    var id: Int { year }
    var year: Int
    var points: Double
    var pointsLabel: String
    var positionLabel: String
    var teamName: String

    init(season: DriverDetailSeasonRow) {
        self.year = season.year
        self.points = season.points
        self.pointsLabel = season.pointsLabel
        self.positionLabel = season.positionLabel
        self.teamName = season.teamName
    }
}

struct DriverDetailHighlight: Identifiable, Hashable {
    var id: String
    var year: Int
    var title: String
    var subtitle: String
    var systemImage: String
}

struct DriverDetailTeamContext: Hashable {
    var teamName: String
    var teammateName: String?
    var roleLabel: String
    var contributionRatio: Double
    var contributionLabel: String
    var teamPointsLabel: String
}

struct DriverDetailHeadToHead: Hashable {
    var driverName: String
    var driverCode: String
    var driverNumber: String
    var teammateName: String
    var teammateCode: String
    var teammateNumber: String
    var teamName: String
    var contributionRatio: Double
    var metrics: [DriverDetailHeadToHeadMetric]

    init(driver: Driver, teammate: Driver, team: Team) {
        self.driverName = driver.name
        self.driverCode = driver.code
        self.driverNumber = driver.number
        self.teammateName = teammate.name
        self.teammateCode = teammate.code
        self.teammateNumber = teammate.number
        self.teamName = TeamName.localized(team)
        self.contributionRatio = team.points > 0 ? Double(driver.points) / Double(team.points) : 0
        self.metrics = [
            .init(title: "积分", left: "\(driver.points) 分", right: "\(teammate.points) 分"),
            .init(title: "排名", left: "P\(driver.rank)", right: "P\(teammate.rank)"),
            .init(title: "胜场", left: "\(driver.wins) 胜", right: "\(teammate.wins) 胜"),
            .init(title: "领奖台", left: "\(driver.podiums) 次", right: "\(teammate.podiums) 次"),
            .init(title: "杆位", left: "\(driver.poles) 次", right: "\(teammate.poles) 次")
        ]
    }
}

struct DriverDetailHeadToHeadMetric: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var left: String
    var right: String
}

struct DriverDetailRelatedEntry: Identifiable, Hashable {
    enum Kind: Hashable {
        case schedule
        case season
    }

    var id: Kind { kind }
    var kind: Kind
    var title: String
    var subtitle: String
    var systemImage: String

    static func defaults(seasonYear: Int) -> [DriverDetailRelatedEntry] {
        [
            .init(kind: .schedule, title: "赛程结果", subtitle: "分站与赛果", systemImage: "calendar"),
            .init(kind: .season, title: "历史赛季", subtitle: "\(seasonYear) 赛季总览", systemImage: "clock.arrow.circlepath")
        ]
    }
}

private extension DriverDetailData {
    static func makeProfileItems(driver: Driver, nationalityName: String) -> [DriverDetailProfileItem] {
        let nationalityCode = cleaned(driver.nationality) ?? "-"
        let birthDateLabel = DriverBirthDate.displayLabel(from: driver.dateOfBirth) ?? "未记录"
        let birthPlace = cleaned(driver.birthPlace) ?? "未记录"
        let ageLabel = DriverBirthDate.ageLabel(from: driver.dateOfBirth) ?? "未记录"
        let identityItem = driverNumberLabel(driver.number).map {
            DriverDetailProfileItem(
                title: "车号",
                value: $0,
                footnote: driver.code,
                systemImage: "number"
            )
        } ?? DriverDetailProfileItem(
            title: "代码",
            value: driver.code,
            footnote: "Driver Code",
            systemImage: "person.text.rectangle"
        )

        return [
            .init(
                title: "国籍",
                value: nationalityName,
                footnote: nationalityCode,
                systemImage: "flag.fill"
            ),
            .init(
                title: "年龄",
                value: ageLabel,
                footnote: "按生日计算",
                systemImage: "calendar.badge.clock"
            ),
            .init(
                title: "出生日期",
                value: birthDateLabel,
                footnote: birthPlace,
                systemImage: "calendar"
            ),
            identityItem
        ]
    }

    static func makeSeasonRows(
        driver: Driver,
        team: Team,
        career: ArchiveDriverCareer?,
        currentSeason: Season,
        currentStanding: ArchiveDriverStanding,
        repository: PitlineRepositoryProtocol
    ) -> [DriverDetailSeasonRow] {
        var rows = career?.seasons.map { season -> DriverDetailSeasonRow in
            let standing = season.standing
            let position = standing.flatMap { $0.position > 0 ? $0.position : nil }
            let seasonTeam = primaryTeam(from: season.teamStints, repository: repository)
            return DriverDetailSeasonRow(
                year: season.year,
                teamName: teamNames(from: season.teamStints, fallback: TeamName.localized(team)),
                team: seasonTeam,
                position: position,
                positionLabel: position.map { "P\($0)" } ?? "-",
                points: standing?.points ?? 0,
                pointsLabel: PointsFormatter.label(standing?.points ?? 0),
                starts: season.raceStarts,
                wins: standing?.wins ?? 0,
                podiums: standing?.podiums ?? 0,
                poles: standing?.poles ?? 0,
                fastestLaps: standing?.fastestLaps ?? 0,
                dnfs: standing?.dnfs ?? 0
            )
        } ?? []

        if rows.isEmpty {
            rows = [
                DriverDetailSeasonRow(
                    year: currentSeason.year,
                    teamName: TeamName.localized(team),
                    team: team,
                    position: currentStanding.position,
                    positionLabel: "P\(currentStanding.position)",
                    points: currentStanding.points,
                    pointsLabel: PointsFormatter.label(currentStanding.points),
                    starts: driver.seasonPoints.count,
                    wins: currentStanding.wins,
                    podiums: currentStanding.podiums,
                    poles: currentStanding.poles,
                    fastestLaps: currentStanding.fastestLaps,
                    dnfs: currentStanding.dnfs
                )
            ]
        } else if !rows.contains(where: { $0.year == currentSeason.year }) {
            rows.insert(
                DriverDetailSeasonRow(
                    year: currentSeason.year,
                    teamName: TeamName.localized(team),
                    team: team,
                    position: currentStanding.position,
                    positionLabel: "P\(currentStanding.position)",
                    points: currentStanding.points,
                    pointsLabel: PointsFormatter.label(currentStanding.points),
                    starts: driver.seasonPoints.count,
                    wins: currentStanding.wins,
                    podiums: currentStanding.podiums,
                    poles: currentStanding.poles,
                    fastestLaps: currentStanding.fastestLaps,
                    dnfs: currentStanding.dnfs
                ),
                at: 0
            )
        }

        return rows.sorted { $0.year > $1.year }
    }

    static func makeCareerSummary(
        driver: Driver,
        seasons: [DriverDetailSeasonRow],
        currentSeason: Season,
        currentStanding: ArchiveDriverStanding,
        firstRace: ArchiveDriverFirstRace?
    ) -> DriverDetailCareerSummary {
        let isCurrentSeasonComplete = currentSeason.completedRounds >= currentSeason.totalRounds || currentSeason.phase != "赛季进行中"
        let firstRace = firstRace.map {
            DriverDetailFirstRace(
                year: $0.year,
                round: $0.round,
                raceName: RaceName.localized($0.raceName)
            )
        }

        guard !seasons.isEmpty else {
            return DriverDetailCareerSummary(
                seasons: 1,
                raceStarts: driver.seasonPoints.count,
                points: currentStanding.points,
                wins: currentStanding.wins,
                podiums: currentStanding.podiums,
                poles: currentStanding.poles,
                fastestLaps: currentStanding.fastestLaps,
                dnfs: currentStanding.dnfs,
                championships: isCurrentSeasonComplete && currentStanding.position == 1 ? 1 : 0,
                bestFinish: currentStanding.position,
                firstRace: firstRace
            )
        }

        let completedSeasonRows = isCurrentSeasonComplete
            ? seasons
            : seasons.filter { $0.year != currentSeason.year }

        return DriverDetailCareerSummary(
            seasons: seasons.count,
            raceStarts: seasons.reduce(0) { $0 + $1.starts },
            points: seasons.reduce(0) { $0 + $1.points },
            wins: seasons.reduce(0) { $0 + $1.wins },
            podiums: seasons.reduce(0) { $0 + $1.podiums },
            poles: seasons.reduce(0) { $0 + $1.poles },
            fastestLaps: seasons.reduce(0) { $0 + $1.fastestLaps },
            dnfs: seasons.reduce(0) { $0 + $1.dnfs },
            championships: completedSeasonRows.filter { $0.position == 1 }.count,
            bestFinish: completedSeasonRows.compactMap(\.position).min() ?? currentStanding.position,
            firstRace: firstRace
        )
    }

    static func makeCurrentSeasonSnapshot(
        season: Season,
        driver: Driver,
        team: Team,
        standing: ArchiveDriverStanding,
        archiveSeason: ArchiveDriverSeason?
    ) -> DriverDetailSeasonSnapshot {
        DriverDetailSeasonSnapshot(
            year: season.year,
            teamName: archiveSeason.map { teamNames(from: $0.teamStints, fallback: TeamName.localized(team)) } ?? TeamName.localized(team),
            positionLabel: "P\(standing.position)",
            pointsLabel: PointsFormatter.label(standing.points),
            starts: archiveSeason?.raceResults.count ?? driver.seasonPoints.count,
            wins: standing.wins,
            podiums: standing.podiums,
            poles: standing.poles,
            fastestLaps: standing.fastestLaps,
            dnfs: standing.dnfs,
            recent: driver.recent
        )
    }

    static func makeHighlights(
        driver: Driver,
        team: Team,
        career: DriverDetailCareerSummary,
        seasonRows: [DriverDetailSeasonRow],
        currentSeasonArchive: ArchiveDriverSeason?,
        repository: PitlineRepositoryProtocol
    ) -> [DriverDetailHighlight] {
        if let verifiedTimeline = DriverCareerTimelineCatalog.highlights(for: driver.id) {
            return verifiedTimeline
        }

        var highlights: [DriverDetailHighlight] = []

        if let firstRace = career.firstRace {
            highlights.append(.init(
                id: "first-race-\(firstRace.year)-\(firstRace.round)",
                year: firstRace.year,
                title: "F1 首站",
                subtitle: "\(firstRace.raceName) · \(firstRace.label)",
                systemImage: "flag.checkered"
            ))
        } else if let debut = seasonRows.min(by: { $0.year < $1.year }) {
            highlights.append(.init(
                id: "debut-\(debut.year)",
                year: debut.year,
                title: "进入一级方程式",
                subtitle: "\(debut.teamName) · \(debut.starts) 场参赛",
                systemImage: "flag.checkered"
            ))
        }

        if let firstWin = firstRaceResult(
            in: seasonRows,
            repository: repository,
            driverId: driver.id,
            matching: { $0.classifiedPosition == 1 }
        ) {
            highlights.append(.init(
                id: "first-win-\(firstWin.year)-\(firstWin.round)",
                year: firstWin.year,
                title: "首个分站胜利",
                subtitle: "\(firstWin.raceName) · \(PointsFormatter.label(firstWin.points))",
                systemImage: "trophy.fill"
            ))
        }

        if let firstPodium = firstRaceResult(
            in: seasonRows,
            repository: repository,
            driverId: driver.id,
            matching: { result in
                guard let position = result.classifiedPosition else { return false }
                return position <= 3
            }
        ) {
            highlights.append(.init(
                id: "first-podium-\(firstPodium.year)-\(firstPodium.round)",
                year: firstPodium.year,
                title: "首次登上领奖台",
                subtitle: "\(firstPodium.raceName) · \(firstPodium.positionLabel)",
                systemImage: "star.fill"
            ))
        }

        if let best = seasonRows.compactMap({ row -> DriverDetailSeasonRow? in
            guard row.position != nil else { return nil }
            return row
        }).min(by: { lhs, rhs in
            if lhs.position == rhs.position { return lhs.points > rhs.points }
            return (lhs.position ?? Int.max) < (rhs.position ?? Int.max)
        }) {
            highlights.append(.init(
                id: "best-season-\(best.year)",
                year: best.year,
                title: "最佳年度排名 \(best.positionLabel)",
                subtitle: "\(best.teamName) · \(best.pointsLabel)",
                systemImage: "chart.line.uptrend.xyaxis"
            ))
        }

        if career.championships > 0 {
            highlights.append(.init(
                id: "titles-\(career.championships)",
                year: seasonRows.first?.year ?? currentSeasonArchive?.year ?? 0,
                title: "世界冠军 \(career.championships) 次",
                subtitle: "\(career.wins) 胜 · \(career.podiums) 次领奖台",
                systemImage: "crown.fill"
            ))
        } else if driver.rank <= 3 {
            highlights.append(.init(
                id: "current-top-three",
                year: currentSeasonArchive?.year ?? seasonRows.first?.year ?? 0,
                title: "当前处于争冠集团",
                subtitle: "\(TeamName.localized(team)) · P\(driver.rank)",
                systemImage: "scope"
            ))
        }

        return Array(uniqueHighlights(highlights).prefix(5))
    }

    static func makeTeamContext(
        driver: Driver,
        team: Team,
        teammate: Driver?,
        teamDrivers: [Driver]
    ) -> DriverDetailTeamContext {
        let sortedDrivers = teamDrivers.sorted { lhs, rhs in
            if lhs.points == rhs.points { return lhs.rank < rhs.rank }
            return lhs.points > rhs.points
        }
        let teamIndex = sortedDrivers.firstIndex(where: { $0.id == driver.id }).map { $0 + 1 }
        let ratio = team.points > 0 ? Double(driver.points) / Double(team.points) : 0

        return DriverDetailTeamContext(
            teamName: TeamName.localized(team),
            teammateName: teammate?.name,
            roleLabel: teamIndex.map { "队内第 \($0)" } ?? "队内车手",
            contributionRatio: ratio,
            contributionLabel: PercentFormatter.label(ratio),
            teamPointsLabel: "\(team.points) 分"
        )
    }

    static func firstRaceResult(
        in seasonRows: [DriverDetailSeasonRow],
        repository: PitlineRepositoryProtocol,
        driverId: String,
        matching predicate: (ArchiveRaceResult) -> Bool
    ) -> ArchiveRaceResult? {
        let ascendingYears = seasonRows.map(\.year).sorted()
        for year in ascendingYears {
            guard let season = repository.driverSeason(driverId: driverId, year: year) else { continue }
            if let result = season.raceResults.sorted(by: { $0.round < $1.round }).first(where: predicate) {
                return result
            }
        }
        return nil
    }

    static func teamNames(from stints: [ArchiveDriverTeamStint], fallback: String) -> String {
        let names = stints
            .map { TeamName.localized(id: $0.teamId, name: $0.teamName) }
            .removingAdjacentDuplicates()
        if names.isEmpty { return fallback }
        return names.joined(separator: " / ")
    }

    static func primaryTeam(
        from stints: [ArchiveDriverTeamStint],
        repository: PitlineRepositoryProtocol
    ) -> Team? {
        for stint in stints {
            if let team = repository.findTeam(stint.teamId) {
                return team
            }
        }
        return nil
    }

    static func uniqueHighlights(_ highlights: [DriverDetailHighlight]) -> [DriverDetailHighlight] {
        var seen = Set<String>()
        return highlights.filter { highlight in
            let key = "\(highlight.title)-\(highlight.subtitle)"
            guard !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
    }

    static func cleaned(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != "-", trimmed != "—" else { return nil }
        return trimmed
    }

    static func driverNumberLabel(_ number: String) -> String? {
        guard let value = cleaned(number), value != "0" else { return nil }
        return "#\(value)"
    }
}

private extension ArchiveDriverStanding {
    init(driver: Driver) {
        self.init(
            position: driver.rank,
            points: Double(driver.points),
            wins: driver.wins,
            podiums: driver.podiums,
            poles: driver.poles,
            fastestLaps: 0,
            dnfs: driver.dnfs
        )
    }
}

private enum PointsFormatter {
    static func label(_ points: Double) -> String {
        let rounded = points.rounded()
        if abs(points - rounded) < 0.001 {
            return "\(Int(rounded)) 分"
        }
        return String(format: "%.1f 分", points)
    }
}

private enum PercentFormatter {
    static func label(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

private enum DriverBirthDate {
    static func displayLabel(from value: String?) -> String? {
        guard let components = dateComponents(from: value),
              let year = components.year,
              let month = components.month,
              let day = components.day else {
            return nil
        }
        return String(format: "%04d.%02d.%02d", year, month, day)
    }

    static func ageLabel(from value: String?, referenceDate: Date = Date()) -> String? {
        guard let components = dateComponents(from: value),
              let birthDate = calendar.date(from: components),
              let years = calendar.dateComponents([.year], from: birthDate, to: referenceDate).year,
              years >= 0 else {
            return nil
        }
        return "\(years) 岁"
    }

    private static func dateComponents(from value: String?) -> DateComponents? {
        guard let value else { return nil }
        let parts = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "-")
            .compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return DateComponents(calendar: calendar, year: parts[0], month: parts[1], day: parts[2])
    }

    private static let calendar = Calendar(identifier: .gregorian)
}

private enum CountryName {
    static func localized(_ code: String) -> String {
        let normalized = code.uppercased()
        return names[normalized] ?? code
    }

    private static let names: [String: String] = [
        "ARG": "阿根廷",
        "AUS": "澳大利亚",
        "AUT": "奥地利",
        "BRA": "巴西",
        "CAN": "加拿大",
        "CHN": "中国",
        "ESP": "西班牙",
        "FIN": "芬兰",
        "FRA": "法国",
        "GBR": "英国",
        "GER": "德国",
        "ITA": "意大利",
        "JPN": "日本",
        "MEX": "墨西哥",
        "MON": "摩纳哥",
        "MCO": "摩纳哥",
        "NED": "荷兰",
        "NZL": "新西兰",
        "THA": "泰国",
        "USA": "美国"
    ]
}

private enum RaceName {
    static func localized(_ name: String) -> String {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return names[normalized.lowercased()] ?? normalized
    }

    private static let names: [String: String] = [
        "australia": "澳大利亚大奖赛",
        "austria": "奥地利大奖赛",
        "belgium": "比利时大奖赛",
        "brazil": "巴西大奖赛",
        "canada": "加拿大大奖赛",
        "france": "法国大奖赛",
        "japan": "日本大奖赛",
        "south africa": "南非大奖赛",
        "spain": "西班牙大奖赛",
        "united states": "美国大奖赛"
    ]
}

private enum TeamName {
    static func localized(_ team: Team) -> String {
        localized(id: team.id, name: team.name)
    }

    static func localized(id: String, name: String) -> String {
        if let value = names[id] { return value }
        if let value = names[name.lowercased()] { return value }
        return name
    }

    private static let names: [String: String] = [
        "alpine": "阿尔派",
        "aston-martin": "阿斯顿·马丁",
        "audi": "奥迪",
        "cadillac": "凯迪拉克",
        "ferrari": "法拉利",
        "haas": "哈斯",
        "mclaren": "迈凯伦",
        "mercedes": "梅赛德斯",
        "racing-bulls": "小红牛",
        "red-bull": "红牛",
        "red-bull-racing": "红牛",
        "sauber": "索伯",
        "williams": "威廉姆斯",
        "racing bulls": "小红牛",
        "red bull racing": "红牛"
    ]
}

private extension Array where Element: Equatable {
    func removingAdjacentDuplicates() -> [Element] {
        reduce(into: []) { result, element in
            if result.last != element {
                result.append(element)
            }
        }
    }
}
