import Foundation
import Observation
import os

@MainActor
@Observable
final class PitlineLiveStore {
    enum Phase: Hashable, Sendable {
        case disabled
        case connecting
        case live
        case failed(String)

        var isLive: Bool {
            if case .live = self { return true }
            return false
        }
    }

    enum Transport: String, Hashable, Sendable {
        case disabled
        case serverSentEvents
        case polling
    }

    private let client: PitlineLiveAPIClient?
    private let pollInterval: Duration
    private var runTask: Task<Void, Never>?

    private(set) var state: PitlineLiveAPIState?
    private(set) var phase: Phase
    private(set) var transport: Transport
    private(set) var lastRefreshAt: Date?
    private(set) var lastErrorMessage: String?

    init(client: PitlineLiveAPIClient? = PitlineLiveAPIConfiguration.developmentClient(),
         pollInterval: Duration = .seconds(3)) {
        self.client = client
        self.pollInterval = pollInterval
        self.phase = client == nil ? .disabled : .connecting
        self.transport = client == nil ? .disabled : .polling
    }

    var isConfigured: Bool {
        client != nil
    }

    var isShowingLiveAPIState: Bool {
        state != nil
    }

    var statusTitle: String {
        switch phase {
        case .disabled:
            return "Live Replay"
        case .connecting:
            return "连接实时数据"
        case .live:
            return transport == .serverSentEvents ? "Live API 实时流" : "Live API 轮询"
        case .failed:
            return state == nil ? "实时数据不可用" : "实时数据暂缓"
        }
    }

    var statusDetail: String {
        switch phase {
        case .disabled:
            return "本地实时样例 · 配置 PITLINE_LIVE_API_BASE_URL 后接入真实 Live API"
        case .connecting:
            return "正在连接 PITLINE live gateway"
        case .live:
            let freshness = state?.clock.freshnessSeconds.map { "新鲜度 \($0)s" } ?? "已连接"
            let refreshed = lastRefreshAt.map(Self.timeFormatter.string(from:)) ?? "--:--:--"
            return "\(freshness) · 更新 \(refreshed)"
        case .failed(let message):
            return state == nil ? message : "保留上一帧 · \(message)"
        }
    }

    func start() {
        guard runTask == nil else { return }
        guard let client else {
            phase = .disabled
            transport = .disabled
            return
        }

        runTask = Task { [weak self] in
            await self?.run(client: client)
        }
    }

    func stop() {
        runTask?.cancel()
        runTask = nil
    }

    func refreshOnce() async {
        guard let client else {
            phase = .disabled
            transport = .disabled
            return
        }

        do {
            let next = try await client.currentLiveState()
            apply(next, transport: .polling)
        } catch is CancellationError {
            return
        } catch {
            apply(error)
        }
    }

    private func run(client: PitlineLiveAPIClient) async {
        phase = .connecting
        do {
            try await consumeServerSentEvents(from: client)
            guard !Task.isCancelled else { return }
            await consumePolling(from: client)
        } catch is CancellationError {
            return
        } catch {
            apply(error)
            await consumePolling(from: client)
        }
    }

    private func consumeServerSentEvents(from client: PitlineLiveAPIClient) async throws {
        transport = .serverSentEvents
        for try await next in client.liveStateStream() {
            if Task.isCancelled { throw CancellationError() }
            apply(next, transport: .serverSentEvents)
        }
    }

    private func consumePolling(from client: PitlineLiveAPIClient) async {
        transport = .polling
        while !Task.isCancelled {
            do {
                let next = try await client.currentLiveState()
                apply(next, transport: .polling)
            } catch is CancellationError {
                return
            } catch {
                apply(error)
            }

            do {
                try await Task.sleep(for: pollInterval)
            } catch {
                return
            }
        }
    }

    private static let logger = Logger(subsystem: "com.xc.PITLINE", category: "live-store")

    private func apply(_ next: PitlineLiveAPIState, transport: Transport) {
        Self.logger.notice("APPLY-OK transport=\(transport.rawValue, privacy: .public) lap=\(next.clock.lap ?? -1, privacy: .public) raceId=\(next.race.raceId, privacy: .public)")
        self.state = next
        self.transport = transport
        self.phase = .live
        self.lastRefreshAt = Date()
        self.lastErrorMessage = nil
    }

    private func apply(_ error: Error) {
        let message = String(describing: error)
        Self.logger.error("APPLY-ERR \(message, privacy: .public)")
        self.lastErrorMessage = message
        self.phase = .failed(message)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}

struct PitlineLiveDisplayMapper {
    var snapshot: PitlineSnapshot

