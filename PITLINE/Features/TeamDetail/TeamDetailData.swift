import Foundation

struct TeamDetailData: Hashable {
    var season: Season
    var team: Team
    var displayName: String
    var countryName: String
    var profile: TeamDetailTeamProfile
    var currentStanding: ArchiveConstructorStanding
    var currentSeason: TeamDetailSeasonSnapshot
    var seasonComparison: TeamDetailSeasonComparison?
    var career: TeamDetailCareerSummary
    var seasonRows: [TeamDetailSeasonRow]
    var pointsTrend: [TeamDetailTrendItem]
    var history: TeamDetailHistoryTrajectory
    var roster: [TeamDetailDriverRow]
    var dataCoverage: TeamDetailDataCoverage
    var identityRows: [TeamDetailIdentityRow]
    var relatedEntries: [TeamDetailRelatedEntry]

    static func make(teamId: String, repository: PitlineRepositoryProtocol, season: Season) -> TeamDetailData? {
        guard let team = repository.findTeam(teamId) else { return nil }

        let currentArchive = repository.teamSeason(teamId: teamId, year: season.year)
        let currentStanding = currentArchive?.standing ?? ArchiveConstructorStanding(team: team)
        let seasonRows = makeSeasonRows(
            team: team,
            currentSeason: season,
            currentStanding: currentStanding,
            repository: repository
        )
        let currentSeason = makeCurrentSeasonSnapshot(
            season: season,
            team: team,
            standing: currentStanding,
            archiveSeason: currentArchive
        )
        let seasonComparison = makeSeasonComparison(
            team: team,
            standing: currentStanding,
            snapshot: repository.snapshot()
        )
        let drivers = repository.driversByTeam(team.id)
        let roster = makeRoster(team: team, drivers: drivers)
        let profile = TeamDetailTeamProfile.make(team: team, archiveSeason: currentArchive)
        let dataCoverage = TeamDetailDataCoverage.make(from: seasonRows)
        let career = makeCareerSummary(
            team: team,
            seasons: seasonRows,
            currentSeason: season,
            currentStanding: currentStanding,
            profile: profile
        )
        let history = makeHistoryTrajectory(
            seasons: seasonRows,
            currentSeason: season,
            career: career,
            dataCoverage: dataCoverage
        )

        return TeamDetailData(
            season: season,
            team: team,
            displayName: TeamDetailTeamName.localized(team),
            countryName: profile.countryName,
            profile: profile,
            currentStanding: currentStanding,
            currentSeason: currentSeason,
            seasonComparison: seasonComparison,
            career: career,
            seasonRows: seasonRows,
            pointsTrend: seasonRows.map { TeamDetailTrendItem(season: $0) },
            history: history,
            roster: roster,
            dataCoverage: dataCoverage,
            identityRows: makeIdentityRows(team: team, profile: profile, roster: roster, dataCoverage: dataCoverage),
            relatedEntries: TeamDetailRelatedEntry.defaults(seasonYear: season.year)
        )
    }
}

struct TeamDetailTeamProfile: Hashable {
    var fullName: String
    var countryName: String
    var countryFootnote: String?
    var baseLocation: String?
    var teamPrincipal: String?
    var technicalChief: String?
    var chassisName: String?
    var engineName: String?
    var firstTeamEntry: Int?
    var officialProfileUrl: String?
    var wikipediaUrl: String?
    var sourceFootnote: String
}

struct TeamDetailSeasonSnapshot: Hashable {
    var year: Int
    var positionLabel: String
    var pointsLabel: String
    var raceCountLabel: String
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
    var recent: [String]
}

struct TeamDetailSeasonComparison: Hashable {
    var rivalName: String
    var rivalCode: String
    var rivalPositionLabel: String
    var rivalPointsLabel: String
    var gapLabel: String
    var gapPointsLabel: String
    var currentPoints: Double
    var rivalPoints: Double
    var isLeading: Bool
}

struct TeamDetailCareerSummary: Hashable {
    var seasons: Int
    var points: Double
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
    var championships: Int
    var bestFinish: Int?
    var firstEntryYear: Int?

    var bestFinishLabel: String {
        guard let bestFinish else { return "-" }
        return "P\(bestFinish)"
    }

    var firstEntryLabel: String {
        guard let firstEntryYear else { return "-" }
        return "\(firstEntryYear)"
    }
}

