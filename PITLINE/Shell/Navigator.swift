import SwiftUI

/// One destination per detail page. Pushed onto a NavigationStack.
enum PitlineDestination: Hashable {
    case race(String)     // race id
    case seasonRace(year: Int, raceId: String)
    case driver(String)   // driver id
    case team(String)     // team id
    case liveRace(String?) // optional race-scoped live center
    case seasonOverview(year: Int)
    case picksPrediction(year: Int, raceId: String)
    case postRaceRating(year: Int, raceId: String)
    case featurePlaceholder(HomeFeaturePlaceholderKind)
}

/// Active tab on the bottom bar.
enum PitlineTab: String, CaseIterable, Identifiable {
    case home, schedule, standings, widgets, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .schedule: return "赛程"
        case .standings: return "榜单"
        case .widgets: return "更多"
        case .profile: return "我的"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .schedule: return "calendar"
        case .standings: return "trophy.fill"
        case .widgets: return "square.grid.2x2.fill"
        case .profile: return "person.fill"
        }
    }
}
