import SwiftUI

/// PITLINE icon namespace — centralises SF Symbol names.
/// Per whitepaper §3.6 / §8: icons live in one place, pages reference them
/// by semantic name, never by raw string.
enum PTIcon {

    // Tab bar
    static let home      = "house.fill"
    static let schedule  = "calendar"
    static let standings = "trophy.fill"
    static let widgets   = "square.grid.2x2.fill"
    static let profile   = "person.fill"

    // Common UI
    static let chevron      = "chevron.right"
    static let chevronLeft  = "chevron.left"
    static let close        = "xmark"
    static let more         = "ellipsis"
    static let plus         = "plus"
    static let check        = "checkmark"
    static let bell         = "bell.fill"
    static let gear         = "gearshape.fill"
    static let watch        = "applewatch"

    // Race / session
    static let flag      = "flag.checkered"
    static let trophy    = "trophy.fill"
    static let clock     = "clock.fill"
    static let cloud     = "cloud.fill"
    static let chart     = "chart.bar.fill"
    static let book      = "book.fill"
    static let school    = "graduationcap.fill"
    static let flame     = "flame.fill"

    // Trends
    static let arrowUp   = "arrow.up"
    static let arrowDown = "arrow.down"

    /// Map a F11 icon name (used in `QuickAction.icon`) to a SF Symbol.
    static func resolve(_ name: String) -> String {
        switch name {
        case "chart":    return chart
        case "book":     return book
        case "school":   return school
        case "flame":    return flame
        case "home":     return home
        case "calendar": return schedule
        case "trophy":   return standings
        case "grid":     return widgets
        case "user":     return profile
        case "flag":     return flag
        case "clock":    return clock
        case "cloud":    return cloud
        case "watch":    return watch
        case "bell":     return bell
        default:         return widgets
        }
    }
}