struct TeamDetailDataCoverage: Hashable {
    var yearRangeLabel: String
    var seasonCountLabel: String

    static func make(from rows: [TeamDetailSeasonRow]) -> TeamDetailDataCoverage {
        let years = rows.map(\.year)
        guard let minYear = years.min(), let maxYear = years.max() else {
            return TeamDetailDataCoverage(yearRangeLabel: "-", seasonCountLabel: "0 个赛季")
        }

        let range = minYear == maxYear ? "\(maxYear)" : "\(minYear)-\(maxYear)"
        return TeamDetailDataCoverage(yearRangeLabel: range, seasonCountLabel: "\(rows.count) 个赛季")
    }
}

struct TeamDetailSeasonRow: Identifiable, Hashable {
    var id: Int { year }
    var year: Int
    var entrantName: String?
    var position: Int?
    var positionLabel: String
    var points: Double
    var pointsLabel: String
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
    var driverNames: [String]
    var chassisName: String?
    var engineName: String?
}

struct TeamDetailTrendItem: Identifiable, Hashable {
    var id: Int { year }
    var year: Int
    var points: Double
    var pointsLabel: String
    var positionLabel: String

    init(season: TeamDetailSeasonRow) {
        self.year = season.year
        self.points = season.points
        self.pointsLabel = season.pointsLabel
        self.positionLabel = season.positionLabel
    }
}

struct TeamDetailHistoryTrajectory: Hashable {
    var title: String
    var subtitle: String
    var currentSeasonNote: String?
    var eras: [TeamDetailHistoryEra]
    var keySeasons: [TeamDetailKeySeason]
    var recentRows: [TeamDetailSeasonRow]
    var trendItems: [TeamDetailTrendItem]
}

struct TeamDetailHistoryEra: Identifiable, Hashable {
    var id: String { "\(kind.rawValue)-\(startYear)-\(endYear)" }
    var kind: TeamDetailHistoryEraKind
    var title: String
    var yearRangeLabel: String
    var subtitle: String
    var startYear: Int
    var endYear: Int
}

enum TeamDetailHistoryEraKind: String, Hashable {
    case foundation
    case dynasty
    case contender
    case rebuild
    case current
}

struct TeamDetailKeySeason: Identifiable, Hashable {
    var id: String { "\(year)-\(title)" }
    var year: Int
    var title: String
    var subtitle: String
    var positionLabel: String
    var pointsLabel: String
    var isChampion: Bool
    var isCurrentSeason: Bool
}

struct TeamDetailDriverRow: Identifiable, Hashable {
    var id: String { driver.id }
    var driver: Driver
    var name: String
    var code: String
    var rankLabel: String
    var pointsLabel: String
    var contributionRatio: Double
    var contributionLabel: String
}

struct TeamDetailIdentityRow: Identifiable, Hashable {
    var id: String { title }
    var title: String
    var value: String
    var footnote: String?
    var systemImage: String
}

struct TeamDetailRelatedEntry: Identifiable, Hashable {
    enum Kind: Hashable {
        case schedule
        case season
    }

    var id: Kind { kind }
    var kind: Kind
    var title: String
    var subtitle: String
    var systemImage: String

    static func defaults(seasonYear: Int) -> [TeamDetailRelatedEntry] {
        [
            .init(kind: .schedule, title: "赛程结果", subtitle: "分站与赛果", systemImage: "calendar"),
            .init(kind: .season, title: "历史赛季", subtitle: "\(seasonYear) 赛季总览", systemImage: "clock.arrow.circlepath")
        ]
    }
}

