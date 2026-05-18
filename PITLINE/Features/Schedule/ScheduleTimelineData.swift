import Foundation

struct ScheduleTimelineData: Hashable {
    var currentYear: Int
    var years: [Int]
    var seasons: [Int: ScheduleSeasonData]

    func season(for year: Int) -> ScheduleSeasonData {
        seasons[year] ?? seasons[currentYear] ?? .fallback
    }

    static func current(snapshot: PitlineSnapshot, repository: PitlineRepositoryProtocol, years: [Int]) -> ScheduleTimelineData {
        let year = snapshot.season.year
        let sortedYears = normalizedYears(years, currentYear: year)
        let isArchive = snapshot.season.phase != "赛季进行中" || year < 2026
        let nextRace = isArchive ? nil : repository.nextRace()
        let completedRounds = snapshot.races.filter { $0.effectiveStatus == .done }.count
        let currentRound = nextRace?.round ?? snapshot.season.currentRound

        let season = ScheduleSeasonData(
            year: year,
            isArchive: isArchive,
            nextRace: nextRace.map { makeNextRaceInfo($0) },
            progress: HomeSeasonProgress(
                title: "\(PitlineDisplayLocalizer.year(year)) 赛季",
                completedText: "已完成 \(completedRounds) / \(snapshot.season.totalRounds) 站",
                currentRoundText: isArchive ? "最终第 \(snapshot.season.totalRounds) 站" : "当前第 \(String(format: "%02d", currentRound)) 站",
                completedRounds: isArchive ? snapshot.season.totalRounds : completedRounds,
                currentRound: isArchive ? snapshot.season.totalRounds : currentRound,
                totalRounds: snapshot.season.totalRounds
            ),
            archiveSummary: isArchive ? makeArchiveSummary(snapshot: snapshot) : nil,
            races: snapshot.races.map { race in
                makeRaceCardData(
                    race,
                    year: year,
                    repository: repository,
                    nextRaceId: nextRace?.id,
                    forceCompleted: isArchive
                )
            }
        )

        let seasons: [Int: ScheduleSeasonData] = [year: season]

        return ScheduleTimelineData(
            currentYear: year,
            years: sortedYears,
            seasons: seasons
        )
    }
}

struct ScheduleSeasonData: Hashable {
    var year: Int
    var isArchive: Bool
    var nextRace: ScheduleNextRaceInfo?
    var progress: HomeSeasonProgress
    var archiveSummary: ScheduleArchiveSummary?
    var races: [ScheduleRaceCardData]

    static let fallback = ScheduleSeasonData(
        year: 2026,
        isArchive: false,
        nextRace: nil,
        progress: HomeSeasonProgress(
            title: "赛季",
            completedText: "已完成 0 / 0 站",
            currentRoundText: "当前第 -- 站",
            completedRounds: 0,
            currentRound: 0,
            totalRounds: 0
        ),
        archiveSummary: nil,
        races: []
    )

}

struct ScheduleNextRaceInfo: Hashable {
    var raceId: String
    var race: Race
    var statusLabel: String
    var englishName: String
    var chineseName: String
    var roundLabel: String
    var circuitName: String
    var raceStartText: String
    var location: String
    var dateRange: String
    var weather: String
    var countryCode: String
    var countdown: [HomeCountdownUnit]
    var sessions: [ScheduleSessionPreview]
}

struct ScheduleSessionPreview: Hashable, Identifiable {
    var id: String { name }
    var name: String
    var time: String
}

enum ScheduleTimelineStatus: String, CaseIterable, Hashable {
    case all
    case upcoming
    case completed
    case live

    static let filterOptions: [ScheduleTimelineStatus] = [
        .all,
        .upcoming,
        .completed
    ]

    var title: String {
        switch self {
        case .all: return "全部"
        case .upcoming: return "即将到来"
        case .completed: return "已结束"
        case .live: return "进行中"
        }
    }
}

enum ScheduleRaceStatus: Hashable {
    case next
    case upcoming
    case completed
    case live

    var label: String {
        switch self {
        case .next: return "下一站"
        case .upcoming: return "未开始"
        case .completed: return "已结束"
        case .live: return "Live"
        }
    }

    var tone: String {
        switch self {
        case .next: return "blue"
        case .upcoming: return "neutral"
        case .completed: return "done"
        case .live: return "live"
        }
    }
}

