import SwiftUI

/// Pushed live race center — opened from anywhere via the
/// `\.openLiveRace` environment action. Mirrors F11 `LiveRacePage`.
///
/// Features:
/// - Lap odometer with auto-tick (every 7.2 s, matching F11 `LAP_TICK_INTERVAL`)
/// - Smooth race progress bar
/// - Top-3 live standings
/// - Filterable event timeline (overtake / pit / flag / system / all)
/// - Lock-screen + Dynamic-Island previews of the (future) Live Activity
struct LiveRaceScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination

    @State private var activeType: String = "all"
    @State private var autoStart = true
    @State private var currentLap: Int = 0

    /// Same cadence as F11.
    private let lapTickInterval: TimeInterval = 7.2

    var body: some View {
        let live = store.snapshot.liveRace
        let race = store.repository.findRace(live.raceId)
        let leader = store.repository.findDriver(live.leaderDriverId)
        let team = store.repository.findTeam(live.leaderTeamId)
        let progress = Double(currentLap) / Double(max(live.totalLaps, 1))

        ScrollView {
            VStack(spacing: PTSpacing.md) {
                if let race, let leader, let team {
                    HeroBlock(race: race, live: live, leader: leader, team: team,
                              currentLap: currentLap, progress: progress) {
                        openDestination(.race(race.id))
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                } else {
                    EmptyStateView(
                        title: "实时模拟数据待校准",
                        message: "当前快照中的实时比赛引用不完整，请先检查 LiveRace 的 race、leader 和 team 关联。"
                    )
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                StandingsStrip(standings: live.standings)
                    .padding(.horizontal, PTSpacing.screenEdge)

                SectionHeader(title: "实时赛况", meta: live.nextUpdate)
                EventFilter(types: live.eventTypes, selection: $activeType)
                EventTimeline(events: filteredEvents(live: live))
                    .padding(.horizontal, PTSpacing.screenEdge)

                if let race, let team {
                    SectionHeader(title: "实时活动预览")
                    HStack(alignment: .top, spacing: 12) {
                        LockScreenPreview(race: race, currentLap: currentLap, totalLaps: live.totalLaps)
                        DynamicIslandPreview(team: team, currentLap: currentLap, totalLaps: live.totalLaps)
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                AutoStartCard(autoStart: $autoStart)
                    .padding(.horizontal, PTSpacing.screenEdge)
            }
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.xxl)
        }
        .scrollIndicators(.hidden)
        .pitlineBackground()
        .navigationTitle("实时模拟")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: live.id) {
            currentLap = live.lap
            await runLapTicker(totalLaps: live.totalLaps)
        }
    }

    private func runLapTicker(totalLaps: Int) async {
        while !Task.isCancelled, currentLap < totalLaps {
            do {
                try await Task.sleep(nanoseconds: UInt64(lapTickInterval * 1_000_000_000))
            } catch {
                break
            }

            if !Task.isCancelled, currentLap < totalLaps {
                withAnimation(Motion.smooth) {
                    currentLap += 1
                }
            }
        }
    }

    private func filteredEvents(live: LiveRace) -> [LiveEvent] {
        if activeType == "all" { return live.events }
        return live.events.filter { $0.type == activeType }
    }
}

// MARK: - Hero block

private struct HeroBlock: View {
    var race: Race
    var live: LiveRace
    var leader: Driver
    var team: Team
    var currentLap: Int
    var progress: Double
    var onOpenRace: () -> Void

    var body: some View {
        let palette = TeamPalette(team: team)

        VStack(spacing: 16) {
            HStack {
                LiveBadge()
                Spacer()
                Button {
                    onOpenRace()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "flag.checkered").font(.system(size: 12, weight: .semibold))
                        Text("赛站详情").font(PTFont.footnoteMedium)
                    }
                    .foregroundStyle(PTColor.textPrimary)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.55), lineWidth: 0.5))
                }
                .buttonStyle(.pressable)
            }

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(race.name).font(PTFont.heroTitle).foregroundStyle(PTColor.textPrimary)
                    if let firstStat = race.stats.first {
                        Text("\(race.circuit) · \(firstStat.value) \(firstStat.unit)")
                            .font(PTFont.footnote).foregroundStyle(PTColor.textSecondary)
                    } else {
                        Text(race.circuit).font(PTFont.footnote).foregroundStyle(PTColor.textSecondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(live.status).font(PTFont.cardTitle).foregroundStyle(PTColor.textPrimary)
                    Text(race.displayLocalStart).font(PTFont.caption).foregroundStyle(PTColor.textSecondary)
                }
            }

            // Stat grid
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                LiveStatTile(label: "当前圈数") {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Odometer(value: currentLap, font: .system(size: 28, weight: .heavy, design: .rounded).monospacedDigit())
                        Text("/\(live.totalLaps)")
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)
                    }
                }
                LiveStatTile(label: "领先车手") {
                    Text(leader.code).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(PTColor.textPrimary)
                }
                LiveStatTile(label: "轮胎") {
                    TyreBadge(compound: live.tyre)
                        .frame(maxWidth: .infinity)
                }
                LiveStatTile(label: "领先间隔") {
                    Text(live.gap)
                        .font(.system(size: 18, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                }
            }

            // Progress bar
            VStack(alignment: .leading, spacing: 6) {
                RaceProgressBar(progress: progress)
                HStack {
                    Text("进度 \(Int(progress * 100))%")
                        .font(PTFont.caption).foregroundStyle(PTColor.textSecondary)
                    Spacer()
                    Text("\(currentLap) / \(live.totalLaps) 圈")
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                }
            }
        }
        .environment(\.teamPalette, palette)
        .padding(PTSpacing.lg)
        .background(
            ZStack {
                PTColor.surfaceElevated
                palette.primary.opacity(0.08)
                palette.accent.opacity(0.10)
            }
            .clipShape(RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        )
        .specularRim(cornerRadius: PTRadius.hero)
        .elevation(2)
    }
}