private extension TeamDetailData {
    static func makeSeasonRows(
        team: Team,
        currentSeason: Season,
        currentStanding: ArchiveConstructorStanding,
        repository: PitlineRepositoryProtocol
    ) -> [TeamDetailSeasonRow] {
        let years = candidateYears(upTo: currentSeason.year)
        var rows: [TeamDetailSeasonRow] = years.compactMap { year in
            guard let archive = repository.teamSeason(teamId: team.id, year: year),
                  archive.hasSeasonData else {
                return nil
            }
            let standing = archive.standing
            let position = standing.flatMap { $0.position > 0 ? $0.position : nil }
            return TeamDetailSeasonRow(
                year: year,
                entrantName: firstNonEmpty(archive.entrantName, archive.teamName),
                position: position,
                positionLabel: position.map { "P\($0)" } ?? "-",
                points: standing?.points ?? 0,
                pointsLabel: TeamDetailPointsFormatter.label(standing?.points ?? 0),
                wins: standing?.wins ?? 0,
                podiums: standing?.podiums ?? 0,
                poles: standing?.poles ?? 0,
                fastestLaps: standing?.fastestLaps ?? 0,
                dnfs: standing?.dnfs ?? 0,
                driverNames: archive.driverStints
                    .map(\.driverName)
                    .removingAdjacentDuplicates(),
                chassisName: archive.chassisName,
                engineName: archive.engineName
            )
        }

        if rows.isEmpty {
            rows.append(
                TeamDetailSeasonRow(
                    year: currentSeason.year,
                    entrantName: firstNonEmpty(team.fullName, team.name),
                    position: currentStanding.position,
                    positionLabel: "P\(currentStanding.position)",
                    points: currentStanding.points,
                    pointsLabel: TeamDetailPointsFormatter.label(currentStanding.points),
                    wins: currentStanding.wins,
                    podiums: currentStanding.podiums,
                    poles: currentStanding.poles,
                    fastestLaps: currentStanding.fastestLaps,
                    dnfs: currentStanding.dnfs,
                    driverNames: [],
                    chassisName: team.chassisName,
                    engineName: team.engineName
                )
            )
        }

        return rows.sorted { $0.year > $1.year }
    }

    static func candidateYears(upTo currentYear: Int) -> [Int] {
        let discovered = LocalRepository.discoverAvailableSeasons()
            .filter { $0 <= currentYear }
            .sorted(by: >)
        if !discovered.isEmpty { return discovered }
        return Array(max(2000, currentYear - 9)...currentYear).sorted(by: >)
    }

    static func makeCurrentSeasonSnapshot(
        season: Season,
        team: Team,
        standing: ArchiveConstructorStanding,
        archiveSeason: ArchiveTeamSeason?
    ) -> TeamDetailSeasonSnapshot {
        let raceCount = archiveSeason?.raceResults.map(\.round).uniqueCount ?? season.completedRounds
        return TeamDetailSeasonSnapshot(
            year: season.year,
            positionLabel: "P\(standing.position)",
            pointsLabel: TeamDetailPointsFormatter.label(standing.points),
            raceCountLabel: "\(raceCount) 场",
            wins: standing.wins,
            podiums: standing.podiums,
            poles: standing.poles,
            fastestLaps: standing.fastestLaps,
            dnfs: standing.dnfs,
            recent: team.recent
        )
    }

    static func makeSeasonComparison(
        team: Team,
        standing: ArchiveConstructorStanding,
        snapshot: PitlineSnapshot
    ) -> TeamDetailSeasonComparison? {
        let teams = snapshot.teams
            .filter { $0.id != team.id }
            .sorted { $0.rank < $1.rank }
        let rival = standing.position == 1
            ? teams.first
            : teams.first(where: { $0.rank == 1 }) ?? teams.first
        guard let rival else { return nil }

        let gap = standing.points - Double(rival.points)
        let absoluteGap = abs(gap)
        let gapLabel: String
        if standing.position == 1 {
            gapLabel = "领先 \(rival.rank > 0 ? "P\(rival.rank)" : rival.code) \(TeamDetailDisplay.points(absoluteGap)) 分"
        } else {
            gapLabel = "落后 \(rival.rank > 0 ? "P\(rival.rank)" : rival.code) \(TeamDetailDisplay.points(absoluteGap)) 分"
        }

        return TeamDetailSeasonComparison(
            rivalName: TeamDetailTeamName.localized(rival),
            rivalCode: rival.code,
            rivalPositionLabel: rival.rank > 0 ? "P\(rival.rank)" : "-",
            rivalPointsLabel: TeamDetailPointsFormatter.label(Double(rival.points)),
            gapLabel: gapLabel,
            gapPointsLabel: "\(TeamDetailDisplay.points(absoluteGap)) 分",
            currentPoints: standing.points,
            rivalPoints: Double(rival.points),
            isLeading: standing.position == 1
        )
    }

