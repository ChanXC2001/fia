import Foundation

struct PitlineLiveAPIState: Codable, Hashable, Sendable {
    var schemaVersion: String
    var responseGeneratedAt: PitlineInstant
    var source: Source
    var race: RaceIdentity
    var clock: Clock
    var leader: DriverState?
    var topStandings: [DriverState]
    var latestEvent: Event?
    var recentEvents: [Event]?
    var weather: Weather?
    var capabilities: Capabilities

    var activitySummary: ActivitySummary {
        ActivitySummary(
            raceName: race.name,
            lapLabel: clock.lapLabel,
            leaderName: leader?.driverName ?? "--",
            flagLabel: clock.flagState?.displayLabel ?? "GREEN",
            latestEventText: latestEvent?.message,
            freshnessSeconds: clock.freshnessSeconds
        )
    }
}

extension PitlineLiveAPIState {
    struct Source: Codable, Hashable, Sendable {
        var kind: String
        var stateSchemaVersion: String
        var stateGeneratedAt: PitlineInstant?
        var stateAgeSeconds: Int?
        var stateFreshnessSeconds: Int?
        var stateLastMessageId: Int?
        var openF1Direct: Bool
    }

    struct RaceIdentity: Codable, Hashable, Sendable {
        var year: Int
        // Round is optional because the OpenF1 /v1/sessions endpoint does
        // not always carry a round number (only /v1/meetings does, and
        // only for completed meetings). Treating it as Optional lets the
        // post-race harvester ship a sensible state.json even when the
        // meetings table hasn't been backfilled yet.
        var round: Int? = nil
        var raceId: String
        var name: String
        var circuitId: String? = nil
        var sessionName: String
        var status: PitlineLiveRaceStatus
    }

    struct Clock: Codable, Hashable, Sendable {
        var state: PitlineLiveClockState
        var lap: Int?
        var totalLaps: Int?
        var flagState: PitlineLiveFlagState?
        var lastUpdatedAt: PitlineInstant?
        var freshnessSeconds: Int?

        var lapLabel: String {
            guard let lap else { return "LAP --" }
            guard let totalLaps else { return "LAP \(lap)" }
            return "LAP \(lap)/\(totalLaps)"
        }
    }

    struct DriverState: Codable, Hashable, Sendable {
        var position: Int?
        var driverNumber: Int?
        var driverName: String
        var teamName: String?
        var gapToLeader: String?
        var interval: String?
        var lapsCompleted: Int?
        var status: String?
        var tyreCompound: String?
        var pitStops: Int?
        var stintNumber: Int?
        var stintLapStart: Int?
        var stintLapEnd: Int?
        var tyreAgeAtStart: Int?
        var tyreAgeLaps: Int?
        var lastPitLap: Int?
        var lastPitLaneDuration: Double?
        var lastPitStopDuration: Double?
        var lastPitDuration: Double?
        var lastUpdatedAt: PitlineInstant?
    }

    struct Event: Codable, Hashable, Sendable {
        var id: String
        var at: PitlineInstant?
        var type: String
        var category: String?
        var message: String
        var flag: PitlineLiveFlagState?
        var scope: String?
        var driverNumber: Int?
        var driverName: String?
        var teamName: String?
        var lap: Int?
        var sector: Int?
        var tone: PitlineLiveEventTone
    }

    struct Weather: Codable, Hashable, Sendable {
        var sampleCount: Int?
        var firstSampleAt: PitlineInstant?
        var lastSampleAt: PitlineInstant?
        var airTemperature: Double?
        var trackTemperature: Double?
        var humidity: Double?
        var pressure: Double?
        var rainfallObserved: Bool?
        var windDirection: Int?
        var windSpeed: Double?
    }

    struct Capabilities: Codable, Hashable, Sendable {
        var polling: Bool
        var serverSentEvents: Bool
        var webSocket: Bool
        var activityKitReadyShape: Bool
    }

    struct ActivitySummary: Hashable, Sendable {
        var raceName: String
        var lapLabel: String
        var leaderName: String
        var flagLabel: String
        var latestEventText: String?
        var freshnessSeconds: Int?
    }
}

enum PitlineLiveRaceStatus: Codable, Hashable, Sendable {
    case archiveReplay
    case liveReplay
    case live
    case unknown(String)

    init(rawValue: String) {
        switch rawValue {
        case "archiveReplay": self = .archiveReplay
        case "liveReplay": self = .liveReplay
        case "live": self = .live
        default: self = .unknown(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .archiveReplay: return "archiveReplay"
        case .liveReplay: return "liveReplay"
        case .live: return "live"
        case .unknown(let value): return value
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum PitlineLiveClockState: Codable, Hashable, Sendable {
    case running
    case chequered
    case unknown
    case other(String)

    init(rawValue: String) {
        switch rawValue {
        case "running": self = .running
        case "chequered": self = .chequered
        case "unknown": self = .unknown
        default: self = .other(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .running: return "running"
        case .chequered: return "chequered"
        case .unknown: return "unknown"
        case .other(let value): return value
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum PitlineLiveFlagState: Codable, Hashable, Sendable {
    case green
    case yellow
    case red
    case other(String)

    init(rawValue: String) {
        switch rawValue.uppercased() {
        case "GREEN": self = .green
        case "YELLOW": self = .yellow
        case "RED": self = .red
        default: self = .other(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .green: return "GREEN"
        case .yellow: return "YELLOW"
        case .red: return "RED"
        case .other(let value): return value
        }
    }

    var displayLabel: String { rawValue }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

enum PitlineLiveEventTone: Codable, Hashable, Sendable {
    case neutral
    case info
    case success
    case warning
    case danger
    case system
    case other(String)

    init(rawValue: String) {
        switch rawValue {
        case "neutral": self = .neutral
        case "info": self = .info
        case "success": self = .success
        case "warning": self = .warning
        case "danger": self = .danger
        case "system": self = .system
        default: self = .other(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .neutral: return "neutral"
        case .info: return "info"
        case .success: return "success"
        case .warning: return "warning"
        case .danger: return "danger"
        case .system: return "system"
        case .other(let value): return value
        }
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self.init(rawValue: try container.decode(String.self))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
