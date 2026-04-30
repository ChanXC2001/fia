import Foundation
import Observation

/// Repository protocol — mirrors `pitline-repository.js`.
/// Current first-phase implementation is synchronous and bundle-backed; a remote
/// implementation can adopt the same contract after the mock data boundary stabilizes.
protocol PitlineRepositoryProtocol: Sendable {
    func snapshot() -> PitlineSnapshot
    func findTeam(_ id: String) -> Team?
    func findDriver(_ id: String) -> Driver?
    func findRace(_ id: String) -> Race?
    func driversByTeam(_ teamId: String) -> [Driver]
    func nextRace() -> Race?
    func raceStatusMeta(_ status: RaceStatus) -> StatusMeta
    func sessionStatusMeta(_ status: RaceSessionStatus) -> StatusMeta
}

struct StatusMeta {
    var label: String
    var tone: String   // "blue" / "neutral" / "muted" / "red" / "live" / "soon" / "done" / "idle"
}

/// Local bundle-backed implementation. Loads the generated current-season
/// snapshot first, then falls back to `MockData.json`, then to a minimal
/// in-memory snapshot if bundled fixtures are unavailable.
final class LocalRepository: PitlineRepositoryProtocol {
    private struct SnapshotResource: Sendable {
        let name: String
        let description: String
    }

    private static let snapshotResources: [SnapshotResource] = [
        SnapshotResource(
            name: "PitlineSnapshot.2026",
            description: "generated 2026 app snapshot"
        ),
        SnapshotResource(
            name: "MockData",
            description: "legacy mock data fixture"
        )
    ]

    private let data: PitlineSnapshot
    private let teamsById: [String: Team]
    private let driversById: [String: Driver]
    private let racesById: [String: Race]
    private let driversByTeamId: [String: [Driver]]
    private let nextRaceValue: Race?

    /// Phase 3C: pass a `targetYear` to load a specific season. When `nil`
    /// (default) the shell's own season is used — preserves Phase 3B
    /// behaviour for callers that don't care about season switching.
    init(targetYear: Int? = nil) {
        let data = Self.loadSnapshot(targetYear: targetYear)
        self.data = data
        self.teamsById = Dictionary(uniqueKeysWithValues: data.teams.map { ($0.id, $0) })
        self.driversById = Dictionary(uniqueKeysWithValues: data.drivers.map { ($0.id, $0) })
        self.racesById = Dictionary(uniqueKeysWithValues: data.races.map { ($0.id, $0) })
        self.driversByTeamId = Dictionary(grouping: data.drivers, by: \.teamId)
        self.nextRaceValue = data.races.first(where: { $0.status == .next }) ?? data.races.first
    }

    private static func loadSnapshot(targetYear: Int?) -> PitlineSnapshot {
        // Phase 3B/3C loading order:
        //   1. JSON shell (gives us LiveRace / User / Widgets / etc.)
        //   2. SQLite overlay — Phase 3C uses `targetYear` so the season
        //      selector can pick any year present in the archive.
        //   3. If either step fails, the surviving layer carries the load.
        var snapshot = loadJSONShell()
        let year = targetYear ?? snapshot.season.year
        if let overlay = applySQLiteOverlay(to: snapshot, year: year) {
            snapshot = overlay
        }
        return snapshot
    }

    private static func loadJSONShell() -> PitlineSnapshot {
        let decoder = JSONDecoder()
        var failures: [String] = []

        for resource in snapshotResources {
            guard let url = Bundle.main.url(forResource: resource.name, withExtension: "json") else {
                failures.append("\(resource.name).json not found in bundle")
                continue
            }

            do {
                let raw = try Data(contentsOf: url)
                let snapshot = try decoder.decode(PitlineSnapshot.self, from: raw)
                #if DEBUG
                print("PITLINE LocalRepository loaded \(resource.description): \(resource.name).json")
                #endif
                return snapshot
            } catch {
                failures.append("Failed to load \(resource.name).json: \(error)")
            }
        }

        let reason = failures.isEmpty ? "No snapshot resources configured" : failures.joined(separator: "; ")
        return fallbackSnapshot(reason: reason)
    }

    /// Phase 3B: layer the bundled SQLite archive on top of the JSON shell.
    /// Phase 3C extends this to accept an explicit `year` parameter so the
    /// season picker can request any historical season.
    /// Returns `nil` if the SQLite resource is missing or fails to open —
    /// the JSON shell stands alone in that case.
    private static func applySQLiteOverlay(to shell: PitlineSnapshot,
                                           year: Int) -> PitlineSnapshot? {
        guard let url = Bundle.main.url(
            forResource: "PitlineArchive",
            withExtension: "sqlite"
        ) else {
            #if DEBUG
            print("PITLINE LocalRepository: PitlineArchive.sqlite not bundled — JSON-only path")
            #endif
            return nil
        }
        guard let loader = SQLiteSnapshotLoader(url: url) else {
            #if DEBUG
            print("PITLINE LocalRepository: SQLite open failed at \(url.path)")
            #endif
            return nil
        }
        guard let result = loader.load(year: year) else {
            #if DEBUG
            print("PITLINE LocalRepository: SQLite has no rows for year \(year)")
            #endif
            return nil
        }
        var merged = shell
        merged.season = result.season
        merged.teams = result.teams
        merged.drivers = result.drivers
        merged.races = result.races
        #if DEBUG
        print("PITLINE LocalRepository: SQLite overlay applied (year=\(result.season.year), races=\(result.races.count), drivers=\(result.drivers.count), teams=\(result.teams.count))")
        #endif
        return merged
    }