struct ScheduleRaceCardData: Hashable, Identifiable {
    var id: String
    var race: Race
    var round: Int
    var chineseName: String
    var englishName: String
    var circuitName: String
    var circuitEnglishName: String? = nil
    var city: String
    var country: String
    var countryCode: String
    var dateRange: String
    var status: ScheduleRaceStatus
    var chips: [String]
    var podium: [SchedulePodiumItem]

    var roundLabel: String {
        "R\(String(format: "%02d", round))"
    }

    var circuitDisplayName: String {
        guard let english = circuitEnglishName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !english.isEmpty,
              english != circuitName else {
            return circuitName
        }
        return "\(circuitName) / \(english)"
    }

}

struct SchedulePodiumItem: Hashable, Identifiable {
    var id: String { position }
    var position: String
    var code: String
}

struct ScheduleArchiveSummary: Hashable {
    var title: String
    var racesText: String
    var driversChampion: String
    var constructorsChampion: String
    var finalRound: String
}

fileprivate func officialCircuitName(for id: String?) -> (zh: String, en: String)? {
    guard let normalizedId = id?.lowercased() else { return nil }
    return [
        "albert-park-grand-prix-circuit": ("阿尔伯特公园赛道", "Albert Park Grand Prix Circuit"),
        "shanghai-international-circuit": ("上海国际赛车场", "Shanghai International Circuit"),
        "suzuka-circuit": ("铃鹿赛道", "Suzuka Circuit"),
        "miami-international-autodrome": ("迈阿密国际赛道", "Miami International Autodrome"),
        "circuit-gilles-villeneuve": ("吉尔·维伦纽夫赛道", "Circuit Gilles-Villeneuve"),
        "circuit-de-monaco": ("摩纳哥赛道", "Circuit de Monaco"),
        "circuit-de-barcelona-catalunya": ("巴塞罗那-加泰罗尼亚赛道", "Circuit de Barcelona-Catalunya"),
        "red-bull-ring": ("红牛环", "Red Bull Ring"),
        "silverstone-circuit": ("银石赛道", "Silverstone Circuit"),
        "circuit-de-spa-francorchamps": ("斯帕-弗朗科尔尚赛道", "Circuit de Spa-Francorchamps"),
        "hungaroring": ("亨格罗宁赛道", "Hungaroring"),
        "circuit-zandvoort": ("赞德沃特赛道", "Circuit Zandvoort"),
        "autodromo-nazionale-monza": ("蒙扎国家赛车场", "Autodromo Nazionale Monza"),
        "madring": ("Madring 马德里赛道", "Madring"),
        "baku-city-circuit": ("巴库城市赛道", "Baku City Circuit"),
        "marina-bay-street-circuit": ("滨海湾街道赛道", "Marina Bay Street Circuit"),
        "circuit-of-the-americas": ("美洲赛道", "Circuit of The Americas"),
        "aut-dromo-hermanos-rodr-guez": ("罗德里格斯兄弟赛道", "Autodromo Hermanos Rodriguez"),
        "aut-dromo-jos-carlos-pace": ("若泽·卡洛斯·帕塞赛道", "Autodromo Jose Carlos Pace"),
        "las-vegas-strip-circuit": ("拉斯维加斯大道赛道", "Las Vegas Strip Circuit"),
        "lusail-international-circuit": ("卢赛尔国际赛道", "Lusail International Circuit"),
        "yas-marina-circuit": ("亚斯码头赛道", "Yas Marina Circuit")
    ][normalizedId]
}

private extension ScheduleTimelineData {
    static func normalizedYears(_ years: [Int], currentYear: Int) -> [Int] {
        let source = years.isEmpty ? [currentYear] : years
        return Array(Set(source + [currentYear])).sorted(by: >)
    }

    static func makeNextRaceInfo(_ race: Race) -> ScheduleNextRaceInfo {
        let officialCircuit = officialCircuitName(for: race.circuitId)
        return ScheduleNextRaceInfo(
            raceId: race.id,
            race: race,
            statusLabel: race.effectiveStatus == .live ? "正在比赛" : "下一站",
            englishName: race.englishName,
            chineseName: race.name,
            roundLabel: "R\(String(format: "%02d", race.round))",
            circuitName: officialCircuit?.zh ?? race.circuit,
            raceStartText: race.displayLocalStart,
            location: race.displayLocation,
            dateRange: scheduleDateRange(for: race),
            weather: race.weather.isEmpty ? "天气待定" : race.weather,
            countryCode: normalizedCountryCode(race.countryFlag),
            countdown: [
                HomeCountdownUnit(value: race.countdown.days, label: "天"),
                HomeCountdownUnit(value: race.countdown.hours, label: "时"),
                HomeCountdownUnit(value: race.countdown.minutes, label: "分")
            ],
            sessions: makeSessionPreviews(race.sessions)
        )
    }

