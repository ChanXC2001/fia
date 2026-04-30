import SwiftUI

/// One destination per detail page. Pushed onto a NavigationStack.
enum PitlineDestination: Hashable {
    case race(String)     // race id
    case driver(String)   // driver id
    case team(String)     // team id
    case liveRace         // live race center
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
        case .widgets: return "小组件"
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
