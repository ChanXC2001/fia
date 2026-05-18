import Foundation

struct ArchiveDriverCareer: Hashable, Sendable {
    var driverId: String
    var driverName: String
    var code: String
    var nationality: String
    var firstRace: ArchiveDriverFirstRace?
    var seasons: [ArchiveDriverCareerSeason]
}

struct ArchiveDriverFirstRace: Hashable, Sendable {
    var year: Int
    var round: Int
    var raceName: String
    var raceId: String
}

struct ArchiveDriverCareerSeason: Hashable, Sendable {
    var year: Int
    var standing: ArchiveDriverStanding?
    var teamStints: [ArchiveDriverTeamStint]
    var raceStarts: Int
}

struct ArchiveDriverSeason: Hashable, Sendable {
    var year: Int
    var driverId: String
    var driverName: String
    var code: String
    var standing: ArchiveDriverStanding?
    var teamStints: [ArchiveDriverTeamStint]
    var raceResults: [ArchiveRaceResult]
    var qualifyingResults: [ArchiveQualifyingResult]
    var sprintResults: [ArchiveSprintResult]
}

struct ArchiveTeamSeason: Hashable, Sendable {
    var year: Int
    var teamId: String
    var teamName: String
    var entrantName: String?
    var chassisName: String?
    var engineName: String?
    var teamPrincipal: String?
    var technicalChief: String?
    var standing: ArchiveConstructorStanding?
    var driverStints: [ArchiveDriverTeamStint]
    var raceResults: [ArchiveRaceResult]
}

struct ArchiveRaceClassification: Hashable, Sendable {
    var year: Int
    var raceId: String
    var rawRaceId: String
    var round: Int
    var raceName: String
    var circuitId: String
    var circuitName: String
    var results: [ArchiveRaceResult]
    var qualifying: [ArchiveQualifyingResult]
    var sprint: [ArchiveSprintResult]
}

struct ArchiveRaceSessionDetail: Hashable, Sendable {
    var year: Int
    var raceId: String
    var rawRaceId: String
    var raceName: String
    var round: Int
    var sessionId: String
    var sessionKey: String?
    var sessionType: String
    var sessionName: String
    var startAt: String?
    var endAt: String?
    var results: [ArchiveOpenF1SessionResult]
    var startingGrid: [ArchiveOpenF1StartingGridPosition]
    var pitStops: [ArchiveOpenF1PitStop]
    var overtakes: [ArchiveOpenF1Overtake]
    var raceControlEvents: [ArchiveOpenF1RaceControlEvent]
    var weatherSamples: [ArchiveOpenF1WeatherSample]
    var weatherSummary: ArchiveOpenF1WeatherSummary?
}

struct ArchiveOpenF1SessionResult: Identifiable, Hashable, Sendable {
    var id: String
    var driverNumber: Int
    var driverName: String?
    var teamName: String?
    var position: Int?
    var duration: String?
    var gapToLeader: String?
    var lapsCompleted: Int?
    var tyreCompound: String?
    var dnf: Bool
    var dns: Bool
    var dsq: Bool
}

struct ArchiveOpenF1StartingGridPosition: Identifiable, Hashable, Sendable {
    var id: String
    var driverNumber: Int
    var driverName: String?
    var teamName: String?
    var position: Int?
}

struct ArchiveOpenF1PitStop: Identifiable, Hashable, Sendable {
    var id: String
    var eventAt: String
    var driverNumber: Int
    var driverName: String?
    var teamName: String?
    var lapNumber: Int?
    var laneDuration: Double?
    var stopDuration: Double?
}

struct ArchiveOpenF1Overtake: Identifiable, Hashable, Sendable {
    var id: String
    var eventAt: String
    var overtakingDriverNumber: Int
    var overtakingDriverName: String?
    var overtakingTeamName: String?
    var overtakenDriverNumber: Int
    var overtakenDriverName: String?
    var overtakenTeamName: String?
    var position: Int?
}

