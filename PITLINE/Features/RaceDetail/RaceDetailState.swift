import Foundation

enum RaceDetailState: Hashable {
    case upcoming
    case raceWeek
    case live
    case finished
    case archived

    var label: String {
        switch self {
        case .upcoming: return "下一站"
        case .raceWeek: return "比赛周"
        case .live: return "进行中"
        case .finished: return "已结束"
        case .archived: return "已归档"
        }
    }

    var tone: String {
        switch self {
        case .upcoming: return "blue"
        case .raceWeek: return "soon"
        case .live: return "live"
        case .finished: return "done"
        case .archived: return "muted"
        }
    }

    var isResultState: Bool {
        switch self {
        case .finished, .archived:
            return true
        case .upcoming, .raceWeek, .live:
            return false
        }
    }

    static func resolve(race: Race, season: Season, nextRaceId: String?) -> RaceDetailState {
        let isArchiveSeason = season.year < 2026 || season.phase != "赛季进行中"
        if isArchiveSeason {
            return .archived
        }

        switch race.effectiveStatus {
        case .done:
            return .finished
        case .live:
            return .live
        case .next, .upcoming, .unknown:
            if isInsideRaceWeek(race) {
                return .raceWeek
            }
            return .upcoming
        }
    }

    private static func isInsideRaceWeek(_ race: Race) -> Bool {
        let now = Date()
        guard let start = race.weekendStartDate else { return false }
        let end = race.weekendEndDate ?? race.raceStartDate?.addingTimeInterval(3 * 3600)
        guard let end else { return false }
        return start <= now && now <= end
    }
}

enum RaceDetailResultKind: String, CaseIterable, Hashable {
    case fp1
    case fp2
    case fp3
    case q1
    case q2
    case q3
    case sprintQualifying
    case sprint
    case race

    var label: String {
        switch self {
        case .fp1: return "FP1"
        case .fp2: return "FP2"
        case .fp3: return "FP3"
        case .q1: return "Q1"
        case .q2: return "Q2"
        case .q3: return "Q3"
        case .sprintQualifying: return "冲刺排位"
        case .sprint: return "冲刺赛"
        case .race: return "正赛"
        }
    }

    var usesTyreColumn: Bool {
        switch self {
        case .fp1, .fp2, .fp3, .q1, .q2, .q3, .sprintQualifying:
            return true
        case .sprint, .race:
            return false
        }
    }

    var timeColumnTitle: String {
        usesTyreColumn ? "成绩" : "时间"
    }

    var valueColumnTitle: String {
        usesTyreColumn ? "轮胎" : "积分"
    }
}

struct RaceDetailData {
    var race: Race
    var state: RaceDetailState
    var seasonYear: Int
    var statusLabel: String
    var statusTone: String
    var countdown: [HomeCountdownUnit]
    var localRaceStartLabel: String
    var circuitRaceStartLabel: String
    var sessions: [RaceDetailSessionItem]
    var circuitMetrics: [RaceDetailMetric]
    var weather: RaceDetailWeatherSummary
    var podium: [RaceDetailPodiumItem]
    var resultRows: [RaceDetailResultKind: [RaceDetailResultRow]]
    var availableResultKinds: [RaceDetailResultKind]
    var controlEvents: [RaceDetailControlEventItem]

    init(race: Race, snapshot: PitlineSnapshot, repository: PitlineRepositoryProtocol) {
        let state = RaceDetailState.resolve(
            race: race,
            season: snapshot.season,
            nextRaceId: repository.nextRace()?.id
        )
        let classification = repository.raceClassification(year: snapshot.season.year, raceId: race.id)
        let sessionDetails = Self.makeSessionDetails(
            race: race,
            year: snapshot.season.year,
            repository: repository
        )
        let raceSession = Self.sessionDetail(
            in: sessionDetails,
            matching: { $0 == "RACE" || $0 == "R" || $0 == "GRAND PRIX" }
        )
        let resultRows = Self.makeResultRows(
            race: race,
            classification: classification,
            sessionDetails: sessionDetails,
            repository: repository
        )
        let podium = Self.makePodium(
            classification: classification,
            raceDetail: raceSession,
            repository: repository
        )

        self.race = race
        self.state = state
        self.seasonYear = snapshot.season.year
        self.statusLabel = state.label
        self.statusTone = state.tone
        self.countdown = [
            HomeCountdownUnit(value: race.countdown.days, label: "DAYS"),
            HomeCountdownUnit(value: race.countdown.hours, label: "HRS"),
            HomeCountdownUnit(value: race.countdown.minutes, label: "MINS")
        ]
        self.localRaceStartLabel = Self.localRaceStartLabel(race)
        self.circuitRaceStartLabel = Self.circuitRaceStartLabel(race)
        self.sessions = Self.makeSessionItems(race.sessions, repository: repository)
        self.circuitMetrics = Self.makeCircuitMetrics(race, repository: repository)
        self.weather = Self.makeWeather(
            race: race,
            detail: raceSession ?? sessionDetails.values.first { $0.weatherSummary != nil }
        )
        self.resultRows = resultRows
        self.availableResultKinds = Self.makeAvailableResultKinds(race: race, rows: resultRows)
        self.podium = podium
        self.controlEvents = Self.makeControlEvents(from: raceSession)
    }

    func rows(for kind: RaceDetailResultKind) -> [RaceDetailResultRow] {
        resultRows[kind, default: []]
    }

    var winnerName: String {
        podium.first?.driverName ?? "--"
    }

    var winnerTeam: String {
        podium.first?.teamName ?? "待补齐"
    }

    private static func makeSessionItems(_ sessions: [Session], repository: PitlineRepositoryProtocol) -> [RaceDetailSessionItem] {
        sessions
            .sorted { sessionSortIndex($0) < sessionSortIndex($1) }
            .map { session in
                let meta = repository.sessionStatusMeta(session.effectiveStatus)
                return RaceDetailSessionItem(
                    id: session.type,
                    type: session.type,
                    title: sessionDisplayName(session),
                    day: session.displayDate,
                    weekday: weekdayLabel(session.startDate) ?? session.displayDate,
                    time: session.displayTime,
                    statusLabel: meta.label,
                    statusTone: meta.tone
                )
            }
    }