    static func makeCareerSummary(
        team: Team,
        seasons: [TeamDetailSeasonRow],
        currentSeason: Season,
        currentStanding: ArchiveConstructorStanding,
        profile: TeamDetailTeamProfile
    ) -> TeamDetailCareerSummary {
        let isCurrentSeasonComplete = currentSeason.completedRounds >= currentSeason.totalRounds || currentSeason.phase != "赛季进行中"
        let completedRows = isCurrentSeasonComplete
            ? seasons
            : seasons.filter { $0.year != currentSeason.year }

        return TeamDetailCareerSummary(
            seasons: seasons.count,
            points: seasons.reduce(0) { $0 + $1.points },
            wins: seasons.reduce(0) { $0 + $1.wins },
            podiums: seasons.reduce(0) { $0 + $1.podiums },
            poles: seasons.reduce(0) { $0 + $1.poles },
            fastestLaps: seasons.reduce(0) { $0 + $1.fastestLaps },
            dnfs: seasons.reduce(0) { $0 + $1.dnfs },
            championships: completedRows.filter { $0.position == 1 }.count,
            bestFinish: completedRows.compactMap(\.position).min() ?? currentStanding.position,
            firstEntryYear: profile.firstTeamEntry ?? team.firstTeamEntry ?? seasons.map(\.year).min()
        )
    }

    static func makeHistoryTrajectory(
        seasons: [TeamDetailSeasonRow],
        currentSeason: Season,
        career: TeamDetailCareerSummary,
        dataCoverage: TeamDetailDataCoverage
    ) -> TeamDetailHistoryTrajectory {
        let isCurrentSeasonComplete = currentSeason.completedRounds >= currentSeason.totalRounds || currentSeason.phase != "赛季进行中"
        let completedRows = isCurrentSeasonComplete
            ? seasons
            : seasons.filter { $0.year != currentSeason.year }
        let currentRow = seasons.first { $0.year == currentSeason.year }
        let eras = makeHistoryEras(
            completedRows: completedRows,
            currentRow: isCurrentSeasonComplete ? nil : currentRow
        )
        let title = career.championships > 0
            ? "\(career.championships) 次车队总冠军"
            : "队史最佳 \(career.bestFinishLabel)"
        let subtitle = makeHistorySubtitle(
            eras: eras,
            dataCoverage: dataCoverage
        )
        let currentSeasonNote = isCurrentSeasonComplete
            ? nil
            : currentRow.map { "\($0.year) 当前赛季进行中，暂列 \($0.positionLabel)" }

        return TeamDetailHistoryTrajectory(
            title: title,
            subtitle: subtitle,
            currentSeasonNote: currentSeasonNote,
            eras: eras,
            keySeasons: makeKeySeasons(
                completedRows: completedRows,
                currentRow: isCurrentSeasonComplete ? nil : currentRow
            ),
            recentRows: Array(seasons.prefix(5)),
            trendItems: seasons.prefix(8).map { TeamDetailTrendItem(season: $0) }
        )
    }

    static func makeHistoryEras(
        completedRows: [TeamDetailSeasonRow],
        currentRow: TeamDetailSeasonRow?
    ) -> [TeamDetailHistoryEra] {
        let ascending = completedRows.sorted { $0.year < $1.year }
        var eras: [TeamDetailHistoryEra] = []

        if let dynasty = longestChampionshipStreak(in: ascending), dynasty.count >= 3 {
            let preDynasty = ascending.filter { $0.year < dynasty.startYear }
            if let era = makeEra(
                rows: preDynasty,
                kind: .foundation,
                title: "建队上升期",
                emptySubtitle: nil
            ) {
                eras.append(era)
            }

            if let era = makeEra(
                rows: dynasty.rows,
                kind: .dynasty,
                title: "王朝期",
                emptySubtitle: nil
            ) {
                eras.append(era)
            }

            let postDynasty = ascending.filter { $0.year > dynasty.endYear }
            if let era = makeEra(
                rows: postDynasty,
                kind: .rebuild,
                title: "规则调整期",
                emptySubtitle: nil
            ) {
                eras.append(era)
            }
        } else {
            eras.append(contentsOf: makeGroupedPerformanceEras(rows: ascending))
        }

        if let currentRow {
            eras.append(TeamDetailHistoryEra(
                kind: .current,
                title: "当前赛季",
                yearRangeLabel: "\(currentRow.year)",
                subtitle: "进行中 · \(currentRow.positionLabel) · \(currentRow.pointsLabel)",
                startYear: currentRow.year,
                endYear: currentRow.year
            ))
        }

        return eras
    }

