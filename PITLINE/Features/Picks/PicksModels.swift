import Foundation

enum PicksSessionKind: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case sprintQualifying
    case sprint
    case qualifying
    case race

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sprintQualifying: return "冲刺排位"
        case .sprint: return "冲刺赛"
        case .qualifying: return "排位赛"
        case .race: return "正赛"
        }
    }

    var englishLabel: String {
        switch self {
        case .sprintQualifying: return "Sprint Qualifying"
        case .sprint: return "Sprint"
        case .qualifying: return "Qualifying"
        case .race: return "Race"
        }
    }

    var shortLabel: String {
        switch self {
        case .sprintQualifying: return "冲排"
        case .sprint: return "冲刺"
        case .qualifying: return "排位"
        case .race: return "正赛"
        }
    }

    var sortIndex: Int {
        switch self {
        case .sprintQualifying: return 10
        case .sprint: return 20
        case .qualifying: return 30
        case .race: return 40
        }
    }

    var systemImage: String {
        switch self {
        case .sprintQualifying: return "flag.checkered"
        case .sprint: return "bolt.fill"
        case .qualifying: return "timer"
        case .race: return "trophy.fill"
        }
    }

    static func kind(for session: Session) -> PicksSessionKind? {
        kind(forSessionType: session.type)
    }

    static func kind(forSessionType value: String) -> PicksSessionKind? {
        switch value.uppercased() {
        case "SQ", "SPRINT_QUALIFYING", "SPRINT QUALIFYING", "SPRINT SHOOTOUT":
            return .sprintQualifying
        case "SPR", "SPRINT":
            return .sprint
        case "Q", "QUALIFYING":
            return .qualifying
        case "R", "RACE", "GRAND PRIX":
            return .race
        default:
            return nil
        }
    }

    static func weekendKinds(for race: Race) -> [PicksSessionKind] {
        let presentKinds = Set(race.sessions.compactMap { kind(for: $0) })
        let isSprintWeekend = presentKinds.contains(.sprintQualifying) || presentKinds.contains(.sprint)
        let ordered: [PicksSessionKind] = isSprintWeekend
            ? [.sprintQualifying, .sprint, .qualifying, .race]
            : [.qualifying, .race]
        return ordered.filter { presentKinds.contains($0) }
    }
}

enum PicksPodiumSlot: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case p1
    case p2
    case p3

    var id: String { rawValue }

    var label: String {
        switch self {
        case .p1: return "P1"
        case .p2: return "P2"
        case .p3: return "P3"
        }
    }

    var title: String {
        switch self {
        case .p1: return "第一名"
        case .p2: return "第二名"
        case .p3: return "第三名"
        }
    }

    var position: Int {
        switch self {
        case .p1: return 1
        case .p2: return 2
        case .p3: return 3
        }
    }

    init?(position: Int) {
        switch position {
        case 1: self = .p1
        case 2: self = .p2
        case 3: self = .p3
        default: return nil
        }
    }
}

struct PicksSessionSelection: Codable, Hashable, Sendable {
    var p1DriverId: String?
    var p2DriverId: String?
    var p3DriverId: String?

    static let empty = PicksSessionSelection()

    func driverId(for slot: PicksPodiumSlot) -> String? {
        switch slot {
        case .p1: return p1DriverId
        case .p2: return p2DriverId
        case .p3: return p3DriverId
        }
    }

    mutating func setDriverId(_ driverId: String?, for slot: PicksPodiumSlot) {
        switch slot {
        case .p1: p1DriverId = driverId
        case .p2: p2DriverId = driverId
        case .p3: p3DriverId = driverId
        }
    }

    var selectedDriverIds: [String] {
        [p1DriverId, p2DriverId, p3DriverId].compactMap { $0 }
    }

    var selectedCount: Int {
        selectedDriverIds.count
    }

    var isComplete: Bool {
        p1DriverId != nil && p2DriverId != nil && p3DriverId != nil
    }

    var hasDuplicateDrivers: Bool {
        Set(selectedDriverIds).count != selectedDriverIds.count
    }

    var isValid: Bool {
        isComplete && !hasDuplicateDrivers
    }
}