    private static func makeCircuitMetrics(_ race: Race, repository: PitlineRepositoryProtocol) -> [RaceDetailMetric] {
        var metrics: [RaceDetailMetric] = []
        if let laps = statValue("比赛圈数", race: race) {
            metrics.append(RaceDetailMetric(title: "圈数", value: laps.value, unit: laps.unit))
        }
        if let length = statValue("赛道长度", race: race) {
            metrics.append(RaceDetailMetric(title: "长度", value: length.value, unit: length.unit))
        }
        if let corners = race.circuitCorners {
            metrics.append(RaceDetailMetric(title: "弯角", value: "\(corners)", unit: "个"))
        }
        if let distance = race.circuitRaceDistanceKm {
            metrics.append(RaceDetailMetric(title: "赛程", value: String(format: "%.1f", distance), unit: "km"))
        }

        if let history = race.circuitId.flatMap({ repository.circuitHistory(circuitId: $0) }) {
            if let driverMetric = mostWinningDriverMetric(from: history) {
                metrics.append(driverMetric)
            }
            if let teamMetric = mostWinningTeamMetric(from: history) {
                metrics.append(teamMetric)
            }
        }

        if let lapRecord = race.circuitLapRecord?.trimmingCharacters(in: .whitespacesAndNewlines), !lapRecord.isEmpty {
            metrics.append(lapRecordMetric(from: lapRecord, repository: repository))
        }
        if let firstYear = race.circuitFirstGrandPrixYear {
            metrics.append(RaceDetailMetric(title: "首次办赛", value: "\(firstYear)", unit: ""))
        }
        return metrics.isEmpty ? [
            RaceDetailMetric(title: "圈数", value: "--", unit: ""),
            RaceDetailMetric(title: "长度", value: "--", unit: "km"),
            RaceDetailMetric(title: "弯角", value: "--", unit: "")
        ] : metrics
    }