    func liveRace(from state: PitlineLiveAPIState, fallback: LiveRace) -> LiveRace {
        let leaderDriver = driver(for: state.leader)
        let leaderTeam = team(for: state.leader, driver: leaderDriver)
        let lap = state.clock.lap ?? state.leader?.lapsCompleted ?? fallback.lap
        let totalLaps = state.clock.totalLaps ?? fallback.totalLaps
        let latestEvent = liveEvent(from: state.latestEvent)
        let standings = state.topStandings.compactMap(liveStanding)
        let events = liveEvents(latestEvent: latestEvent, state: state, fallback: fallback)

        return LiveRace(
            id: "\(state.race.raceId)-live-api",
            raceId: state.race.raceId,
            status: statusLabel(for: state),
            lap: lap,
            totalLaps: totalLaps,
            leaderDriverId: leaderDriver?.id ?? fallback.leaderDriverId,
            leaderTeamId: leaderTeam?.id ?? leaderDriver?.teamId ?? fallback.leaderTeamId,
            tyre: tyreCode(from: state.leader?.tyreCompound) ?? fallback.tyre,
            gap: state.leader?.gapToLeader ?? "Leader",
            nextUpdate: nextUpdateLabel(for: state),
            eventTypes: LiveEventTypeCatalog.makeTypes(for: events),
            events: events,
            standings: standings.isEmpty ? fallback.standings : standings
        )
    }

    private func liveEvents(latestEvent: LiveEvent?, state: PitlineLiveAPIState, fallback: LiveRace) -> [LiveEvent] {
        var events: [LiveEvent] = []
        let apiEvents = state.recentEvents?.isEmpty == false
            ? state.recentEvents ?? []
            : state.latestEvent.map { [$0] } ?? []
        events.append(contentsOf: apiEvents.reversed().compactMap { liveEvent(from: $0) })

        if events.isEmpty, let latestEvent {
            events.append(latestEvent)
        }
        if let weather = state.weather {
            events.append(weatherEvent(from: weather, state: state))
        }
        events.append(sourceEvent(from: state))
        return events.isEmpty ? fallback.events : events
    }

    private func liveStanding(from row: PitlineLiveAPIState.DriverState) -> LiveStanding? {
        guard let position = row.position,
              let driver = driver(for: row) else {
            return nil
        }
        // gap = to leader; interval = to car ahead. Keep them separate so the
        // tile can render both lines when the session is Race or Sprint.
        let gapValue = position == 1 ? "Leader"
            : (row.gapToLeader ?? row.interval ?? "—")
        return LiveStanding(
            position: position,
            driverId: driver.id,
            gap: gapValue,
            interval: position == 1 ? nil : row.interval,
            lapsCompleted: row.lapsCompleted,
            tyreCompound: row.tyreCompound,
            pitStops: row.pitStops,
            lastPitLap: row.lastPitLap,
            lastPitLaneDuration: row.lastPitLaneDuration,
            lastPitStopDuration: row.lastPitStopDuration
        )
    }

    private func liveEvent(from event: PitlineLiveAPIState.Event?) -> LiveEvent? {
        guard let event else { return nil }
        let type = eventType(for: event)
        return LiveEvent(
            id: "api-\(event.id)",
            type: type,
            time: timeLabel(from: event.at),
            label: eventLabel(for: event),
            detail: event.message,
            position: eventPosition(for: event),
            tone: toneColor(for: event.tone)
        )
    }

    private func weatherEvent(from weather: PitlineLiveAPIState.Weather,
                              state: PitlineLiveAPIState) -> LiveEvent {
        let air = weather.airTemperature.map { String(format: "%.1f", $0) } ?? "--"
        let track = weather.trackTemperature.map { String(format: "%.1f", $0) } ?? "--"
        let pressure = weather.pressure.map { String(format: " · %.0fhPa", $0) } ?? ""
        let rain = weather.rainfallObserved == true ? "有降雨" : "无降雨"
        return LiveEvent(
            id: "api-weather-\(state.responseGeneratedAt.iso8601)",
            type: "weather",
            time: timeLabel(from: weather.lastSampleAt),
            label: "赛道天气",
            detail: "气温 \(air)°C · 赛道 \(track)°C · \(rain)\(pressure)",
            position: "",
            tone: "#20b486"
        )
    }