struct PicksSessionPrediction: Codable, Hashable, Sendable {
    var kind: PicksSessionKind
    var selection: PicksSessionSelection
    var submittedAt: Date
    var updatedAt: Date
}

struct PicksPrediction: Identifiable, Codable, Hashable, Sendable {
    var seasonYear: Int
    var raceId: String
    var sessionPredictions: [PicksSessionKind: PicksSessionPrediction]
    var createdAt: Date
    var updatedAt: Date

    var id: String { "\(seasonYear)-\(raceId)" }

    func prediction(for kind: PicksSessionKind) -> PicksSessionPrediction? {
        sessionPredictions[kind]
    }
}

struct PicksSessionContext: Identifiable, Hashable, Sendable {
    var id: PicksSessionKind { kind }
    var kind: PicksSessionKind
    var title: String
    var displayDate: String
    var displayTime: String
    var startDate: Date?
    var lockDate: Date?

    init(kind: PicksSessionKind, session: Session?, race: Race) {
        self.kind = kind
        self.title = kind.label
        self.displayDate = session?.displayDate ?? race.dateRange
        self.displayTime = session?.displayTime ?? race.displayLocalStart
        self.startDate = session?.startDate ?? (kind == .race ? race.raceStartDate : nil)
        self.lockDate = self.startDate?.addingTimeInterval(-5 * 60)
    }

    func isLocked(now: Date = Date()) -> Bool {
        guard let lockDate else { return false }
        return now >= lockDate
    }

    func lockStatusLabel(now: Date = Date()) -> String {
        guard let lockDate else { return "锁定时间待公布" }
        if now >= lockDate { return "已锁定" }
        return "距锁定 \(Self.relativeLabel(from: now, to: lockDate))"
    }

    private static func relativeLabel(from now: Date, to target: Date) -> String {
        let seconds = max(0, Int(target.timeIntervalSince(now)))
        let days = seconds / 86_400
        let hours = (seconds % 86_400) / 3_600
        let minutes = (seconds % 3_600) / 60
        if days > 0 { return "\(days)天 \(hours)小时" }
        if hours > 0 { return "\(hours)小时 \(minutes)分钟" }
        return "\(max(1, minutes))分钟"
    }
}

enum PicksRacePredictionStatus: Hashable, Sendable {
    case notSubmitted
    case submittedEditable
    case lockedSubmitted
    case missed

    var title: String {
        switch self {
        case .notSubmitted: return "开始预测"
        case .submittedEditable: return "已提交，可修改"
        case .lockedSubmitted: return "已锁定，等待结果"
        case .missed: return "已错过本场预测"
        }
    }

    var subtitle: String {
        switch self {
        case .notSubmitted:
            return "选择各 Session 的前三名"
        case .submittedEditable:
            return "锁定前仍可继续修改"
        case .lockedSubmitted:
            return "预测记录已保存在本机"
        case .missed:
            return "所有可预测 Session 已锁定"
        }
    }

    var tone: String {
        switch self {
        case .notSubmitted: return "blue"
        case .submittedEditable: return "done"
        case .lockedSubmitted: return "soon"
        case .missed: return "muted"
        }
    }
}

struct PicksRacePredictionSummary: Hashable, Sendable {
    var status: PicksRacePredictionStatus
    var submittedSessionCount: Int
    var totalSessionCount: Int
    var nextLockDate: Date?

    static func make(
        sessions: [PicksSessionContext],
        prediction: PicksPrediction?,
        now: Date = Date()
    ) -> PicksRacePredictionSummary {
        let submittedCount = prediction?.sessionPredictions.count ?? 0
        let allLocked = !sessions.isEmpty && sessions.allSatisfy { $0.isLocked(now: now) }
        let nextLockDate = sessions
            .compactMap(\.lockDate)
            .filter { $0 > now }
            .sorted()
            .first

        let status: PicksRacePredictionStatus
        if submittedCount == 0 {
            status = allLocked ? .missed : .notSubmitted
        } else {
            status = allLocked ? .lockedSubmitted : .submittedEditable
        }

        return PicksRacePredictionSummary(
            status: status,
            submittedSessionCount: submittedCount,
            totalSessionCount: sessions.count,
            nextLockDate: nextLockDate
        )
    }
}