    /// Phase 3C: enumerate the seasons present in the bundled SQLite
    /// archive. Used by `AppStore.availableSeasons` to populate the season
    /// picker. Returns the seasons in descending order (newest first), or
    /// an empty array if the archive is missing.
    static func discoverAvailableSeasons() -> [Int] {
        guard let url = Bundle.main.url(
            forResource: "PitlineArchive",
            withExtension: "sqlite"
        ) else { return [] }
        guard let connection = SQLiteConnection(url: url) else { return [] }
        let rows = connection.query(
            "SELECT year FROM seasons ORDER BY year DESC"
        ) { row -> Int? in
            row.int(0)
        }
        return rows.compactMap { $0 }
    }

    private static func fallbackSnapshot(reason: String) -> PitlineSnapshot {
        #if DEBUG
        print("PITLINE LocalRepository fallback: \(reason)")
        #endif
        return .repositoryFallback
    }

    func snapshot() -> PitlineSnapshot { data }

    func findTeam(_ id: String) -> Team? {
        teamsById[id]
    }

    func findDriver(_ id: String) -> Driver? {
        driversById[id]
    }

    func findRace(_ id: String) -> Race? {
        racesById[id]
    }

    func driversByTeam(_ teamId: String) -> [Driver] {
        driversByTeamId[teamId, default: []]
    }

    func nextRace() -> Race? {
        nextRaceValue
    }

    func raceStatusMeta(_ status: RaceStatus) -> StatusMeta {
        switch status {
        case .next:     return StatusMeta(label: "下一站", tone: "blue")
        case .upcoming: return StatusMeta(label: "即将到来", tone: "neutral")
        case .done:     return StatusMeta(label: "已结束", tone: "muted")
        case .live:     return StatusMeta(label: "进行中", tone: "red")
        case .unknown:  return StatusMeta(label: "即将到来", tone: "neutral")
        }
    }

    func sessionStatusMeta(_ status: RaceSessionStatus) -> StatusMeta {
        switch status {
        case .done:    return StatusMeta(label: "已结束", tone: "done")
        case .soon:    return StatusMeta(label: "即将开始", tone: "soon")
        case .live:    return StatusMeta(label: "进行中", tone: "live")
        case .idle:    return StatusMeta(label: "未开始", tone: "idle")
        case .unknown: return StatusMeta(label: "未开始", tone: "idle")
        }
    }
}

private extension PitlineSnapshot {
    static let repositoryFallback = PitlineSnapshot(
        source: DataSource(
            label: "PITLINE local fallback snapshot",
            updatedAt: "fallback",
            links: []
        ),
        user: UserPreference(
            name: "F1 车迷",
            handle: "@pitline",
            favoriteDriverId: "fallback-driver",
            favoriteTeamId: "fallback-team"
        ),
        season: Season(
            year: 2026,
            currentRound: 0,
            completedRounds: 0,
            totalRounds: 1,
            phase: "本地数据待恢复"
        ),
        teams: [
            Team(
                id: "fallback-team",
                rank: 1,
                name: "PITLINE Mock Team",
                shortName: "PITLINE",
                code: "PIT",
                country: "本地",
                color: "#1d4ed8",
                accent: "#93c5fd",
                points: 0,
                wins: 0,
                podiums: 0,
                trend: 0,
                recent: ["-"]
            )
        ],
        drivers: [
            Driver(
                id: "fallback-driver",
                rank: 1,
                number: "00",
                name: "PITLINE 车手",
                latinName: "Pitline Driver",
                code: "PIT",
                nationality: "本地",
                teamId: "fallback-team",
                points: 0,
                wins: 0,
                podiums: 0,
                poles: 0,
                dnfs: 0,
                trend: 0,
                seasonPoints: [0],
                recent: ["-"]
            )
        ],
        races: [
            Race(
                id: "fallback-race",
                round: 0,
                status: .upcoming,
                countryFlag: "GB",
                name: "数据恢复中",
                englishName: "Fallback Race",
                circuit: "PITLINE Mock Circuit",
                city: "Local",
                country: "本地",
                dateRange: "待定",
                localStart: "待定",
                timezone: "Local",
                weather: "待更新",
                countdown: CountdownFixture(days: "--", hours: "--", minutes: "--"),
                stats: [
                    RaceStat(label: "状态", value: "待恢复", unit: "")
                ],
                sessions: [
                    Session(type: "race", name: "正赛", date: "待定", time: "待定", status: .soon)
                ],
                trackMap: nil
            )
        ],
        quickActions: [
            QuickAction(
                id: "stats",
                label: "数据状态",
                sublabel: "等待本地数据恢复",
                icon: "chart",
                tone: "#1d4ed8"
            )
        ],
        quickActionPanels: [
            "stats": QuickActionPanel(
                title: "本地数据待恢复",
                summary: "MockData.json 当前不可用,应用已切换到最小 fallback 数据以保持界面可打开。",
                metric: "--",
                label: "fallback"
            )
        ],
        contentCards: [
            ContentCard(
                id: "radio",
                type: "SYSTEM",
                title: "Mock 数据待恢复",
                subtitle: "请检查本地数据文件",
                meta: "PITLINE fallback",
                tone: "#1d4ed8"
            )
        ],
        widgetTemplates: [
            WidgetTemplate(
                id: "countdown",
                name: "比赛倒计时",
                type: "主屏",
                size: "中尺寸",
                tone: 0,
                description: "本地 fallback 模板"
            )
        ],
        widgetThemes: [
            WidgetTheme(
                id: "white",
                name: "默认主题",
                description: "本地 fallback 主题",
                tone: "light"
            )
        ],
        liveRace: LiveRace(
            id: "fallback-live",
            raceId: "fallback-race",
            status: "数据待恢复",
            lap: 0,
            totalLaps: 1,
            leaderDriverId: "fallback-driver",
            leaderTeamId: "fallback-team",
            tyre: "M",
            gap: "--",
            nextUpdate: "等待本地 Mock 数据恢复",
            eventTypes: [
                LiveEventType(id: "all", label: "全部")
            ],
            events: [
                LiveEvent(
                    id: "fallback-event",
                    type: "all",
                    time: "--",
                    label: "本地数据待恢复",
                    detail: "MockData.json 缺失或解析失败,当前使用最小 fallback 数据。",
                    position: "--",
                    tone: "system"
                )
            ],
            standings: [
                LiveStanding(position: 1, driverId: "fallback-driver", gap: "--")
            ]
        )
    )
}

