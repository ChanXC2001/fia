import Foundation

struct PicksPredictionData: Hashable {
    var race: Race
    var seasonYear: Int
    var sessions: [PicksSessionContext]
    var drivers: [PicksDriverChoice]
    var driverReference: [PicksDriverReferenceRow]
    var teamReference: [PicksTeamReferenceRow]
    var recentRacePodiums: [PicksRacePodiumReferenceRow]
    var circuitReference: [PicksCircuitReferenceRow]
    var communityPlaceholder: [PicksCommunityPlaceholderRow]

    @MainActor
    static func make(
        race: Race,
        snapshot: PitlineSnapshot,
        repository: PitlineRepositoryProtocol
    ) -> PicksPredictionData {
        let sessionByKind = Dictionary(
            race.sessions.compactMap { session -> (PicksSessionKind, Session)? in
                guard let kind = PicksSessionKind.kind(for: session) else { return nil }
                return (kind, session)
            },
            uniquingKeysWith: { first, _ in first }
        )
        let sessionContexts = PicksSessionKind.weekendKinds(for: race)
            .map { kind in
                PicksSessionContext(kind: kind, session: sessionByKind[kind], race: race)
            }
        let teamsById = Dictionary(uniqueKeysWithValues: snapshot.teams.map { ($0.id, $0) })
        let orderedDrivers = snapshot.drivers.sorted { lhs, rhs in
            if lhs.rank == rhs.rank { return lhs.code < rhs.code }
            return lhs.rank < rhs.rank
        }
        let driverChoices = orderedDrivers.map { driver in
            PicksDriverChoice(driver: driver, team: teamsById[driver.teamId])
        }

        return PicksPredictionData(
            race: race,
            seasonYear: snapshot.season.year,
            sessions: sessionContexts,
            drivers: driverChoices,
            driverReference: orderedDrivers.prefix(5).map { driver in
                PicksDriverReferenceRow(driver: driver, team: teamsById[driver.teamId])
            },
            teamReference: snapshot.teams
                .sorted { lhs, rhs in
                    if lhs.rank == rhs.rank { return lhs.name < rhs.name }
                    return lhs.rank < rhs.rank
                }
                .prefix(5)
                .map(PicksTeamReferenceRow.init(team:)),
            recentRacePodiums: makeRecentRacePodiums(
                race: race,
                snapshot: snapshot,
                repository: repository,
                driversById: Dictionary(uniqueKeysWithValues: snapshot.drivers.map { ($0.id, $0) })
            ),
            circuitReference: makeCircuitReference(
                race: race,
                seasonYear: snapshot.season.year,
                repository: repository
            ),
            communityPlaceholder: makeCommunityPlaceholder(drivers: Array(orderedDrivers.prefix(5)))
        )
    }

    @MainActor
    private static func makeRecentRacePodiums(
        race: Race,
        snapshot: PitlineSnapshot,
        repository: PitlineRepositoryProtocol,
        driversById: [String: Driver]
    ) -> [PicksRacePodiumReferenceRow] {
        snapshot.races
            .filter { $0.round < race.round }
            .sorted { lhs, rhs in
                if lhs.round == rhs.round { return lhs.id > rhs.id }
                return lhs.round > rhs.round
            }
            .compactMap { previousRace in
                podiumRow(
                    id: "\(snapshot.season.year)-\(previousRace.id)",
                    title: previousRace.name,
                    meta: shortDateLabel(for: previousRace),
                    year: snapshot.season.year,
                    raceId: previousRace.id,
                    repository: repository,
                    driversById: driversById
                )
            }
            .prefix(3)
            .map { $0 }
    }

    @MainActor
    private static func makeCircuitReference(
        race: Race,
        seasonYear: Int,
        repository: PitlineRepositoryProtocol
    ) -> [PicksCircuitReferenceRow] {
        guard let circuitId = race.circuitId,
              let history = repository.circuitHistory(circuitId: circuitId) else {
            return []
        }
        return history.races
            .filter { $0.year < seasonYear }
            .sorted { lhs, rhs in
                if lhs.year == rhs.year { return lhs.round > rhs.round }
                return lhs.year > rhs.year
            }
            .compactMap { summary in
                podiumRow(
                    id: "\(summary.year)-\(summary.raceId)",
                    title: "\(summary.year)",
                    meta: summary.raceName,
                    year: summary.year,
                    raceId: summary.raceId,
                    repository: repository,
                    driversById: [:]
                )
            }
            .prefix(3)
            .map { row in
                PicksCircuitReferenceRow(
                    id: row.id,
                    year: row.title,
                    raceName: row.meta,
                    podium: row.podium
                )
            }
    }