    private func sourceEvent(from state: PitlineLiveAPIState) -> LiveEvent {
        let freshness = state.clock.freshnessSeconds.map { "\($0)s" } ?? "--"
        return LiveEvent(
            id: "api-source-\(state.responseGeneratedAt.iso8601)",
            type: "system",
            time: timeLabel(from: state.responseGeneratedAt),
            label: "Live API 心跳",
            detail: "PITLINE gateway 数据新鲜度 \(freshness)，iOS 端未直连 OpenF1。",
            position: "",
            tone: "#8E96A1"
        )
    }

    private func driver(for row: PitlineLiveAPIState.DriverState?) -> Driver? {
        guard let row else { return nil }
        return driver(forName: row.driverName)
    }

    private func driver(forName name: String) -> Driver? {
        let candidate = normalized(name)
        return snapshot.drivers.first { driver in
            let latin = normalized(driver.latinName)
            let local = normalized(driver.name)
            return latin == candidate
                || local == candidate
                || latin.contains(candidate)
                || candidate.contains(latin)
        }
    }

    private func team(for row: PitlineLiveAPIState.DriverState?, driver: Driver?) -> Team? {
        if let driver {
            return snapshot.teams.first { $0.id == driver.teamId }
        }
        guard let teamName = row?.teamName else { return nil }
        return team(forName: teamName)
    }

    private func team(forName name: String) -> Team? {
        let candidate = normalized(name)
        return snapshot.teams.first { team in
            [team.name, team.shortName, team.fullName ?? "", team.code]
                .map(normalized)
                .contains(candidate)
        }
    }

    private func statusLabel(for state: PitlineLiveAPIState) -> String {
        switch state.race.status {
        case .live:
            return "实时比赛中"
        case .liveReplay:
            return "实时回放"
        case .archiveReplay:
            return "归档回放"
        case .unknown(let value):
            return value
        }
    }

    private func nextUpdateLabel(for state: PitlineLiveAPIState) -> String {
        let freshness = state.clock.freshnessSeconds.map { "数据新鲜度 \($0)s" } ?? "等待下一帧"
        let flag = state.clock.flagState?.displayLabel ?? "GREEN"
        return "\(freshness) · \(flag)"
    }

    private func eventType(for event: PitlineLiveAPIState.Event) -> String {
        let category = normalized(event.category ?? "")
        let raw = normalized([event.type, event.category ?? "", event.scope ?? ""].joined(separator: " "))
        let message = normalized(event.message)
        let flag = normalized(event.flag?.displayLabel ?? "")

        if event.type == "overtake" || raw.contains("overtake") && !message.contains("overtakedisabled") && !message.contains("overtakeenabled") {
            return "overtake"
        }
        if event.type == "pit" || raw.contains("pit") && !raw.contains("pitlane") {
            return "pit"
        }
        if category == "flag" || !flag.isEmpty {
            return flagEventType(flag: flag, message: message)
        }
        if category == "safetycar"
            || message.contains("safetycar")
            || message.contains("virtualsafetycar") {
            return "safety-car"
        }
        if category == "drs" || raw.contains("drs") || message.contains("drs") || message.contains("overtakeenabled") || message.contains("overtakedisabled") {
            return "drs"
        }
        if category == "sessionstatus" {
            return "session-status"
        }
        if category == "carevent" {
            return "car-event"
        }
        if message.contains("penalty") {
            return "penalty"
        }
        if category == "other" {
            return otherRaceControlType(message: message)
        }
        return "system"
    }

    private func eventLabel(for event: PitlineLiveAPIState.Event) -> String {
        switch eventType(for: event) {
        case "finish":
            return openF1FlagLabel(event.flag?.displayLabel) ?? "冲线"
        case "red":
            return openF1FlagLabel(event.flag?.displayLabel) ?? "红旗"
        case "green":
            return openF1FlagLabel(event.flag?.displayLabel) ?? "绿旗"
        case "blue":
            return openF1FlagLabel(event.flag?.displayLabel) ?? "蓝旗"
        case "black-white":
            return "黑白旗"
        case "drs":
            return "DRS"
        case "yellow":
            return openF1FlagLabel(event.flag?.displayLabel) ?? "黄旗"
        case "safety-car":
            return "安全车"
        case "penalty":
            return "罚时"
        case "pit":
            return "进站"
        case "overtake":
            return "超车"
        case "stewards":
            return stewardsLabel(from: event.message)
        case "track-limits":
            return "赛道限制"
        case "pit-lane":
            return "维修区通告"
        case "session-status":
            return "赛段状态"
        case "car-event":
            return "车辆事件"
        case "race-control":
            return openF1CategoryLabel(event.category) ?? "赛控通告"
        default:
            break
        }
        if let category = event.category, !category.isEmpty {
            return openF1CategoryLabel(category) ?? category
        }
        switch event.tone {
        case .warning:
            return "赛道警告"
        case .danger:
            return "危险事件"
        case .success:
            return "位置变化"
        case .info:
            return "赛事信息"
        default:
            return "赛况更新"
        }
    }

