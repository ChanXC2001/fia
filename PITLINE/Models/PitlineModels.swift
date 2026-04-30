import Foundation

struct PitlineSnapshot: Codable, Hashable, Sendable {
    var source: DataSource
    var user: UserPreference
    var season: Season
    var teams: [Team]
    var drivers: [Driver]
    var races: [Race]
    var quickActions: [QuickAction]
    var quickActionPanels: [String: QuickActionPanel]
    var contentCards: [ContentCard]
    var widgetTemplates: [WidgetTemplate]
    var widgetThemes: [WidgetTheme]
    var liveRace: LiveRace
}

struct DataSource: Codable, Hashable, Sendable {
    var label: String
    var updatedAt: String
    var links: [String]
}

struct UserPreference: Codable, Hashable, Sendable {
    var name: String
    var handle: String
    var favoriteDriverId: String
    var favoriteTeamId: String
}

struct Season: Codable, Hashable, Sendable {
    var year: Int
    var currentRound: Int
    var completedRounds: Int
    var totalRounds: Int
    var phase: String
}

struct PitlineInstant: Codable, Hashable, Sendable {
    var iso8601: String
    var timeZoneIdentifier: String?

    var date: Date? {
        PitlineISO8601Parser.date(from: iso8601)
    }

    init(iso8601: String, timeZoneIdentifier: String? = nil) {
        self.iso8601 = iso8601
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let value = try? container.decode(String.self) {
            self.init(iso8601: value)
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let iso8601 = try container.decode(String.self, forKey: .iso8601)
        let timeZoneIdentifier = try container.decodeIfPresent(String.self, forKey: .timeZoneIdentifier)
        self.init(iso8601: iso8601, timeZoneIdentifier: timeZoneIdentifier)
    }

    func encode(to encoder: Encoder) throws {
        if let timeZoneIdentifier {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(iso8601, forKey: .iso8601)
            try container.encode(timeZoneIdentifier, forKey: .timeZoneIdentifier)
        } else {
            var container = encoder.singleValueContainer()
            try container.encode(iso8601)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case iso8601
        case timeZoneIdentifier
    }
}

private enum PitlineISO8601Parser {
    static func date(from value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: value) {
            return date
        }

        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: value) {
            return date
        }

        formatter.formatOptions = [.withFullDate]
        return formatter.date(from: value)
    }
}

struct Team: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var rank: Int
    var name: String
    var shortName: String
    var code: String
    var country: String
    var color: String
    var accent: String
    var points: Int
    var wins: Int
    var podiums: Int
    var trend: Int
    var recent: [String]
}

struct Driver: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var rank: Int
    var number: String
    var name: String
    var latinName: String
    var code: String
    var nationality: String
    var teamId: String
    var points: Int
    var wins: Int
    var podiums: Int
    var poles: Int
    var dnfs: Int
    var trend: Int
    var seasonPoints: [Int]
    var recent: [String]
}

enum RaceStatus: Hashable, Sendable, Codable {
    case next
    case upcoming
    case done
    case live
    case unknown(String)

    var rawValue: String {
        switch self {
        case .next: return "next"
        case .upcoming: return "upcoming"
        case .done: return "done"
        case .live: return "live"
        case .unknown(let value): return value
        }
    }

