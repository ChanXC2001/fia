import Foundation

struct HomeDashboardData: Hashable {
    var nextRace: HomeNextRaceInfo
    var seasonProgress: HomeSeasonProgress
    var weekendActions: [HomeActionEntry]
    var favoriteDriver: HomeFavoriteDriver
    var favoriteTeam: HomeFavoriteTeam
    var driverPK: HomePKComparison
    var teamPK: HomePKComparison
    var predictions: HomePredictionsPreview
    var standings: HomeStandingsPreview
    var widgetsWallpapers: HomeWidgetsWallpapersPreview

    static let mock = HomeDashboardData(
        nextRace: HomeNextRaceInfo(
            raceId: "canada",
            statusLabel: "下一站",
            englishName: "第 05 站 · Montréal · 加拿大",
            chineseName: "加拿大大奖赛",
            roundLabel: "第 05 站",
            circuitName: "吉尔·维伦纽夫赛道",
            dateRange: "05.23 - 05.24",
            location: "Montréal · 加拿大",
            previousWinner: "Max Verstappen",
            countdown: [
                HomeCountdownUnit(value: "17", label: "天"),
                HomeCountdownUnit(value: "19", label: "时"),
                HomeCountdownUnit(value: "21", label: "分")
            ]
        ),
        seasonProgress: HomeSeasonProgress(
            title: "2026 赛季",
            completedText: "已完成 3 / 22 站",
            currentRoundText: "当前第 05 站",
            completedRounds: 3,
            currentRound: 5,
            totalRounds: 22
        ),
        weekendActions: [
            HomeActionEntry(
                title: "提交预测",
                subtitle: "预测开放中",
                systemImage: "checkmark.seal",
                destination: .predictions
            ),
            HomeActionEntry(
                title: "查看赛程",
                subtitle: "查看本周末时间表",
                systemImage: "calendar",
                destination: .schedule
            ),
            HomeActionEntry(
                title: "进入实时中心",
                subtitle: "实时中心待命",
                systemImage: "dot.radiowaves.left.and.right",
                destination: .liveCenter
            ),
            HomeActionEntry(
                title: "添加小组件",
                subtitle: "快速添加赛历组件",
                systemImage: "square.grid.2x2",
                destination: .widgets
            )
        ],
        favoriteDriver: HomeFavoriteDriver(
            title: "车手",
            name: "A. Moreau",
            team: "Apex Racing",
            standing: "车手榜 P1",
            points: "87 分",
            visualDriver: nil,
            visualTeam: nil
        ),
        favoriteTeam: HomeFavoriteTeam(
            title: "车队",
            name: "Apex Racing",
            drivers: "Moreau · Reyes",
            standing: "车队榜 P1",
            points: "162 分",
            visualTeam: nil
        ),
        driverPK: HomePKComparison(
            mode: .driver,
            leftName: "A. Moreau",
            rightName: "L. Reyes",
            leftPoints: "87 分",
            rightPoints: "72 分",
            dimensions: [
                HomePKDimension(label: "积分", leftValue: "87", rightValue: "72"),
                HomePKDimension(label: "领奖台", leftValue: "4", rightValue: "3"),
                HomePKDimension(label: "胜场", leftValue: "2", rightValue: "1"),
                HomePKDimension(label: "冠军", leftValue: "0", rightValue: "0")
            ]
        ),
        teamPK: HomePKComparison(
            mode: .team,
            leftName: "Apex Racing",
            rightName: "Nova Motorsport",
            leftPoints: "162 分",
            rightPoints: "139 分",
            dimensions: [
                HomePKDimension(label: "积分", leftValue: "162", rightValue: "139"),
                HomePKDimension(label: "领奖台", leftValue: "8", rightValue: "6")
            ]
        ),
        predictions: HomePredictionsPreview(
            title: "赛前预测",
            status: "开放中",
            subtitle: "加拿大赛前预测开放中",
            slots: ["P1", "P2", "P3"]
        ),
        standings: HomeStandingsPreview(
            driverTitle: "车手榜预览",
            teamTitle: "车队榜预览",
            drivers: [
                HomeStandingItem(rank: 1, name: "A. Moreau", points: "87 分", pointsValue: 87),
                HomeStandingItem(rank: 2, name: "L. Reyes", points: "72 分", pointsValue: 72),
                HomeStandingItem(rank: 3, name: "N. Voss", points: "68 分", pointsValue: 68)
            ],
            teams: [
                HomeStandingItem(rank: 1, name: "Apex Racing", points: "162 分", pointsValue: 162),
                HomeStandingItem(rank: 2, name: "Nova Motorsport", points: "139 分", pointsValue: 139),
                HomeStandingItem(rank: 3, name: "Velocity GP", points: "121 分", pointsValue: 121)
            ]
        ),
        widgetsWallpapers: HomeWidgetsWallpapersPreview(
            title: "小组件与壁纸",
            subtitle: "个性化你的赛周桌面"
        )
    )
}