private struct LiveStatTile<Content: View>: View {
    var label: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(PTFont.caption).foregroundStyle(PTColor.textSecondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5))
    }
}

// MARK: - Live standings strip

private struct StandingsStrip: View {
    @Environment(AppStore.self) private var store
    var standings: [LiveStanding]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(standings, id: \.driverId) { item in
                    if let driver = store.repository.findDriver(item.driverId),
                       let team = store.repository.findTeam(driver.teamId) {
                        StandingTile(position: item.position, driver: driver, team: team, gap: item.gap)
                    }
                }
            }
        }
        .scrollClipDisabled()
    }
}

private struct StandingTile: View {
    var position: Int
    var driver: Driver
    var team: Team
    var gap: String

    var body: some View {
        HStack(spacing: 10) {
            Text("P\(position)")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(positionColor, in: Circle())
            DriverAsset(team: team, size: .small)
            VStack(alignment: .leading, spacing: 2) {
                Text(driver.code).font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(PTColor.textPrimary)
                Text(gap).font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(PTColor.textSecondary)
            }
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5))
    }

    private var positionColor: Color {
        switch position {
        case 1: return Color(hex: 0xC8A04A)   // gold
        case 2: return Color(hex: 0x8E96A1)   // silver
        case 3: return Color(hex: 0xB57644)   // bronze
        default: return PTColor.textSecondary
        }
    }
}

// MARK: - Event filter & timeline

private struct EventFilter: View {
    var types: [LiveEventType]
    @Binding var selection: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(types, id: \.id) { type in
                    Button {
                        withAnimation(Motion.spring) { selection = type.id }
                    } label: {
                        Text(type.label)
                            .font(PTFont.footnoteMedium)
                            .foregroundStyle(selection == type.id ? .white : PTColor.textSecondary)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(selection == type.id ? AnyShapeStyle(PTColor.primary) : AnyShapeStyle(.thinMaterial),
                                        in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.55), lineWidth: 0.5))
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
        }
        .scrollClipDisabled()
    }
}

private struct EventTimeline: View {
    var events: [LiveEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(events, id: \.id) { event in
                EventTimelineRow(event: event)
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .opacity
                    ))
            }
        }
        .padding(.vertical, 8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim()
        .animation(Motion.spring, value: events.map(\.id))
    }
}

// MARK: - Live activity previews

private struct LockScreenPreview: View {
    var race: Race
    var currentLap: Int
    var totalLaps: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("5月3日 周六").font(PTFont.caption).foregroundStyle(.white.opacity(0.7))
            Text("9:41").font(.system(size: 26, weight: .light)).foregroundStyle(.white)
            Spacer().frame(height: 6)
            VStack(alignment: .leading, spacing: 4) {
                LiveBadge()
                Text(race.name).font(PTFont.cardTitle).foregroundStyle(.white)
                Text("LAP \(currentLap)/\(totalLaps)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(8)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 200)
        .background(
            Color(hex: 0x1B2430),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .elevation(2)
    }
}

private struct DynamicIslandPreview: View {
    var team: Team
    var currentLap: Int
    var totalLaps: Int

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                LiveBadge()
                Spacer()
                Text("DYNAMIC ISLAND")
                    .font(.system(size: 9, weight: .heavy)).tracking(1)
                    .foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Text("LAP \(currentLap)/\(totalLaps)")
                .font(.system(size: 18, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            DriverAsset(team: team, size: .small)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .center)
        .frame(height: 200)
        .background(
            Color(hex: 0x0A0A0A),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .elevation(2)
    }
}

private struct AutoStartCard: View {
    @Binding var autoStart: Bool

    var body: some View {
        GlassCard(weight: .thin) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动开始实时活动").font(PTFont.cardTitle).foregroundStyle(PTColor.textPrimary)
                    Text("比赛开始前 30 分钟自动开启,比赛结束后自动收起。")
                        .font(PTFont.footnote).foregroundStyle(PTColor.textSecondary)
                }
                Spacer()
                Toggle("自动开始实时活动", isOn: $autoStart)
                    .labelsHidden()
                    .tint(PTColor.primary)
                    .accessibilityLabel("自动开始实时活动")
                    .accessibilityValue(autoStart ? "开启" : "关闭")
            }
        }
    }
}
