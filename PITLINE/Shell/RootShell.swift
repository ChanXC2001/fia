import SwiftUI

/// Root view — owns tab + path state.
///
/// Architecture:
/// - Uses iOS 26 native `TabView` + `Tab`. On iOS 26 this automatically
///   renders the Liquid Glass floating capsule (the App Store-style bar
///   the user requested), with proper safe-area insets handled by the system.
/// - `.tabBarMinimizeBehavior(.onScrollDown)` is the iOS 26 feature that
///   shrinks the tab bar when scrolling down — the same behavior the user
///   sees in App Store, Music, Photos.
/// - Each tab gets its own NavigationStack so back stacks don't bleed.
/// - Tab root views hide their navigation bar (we use the custom AppHeader);
///   pushed detail views show theirs (with the LogoMark in the principal slot).
struct RootShell: View {
    @State private var store = AppStore()
    @State private var selection: PitlineTab = .home
    @State private var paths: [PitlineTab: [PitlineDestination]] = [:]

    var body: some View {
        TabView(selection: $selection) {
            Tab("首页", systemImage: "house.fill", value: .home) {
                rootStack(for: .home) { DashboardScreen() }
            }
            Tab("赛程", systemImage: "calendar", value: .schedule) {
                rootStack(for: .schedule) { ScheduleScreen() }
            }
            Tab("榜单", systemImage: "trophy.fill", value: .standings) {
                rootStack(for: .standings) { StandingsScreen() }
            }
            Tab("小组件", systemImage: "square.grid.2x2.fill", value: .widgets) {
                rootStack(for: .widgets) { WidgetsScreen() }
            }
            Tab("我的", systemImage: "person.fill", value: .profile) {
                rootStack(for: .profile) { ProfileScreen() }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .environment(store)
        .environment(\.openLiveRace, OpenLiveRaceAction {
            paths[selection, default: []].append(.liveRace)
        })
        .environment(\.openTab, OpenTabAction { tab in selection = tab })
        .environment(\.openDestination, OpenDestinationAction { destination in
            paths[selection, default: []].append(destination)
        })
        // Phase 2E fix 2E-TZ-1 + Phase 3C: re-identify the TabView when
        // either the system time zone changes or the user picks a different
        // archive season. A composite identity ensures both signals trigger
        // a fresh evaluation of every time-rendering / data-bound view.
        .id("tz=\(store.timezoneRevision)|season=\(store.selectedSeason)")
    }

    @ViewBuilder
    private func rootStack<Root: View>(for tab: PitlineTab,
                                        @ViewBuilder root: () -> Root) -> some View {
        NavigationStack(path: Binding(
            get: { paths[tab, default: []] },
            set: { paths[tab] = $0 }
        )) {
            ZStack {
                ScreenBackground()
                root()
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: PitlineDestination.self) { destination in
                switch destination {
                case .race(let id):    RaceDetailScreen(raceId: id)
                case .driver(let id):  DriverDetailScreen(driverId: id)
                case .team(let id):    TeamDetailScreen(teamId: id)
                case .liveRace:        LiveRaceScreen()
                }
            }
        }
    }
}

// MARK: - Cross-tree actions (navigation)

struct OpenLiveRaceAction {
    var perform: () -> Void
    func callAsFunction() { perform() }
}

struct OpenDestinationAction {
    var perform: (PitlineDestination) -> Void
    func callAsFunction(_ destination: PitlineDestination) { perform(destination) }
}

struct OpenTabAction {
    var perform: (PitlineTab) -> Void
    func callAsFunction(_ tab: PitlineTab) { perform(tab) }
}

private struct OpenLiveRaceKey: EnvironmentKey {
    static let defaultValue = OpenLiveRaceAction(perform: {})
}

private struct OpenTabKey: EnvironmentKey {
    static let defaultValue = OpenTabAction(perform: { _ in })
}

private struct OpenDestinationKey: EnvironmentKey {
    static let defaultValue = OpenDestinationAction(perform: { _ in })
}

extension EnvironmentValues {
    var openLiveRace: OpenLiveRaceAction {
        get { self[OpenLiveRaceKey.self] }
        set { self[OpenLiveRaceKey.self] = newValue }
    }
    var openTab: OpenTabAction {
        get { self[OpenTabKey.self] }
        set { self[OpenTabKey.self] = newValue }
    }
    var openDestination: OpenDestinationAction {
        get { self[OpenDestinationKey.self] }
        set { self[OpenDestinationKey.self] = newValue }
    }
}

#Preview("PITLINE Root") {
    RootShell()
}