    static func makeKeySeasons(
        completedRows: [TeamDetailSeasonRow],
        currentRow: TeamDetailSeasonRow?
    ) -> [TeamDetailKeySeason] {
        let ascending = completedRows.sorted { $0.year < $1.year }
        var keyed: [TeamDetailKeySeason] = []
        var usedYears = Set<Int>()

        func append(_ row: TeamDetailSeasonRow, title: String, isCurrent: Bool = false) {
            guard usedYears.insert(row.year).inserted else { return }
            keyed.append(TeamDetailKeySeason(
                year: row.year,
                title: title,
                subtitle: "\(row.positionLabel) · \(row.wins) 胜 · \(row.podiums) 次领奖台",
                positionLabel: row.positionLabel,
                pointsLabel: row.pointsLabel,
                isChampion: row.position == 1,
                isCurrentSeason: isCurrent
            ))
        }

        if let dynasty = longestChampionshipStreak(in: ascending), dynasty.count >= 3 {
            if let start = dynasty.rows.first {
                append(start, title: "王朝开始")
            }
            if let peak = dynasty.rows.max(by: { $0.points < $1.points }) {
                append(peak, title: "统治峰值")
            }
            if let end = dynasty.rows.last {
                append(end, title: "最后冠军年")
            }
            if let firstPostDynasty = ascending.first(where: { $0.year > dynasty.endYear }) {
                append(firstPostDynasty, title: "新规回落")
            }
        } else {
            if let first = ascending.first {
                append(first, title: "队史起点")
            }
            if let best = ascending.min(by: { ($0.position ?? Int.max) < ($1.position ?? Int.max) }) {
                append(best, title: best.position == 1 ? "冠军赛季" : "最佳排名")
            }
            if let peak = ascending.max(by: { $0.points < $1.points }) {
                append(peak, title: "积分峰值")
            }
        }

        if let currentRow {
            append(currentRow, title: "当前赛季", isCurrent: true)
        }

        return keyed.sorted { $0.year < $1.year }
    }

    static func makeGroupedPerformanceEras(rows: [TeamDetailSeasonRow]) -> [TeamDetailHistoryEra] {
        var grouped: [[TeamDetailSeasonRow]] = []
        for row in rows {
            guard var last = grouped.popLast() else {
                grouped.append([row])
                continue
            }
            if let lastKind = last.last.map({ classifyHistoryKind($0) }),
               lastKind == classifyHistoryKind(row) {
                last.append(row)
                grouped.append(last)
            } else {
                grouped.append(last)
                grouped.append([row])
            }
        }

        return grouped.compactMap { rows in
            guard let first = rows.first else { return nil }
            return makeEra(
                rows: rows,
                kind: classifyHistoryKind(first),
                title: title(for: classifyHistoryKind(first)),
                emptySubtitle: nil
            )
        }
    }

    static func makeEra(
        rows: [TeamDetailSeasonRow],
        kind: TeamDetailHistoryEraKind,
        title: String,
        emptySubtitle: String?
    ) -> TeamDetailHistoryEra? {
        guard let first = rows.first, let last = rows.last else {
            guard let emptySubtitle else { return nil }
            return TeamDetailHistoryEra(
                kind: kind,
                title: title,
                yearRangeLabel: "-",
                subtitle: emptySubtitle,
                startYear: 0,
                endYear: 0
            )
        }

        let bestPosition = rows.compactMap(\.position).min()
        let yearRange = first.year == last.year ? "\(first.year)" : "\(first.year)-\(last.year)"
        let subtitle: String
        if kind == .dynasty {
            subtitle = "连续 \(rows.count) 个赛季车队冠军"
        } else if let bestPosition {
            subtitle = "\(rows.count) 个赛季 · 最佳 P\(bestPosition)"
        } else {
            subtitle = "\(rows.count) 个赛季 · 排名待补全"
        }

        return TeamDetailHistoryEra(
            kind: kind,
            title: title,
            yearRangeLabel: yearRange,
            subtitle: subtitle,
            startYear: first.year,
            endYear: last.year
        )
    }

    static func makeHistorySubtitle(
        eras: [TeamDetailHistoryEra],
        dataCoverage: TeamDetailDataCoverage
    ) -> String {
        if let dynasty = eras.first(where: { $0.kind == .dynasty }) {
            return "\(dynasty.yearRangeLabel) \(dynasty.title) · 覆盖 \(dataCoverage.yearRangeLabel)"
        }
        return "覆盖 \(dataCoverage.yearRangeLabel) · \(dataCoverage.seasonCountLabel)"
    }