    private static func mostWinningDriverMetric(from history: ArchiveCircuitHistory) -> RaceDetailMetric? {
        let counts = Dictionary(grouping: history.races.compactMap { PitlineDisplayLocalizer.driverName($0.winnerDriverName) }, by: { $0 })
            .map { (name: $0.key, wins: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.wins == rhs.wins {
                    return lhs.name < rhs.name
                }
                return lhs.wins > rhs.wins
            }
        guard let leader = counts.first else { return nil }
        return RaceDetailMetric(title: "最多胜车手", value: leader.name, unit: "\(leader.wins) 胜")
    }

    private static func mostWinningTeamMetric(from history: ArchiveCircuitHistory) -> RaceDetailMetric? {
        let counts = Dictionary(grouping: history.races.compactMap {
            PitlineDisplayLocalizer.teamName(id: nil, name: $0.winnerTeamName)
        }, by: { $0 })
            .map { (name: $0.key, wins: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.wins == rhs.wins {
                    return lhs.name < rhs.name
                }
                return lhs.wins > rhs.wins
            }
        guard let leader = counts.first else { return nil }
        return RaceDetailMetric(title: "最多胜车队", value: leader.name, unit: "\(leader.wins) 胜")
    }

    private static func lapRecordMetric(
        from lapRecord: String,
        repository: PitlineRepositoryProtocol
    ) -> RaceDetailMetric {
        let pieces = lapRecord
            .split(separator: "·", maxSplits: 1)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let time = pieces.first?.isEmpty == false ? pieces[0] : lapRecord
        guard pieces.count > 1 else {
            return RaceDetailMetric(title: "赛道纪录", value: time, unit: "")
        }

        let rawHolder = pieces[1]
        let year: String? = {
            guard let start = rawHolder.lastIndex(of: "("),
                  let end = rawHolder.lastIndex(of: ")"),
                  start < end else { return nil }
            return String(rawHolder[rawHolder.index(after: start)..<end])
        }()
        let rawDriver = rawHolder
            .replacingOccurrences(of: "\\s*\\([^)]*\\)", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let driverName = PitlineDisplayLocalizer.driverName(
            localDriver(forOpenF1Name: rawDriver, repository: repository)?.name ?? rawDriver
        ) ?? rawDriver
        let unit = [driverName, year].compactMap { item in
            guard let item else { return nil }
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }.joined(separator: " · ")
        return RaceDetailMetric(title: "赛道纪录", value: time, unit: unit)
    }

    private static func makeWeather(race: Race, detail: ArchiveRaceSessionDetail?) -> RaceDetailWeatherSummary {
        if let weather = detail?.weatherSummary {
            return RaceDetailWeatherSummary(
                title: weather.rainfallObserved ? "OpenF1 记录到降雨" : "OpenF1 天气采样",
                subtitle: weather.subtitle,
                metrics: [
                    RaceDetailMetric(title: "空气", value: weather.temperatureLabel(average: weather.airTemperatureAverage), unit: ""),
                    RaceDetailMetric(title: "赛道", value: weather.temperatureLabel(average: weather.trackTemperatureAverage), unit: ""),
                    RaceDetailMetric(title: "湿度", value: weather.percentLabel(weather.humidityAverage), unit: ""),
                    RaceDetailMetric(title: "风速", value: weather.speedLabel(weather.windSpeedAverage), unit: ""),
                    RaceDetailMetric(title: "气压", value: weather.pressureLabel(weather.pressureAverage), unit: ""),
                    RaceDetailMetric(title: "降雨", value: weather.rainfallObserved ? "是" : "否", unit: "")
                ]
            )
        }

        let title = race.weather.trimmingCharacters(in: .whitespacesAndNewlines)
        return RaceDetailWeatherSummary(
            title: title.isEmpty || title == "天气数据待接入" ? "OpenF1 天气待发布" : title,
            subtitle: "OpenF1 weather · 赛前暂无采样",
            metrics: []
        )
    }

    private static func localRaceStartLabel(_ race: Race) -> String {
        raceStartLabel(
            date: race.raceStartDate,
            timeZone: .current,
            fallback: race.displayLocalStart
        )
    }

    private static func circuitRaceStartLabel(_ race: Race) -> String {
        guard let date = race.raceStartDate else {
            return race.timezone
        }
        let timeZone = circuitTimeZone(for: race)
        let start = raceStartLabel(
            date: date,
            timeZone: timeZone,
            fallback: race.localStart
        )
        return "\(start) · \(gmtOffsetLabel(timeZone: timeZone, date: date))"
    }

    private static func raceStartLabel(date: Date?, timeZone: TimeZone, fallback: String) -> String {
        guard let date else { return fallback }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "MM/dd"
        let datePart = formatter.string(from: date)
        formatter.dateFormat = "HH:mm"
        return "\(datePart) 正赛 \(formatter.string(from: date))"
    }

    private static func circuitTimeZone(for race: Race) -> TimeZone {
        let fallback = TimeZone(identifier: race.timeZoneIdentifier ?? "") ?? TimeZone(secondsFromGMT: 0) ?? .current
        guard let circuitId = race.circuitId else { return fallback }
        let identifiers: [String: String] = [
            "albert-park-grand-prix-circuit": "Australia/Melbourne",
            "shanghai-international-circuit": "Asia/Shanghai",
            "suzuka-circuit": "Asia/Tokyo",
            "miami-international-autodrome": "America/New_York",
            "circuit-gilles-villeneuve": "America/Toronto",
            "circuit-de-monaco": "Europe/Monaco",
            "circuit-de-barcelona-catalunya": "Europe/Madrid",
            "red-bull-ring": "Europe/Vienna",
            "silverstone-circuit": "Europe/London",
            "circuit-de-spa-francorchamps": "Europe/Brussels",
            "hungaroring": "Europe/Budapest",
            "circuit-zandvoort": "Europe/Amsterdam",
            "autodromo-nazionale-monza": "Europe/Rome",
            "madrid-street-circuit": "Europe/Madrid",
            "baku-city-circuit": "Asia/Baku",
            "marina-bay-street-circuit": "Asia/Singapore",
            "circuit-of-the-americas": "America/Chicago",
            "aut-dromo-hermanos-rodr-guez": "America/Mexico_City",
            "aut-dromo-jos-carlos-pace": "America/Sao_Paulo",
            "las-vegas-strip-circuit": "America/Los_Angeles",
            "lusail-international-circuit": "Asia/Qatar",
            "yas-marina-circuit": "Asia/Dubai"
        ]
        return identifiers[circuitId].flatMap(TimeZone.init(identifier:)) ?? fallback
    }

    private static func gmtOffsetLabel(timeZone: TimeZone, date: Date) -> String {
        let seconds = timeZone.secondsFromGMT(for: date)
        let sign = seconds >= 0 ? "+" : "-"
        let absolute = abs(seconds)
        let hours = absolute / 3600
        let minutes = (absolute % 3600) / 60
        if minutes == 0 {
            return "UTC\(sign)\(String(format: "%02d", hours))"
        }
        return "UTC\(sign)\(String(format: "%02d:%02d", hours, minutes))"
    }

    private static func raceRows(
        from classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        let detailByDriverNumber = detailRowsByDriverNumber(detail)
        let detailByDriverCode = detailRowsByDriverCode(detail)
        let classificationRows: [RaceDetailResultRow] = classification?.results
            .sorted { ($0.classifiedPosition ?? Int.max) < ($1.classifiedPosition ?? Int.max) }
            .map { result in
                let code = driverCode(driverId: result.driverId, driverName: result.driverName, repository: repository)
                let detailResult = driverNumber(driverId: result.driverId, repository: repository)
                    .flatMap { detailByDriverNumber[$0] } ?? detailByDriverCode[code]
                return RaceDetailResultRow(
                    id: result.id,
                    position: result.classifiedPosition.map { "\($0)" } ?? result.positionLabel,
                    driverName: PitlineDisplayLocalizer.driverName(result.driverName) ?? result.driverName,
                    driverCode: code,
                    teamName: PitlineDisplayLocalizer.teamName(id: result.teamId, name: result.teamName) ?? result.teamName,
                    timeOrGap: raceTimeLabel(
                        classifiedPosition: result.classifiedPosition,
                        timeOrGap: result.timeOrGap,
                        status: result.status,
                        detail: detailResult
                    ),
                    points: resultPointsLabel(result.points),
                    tyre: nil
                )
            } ?? []
        if !classificationRows.isEmpty {
            return classificationRows
        }

        return detailRows(from: detail, repository: repository, includePoints: true)
    }

    private static func makeResultRows(
        race: Race,
        classification: ArchiveRaceClassification?,
        sessionDetails: [String: ArchiveRaceSessionDetail],
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultKind: [RaceDetailResultRow]] {
        let raceSession = sessionDetail(
            in: sessionDetails,
            matching: { $0 == "RACE" || $0 == "R" || $0 == "GRAND PRIX" }
        )
        let sprintSession = sessionDetail(
            in: sessionDetails,
            matching: { $0 == "SPR" || $0 == "SPRINT" }
        )
        let sprintQualifyingSession = sessionDetail(
            in: sessionDetails,
            matching: { $0 == "SQ" || $0 == "SPRINT_QUALIFYING" || $0 == "SPRINT QUALIFYING" || $0 == "SPRINT SHOOTOUT" }
        )
        let qualifyingSession = sessionDetail(
            in: sessionDetails,
            matching: { $0 == "Q" || $0 == "QUALIFYING" }
        )

        var rows: [RaceDetailResultKind: [RaceDetailResultRow]] = [
            .fp1: timedGapDetailRows(from: sessionDetails["FP1"], repository: repository),
            .fp2: timedGapDetailRows(from: sessionDetails["FP2"], repository: repository),
            .fp3: timedGapDetailRows(from: sessionDetails["FP3"], repository: repository),
            .q1: qualifyingPhaseRows(from: classification, detail: qualifyingSession, phase: .q1, repository: repository),
            .q2: qualifyingPhaseRows(from: classification, detail: qualifyingSession, phase: .q2, repository: repository),
            .q3: qualifyingPhaseRows(from: classification, detail: qualifyingSession, phase: .q3, repository: repository),
            .sprintQualifying: timedGapDetailRows(from: sprintQualifyingSession, repository: repository),
            .sprint: sprintRows(from: classification, detail: sprintSession, repository: repository),
            .race: raceRows(from: classification, detail: raceSession, repository: repository)
        ]

        for session in race.sessions {
            let normalized = session.type.uppercased()
            guard let kind = resultKind(forConcreteSessionType: normalized),
                  rows[kind, default: []].isEmpty,
                  let detail = sessionDetails[normalized] else { continue }
            rows[kind] = kind.usesTyreColumn
                ? timedGapDetailRows(from: detail, repository: repository)
                : detailRows(from: detail, repository: repository, includePoints: false)
        }

        return rows
    }

    private static func sprintRows(
        from classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        let detailByDriverNumber = detailRowsByDriverNumber(detail)
        let detailByDriverCode = detailRowsByDriverCode(detail)
        let sprintResults = classification?.sprint
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            ?? []
        let classificationLeaderSeconds = sprintResults
            .first { $0.position == 1 }?
            .timeOrGap
            .flatMap { lapTimeSeconds($0) }
        let classificationRows: [RaceDetailResultRow] = sprintResults
            .map { result in
                let code = driverCode(driverId: result.driverId, driverName: result.driverName, repository: repository)
                let detailResult = driverNumber(driverId: result.driverId, repository: repository)
                    .flatMap { detailByDriverNumber[$0] } ?? detailByDriverCode[code]
                return RaceDetailResultRow(
                    id: result.id,
                    position: result.position.map { "\($0)" } ?? result.status ?? "--",
                    driverName: PitlineDisplayLocalizer.driverName(result.driverName) ?? result.driverName,
                    driverCode: code,
                    teamName: PitlineDisplayLocalizer.teamName(id: result.teamId, name: result.teamName) ?? result.teamName,
                    timeOrGap: sprintTimeLabel(
                        classifiedPosition: result.position,
                        timeOrGap: result.timeOrGap,
                        status: result.status,
                        detail: detailResult,
                        leaderSeconds: classificationLeaderSeconds
                    ),
                    points: resultPointsLabel(result.points),
                    tyre: nil
                )
            }
        if !classificationRows.isEmpty {
            return classificationRows
        }

        return sprintDetailRows(from: detail, repository: repository)
    }

    private enum QualifyingPhase: String {
        case q1 = "Q1"
        case q2 = "Q2"
        case q3 = "Q3"
    }

    private static func qualifyingPhaseRows(
        from classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?,
        phase: QualifyingPhase,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        let detailByDriverNumber = detailRowsByDriverNumber(detail)
        let detailByDriverCode = detailRowsByDriverCode(detail)
        let phaseResults = classification?.qualifying
            .compactMap { result -> (ArchiveQualifyingResult, String, Double)? in
                guard let time = qualifyingTime(result, phase: phase),
                      let seconds = lapTimeSeconds(time) else { return nil }
                return (result, time, seconds)
            }
            .sorted { lhs, rhs in
                if lhs.2 == rhs.2 {
                    return (lhs.0.position ?? Int.max) < (rhs.0.position ?? Int.max)
                }
                return lhs.2 < rhs.2
            } ?? []
        let leaderSeconds = phaseResults.first?.2

        let classificationRows = phaseResults.enumerated().map { index, item in
            let result = item.0
            let code = driverCode(driverId: result.driverId, driverName: result.driverName, repository: repository)
            let rawTime = item.1
            let seconds = item.2
            return RaceDetailResultRow(
                id: "\(result.id)-\(phase.rawValue.lowercased())",
                position: "\(index + 1)",
                driverName: PitlineDisplayLocalizer.driverName(result.driverName) ?? result.driverName,
                driverCode: code,
                teamName: PitlineDisplayLocalizer.teamName(id: result.teamId, name: result.teamName) ?? result.teamName,
                timeOrGap: timedGapLabel(
                    seconds: seconds,
                    leaderSeconds: leaderSeconds,
                    leaderLabel: lapTimeLabel(rawTime) ?? rawTime
                ),
                points: nil,
                tyre: (driverNumber(driverId: result.driverId, repository: repository)
                    .flatMap { detailByDriverNumber[$0]?.tyreCompound } ?? detailByDriverCode[code]?.tyreCompound)
                    .flatMap { compound in tyreCode(compound) }
            )
        }

        if !classificationRows.isEmpty {
            return classificationRows
        }

        guard let detail else { return [] }
        let detailPhaseRows = detail.results
            .compactMap { result -> (ArchiveOpenF1SessionResult, String, Double)? in
                guard let rawTime = qualifyingPhaseTime(result.duration, phase: phase),
                      let seconds = lapTimeSeconds(rawTime),
                      let formatted = lapTimeLabel(rawTime) else {
                    return nil
                }
                return (result, formatted, seconds)
            }
            .sorted { lhs, rhs in
                if lhs.2 == rhs.2 {
                    return (lhs.0.position ?? Int.max) < (rhs.0.position ?? Int.max)
                }
                return lhs.2 < rhs.2
            }
        let detailLeaderSeconds = detailPhaseRows.first?.2

        return detailPhaseRows.enumerated().map { index, item in
            let result = item.0
            let identity = openF1Identity(for: result, repository: repository)
            return RaceDetailResultRow(
                id: "\(result.id)-\(phase.rawValue.lowercased())",
                position: "\(index + 1)",
                driverName: identity.driverName,
                driverCode: identity.driverCode,
                teamName: identity.teamName,
                timeOrGap: timedGapLabel(
                    seconds: item.2,
                    leaderSeconds: detailLeaderSeconds,
                    leaderLabel: item.1
                ),
                points: nil,
                tyre: tyreCode(result.tyreCompound)
            )
        }
    }

    private static func qualifyingTime(_ result: ArchiveQualifyingResult, phase: QualifyingPhase) -> String? {
        let value: String?
        switch phase {
        case .q1:
            value = result.q1
        case .q2:
            value = result.q2
        case .q3:
            value = result.q3
        }
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.isEmpty == false ? trimmed : nil
    }

    private static func lapTimeSeconds(_ value: String) -> Double? {
        let cleaned = value
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleaned.split(separator: ":")
        if parts.count == 3,
           let hours = Double(parts[0]),
           let minutes = Double(parts[1]),
           let seconds = Double(parts[2]) {
            return hours * 3600 + minutes * 60 + seconds
        }
        if parts.count == 2,
           let minutes = Double(parts[0]),
           let seconds = Double(parts[1]) {
            return minutes * 60 + seconds
        }
        return Double(cleaned)
    }

    private static func detailRowsByDriverNumber(_ detail: ArchiveRaceSessionDetail?) -> [Int: ArchiveOpenF1SessionResult] {
        guard let detail else { return [:] }
        return detail.results.reduce(into: [:]) { partial, result in
            partial[result.driverNumber] = result
        }
    }

    private static func detailRowsByDriverCode(_ detail: ArchiveRaceSessionDetail?) -> [String: ArchiveOpenF1SessionResult] {
        guard let detail else { return [:] }
        return detail.results.reduce(into: [:]) { partial, result in
            let code = openF1DriverCode(driverName: result.driverName, driverNumber: result.driverNumber)
            partial[code] = result
        }
    }

    private static func driverNumber(driverId: String, repository: PitlineRepositoryProtocol) -> Int? {
        guard let number = repository.findDriver(driverId)?.number else { return nil }
        return Int(number)
    }

    private static func qualifyingPhaseTime(_ value: String?, phase: QualifyingPhase) -> String? {
        let index: Int
        switch phase {
        case .q1: index = 0
        case .q2: index = 1
        case .q3: index = 2
        }
        return valueAtIndex(value, index: index)
    }

    private static func bestSessionDuration(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmed, !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("[") {
            return arrayValues(trimmed).last
        }
        return trimmed
    }

    private static func valueAtIndex(_ value: String?, index: Int) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let trimmed, !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("[") {
            let values = arrayValues(trimmed)
            guard values.indices.contains(index) else { return nil }
            return values[index]
        }
        return index == 0 ? trimmed : nil
    }

    private static func arrayValues(_ value: String) -> [String] {
        guard let data = value.data(using: .utf8),
              let rawArray = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
            return []
        }
        return rawArray.compactMap { item in
            if item is NSNull { return nil }
            if let number = item as? NSNumber { return String(format: "%.3f", number.doubleValue) }
            let text = String(describing: item).trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty || text.lowercased() == "null" ? nil : text
        }
    }

    private static func lapTimeLabel(_ value: String?) -> String? {
        guard let value,
              let seconds = lapTimeSeconds(value) else { return value }
        return secondsLabel(seconds)
    }

    private static func raceDurationLabel(_ value: String?) -> String? {
        guard let value,
              let seconds = lapTimeSeconds(value) else { return value }
        return secondsLabel(seconds)
    }

    private static func raceGapLabel(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.contains("LAP") || trimmed.contains("Lap") || trimmed.hasPrefix("+") {
            return trimmed
        }
        guard let seconds = lapTimeSeconds(trimmed) else { return trimmed }
        if abs(seconds) < 0.0005 { return "0" }
        return "+\(secondsLabel(seconds))"
    }

    private static func timedGapLabel(
        seconds: Double,
        leaderSeconds: Double?,
        leaderLabel: String
    ) -> String {
        guard let leaderSeconds else { return leaderLabel }
        let delta = seconds - leaderSeconds
        guard delta > 0.0005 else { return leaderLabel }
        return "+\(secondsLabel(delta))"
    }

    private static func secondsLabel(_ seconds: Double) -> String {
        let totalMilliseconds = max(0, Int((seconds * 1000).rounded()))
        let milliseconds = totalMilliseconds % 1000
        let totalSeconds = totalMilliseconds / 1000
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let secondsPart = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d.%03d", hours, minutes, secondsPart, milliseconds)
        }
        if minutes > 0 {
            return String(format: "%d:%02d.%03d", minutes, secondsPart, milliseconds)
        }
        return String(format: "%d.%03d", secondsPart, milliseconds)
    }

