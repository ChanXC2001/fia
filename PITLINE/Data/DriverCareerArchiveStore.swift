import Foundation

struct DriverCareerArchiveStore {
    private struct Archive: Decodable {
        var schemaVersion: Int
        var drivers: [Record]
    }

    private struct Record: Decodable {
        var driverId: String
        var aliases: [String]
        var championshipYears: [Int]
        var firstRace: FirstRace?
        var seasons: [Season]
    }

    private struct FirstRace: Decodable, Hashable {
        var year: Int
        var round: Int
        var raceName: String
        var raceId: String
    }

    private struct Season: Decodable {
        var year: Int
        var teamName: String
        var position: Int?
        var points: Double
        var starts: Int
        var wins: Int
        var podiums: Int
        var poles: Int
        var fastestLaps: Int
        var dnfs: Int
    }

    private let recordsByDriverId: [String: Record]

    init?(url: URL?) {
        guard let url else { return nil }
        do {
            let data = try Data(contentsOf: url)
            let archive = try JSONDecoder().decode(Archive.self, from: data)
            guard archive.schemaVersion == 1 else { return nil }
            var records: [String: Record] = [:]
            for record in archive.drivers {
                records[record.driverId] = record
                for alias in record.aliases {
                    records[alias] = record
                }
            }
            self.recordsByDriverId = records
        } catch {
            return nil
        }
    }

    func driverCareer(driver: Driver) -> ArchiveDriverCareer? {
        guard let record = recordsByDriverId[driver.id] else { return nil }
        return ArchiveDriverCareer(
            driverId: driver.id,
            driverName: driver.name,
            code: driver.code,
            nationality: driver.nationality,
            firstRace: record.firstRace.map {
                ArchiveDriverFirstRace(
                    year: $0.year,
                    round: $0.round,
                    raceName: $0.raceName,
                    raceId: $0.raceId
                )
            },
            seasons: record.seasons.map { season in
                ArchiveDriverCareerSeason(
                    year: season.year,
                    standing: ArchiveDriverStanding(
                        position: season.position ?? 0,
                        points: season.points,
                        wins: season.wins,
                        podiums: season.podiums,
                        poles: season.poles,
                        fastestLaps: season.fastestLaps,
                        dnfs: season.dnfs
                    ),
                    teamStints: [
                        ArchiveDriverTeamStint(
                            driverId: driver.id,
                            driverName: driver.name,
                            teamId: Self.teamId(for: season.teamName),
                            teamName: season.teamName,
                            year: season.year,
                            roundStart: nil,
                            roundEnd: nil,
                            role: "driver",
                            carNumber: driver.number
                        )
                    ],
                    raceStarts: season.starts
                )
            }
        )
    }

    private static func teamId(for teamName: String) -> String {
        let normalized = teamName.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let lowercased = normalized.lowercased()
        let primaryName = lowercased
            .split(separator: "·", maxSplits: 1)
            .first
            .map(String.init) ?? lowercased
        let mappings: [(String, String)] = [
            ("迈凯伦", "mclaren"),
            ("mclaren", "mclaren"),
            ("威廉姆斯", "williams"),
            ("williams", "williams"),
            ("红牛", "red-bull"),
            ("red bull", "red-bull"),
            ("阿斯顿", "aston-martin"),
            ("aston martin", "aston-martin"),
            ("阿尔派", "alpine"),
            ("alpine", "alpine"),
            ("renault", "alpine"),
            ("索伯", "sauber"),
            ("sauber", "sauber"),
            ("哈斯", "haas"),
            ("haas", "haas"),
            ("小红牛", "racing-bulls"),
            ("racing bulls", "racing-bulls"),
            ("toro rosso", "racing-bulls"),
            ("alphatauri", "racing-bulls"),
            ("minardi", "racing-bulls"),
            ("法拉利", "ferrari"),
            ("ferrari", "ferrari"),
            ("梅赛德斯", "mercedes"),
            ("mercedes", "mercedes")
        ]
        return mappings.first {
            primaryName.contains($0.0) || teamName.contains($0.0)
        }?.1 ?? ""
    }
}