extension HomeDashboardData {
    static func current(
        snapshot: PitlineSnapshot,
        repository: PitlineRepositoryProtocol,
        liveActionSubtitle: String
    ) -> HomeDashboardData {
        let nextRace = repository.nextRace()
        let season = snapshot.season
        let favoriteDriver = repository.findDriver(snapshot.user.favoriteDriverId)
            ?? snapshot.drivers.sorted(by: { $0.rank < $1.rank }).first
        let favoriteDriverTeam = favoriteDriver.flatMap { repository.findTeam($0.teamId) }
        let favoriteTeam = repository.findTeam(snapshot.user.favoriteTeamId)
            ?? favoriteDriverTeam
            ?? snapshot.teams.sorted(by: { $0.rank < $1.rank }).first
        let driverPK = makeDriverPK(repository: repository, snapshot: snapshot)
        let teamPK = makeTeamPK(repository: repository, snapshot: snapshot)

        return HomeDashboardData(
            nextRace: nextRace.map {
                makeNextRaceInfo($0, repository: repository, seasonYear: season.year)
            } ?? mock.nextRace,
            seasonProgress: HomeSeasonProgress(
                title: "\(PitlineDisplayLocalizer.year(season.year)) 赛季",
                completedText: "已完成 \(season.completedRounds) / \(season.totalRounds) 站",
                currentRoundText: "当前第 \(String(format: "%02d", season.currentRound)) 站",
                completedRounds: season.completedRounds,
                currentRound: season.currentRound,
                totalRounds: season.totalRounds
            ),
            weekendActions: [
                HomeActionEntry(
                    title: "提交预测",
                    subtitle: "\(nextRace?.name ?? "下一站") 开放中",
                    systemImage: "checkmark.seal",
                    destination: .predictions
                ),
                HomeActionEntry(
                    title: "查看赛程",
                    subtitle: "\(season.completedRounds) 站已结束 · 查看赛程",
                    systemImage: "calendar",
                    destination: .schedule
                ),
                HomeActionEntry(
                    title: "进入实时中心",
                    subtitle: liveActionSubtitle,
                    systemImage: "dot.radiowaves.left.and.right",
                    destination: .liveCenter
                ),
                HomeActionEntry(
                    title: "添加小组件",
                    subtitle: "快速添加赛历组件",
                    systemImage: "square.grid.2x2",
                    destination: .widgets
                )
            ],
            favoriteDriver: makeFavoriteDriver(favoriteDriver, team: favoriteDriverTeam),
            favoriteTeam: makeFavoriteTeam(favoriteTeam, repository: repository),
            driverPK: driverPK,
            teamPK: teamPK,
            predictions: HomePredictionsPreview(
                title: "赛前预测",
                status: "开放中",
                subtitle: "\(nextRace?.name ?? "下一站") 赛前预测开放中",
                slots: ["P1", "P2", "P3"]
            ),
            standings: HomeStandingsPreview(
                driverTitle: "车手榜预览",
                teamTitle: "车队榜预览",
                drivers: snapshot.drivers
                    .sorted(by: { $0.rank < $1.rank })
                    .prefix(3)
                    .map { driver in
                        HomeStandingItem(
                            rank: driver.rank,
                            name: driver.name,
                            points: pointsText(driver.points),
                            pointsValue: driver.points,
                            driver: driver,
                            team: repository.findTeam(driver.teamId)
                        )
                    },
                teams: snapshot.teams
                    .sorted(by: { $0.rank < $1.rank })
                    .prefix(3)
                    .map { team in
                        HomeStandingItem(
                            rank: team.rank,
                            name: team.name,
                            points: pointsText(team.points),
                            pointsValue: team.points,
                            team: team
                        )
                    }
            ),
            widgetsWallpapers: mock.widgetsWallpapers
        )
    }