    private static func raceTimeLabel(
        classifiedPosition: Int?,
        timeOrGap: String?,
        status: String?,
        detail: ArchiveOpenF1SessionResult?
    ) -> String {
        if let detail, detail.dsq || detail.dns || detail.dnf {
            return detail.sessionDeltaLabel
        }
        if classifiedPosition == 1,
           let label = raceDurationLabel(detail?.duration ?? timeOrGap),
           label != "0.000",
           label != "0" {
            return label
        }
        if let detailGap = raceGapLabel(detail?.gapToLeader), detailGap != "0" {
            return detailGap
        }
        if let label = raceGapLabel(timeOrGap), label != "0" {
            return label
        }
        if classifiedPosition == 1 {
            return "Winner"
        }
        return status ?? "--"
    }

    private static func sprintTimeLabel(
        classifiedPosition: Int?,
        timeOrGap: String?,
        status: String?,
        detail: ArchiveOpenF1SessionResult?,
        leaderSeconds: Double?
    ) -> String {
        if let detail, detail.dsq || detail.dns || detail.dnf {
            return detail.sessionDeltaLabel
        }
        if classifiedPosition == 1,
           let label = raceDurationLabel(detail?.duration ?? timeOrGap),
           label != "0.000",
           label != "0" {
            return label
        }
        if let detailGap = raceGapLabel(detail?.gapToLeader), detailGap != "0" {
            return detailGap
        }
        if let timeOrGap {
            let trimmed = timeOrGap.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("+") || trimmed.contains("LAP") || trimmed.contains("Lap") {
                return raceGapLabel(trimmed) ?? trimmed
            }
            if let seconds = lapTimeSeconds(trimmed), let leaderSeconds, classifiedPosition != 1 {
                return timedGapLabel(seconds: seconds, leaderSeconds: leaderSeconds, leaderLabel: raceDurationLabel(trimmed) ?? trimmed)
            }
            if let label = raceGapLabel(trimmed), label != "0" {
                return label
            }
        }
        if let detail,
           let seconds = sessionLapSeconds(detail),
           let leaderSeconds,
           classifiedPosition != 1 {
            return timedGapLabel(
                seconds: seconds,
                leaderSeconds: leaderSeconds,
                leaderLabel: sessionLapLabel(detail) ?? sessionResultTimeLabel(detail)
            )
        }
        return status ?? "--"
    }