    static func makeRaceCardData(
        _ race: Race,
        year: Int,
        repository: PitlineRepositoryProtocol,
        nextRaceId: String?,
        forceCompleted: Bool
    ) -> ScheduleRaceCardData {
        let status = makeRaceStatus(race: race, nextRaceId: nextRaceId, forceCompleted: forceCompleted)
        let classification = status == .completed
            ? repository.raceClassification(year: year, raceId: race.id)
            : nil
        return ScheduleRaceCardData(
            id: race.id,
            race: race,
            round: race.round,
            chineseName: race.name,
            englishName: race.englishName,
            circuitName: officialCircuitName(for: race.circuitId)?.zh ?? race.circuit,
            circuitEnglishName: race.circuitEnglishName ?? officialCircuitName(for: race.circuitId)?.en,
            city: race.city,
            country: race.country,
            countryCode: normalizedCountryCode(race.countryFlag),
            dateRange: scheduleDateRange(for: race),
            status: status,
            chips: makeRaceChips(race),
            podium: status == .completed
                ? podiumItems(from: classification, repository: repository)
                : []
        )
    }

    static func makeRaceStatus(race: Race, nextRaceId: String?, forceCompleted: Bool) -> ScheduleRaceStatus {
        if forceCompleted { return .completed }
        switch race.effectiveStatus {
        case .done:
            return .completed
        case .live:
            return .live
        case .next, .upcoming:
            return race.id == nextRaceId ? .next : .upcoming
        case .unknown:
            return race.id == nextRaceId ? .next : .upcoming
        }
    }

    static func makeSessionPreviews(_ sessions: [Session]) -> [ScheduleSessionPreview] {
        let sorted = sessions.sorted { lhs, rhs in
            let leftIndex = sessionSortIndex(lhs)
            let rightIndex = sessionSortIndex(rhs)
            if leftIndex == rightIndex { return lhs.date < rhs.date }
            return leftIndex < rightIndex
        }
        return Array(sorted.prefix(5)).map { session in
            ScheduleSessionPreview(
                name: sessionDisplayName(session),
                time: sessionDisplayTime(session)
            )
        }
    }

    static func sessionSortIndex(_ session: Session) -> Int {
        let type = session.type.uppercased()
        switch type {
        case "FP1", "PRACTICE 1":
            return 10
        case "FP2", "PRACTICE 2":
            return 20
        case "FP3", "PRACTICE 3":
            return 30
        case "SQ", "SPRINT_QUALIFYING", "SPRINT QUALIFYING", "SPRINT SHOOTOUT":
            return 40
        case "SPR", "SPRINT":
            return 50
        case "Q", "QUALIFYING":
            return 60
        case "R", "RACE", "GRAND PRIX":
            return 70
        default:
            return 90
        }
    }

    static func sessionDisplayName(_ session: Session) -> String {
        switch session.type.uppercased() {
        case "FP1", "FP2", "FP3": return session.type.uppercased()
        case "Q", "QUALIFYING": return session.name.isEmpty ? "排位赛" : session.name
        case "R", "RACE": return "正赛"
        default: return session.name.isEmpty ? session.type : session.name
        }
    }

    static func sessionDisplayTime(_ session: Session) -> String {
        let weekday = session.startDate.map(weekdayFormatter.string(from:)) ?? String(session.date.prefix(3)).uppercased()
        let time = session.displayTime.components(separatedBy: " - ").first ?? session.time
        return "\(weekday) \(time)"
    }

    static func makeRaceChips(_ race: Race) -> [String] {
        let hasSprint = race.sessions.contains { session in
            let type = session.type.uppercased()
            return type.contains("SPRINT") || type == "SQ" || type == "SPR"
        }
        return hasSprint ? ["冲刺周末"] : []
    }