    @MainActor
    private static func podiumRow(
        id: String,
        title: String,
        meta: String,
        year: Int,
        raceId: String,
        repository: PitlineRepositoryProtocol,
        driversById: [String: Driver]
    ) -> PicksRacePodiumReferenceRow? {
        guard let classification = repository.raceClassification(year: year, raceId: raceId) else {
            return nil
        }
        let podium = classification.results
            .compactMap { result -> PicksReferencePodiumEntry? in
                guard let position = result.classifiedPosition,
                      let slot = PicksPodiumSlot(position: position),
                      position <= 3 else {
                    return nil
                }
                return PicksReferencePodiumEntry(
                    slot: slot,
                    driverCode: driverCode(for: result, driversById: driversById)
                )
            }
            .sorted { $0.slot.position < $1.slot.position }
        guard podium.count == 3 else { return nil }
        return PicksRacePodiumReferenceRow(id: id, title: title, meta: meta, podium: podium)
    }

    private static func driverCode(
        for result: ArchiveRaceResult,
        driversById: [String: Driver]
    ) -> String {
        if let driver = driversById[result.driverId] {
            return driver.code
        }
        let nameCode = codeFromDriverName(result.driverName)
        if !nameCode.isEmpty {
            return nameCode
        }
        let suffix = result.driverId
            .split(separator: "-")
            .last
            .map(String.init) ?? result.driverName
        return latinCode(from: suffix)
    }

    private static func codeFromDriverName(_ name: String) -> String {
        let parts = name
            .replacingOccurrences(of: ".", with: " ")
            .split(separator: " ")
            .map(String.init)
        guard let surname = parts.last else { return "" }
        return latinCode(from: surname)
    }

    private static func latinCode(from value: String) -> String {
        let letters = value.uppercased().unicodeScalars.filter { scalar in
            (65...90).contains(Int(scalar.value))
        }
        return String(String.UnicodeScalarView(letters.prefix(3)))
    }

    private static func shortDateLabel(for race: Race) -> String {
        guard let date = race.raceStartDate ?? race.weekendEndDate ?? race.weekendStartDate else {
            return race.dateRange
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "M/d"
        return formatter.string(from: date)
    }

    private static func makeCommunityPlaceholder(drivers: [Driver]) -> [PicksCommunityPlaceholderRow] {
        drivers.enumerated().map { index, driver in
            let top3 = max(18, 72 - index * 9)
            let p1 = max(6, 34 - index * 5)
            return PicksCommunityPlaceholderRow(
                id: driver.id,
                rank: index + 1,
                driverCode: driver.code,
                driverName: driver.name,
                top3Rate: top3,
                p1Rate: p1
            )
        }
    }
}

struct PicksDriverChoice: Identifiable, Hashable {
    var driver: Driver
    var team: Team?

    var id: String { driver.id }

    var teamName: String {
        team?.shortName ?? driver.teamId
    }
}

struct PicksDriverReferenceRow: Identifiable, Hashable {
    var driver: Driver
    var team: Team?

    var id: String { driver.id }

    var pointsLabel: String { "\(driver.points) 分" }
    var rankLabel: String { "排名 \(driver.rank)" }
    var recentLabel: String {
        let values = driver.recent.prefix(5).joined(separator: " ")
        return values.isEmpty ? "近期状态待补齐" : values
    }
}

struct PicksTeamReferenceRow: Identifiable, Hashable {
    var team: Team

    var id: String { team.id }
    var pointsLabel: String { "\(team.points) 分" }
    var rankLabel: String { "排名 \(team.rank)" }
}

struct PicksRacePodiumReferenceRow: Identifiable, Hashable {
    var id: String
    var title: String
    var meta: String
    var podium: [PicksReferencePodiumEntry]
}

struct PicksReferencePodiumEntry: Identifiable, Hashable {
    var slot: PicksPodiumSlot
    var driverCode: String

    var id: String { slot.rawValue }
}

struct PicksCircuitReferenceRow: Identifiable, Hashable {
    var id: String
    var year: String
    var raceName: String
    var podium: [PicksReferencePodiumEntry]
}

struct PicksCommunityPlaceholderRow: Identifiable, Hashable {
    var id: String
    var rank: Int
    var driverCode: String
    var driverName: String
    var top3Rate: Int
    var p1Rate: Int
}