    private static func sessionResultTimeLabel(_ result: ArchiveOpenF1SessionResult) -> String {
        if result.dsq || result.dns || result.dnf {
            return result.sessionDeltaLabel
        }
        if let duration = bestSessionDuration(result.duration),
           let seconds = lapTimeSeconds(duration) {
            return seconds >= 300 ? secondsLabel(seconds) : secondsLabel(seconds)
        }
        if let gap = raceGapLabel(result.gapToLeader) {
            return gap
        }
        return result.sessionDeltaLabel
    }

    private static func sessionLapSeconds(_ result: ArchiveOpenF1SessionResult) -> Double? {
        guard !result.dsq, !result.dns, !result.dnf,
              let duration = bestSessionDuration(result.duration) else {
            return nil
        }
        return lapTimeSeconds(duration)
    }

    private static func sessionLapLabel(_ result: ArchiveOpenF1SessionResult) -> String? {
        guard let duration = bestSessionDuration(result.duration) else { return nil }
        return lapTimeLabel(duration)
    }

    nonisolated private static func tyreCode(_ compound: String?) -> String? {
        let normalized = compound?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard let normalized, !normalized.isEmpty else { return nil }
        switch normalized {
        case "SOFT", "S": return "S"
        case "MEDIUM", "M": return "M"
        case "HARD", "H": return "H"
        case "INTERMEDIATE", "I": return "I"
        case "WET", "FULL_WET", "W": return "W"
        default: return String(normalized.prefix(1))
        }
    }