    private static func makeNextRaceInfo(
        _ race: Race,
        repository: PitlineRepositoryProtocol,
        seasonYear: Int
    ) -> HomeNextRaceInfo {
        let meta = repository.raceStatusMeta(race.effectiveStatus)
        return HomeNextRaceInfo(
            raceId: race.id,
            statusLabel: meta.label,
            englishName: race.englishName,
            chineseName: race.name,
            roundLabel: "R\(String(format: "%02d", race.round))",
            circuitName: PitlineDisplayLocalizer.circuitName(id: race.circuitId, fallback: race.circuit),
            dateRange: race.dateRange,
            location: race.displayLocation,
            previousWinner: previousWinnerText(for: race, repository: repository, seasonYear: seasonYear),
            countdown: [
                HomeCountdownUnit(value: race.countdown.days, label: "天"),
                HomeCountdownUnit(value: race.countdown.hours, label: "时"),
                HomeCountdownUnit(value: race.countdown.minutes, label: "分")
            ]
        )
    }

    private static func previousWinnerText(
        for race: Race,
        repository: PitlineRepositoryProtocol,
        seasonYear: Int
    ) -> String {
        guard let circuitId = race.circuitId,
              let summary = repository.circuitHistory(circuitId: circuitId)?
                  .races
                  .first(where: { $0.year < seasonYear && $0.winnerDriverName?.isEmpty == false }),
              let winner = PitlineDisplayLocalizer.driverName(summary.winnerDriverName) ?? summary.winnerDriverName
        else {
            return "待补充"
        }
        return winner
    }

    private static func makeFavoriteDriver(_ driver: Driver?, team: Team?) -> HomeFavoriteDriver {
        guard let driver else { return mock.favoriteDriver }
        return HomeFavoriteDriver(
            title: "车手",
            name: driver.name,
            team: team?.shortName ?? driver.teamId,
            standing: "车手榜 P\(driver.rank)",
            points: pointsText(driver.points),
            visualDriver: driver,
            visualTeam: team
        )
    }

    private static func makeFavoriteTeam(_ team: Team?, repository: PitlineRepositoryProtocol) -> HomeFavoriteTeam {
        guard let team else { return mock.favoriteTeam }
        let drivers = repository.driversByTeam(team.id)
            .sorted(by: { $0.rank < $1.rank })
            .map(\.code)
            .joined(separator: " / ")
        return HomeFavoriteTeam(
            title: "车队",
            name: team.name,
            drivers: drivers.isEmpty ? team.shortName : drivers,
            standing: "车队榜 P\(team.rank)",
            points: pointsText(team.points),
            visualTeam: team
        )
    }