    static func classifyHistoryKind(_ row: TeamDetailSeasonRow) -> TeamDetailHistoryEraKind {
        guard let position = row.position else { return .rebuild }
        if position == 1 { return .dynasty }
        if position <= 3 { return .contender }
        return .rebuild
    }

    static func title(for kind: TeamDetailHistoryEraKind) -> String {
        switch kind {
        case .foundation:
            return "建队上升期"
        case .dynasty:
            return "王朝期"
        case .contender:
            return "争冠期"
        case .rebuild:
            return "调整期"
        case .current:
            return "当前赛季"
        }
    }

    static func longestChampionshipStreak(in rows: [TeamDetailSeasonRow]) -> (rows: [TeamDetailSeasonRow], startYear: Int, endYear: Int, count: Int)? {
        var best: [TeamDetailSeasonRow] = []
        var current: [TeamDetailSeasonRow] = []

        for row in rows {
            if row.position == 1 {
                if let previous = current.last, row.year != previous.year + 1 {
                    if current.count > best.count {
                        best = current
                    }
                    current = []
                }
                current.append(row)
            } else {
                if current.count > best.count {
                    best = current
                }
                current = []
            }
        }

        if current.count > best.count {
            best = current
        }

        guard let first = best.first, let last = best.last else { return nil }
        return (best, first.year, last.year, best.count)
    }

    static func makeRoster(team: Team, drivers: [Driver]) -> [TeamDetailDriverRow] {
        drivers
            .sorted { lhs, rhs in
                if lhs.rank == rhs.rank { return lhs.points > rhs.points }
                return lhs.rank < rhs.rank
            }
            .map { driver in
                let ratio = team.points > 0 ? Double(driver.points) / Double(team.points) : 0
                return TeamDetailDriverRow(
                    driver: driver,
                    name: driver.name,
                    code: driver.code,
                    rankLabel: "P\(driver.rank)",
                    pointsLabel: "\(driver.points) 分",
                    contributionRatio: ratio,
                    contributionLabel: TeamDetailPercentFormatter.label(ratio)
                )
            }
    }

    static func makeIdentityRows(
        team: Team,
        profile: TeamDetailTeamProfile,
        roster: [TeamDetailDriverRow],
        dataCoverage: TeamDetailDataCoverage
    ) -> [TeamDetailIdentityRow] {
        var rows: [TeamDetailIdentityRow] = []
        rows.append(.init(
            title: "官方全称",
            value: profile.fullName,
            footnote: team.code,
            systemImage: "text.badge.star"
        ))
        rows.append(.init(
            title: "注册国家",
            value: profile.countryName,
            footnote: profile.countryFootnote,
            systemImage: "flag.fill"
        ))
        if let base = profile.baseLocation {
            rows.append(.init(title: "总部基地", value: base, footnote: nil, systemImage: "building.2.fill"))
        }
        if let principal = profile.teamPrincipal {
            rows.append(.init(title: "车队负责人", value: principal, footnote: nil, systemImage: "person.crop.circle.badge.checkmark"))
        }
        if let technicalChief = profile.technicalChief {
            rows.append(.init(title: "技术负责人", value: technicalChief, footnote: nil, systemImage: "person.text.rectangle.fill"))
        }
        let car = [profile.chassisName, profile.engineName]
            .compactMap { $0 }
            .joined(separator: " · ")
        if !car.isEmpty {
            rows.append(.init(title: "赛车 / 动力单元", value: car, footnote: nil, systemImage: "wrench.and.screwdriver.fill"))
        }
        if !roster.isEmpty {
            rows.append(.init(
                title: "当前阵容",
                value: roster.map(\.name).joined(separator: " · "),
                footnote: roster.map(\.code).joined(separator: " / "),
                systemImage: "person.2.fill"
            ))
        }
        if let firstEntry = profile.firstTeamEntry {
            rows.append(.init(title: "首次参赛", value: "\(firstEntry)", footnote: "First Team Entry", systemImage: "flag.checkered"))
        }
        rows.append(.init(
            title: "队史覆盖",
            value: dataCoverage.yearRangeLabel,
            footnote: dataCoverage.seasonCountLabel,
            systemImage: "archivebox.fill"
        ))
        let sourceParts = [
            profile.officialProfileUrl.map { _ in "Formula 1 官方" },
            profile.wikipediaUrl.map { _ in "Wikipedia" }
        ].compactMap { $0 }
        if !sourceParts.isEmpty {
            rows.append(.init(
                title: "数据来源",
                value: sourceParts.joined(separator: " / "),
                footnote: profile.sourceFootnote,
                systemImage: "checkmark.seal.fill"
            ))
        }
        return rows
    }