    private func eventPosition(for event: PitlineLiveAPIState.Event) -> String {
        var parts: [String] = []
        if let lap = event.lap {
            parts.append("L\(lap)")
        }
        if let sector = event.sector {
            parts.append("S\(sector)")
        }
        if !parts.isEmpty {
            return parts.joined(separator: " · ")
        }
        if let driverNumber = event.driverNumber {
            return "车号 #\(driverNumber)"
        }
        return ""
    }

    private func flagEventType(flag: String, message: String) -> String {
        if flag.contains("chequer") || flag.contains("checker") || message.contains("chequer") || message.contains("checker") {
            return "finish"
        }
        if flag.contains("red") {
            return "red"
        }
        if flag.contains("blue") {
            return "blue"
        }
        if flag.contains("blackandwhite") {
            return "black-white"
        }
        if flag.contains("green") || flag.contains("clear") {
            return "green"
        }
        if flag.contains("yellow") {
            return "yellow"
        }
        return "race-control"
    }

    private func otherRaceControlType(message: String) -> String {
        if message.contains("timedeleted") || message.contains("tracklimits") {
            return "track-limits"
        }
        if message.contains("fiastewards")
            || message.contains("investigated")
            || message.contains("investigation")
            || message.contains("reviewed")
            || message.contains("incident")
            || message.contains("noted")
            || message.contains("collision") {
            return "stewards"
        }
        if message.contains("pitlane") || message.contains("pitexit") || message.contains("passholders") {
            return "pit-lane"
        }
        return "race-control"
    }

    private func stewardsLabel(from message: String?) -> String {
        let value = normalized(message ?? "")
        if value.contains("nofurtherinvestigation") {
            return "调查结论"
        }
        if value.contains("willbeinvestigated") || value.contains("investigatedaftertherace") {
            return "赛后调查"
        }
        if value.contains("timedeleted") || value.contains("tracklimits") {
            return "赛道限制"
        }
        if value.contains("noted") {
            return "事故记录"
        }
        return "赛会调查"
    }

    private func openF1CategoryLabel(_ category: String?) -> String? {
        switch normalized(category ?? "") {
        case "flag":
            return "旗语"
        case "other":
            return "赛控通告"
        case "sessionstatus":
            return "赛段状态"
        case "safetycar":
            return "安全车"
        case "drs":
            return "DRS"
        case "carevent":
            return "车辆事件"
        default:
            return nil
        }
    }

    private func openF1FlagLabel(_ flag: String?) -> String? {
        switch normalized(flag ?? "") {
        case "green", "clear":
            return normalized(flag ?? "") == "clear" ? "黄旗解除" : "绿旗"
        case "yellow":
            return "黄旗"
        case "doubleyellow":
            return "双黄旗"
        case "blue":
            return "蓝旗"
        case "red":
            return "红旗"
        case "chequered", "checkered":
            return "方格旗"
        case "blackandwhite":
            return "黑白旗"
        default:
            return nil
        }
    }

    private func tyreCode(from compound: String?) -> String? {
        switch compound?.uppercased() {
        case "SOFT", "S":
            return "S"
        case "MEDIUM", "M":
            return "M"
        case "HARD", "H":
            return "H"
        case "INTERMEDIATE", "INTER", "I":
            return "I"
        case "WET", "W":
            return "W"
        default:
            return nil
        }
    }

    private func toneColor(for tone: PitlineLiveEventTone) -> String {
        switch tone {
        case .neutral:
            return "#8E96A1"
        case .info:
            return "#2f6df6"
        case .success:
            return "#20b486"
        case .warning:
            return "#f0b429"
        case .danger:
            return "#e5484d"
        case .system:
            return "#8E96A1"
        case .other:
            return "#2f6df6"
        }
    }

    private func timeLabel(from instant: PitlineInstant?) -> String {
        guard let date = instant?.date else { return "--:--:--" }
        return Self.timeFormatter.string(from: date)
    }

    private func normalized(_ value: String) -> String {
        value
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .replacingOccurrences(of: "[^a-z0-9]+", with: "", options: .regularExpression)
            .lowercased()
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}