    private static func qualifyingRows(
        from classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        let detailRows = timedGapDetailRows(from: detail, repository: repository)
        if !detailRows.isEmpty {
            return detailRows
        }

        let classificationRows = classification?.qualifying
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            .map { result in
                RaceDetailResultRow(
                    id: result.id,
                    position: result.position.map { "\($0)" } ?? "--",
                    driverName: result.driverName,
                    driverCode: driverCode(driverId: result.driverId, driverName: result.driverName, repository: repository),
                    teamName: result.teamName,
                    timeOrGap: result.q3 ?? result.q2 ?? result.q1 ?? "--",
                    points: nil,
                    tyre: nil
                )
            } ?? []
        if !classificationRows.isEmpty {
            return classificationRows
        }

        return []
    }

    private static func practiceRows(
        from detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        timedGapDetailRows(from: detail, repository: repository)
    }

    private static func timedGapDetailRows(
        from detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        guard let detail else { return [] }
        let leaderSeconds = detail.results
            .compactMap { sessionLapSeconds($0) }
            .min()
        return detail.results
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            .map { result in
                let identity = openF1Identity(for: result, repository: repository)
                let seconds = sessionLapSeconds(result)
                let timeOrGap = seconds.map {
                    timedGapLabel(
                        seconds: $0,
                        leaderSeconds: leaderSeconds,
                        leaderLabel: sessionLapLabel(result) ?? sessionResultTimeLabel(result)
                    )
                } ?? sessionResultTimeLabel(result)
                return RaceDetailResultRow(
                    id: result.id,
                    position: result.position.map { "\($0)" } ?? result.classificationLabel,
                    driverName: identity.driverName,
                    driverCode: identity.driverCode,
                    teamName: identity.teamName,
                    timeOrGap: timeOrGap,
                    points: nil,
                    tyre: tyreCode(result.tyreCompound)
                )
            }
    }

    private static func sprintDetailRows(
        from detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailResultRow] {
        guard let detail else { return [] }
        let sortedResults = detail.results.sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
        let leaderSeconds = sortedResults
            .first { $0.position == 1 }
            .flatMap { sessionLapSeconds($0) }
        return sortedResults.map { result in
            let identity = openF1Identity(for: result, repository: repository)
            return RaceDetailResultRow(
                id: result.id,
                position: result.position.map { "\($0)" } ?? result.classificationLabel,
                driverName: identity.driverName,
                driverCode: identity.driverCode,
                teamName: identity.teamName,
                timeOrGap: sprintTimeLabel(
                    classifiedPosition: result.position,
                    timeOrGap: nil,
                    status: result.classificationLabel,
                    detail: result,
                    leaderSeconds: leaderSeconds
                ),
                points: sprintPointsLabel(position: result.position),
                tyre: nil
            )
        }
    }

    private static func detailRows(
        from detail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol,
        includePoints: Bool
    ) -> [RaceDetailResultRow] {
        guard let detail else { return [] }
        return detail.results
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            .map { result in
                let identity = openF1Identity(for: result, repository: repository)
                return RaceDetailResultRow(
                    id: result.id,
                    position: result.position.map { "\($0)" } ?? result.classificationLabel,
                    driverName: identity.driverName,
                    driverCode: identity.driverCode,
                    teamName: identity.teamName,
                    timeOrGap: sessionResultTimeLabel(result),
                    points: includePoints ? sprintPointsLabel(position: result.position) : nil,
                    tyre: tyreCode(result.tyreCompound)
                )
            }
    }