// MARK: - Shared instance + Environment injection

@MainActor
@Observable
final class AppStore {
    private(set) var repository: PitlineRepositoryProtocol
    private(set) var snapshot: PitlineSnapshot

    /// Bumps every time the system time zone changes. SwiftUI subscribers
    /// (typically the root view via `.id(store.timezoneRevision)`) re-evaluate
    /// when this value changes, which lets `Race.displayLocalStart` and
    /// friends pick up `TimeZone.current` without a force-relaunch.
    /// Closes Phase 2E known-limitation 2E-TZ-1.
    var timezoneRevision: Int = 0

    /// Phase 3C: the season the user has currently selected. Defaults to
    /// the JSON shell's own `season.year` (the live current season).
    /// `RootShell` couples its `.id()` to this so changing the season
    /// rebuilds every time-rendering view with the new data.
    private(set) var selectedSeason: Int

    /// Phase 3C: the seasons available in the bundled SQLite archive,
    /// newest first. Discovered once at init from the SQLite archive;
    /// empty when SQLite is unavailable.
    let availableSeasons: [Int]

    init(repository: PitlineRepositoryProtocol? = nil) {
        let repository = repository
            ?? LocalRepository(targetYear: Self.resolveInitialSeason())
        self.repository = repository
        let snapshot = repository.snapshot()
        self.snapshot = snapshot
        self.selectedSeason = snapshot.season.year
        self.availableSeasons = LocalRepository.discoverAvailableSeasons()
        startObservingTimeZoneChanges()
    }

    /// Phase 3C dev hook: respect `PITLINE_INITIAL_SEASON=YYYY` to launch
    /// directly into a specific archive season. Used by the season-matrix
    /// screenshot capture (mirrors the `TZ` env-var pattern from Phase 2E).
    /// Production launches do not set this; ignored if the value is not
    /// a parseable integer.
    private static func resolveInitialSeason() -> Int? {
        guard let raw = ProcessInfo.processInfo.environment["PITLINE_INITIAL_SEASON"],
              let year = Int(raw) else { return nil }
        return year
    }

    /// Phase 3C: rebuild the repository for a different archive year.
    /// Called from `SeasonPicker`. No-op when `year == selectedSeason`.
    /// Does nothing when `year` is not present in `availableSeasons`.
    func switchSeason(_ year: Int) {
        guard year != selectedSeason else { return }
        guard availableSeasons.contains(year) else { return }
        let newRepository = LocalRepository(targetYear: year)
        self.repository = newRepository
        self.snapshot = newRepository.snapshot()
        self.selectedSeason = year
        #if DEBUG
        print("PITLINE AppStore: switched to \(year) season (\(snapshot.races.count) races)")
        #endif
    }

    private func startObservingTimeZoneChanges() {
        Task { @MainActor [weak self] in
            let stream = NotificationCenter.default
                .notifications(named: .NSSystemTimeZoneDidChange)
            for await _ in stream {
                guard let self else { break }
                self.timezoneRevision &+= 1
            }
        }
    }

    var favoriteDriver: Driver? {
        repository.findDriver(snapshot.user.favoriteDriverId)
    }

    var favoriteTeam: Team? {
        repository.findTeam(snapshot.user.favoriteTeamId)
    }

    var nextRace: Race? {
        repository.nextRace()
    }
}