    private static func makeDriverPK(
        repository: PitlineRepositoryProtocol,
        snapshot: PitlineSnapshot
    ) -> HomePKComparison {
        let left = repository.findDriver("max-verstappen")
            ?? snapshot.drivers.first(where: { $0.code == "VER" })
            ?? snapshot.drivers.sorted(by: { $0.rank < $1.rank }).first
        let right = repository.findDriver("charles-leclerc")
            ?? snapshot.drivers.first(where: { $0.code == "LEC" })
            ?? snapshot.drivers.sorted(by: { $0.rank < $1.rank }).dropFirst().first

        guard let left, let right else { return mock.driverPK }

        return HomePKComparison(
            mode: .driver,
            leftName: shortDriverName(left),
            rightName: shortDriverName(right),
            leftPoints: pointsText(left.points),
            rightPoints: pointsText(right.points),
            dimensions: [
                HomePKDimension(label: "积分", leftValue: "\(left.points)", rightValue: "\(right.points)"),
                HomePKDimension(label: "领奖台", leftValue: "\(left.podiums)", rightValue: "\(right.podiums)"),
                HomePKDimension(label: "胜场", leftValue: "\(left.wins)", rightValue: "\(right.wins)"),
                HomePKDimension(
                    label: "冠军",
                    leftValue: "\(driverTitles(left.id, repository: repository))",
                    rightValue: "\(driverTitles(right.id, repository: repository))"
                )
            ]
        )
    }

    private static func makeTeamPK(
        repository: PitlineRepositoryProtocol,
        snapshot: PitlineSnapshot
    ) -> HomePKComparison {
        let left = repository.findTeam("ferrari")
            ?? snapshot.teams.first(where: { $0.code == "FER" })
            ?? snapshot.teams.sorted(by: { $0.rank < $1.rank }).first
        let right = repository.findTeam("mclaren")
            ?? snapshot.teams.first(where: { $0.code == "MCL" })
            ?? snapshot.teams.sorted(by: { $0.rank < $1.rank }).dropFirst().first

        guard let left, let right else { return mock.teamPK }

        return HomePKComparison(
            mode: .team,
            leftName: left.name,
            rightName: right.name,
            leftPoints: pointsText(left.points),
            rightPoints: pointsText(right.points),
            dimensions: [
                HomePKDimension(label: "积分", leftValue: "\(left.points)", rightValue: "\(right.points)"),
                HomePKDimension(label: "领奖台", leftValue: "\(left.podiums)", rightValue: "\(right.podiums)"),
                HomePKDimension(label: "胜场", leftValue: "\(left.wins)", rightValue: "\(right.wins)")
            ]
        )
    }

    private static func driverTitles(_ driverId: String, repository: PitlineRepositoryProtocol) -> Int {
        repository.driverCareer(driverId)?.seasons.filter { $0.standing?.position == 1 }.count ?? 0
    }

    private static func shortDriverName(_ driver: Driver) -> String {
        let parts = driver.name.split(separator: "·")
        if let last = parts.last, !last.isEmpty {
            return String(last)
        }
        return driver.code
    }

    private static func pointsText(_ points: Int) -> String {
        "\(points) 分"
    }
}

struct HomeNextRaceInfo: Hashable {
    var raceId: String
    var statusLabel: String
    var englishName: String
    var chineseName: String
    var roundLabel: String
    var circuitName: String
    var dateRange: String
    var location: String
    var previousWinner: String
    var countdown: [HomeCountdownUnit]
}

struct HomeCountdownUnit: Hashable, Identifiable {
    var id: String { label }
    var value: String
    var label: String
}

struct HomeSeasonProgress: Hashable {
    var title: String
    var completedText: String
    var currentRoundText: String
    var completedRounds: Int
    var currentRound: Int
    var totalRounds: Int
}

struct HomeActionEntry: Hashable, Identifiable {
    var id: String { title }
    var title: String
    var subtitle: String
    var systemImage: String
    var destination: HomeActionDestination
}

enum HomeActionDestination: Hashable {
    case schedule
    case standings
    case widgets
    case liveCenter
    case placeholder(HomeFeaturePlaceholderKind)

    static let predictions: HomeActionDestination = .placeholder(.predictions)
}

struct HomeFavoriteDriver: Hashable {
    var title: String
    var name: String
    var team: String
    var standing: String
    var points: String
    var visualDriver: Driver?
    var visualTeam: Team?
}