    static func podiumItems(from classification: ArchiveRaceClassification?, repository: PitlineRepositoryProtocol) -> [SchedulePodiumItem] {
        let classifiedResults = classification?.results
            .filter { $0.classifiedPosition != nil }
            .sorted { ($0.classifiedPosition ?? Int.max) < ($1.classifiedPosition ?? Int.max) }
        let podiumFromClassification = (1...3).compactMap { position -> SchedulePodiumItem? in
            guard let result = classifiedResults?.first(where: { $0.classifiedPosition == position }) else {
                return nil
            }
            return SchedulePodiumItem(
                position: "P\(position)",
                code: driverCode(driverId: result.driverId, driverName: result.driverName, repository: repository)
            )
        }
        if podiumFromClassification.count == 3 {
            return podiumFromClassification
        }

        return [
            SchedulePodiumItem(position: "P1", code: "--"),
            SchedulePodiumItem(position: "P2", code: "--"),
            SchedulePodiumItem(position: "P3", code: "--")
        ]
    }

    static func makeArchiveSummary(snapshot: PitlineSnapshot) -> ScheduleArchiveSummary {
        let driverChampion = snapshot.drivers.sorted { $0.rank < $1.rank }.first
        let constructorChampion = snapshot.teams.sorted { $0.rank < $1.rank }.first
        let finalRace = snapshot.races.sorted { $0.round > $1.round }.first
        return ScheduleArchiveSummary(
            title: "\(PitlineDisplayLocalizer.year(snapshot.season.year)) 赛季归档",
            racesText: "\(snapshot.races.count) 站比赛",
            driversChampion: "车手冠军: \(driverChampion?.code ?? "--")",
            constructorsChampion: "车队冠军: \(constructorChampion?.name ?? "--")",
            finalRound: "收官站: \(finalRace?.name ?? "--")"
        )
    }

    static func driverCode(driverId: String, driverName: String, repository: PitlineRepositoryProtocol) -> String {
        if let driver = repository.findDriver(driverId) {
            return driver.code
        }
        let words = driverName
            .split(separator: " ")
            .compactMap { $0.first }
        let code = String(words).uppercased()
        return code.isEmpty ? String(driverName.prefix(3)).uppercased() : code
    }

    static func normalizedCountryCode(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "un" }
        return trimmed.lowercased()
    }

    static func scheduleDateRange(for race: Race) -> String {
        if let start = race.weekendStartDate,
           let end = race.weekendEndDate {
            return compactScheduleDateRange(start: start, end: end)
        }
        if let start = race.weekendStartDate ?? race.raceStartDate {
            return "\(dayFormatter.string(from: start)) \(monthFormatter.string(from: start).uppercased())"
        }
        return normalizedLegacyDateRange(race.dateRange)
    }

    static func compactScheduleDateRange(start: Date, end: Date) -> String {
        let startMonth = monthFormatter.string(from: start).uppercased()
        let endMonth = monthFormatter.string(from: end).uppercased()
        let startDay = dayFormatter.string(from: start)
        let endDay = dayFormatter.string(from: end)

        if Calendar.current.isDate(start, inSameDayAs: end) {
            return "\(startDay) \(startMonth)"
        }
        if startMonth == endMonth {
            return "\(startDay)-\(endDay) \(endMonth)"
        }
        return "\(startDay) \(startMonth)-\(endDay) \(endMonth)"
    }

    static func normalizedLegacyDateRange(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.range(of: #"\d{2}\.\d{2}"#, options: .regularExpression) != nil {
            let parts = trimmed
                .replacingOccurrences(of: "–", with: "-")
                .components(separatedBy: "-")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            if let first = parts.first,
               let last = parts.last,
               let firstMonth = first.components(separatedBy: ".").first,
               let firstDay = first.components(separatedBy: ".").last,
               let lastMonth = last.components(separatedBy: ".").first,
               let lastDay = last.components(separatedBy: ".").last {
                let startMonth = monthSymbol(for: firstMonth)
                let endMonth = monthSymbol(for: lastMonth)
                if startMonth == endMonth {
                    return "\(firstDay)-\(lastDay) \(endMonth)"
                }
                return "\(firstDay) \(startMonth)-\(lastDay) \(endMonth)"
            }
        }
        return trimmed.replacingOccurrences(of: "–", with: "-")
    }

    static func monthSymbol(for month: String) -> String {
        guard let index = Int(month), (1...12).contains(index) else { return month.uppercased() }
        return ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"][index - 1]
    }

    static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "EEE"
        return formatter
    }()

    static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "dd"
        return formatter
    }()

    static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "MMM"
        return formatter
    }()
}