    init(rawValue: String) {
        switch rawValue {
        case "next": self = .next
        case "upcoming": self = .upcoming
        case "done": self = .done
        case "live": self = .live
        default: self = .unknown(rawValue)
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

struct Race: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var round: Int
    var status: RaceStatus
    var countryFlag: String
    var name: String
    var englishName: String
    var circuit: String
    var city: String
    var country: String
    var dateRange: String
    var localStart: String
    var timezone: String
    var timeZoneIdentifier: String? = nil
    var weekendStartAt: PitlineInstant? = nil
    var weekendEndAt: PitlineInstant? = nil
    var raceStartAt: PitlineInstant? = nil
    var weather: String
    var countdown: CountdownFixture
    var stats: [RaceStat]
    var sessions: [Session]
    var trackMap: TrackMap?

    var weekendStartDate: Date? { weekendStartAt?.date }
    var weekendEndDate: Date? { weekendEndAt?.date }
    var raceStartDate: Date? { raceStartAt?.date }
    var displayLocalStart: String {
        PitlineTimeDisplay.raceStartLabel(from: raceStartDate) ?? localStart
    }
    var displayTimeReference: String {
        raceStartDate == nil ? timezone : "设备本地时间"
    }
}

struct CountdownFixture: Codable, Hashable, Sendable {
    var days: String
    var hours: String
    var minutes: String
    var targetAt: PitlineInstant? = nil

    var targetDate: Date? { targetAt?.date }
}

struct RaceStat: Codable, Hashable, Sendable {
    var label: String
    var value: String
    var unit: String
}

enum RaceSessionStatus: Hashable, Sendable, Codable {
    case done
    case soon
    case live
    case idle
    case unknown(String)

    var rawValue: String {
        switch self {
        case .done: return "done"
        case .soon: return "soon"
        case .live: return "live"
        case .idle: return "idle"
        case .unknown(let value): return value
        }
    }

    init(rawValue: String) {
        switch rawValue {
        case "done": self = .done
        case "soon": self = .soon
        case "live": self = .live
        case "idle": self = .idle
        default: self = .unknown(rawValue)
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

struct Session: Codable, Hashable, Sendable {
    var type: String
    var name: String
    var date: String
    var time: String
    var startAt: PitlineInstant? = nil
    var endAt: PitlineInstant? = nil
    var status: RaceSessionStatus

    var startDate: Date? { startAt?.date }
    var endDate: Date? { endAt?.date }
    var displayDate: String {
        PitlineTimeDisplay.dateLabel(from: startDate) ?? date
    }
    var displayTime: String {
        PitlineTimeDisplay.timeRangeLabel(start: startDate, end: endDate) ?? time
    }
}

private enum PitlineTimeDisplay {
    static func raceStartLabel(from date: Date?) -> String? {
        guard let date else { return nil }
        return "\(formatted(date, pattern: "MM/dd")) 正赛 \(formatted(date, pattern: "HH:mm"))"
    }

    static func dateLabel(from date: Date?) -> String? {
        guard let date else { return nil }
        return formatted(date, pattern: "MM月dd日")
    }

    static func timeRangeLabel(start: Date?, end: Date?) -> String? {
        guard let start else { return nil }
        let startLabel = formatted(start, pattern: "HH:mm")
        guard let end else { return startLabel }
        return "\(startLabel) - \(formatted(end, pattern: "HH:mm"))"
    }

    private static func formatted(_ date: Date, pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }
}

struct TrackMap: Codable, Hashable, Sendable {
    var path: String
    var sourceImage: String?
    var viewBox: String
}

struct QuickAction: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var label: String
    var sublabel: String
    var icon: String
    var tone: String
}

struct QuickActionPanel: Codable, Hashable, Sendable {
    var title: String
    var summary: String
    var metric: String
    var label: String
}

struct ContentCard: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var type: String
    var title: String
    var subtitle: String
    var meta: String
    var tone: String
}

struct WidgetTemplate: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var name: String
    var type: String
    var size: String
    var tone: Int
    var description: String
}

struct WidgetTheme: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var name: String
    var description: String
    var tone: String
}

struct LiveRace: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var raceId: String
    var status: String
    var lap: Int
    var totalLaps: Int
    var leaderDriverId: String
    var leaderTeamId: String
    var tyre: String
    var gap: String
    var nextUpdate: String
    var eventTypes: [LiveEventType]
    var events: [LiveEvent]
    var standings: [LiveStanding]
}

struct LiveEventType: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var label: String
}

struct LiveEvent: Identifiable, Codable, Hashable, Sendable {
    var id: String
    var type: String
    var time: String
    var label: String
    var detail: String
    var position: String
    var tone: String
}

struct LiveStanding: Codable, Hashable, Sendable {
    var position: Int
    var driverId: String
    var gap: String
}