struct HomeFavoriteTeam: Hashable {
    var title: String
    var name: String
    var drivers: String
    var standing: String
    var points: String
    var visualTeam: Team?
}

enum HomePKMode: String, CaseIterable, Hashable {
    case driver
    case team

    var title: String {
        switch self {
        case .driver: return "车手 PK"
        case .team: return "车队 PK"
        }
    }
}

struct HomePKComparison: Hashable {
    var mode: HomePKMode
    var leftName: String
    var rightName: String
    var leftPoints: String
    var rightPoints: String
    var dimensions: [HomePKDimension]
}

struct HomePKDimension: Hashable, Identifiable {
    var id: String { label }
    var label: String
    var leftValue: String
    var rightValue: String
}

struct HomePredictionsPreview: Hashable {
    var title: String
    var status: String
    var subtitle: String
    var slots: [String]
}

struct HomeStandingsPreview: Hashable {
    var driverTitle: String
    var teamTitle: String
    var drivers: [HomeStandingItem]
    var teams: [HomeStandingItem]
}

struct HomeStandingItem: Hashable, Identifiable {
    var id: Int { rank }
    var rank: Int
    var name: String
    var points: String
    var pointsValue: Int
    var driver: Driver? = nil
    var team: Team? = nil
}

struct HomeWidgetsWallpapersPreview: Hashable {
    var title: String
    var subtitle: String
}

enum HomeFeaturePlaceholderKind: String, Hashable {
    case predictions
    case customPK
    case favoriteDriver
    case favoriteTeam
    case widgets
    case wallpapers
    case postRaceRatings
    case raceReminder
    case raceResults
    case seasonOverview

    var title: String {
        switch self {
        case .predictions: return "赛前预测"
        case .customPK: return "我的对比"
        case .favoriteDriver: return "关注车手"
        case .favoriteTeam: return "关注车队"
        case .widgets: return "小组件"
        case .wallpapers: return "壁纸"
        case .postRaceRatings: return "赛后评分"
        case .raceReminder: return "比赛提醒"
        case .raceResults: return "查看赛果"
        case .seasonOverview: return "赛季总览"
        }
    }

    var subtitle: String {
        switch self {
        case .predictions:
            return "该模块已预留预测入口，后续将接入完整的赛前提交与结果回看。"
        case .customPK:
            return "对比入口已保留，后续可扩展为车手、车队和自定义维度 PK。"
        case .favoriteDriver:
            return "关注车手详情入口已保留，后续可接入个人趋势、近期表现和提醒。"
        case .favoriteTeam:
            return "关注车队详情入口已保留，后续可接入车队状态、积分趋势和周末目标。"
        case .widgets:
            return "小组件入口已保留，后续将接入主屏、锁屏和赛历组件配置。"
        case .wallpapers:
            return "壁纸入口已保留，后续将接入赛周壁纸与个性化导出。"
        case .postRaceRatings:
            return "评分入口已保留，后续将接入赛后车手与车队评分。"
        case .raceReminder:
            return "提醒入口已保留，后续可接入系统日历、通知和赛前提醒。"
        case .raceResults:
            return "赛果入口已保留，后续将接入完整正赛结果、领奖台和关键事件。"
        case .seasonOverview:
            return "赛季总览入口已保留，后续将接入完整赛历、冠军、积分和年度故事。"
        }
    }

    var systemImage: String {
        switch self {
        case .predictions: return "checkmark.seal"
        case .customPK: return "arrow.left.arrow.right"
        case .favoriteDriver: return "person.crop.circle.badge.heart"
        case .favoriteTeam: return "heart.circle"
        case .widgets: return "square.grid.2x2"
        case .wallpapers: return "photo"
        case .postRaceRatings: return "star.bubble"
        case .raceReminder: return "bell.badge"
        case .raceResults: return "trophy"
        case .seasonOverview: return "calendar.badge.clock"
        }
    }
}