struct ArchiveOpenF1RaceControlEvent: Identifiable, Hashable, Sendable {
    var id: String
    var eventAt: String
    var category: String?
    var message: String?
    var flag: String?
    var scope: String?
    var driverNumber: Int?
    var driverName: String?
    var lapNumber: Int?
    var sector: Int?
    var qualifyingPhase: String?
}

struct ArchiveOpenF1WeatherSample: Identifiable, Hashable, Sendable {
    var id: String
    var sampleAt: String
    var airTemperature: Double?
    var trackTemperature: Double?
    var humidity: Double?
    var pressure: Double?
    var rainfall: Bool
    var windDirection: Int?
    var windSpeed: Double?
}

struct ArchiveOpenF1WeatherSummary: Hashable, Sendable {
    var sampleCount: Int
    var firstSampleAt: String?
    var lastSampleAt: String?
    var airTemperatureMin: Double?
    var airTemperatureMax: Double?
    var airTemperatureAverage: Double?
    var trackTemperatureMin: Double?
    var trackTemperatureMax: Double?
    var trackTemperatureAverage: Double?
    var humidityAverage: Double?
    var pressureAverage: Double?
    var rainfallObserved: Bool
    var windSpeedAverage: Double?
}

struct ArchiveCircuitHistory: Hashable, Sendable {
    var circuitId: String
    var circuitName: String
    var city: String
    var country: String
    var races: [ArchiveCircuitRaceSummary]
}

struct ArchiveCircuitRaceSummary: Hashable, Sendable {
    var year: Int
    var round: Int
    var raceId: String
    var raceName: String
    var winnerDriverId: String?
    var winnerDriverName: String?
    var winnerTeamId: String?
    var winnerTeamName: String?
    var poleDriverId: String?
    var poleDriverName: String?
}

struct ArchiveDriverTeamStint: Hashable, Sendable {
    var driverId: String
    var driverName: String
    var teamId: String
    var teamName: String
    var year: Int
    var roundStart: Int?
    var roundEnd: Int?
    var role: String
    var carNumber: String?
}

struct ArchiveDriverStanding: Hashable, Sendable {
    var position: Int
    var points: Double
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
}

struct ArchiveConstructorStanding: Hashable, Sendable {
    var position: Int
    var points: Double
    var wins: Int
    var podiums: Int
    var poles: Int
    var fastestLaps: Int
    var dnfs: Int
}

struct ArchiveRaceResult: Identifiable, Hashable, Sendable {
    var id: String
    var year: Int
    var round: Int
    var raceId: String
    var rawRaceId: String
    var raceName: String
    var circuitId: String
    var circuitName: String
    var driverId: String
    var driverName: String
    var teamId: String
    var teamName: String
    var classifiedPosition: Int?
    var gridPosition: Int?
    var points: Double
    var lapsCompleted: Int?
    var status: String?
    var timeOrGap: String?
    var fastestLapRank: Int?
    var fastestLapTime: String?

    var positionLabel: String {
        if let classifiedPosition { return "P\(classifiedPosition)" }
        return status ?? "NC"
    }
}

struct ArchiveQualifyingResult: Identifiable, Hashable, Sendable {
    var id: String
    var year: Int
    var round: Int
    var raceId: String
    var rawRaceId: String
    var raceName: String
    var driverId: String
    var driverName: String
    var teamId: String
    var teamName: String
    var position: Int?
    var q1: String?
    var q2: String?
    var q3: String?
}

struct ArchiveSprintResult: Identifiable, Hashable, Sendable {
    var id: String
    var year: Int
    var round: Int
    var raceId: String
    var rawRaceId: String
    var raceName: String
    var driverId: String
    var driverName: String
    var teamId: String
    var teamName: String
    var position: Int?
    var points: Double
    var lapsCompleted: Int?
    var status: String?
    var timeOrGap: String?
}