    static func firstNonEmpty(_ values: String?...) -> String? {
        values.compactMap { value in
            let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed?.isEmpty == false ? trimmed : nil
        }.first
    }
}

extension TeamDetailTeamProfile {
    static func make(team: Team, archiveSeason: ArchiveTeamSeason?) -> TeamDetailTeamProfile {
        let official = TeamOfficialProfileCatalog.profile(for: team.id)
        let countryRaw = TeamDetailData.firstNonEmpty(team.country, official?.countryCode) ?? ""
        let officialProfileUrl = TeamDetailData.firstNonEmpty(team.profileUrl, official?.profileUrl)
        let wikipediaUrl = TeamDetailData.firstNonEmpty(team.wikipediaUrl, official?.wikipediaUrl)

        return TeamDetailTeamProfile(
            fullName: TeamDetailData.firstNonEmpty(team.fullName, archiveSeason?.entrantName, official?.fullName, team.name) ?? team.name,
            countryName: TeamDetailCountryName.localized(countryRaw),
            countryFootnote: TeamDetailData.firstNonEmpty(official?.countryCode, countryRaw),
            baseLocation: TeamDetailData.firstNonEmpty(team.baseLocation, official?.baseLocation),
            teamPrincipal: TeamDetailData.firstNonEmpty(team.teamPrincipal, archiveSeason?.teamPrincipal, official?.teamPrincipal),
            technicalChief: TeamDetailData.firstNonEmpty(team.technicalChief, archiveSeason?.technicalChief, official?.technicalChief),
            chassisName: TeamDetailData.firstNonEmpty(team.chassisName, archiveSeason?.chassisName, official?.chassisName),
            engineName: TeamDetailData.firstNonEmpty(team.engineName, archiveSeason?.engineName, official?.engineName),
            firstTeamEntry: team.firstTeamEntry ?? official?.firstTeamEntry,
            officialProfileUrl: officialProfileUrl,
            wikipediaUrl: wikipediaUrl,
            sourceFootnote: "本地 SQLite 优先"
        )
    }
}

private extension ArchiveConstructorStanding {
    init(team: Team) {
        self.init(
            position: team.rank,
            points: Double(team.points),
            wins: team.wins,
            podiums: team.podiums,
            poles: 0,
            fastestLaps: 0,
            dnfs: 0
        )
    }
}

private extension ArchiveTeamSeason {
    var hasSeasonData: Bool {
        standing != nil || driverStints.isEmpty == false || raceResults.isEmpty == false
    }
}

private enum TeamDetailPointsFormatter {
    static func label(_ points: Double) -> String {
        let rounded = points.rounded()
        if abs(points - rounded) < 0.001 {
            return "\(Int(rounded)) 分"
        }
        return String(format: "%.1f 分", points)
    }
}

private enum TeamDetailDisplay {
    static func points(_ points: Double) -> String {
        let rounded = points.rounded()
        if abs(points - rounded) < 0.001 {
            return "\(Int(rounded))"
        }
        return String(format: "%.1f", points)
    }
}

private enum TeamDetailPercentFormatter {
    static func label(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

private enum TeamDetailCountryName {
    static func localized(_ code: String) -> String {
        names[code.uppercased()] ?? code
    }

    private static let names: [String: String] = [
        "AT": "奥地利",
        "AUT": "奥地利",
        "CH": "瑞士",
        "DE": "德国",
        "FRA": "法国",
        "FR": "法国",
        "GB": "英国",
        "GBR": "英国",
        "GER": "德国",
        "IT": "意大利",
        "ITA": "意大利",
        "JP": "日本",
        "JPN": "日本",
        "NL": "荷兰",
        "NED": "荷兰",
        "SUI": "瑞士",
        "US": "美国",
        "USA": "美国"
    ]
}

private enum TeamDetailTeamName {
    static func localized(_ team: Team) -> String {
        names[team.id] ?? names[team.name.lowercased()] ?? team.name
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

private extension Array where Element == Int {
    var uniqueCount: Int {
        Set(self).count
    }
}