    private static func makePodium(
        classification: ArchiveRaceClassification?,
        raceDetail: ArchiveRaceSessionDetail?,
        repository: PitlineRepositoryProtocol
    ) -> [RaceDetailPodiumItem] {
        let classified: [RaceDetailPodiumItem] = classification?.results
            .filter { result in
                guard let position = result.classifiedPosition else { return false }
                return (1...3).contains(position)
            }
            .sorted { ($0.classifiedPosition ?? Int.max) < ($1.classifiedPosition ?? Int.max) }
            .map { result in
                let driver = repository.findDriver(result.driverId)
                let team = driver.flatMap { repository.findTeam($0.teamId) } ?? repository.findTeam(result.teamId)
                return RaceDetailPodiumItem(
                    position: result.classifiedPosition ?? 0,
                    driverName: result.driverName,
                    driverCode: driverCode(driverId: result.driverId, driverName: result.driverName, repository: repository),
                    teamName: result.teamName,
                    points: pointsLabel(result.points),
                    driver: driver,
                    team: team
                )
            } ?? []
        if classified.count == 3 {
            return classified
        }

        return raceDetail?.results
            .filter { result in
                guard let position = result.position else { return false }
                return (1...3).contains(position) && !result.dnf && !result.dns && !result.dsq
            }
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            .map { result in
                let identity = openF1Identity(for: result, repository: repository)
                return RaceDetailPodiumItem(
                    position: result.position ?? 0,
                    driverName: identity.driverName,
                    driverCode: identity.driverCode,
                    teamName: identity.teamName,
                    points: nil,
                    driver: identity.driver,
                    team: identity.team
                )
            } ?? []
    }

    private static func makeAvailableResultKinds(
        race: Race,
        rows: [RaceDetailResultKind: [RaceDetailResultRow]]
    ) -> [RaceDetailResultKind] {
        var scheduled = Set<RaceDetailResultKind>()
        for session in race.sessions {
            scheduled.formUnion(resultKinds(forScheduledSessionType: session.type.uppercased()))
        }

        let available = RaceDetailResultKind.allCases.filter { kind in
            scheduled.contains(kind) || !(rows[kind] ?? []).isEmpty
        }
        return available.isEmpty ? [.race] : available
    }

    private static func makeControlEvents(from detail: ArchiveRaceSessionDetail?) -> [RaceDetailControlEventItem] {
        guard let detail else { return [] }
        return detail.significantRaceControlEvents.prefix(6).map { event in
            RaceDetailControlEventItem(
                id: event.id,
                time: event.shortTimeLabel,
                meta: event.compactMeta,
                message: event.message ?? event.category ?? "Race control update",
                tone: controlEventTone(event),
                systemImage: controlEventIcon(event)
            )
        }
    }

    private static func controlEventTone(_ event: ArchiveOpenF1RaceControlEvent) -> String {
        switch event.flag?.uppercased() {
        case "GREEN":
            return "done"
        case "YELLOW":
            return "soon"
        case "RED":
            return "live"
        case "CHEQUERED":
            return "muted"
        default:
            return "blue"
        }
    }

    private static func controlEventIcon(_ event: ArchiveOpenF1RaceControlEvent) -> String {
        if let flag = event.flag, !flag.isEmpty { return "flag.fill" }
        if event.lapNumber != nil { return "timer" }
        if event.driverNumber != nil { return "person.fill" }
        return "dot.radiowaves.left.and.right"
    }

    private static func makeSessionDetails(
        race: Race,
        year: Int,
        repository: PitlineRepositoryProtocol
    ) -> [String: ArchiveRaceSessionDetail] {
        var details: [String: ArchiveRaceSessionDetail] = [:]
        for type in race.sessions.map({ $0.type.uppercased() }) {
            if let detail = repository.raceSessionDetail(year: year, raceId: race.id, sessionType: type),
               details[type] == nil {
                details[type] = detail
            }
        }
        return details
    }

    private static func sessionDetail(
        in details: [String: ArchiveRaceSessionDetail],
        matching: (String) -> Bool
    ) -> ArchiveRaceSessionDetail? {
        for key in details.keys.sorted(by: { sessionTypeSortIndex($0) < sessionTypeSortIndex($1) }) where matching(key) {
            return details[key]
        }
        return nil
    }

    private static func resultKinds(forScheduledSessionType type: String) -> [RaceDetailResultKind] {
        switch type {
        case "FP1", "PRACTICE 1": return [.fp1]
        case "FP2", "PRACTICE 2": return [.fp2]
        case "FP3", "PRACTICE 3": return [.fp3]
        case "Q", "QUALIFYING": return [.q1, .q2, .q3]
        case "SQ", "SPRINT_QUALIFYING", "SPRINT QUALIFYING", "SPRINT SHOOTOUT": return [.sprintQualifying]
        case "SPR", "SPRINT": return [.sprint]
        case "R", "RACE", "GRAND PRIX": return [.race]
        default: return []
        }
    }

    private static func resultKind(forConcreteSessionType type: String) -> RaceDetailResultKind? {
        switch type {
        case "FP1", "PRACTICE 1": return .fp1
        case "FP2", "PRACTICE 2": return .fp2
        case "FP3", "PRACTICE 3": return .fp3
        case "SQ", "SPRINT_QUALIFYING", "SPRINT QUALIFYING", "SPRINT SHOOTOUT": return .sprintQualifying
        case "SPR", "SPRINT": return .sprint
        case "R", "RACE", "GRAND PRIX": return .race
        default: return nil
        }
    }

    private static func sessionTypeSortIndex(_ type: String) -> Int {
        switch type.uppercased() {
        case "FP1", "PRACTICE 1": return 10
        case "FP2", "PRACTICE 2": return 20
        case "FP3", "PRACTICE 3": return 30
        case "SQ", "SPRINT_QUALIFYING", "SPRINT QUALIFYING", "SPRINT SHOOTOUT": return 40
        case "SPR", "SPRINT": return 50
        case "Q", "QUALIFYING": return 60
        case "R", "RACE", "GRAND PRIX": return 70
        default: return 90
        }
    }

    private static func statValue(_ label: String, race: Race) -> RaceStat? {
        race.stats.first { $0.label == label }
    }

    private static func sessionSortIndex(_ session: Session) -> Int {
        switch session.type.uppercased() {
        case "FP1", "PRACTICE 1": return 10
        case "FP2", "PRACTICE 2": return 20
        case "FP3", "PRACTICE 3": return 30
        case "SQ", "SPRINT_QUALIFYING", "SPRINT QUALIFYING", "SPRINT SHOOTOUT": return 40
        case "SPR", "SPRINT": return 50
        case "Q", "QUALIFYING": return 60
        case "R", "RACE", "GRAND PRIX": return 70
        default: return 90
        }
    }

    private static func sessionDisplayName(_ session: Session) -> String {
        switch session.type.uppercased() {
        case "FP1", "FP2", "FP3": return session.type.uppercased()
        case "Q", "QUALIFYING": return "Qualifying"
        case "R", "RACE": return "Race"
        default: return session.name.isEmpty ? session.type : session.name
        }
    }

    private static func weekdayLabel(_ date: Date?) -> String? {
        guard let date else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }

    private static func driverCode(driverId: String, driverName: String, repository: PitlineRepositoryProtocol) -> String {
        if let driver = repository.findDriver(driverId) {
            return driver.code
        }
        return initialsCode(driverName)
    }

    private static func openF1DriverCode(driverName: String?, driverNumber: Int) -> String {
        guard let driverName,
              !driverName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return String(driverNumber)
        }
        let parts = driverName.split(separator: " ").map(String.init)
        if let surname = parts.last {
            return String(surname.prefix(3)).uppercased()
        }
        return String(driverName.prefix(3)).uppercased()
    }

    private static func openF1Identity(
        for result: ArchiveOpenF1SessionResult,
        repository: PitlineRepositoryProtocol
    ) -> RaceDetailOpenF1Identity {
        let driver = localDriver(forOpenF1Name: result.driverName, repository: repository)
        let team = driver.flatMap { repository.findTeam($0.teamId) }
            ?? localTeam(forName: result.teamName, repository: repository)
        let driverName = PitlineDisplayLocalizer.driverName(driver?.name ?? result.driverDisplayName)
            ?? result.driverDisplayName
        let driverCode = driver?.code ?? openF1DriverCode(driverName: result.driverName, driverNumber: result.driverNumber)
        let teamName = team
            .flatMap { PitlineDisplayLocalizer.teamName(id: $0.id, name: $0.name) }
            ?? result.teamName
            ?? "#\(result.driverNumber)"

        return RaceDetailOpenF1Identity(
            driverName: driverName,
            driverCode: driverCode,
            teamName: teamName,
            driver: driver,
            team: team
        )
    }

    private static func localDriver(
        forOpenF1Name driverName: String?,
        repository: PitlineRepositoryProtocol
    ) -> Driver? {
        let key = identityKey(driverName)
        guard !key.isEmpty else { return nil }

        return repository.snapshot().drivers.first { driver in
            identityKey(driver.latinName) == key
                || identityKey(driver.name) == key
        }
    }

    private static func localizedTeamName(
        _ teamName: String?,
        repository: PitlineRepositoryProtocol
    ) -> String? {
        localTeam(forName: teamName, repository: repository).flatMap {
            PitlineDisplayLocalizer.teamName(id: $0.id, name: $0.name)
        }
    }

    private static func localTeam(
        forName teamName: String?,
        repository: PitlineRepositoryProtocol
    ) -> Team? {
        let key = identityKey(teamName)
        guard !key.isEmpty else { return nil }

        if let directMatch = repository.snapshot().teams.first(where: { team in
            identityKey(team.id) == key
                || identityKey(team.name) == key
                || identityKey(team.shortName) == key
                || identityKey(team.fullName) == key
        }) {
            return directMatch
        }

        let aliases = [
            "mercedes": "mercedes",
            "ferrari": "ferrari",
            "mclaren": "mclaren",
            "redbull": "red-bull",
            "redbullracing": "red-bull",
            "racingbulls": "racing-bulls",
            "williams": "williams",
            "haas": "haas",
            "haasf1team": "haas",
            "alpine": "alpine",
            "audi": "audi",
            "cadillac": "cadillac",
            "astonmartin": "aston-martin"
        ]

        return aliases[key].flatMap { repository.findTeam($0) }
    }

    private static func identityKey(_ value: String?) -> String {
        guard let value else { return "" }
        let folded = value.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
        return folded.unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
            .lowercased()
    }

    private static func initialsCode(_ driverName: String) -> String {
        let words = driverName
            .split(separator: " ")
            .compactMap { $0.first }
        let code = String(words).uppercased()
        return code.isEmpty ? String(driverName.prefix(3)).uppercased() : code
    }

    private static func pointsLabel(_ points: Double) -> String {
        if points.rounded(.down) == points {
            return "\(Int(points)) 分"
        }
        return String(format: "%.1f 分", points)
    }

    private static func resultPointsLabel(_ points: Double) -> String {
        if points == 0 {
            return "0"
        }
        if points.rounded(.down) == points {
            return "+\(Int(points))"
        }
        return String(format: "+%.1f", points)
    }

    private static func sprintPointsLabel(position: Int?) -> String {
        guard let position else { return "0" }
        let points = max(0, 9 - position)
        return resultPointsLabel(Double(points))
    }
}

struct RaceDetailSessionItem: Identifiable, Hashable {
    var id: String
    var type: String
    var title: String
    var day: String
    var weekday: String
    var time: String
    var statusLabel: String
    var statusTone: String
}

struct RaceDetailMetric: Identifiable, Hashable {
    var id: String { "\(title)-\(value)-\(unit)" }
    var title: String
    var value: String
    var unit: String
}

struct RaceDetailWeatherSummary: Hashable {
    var title: String
    var subtitle: String
    var metrics: [RaceDetailMetric]
}

struct RaceDetailPodiumItem: Identifiable, Hashable {
    var id: Int { position }
    var position: Int
    var driverName: String
    var driverCode: String
    var teamName: String
    var points: String?
    var driver: Driver? = nil
    var team: Team? = nil
}

struct RaceDetailResultRow: Identifiable, Hashable {
    var id: String
    var position: String
    var driverName: String
    var driverCode: String
    var teamName: String
    var timeOrGap: String
    var points: String?
    var tyre: String?
}

private struct RaceDetailOpenF1Identity {
    var driverName: String
    var driverCode: String
    var teamName: String
    var driver: Driver? = nil
    var team: Team? = nil
}

struct RaceDetailControlEventItem: Identifiable, Hashable {
    var id: String
    var time: String
    var meta: String
    var message: String
    var tone: String
    var systemImage: String
}
