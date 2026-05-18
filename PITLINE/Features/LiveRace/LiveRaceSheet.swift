import SwiftUI

/// Pushed live race center — opened from anywhere via the
/// `\.openLiveRace` environment action. Mirrors F11 `LiveRacePage`.
///
/// The screen is race-scoped when a race id is provided. Runtime live API
/// frames are only rendered when their `race.raceId` matches the requested
/// race, which prevents a stale/global live payload from leaking into past or
/// future 2026 race detail pages.
struct LiveRaceScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(PitlineLiveStore.self) private var liveStore
    @Environment(\.openDestination) private var openDestination

    var raceId: String?

    @State private var activeType: String = "all"
    @State private var autoStart = true
    @State private var currentLap: Int = 0
    @State private var timingExpanded = false
    @State private var eventDisplayLimit = 30

    /// Same cadence as F11.
    private let lapTickInterval: TimeInterval = 7.2
    private let initialEventLimit = 30
    private let eventLimitStep = 30

    init(raceId: String? = nil) {
        self.raceId = raceId
    }

    var body: some View {
        let context = displayContext

        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: PTSpacing.lg) {
                    switch context.content {
                    case .raceCenter(let live):
                        raceCenterContent(live: live, context: context) { section in
                            withAnimation(Motion.spring) {
                                proxy.scrollTo(section, anchor: .top)
                            }
                        }
                    case .scopedUnavailable(let race, let detail, let mismatchedState):
                        LiveConnectionBanner(
                            title: liveStore.statusTitle,
                            detail: connectionDetail(for: context),
                            isLiveAPI: context.isLiveAPI,
                            phase: liveStore.phase,
                            onRefresh: refreshLiveData
                        )
                        .padding(.horizontal, PTSpacing.screenEdge)

                        RaceScopedLiveUnavailableCard(
                            race: race,
                            archiveDetail: detail,
                            liveStatusTitle: liveStore.statusTitle,
                            liveStatusDetail: liveStore.statusDetail,
                            mismatchedState: mismatchedState
                        ) {
                            openDestination(.race(race.id))
                        }
                        .padding(.horizontal, PTSpacing.screenEdge)
                    case .missingRace(let id):
                        EmptyStateView(
                            title: "Live 赛站不存在",
                            message: "当前赛季快照中没有找到 \(id)，因此没有可绑定的 race-scoped Live 页面。"
                        )
                        .padding(.horizontal, PTSpacing.screenEdge)
                    }
                }
                .padding(.top, PTSpacing.md)
                .padding(.bottom, PTSpacing.xxl)
            }
            .scrollIndicators(.hidden)
        }
        .pitlineBackground()
        .navigationTitle(context.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task {
            liveStore.start()
        }
        .task(id: context.lapSyncKey) {
            guard let live = context.live else {
                currentLap = 0
                return
            }
            currentLap = live.lap
            if !context.isLiveAPI {
                await runLapTicker(totalLaps: live.totalLaps)
            }
        }
        .onChange(of: activeType) { _, _ in
            eventDisplayLimit = initialEventLimit
        }
        .onChange(of: raceId) { _, _ in
            eventDisplayLimit = initialEventLimit
        }
    }

    @ViewBuilder
    private func raceCenterContent(live: LiveRace,
                                   context: LiveRaceDisplayContext,
                                   onJumpToSection: @escaping (LiveRaceSectionID) -> Void) -> some View {
        let race = store.repository.findRace(live.raceId) ?? context.requestedRace
        let leader = store.repository.findDriver(live.leaderDriverId)
        let team = store.repository.findTeam(live.leaderTeamId)
        let progress = Double(currentLap) / Double(max(live.totalLaps, 1))
        let visibleEvents = filteredEvents(live: live)
        let timelineEvents = displayedEvents(visibleEvents)

        if let race, let leader, let team {
            LiveRaceStatusHeader(
                race: race,
                live: live,
                leader: leader,
                team: team,
                currentLap: currentLap,
                progress: progress,
                flagLabel: context.flagLabel,
                connectionTitle: liveStore.statusTitle,
                connectionDetail: connectionDetail(for: context),
                isLiveAPI: context.isLiveAPI,
                phase: liveStore.phase,
                onRefresh: refreshLiveData,
                onOpenRace: { openDestination(.race(race.id)) }
            )
            .padding(.horizontal, PTSpacing.screenEdge)
        } else {
            EmptyStateView(
                title: "实时数据待校准",
                message: "当前 LiveRace 引用不完整，请检查 race、leader 和 team 的本地映射。"
            )
            .padding(.horizontal, PTSpacing.screenEdge)
        }

        LiveRaceSectionRail(sections: context.availableSections, onSelect: onJumpToSection)

        LiveTimingBoard(
            state: context.apiState,
            standings: live.standings,
            currentLap: currentLap,
            maxVisibleRows: timingExpanded ? 20 : 8,
            isExpanded: timingExpanded,
            onToggleExpanded: toggleTimingRows
        )
        .padding(.horizontal, PTSpacing.screenEdge)
        .id(LiveRaceSectionID.timing)

        if let trackPulse = context.trackPulse {
            LiveTrackPulseStrip(pulse: trackPulse)
                .padding(.horizontal, PTSpacing.screenEdge)
                .id(LiveRaceSectionID.trackPulse)
        }

        LiveEventDigest(events: live.events, activeType: activeType)
            .padding(.horizontal, PTSpacing.screenEdge)
            .id(LiveRaceSectionID.raceControl)

        EventFilter(types: live.eventTypes, events: live.events, selection: $activeType)
        LiveEventImpactCard(events: visibleEvents, activeType: activeType)
            .padding(.horizontal, PTSpacing.screenEdge)
        EventTimeline(events: timelineEvents)
            .padding(.horizontal, PTSpacing.screenEdge)
        if visibleEvents.count > initialEventLimit {
            LiveEventTimelineControls(
                visibleCount: timelineEvents.count,
                totalCount: visibleEvents.count,
                onShowMore: { showMoreEvents(total: visibleEvents.count) },
                onShowAll: { showAllEvents(total: visibleEvents.count) },
                onCollapse: collapseEvents
            )
            .padding(.horizontal, PTSpacing.screenEdge)
        }

        LiveRaceInsightGrid(
            live: live,
            state: context.apiState,
            leader: leader,
            progress: progress
        )
        .padding(.horizontal, PTSpacing.screenEdge)
        .id(LiveRaceSectionID.insights)

        if let apiState = context.apiState {
            LiveStrategySnapshot(state: apiState)
                .padding(.horizontal, PTSpacing.screenEdge)
                .id(LiveRaceSectionID.strategy)
        }

        LiveRaceSupportCard(
            autoStart: $autoStart,
            onOpenRace: {
                if let race { openDestination(.race(race.id)) }
            }
        )
        .padding(.horizontal, PTSpacing.screenEdge)
    }

    private var displayContext: LiveRaceDisplayContext {
        let requestedRace = raceId.flatMap(store.repository.findRace)
        let fallback = store.snapshot.liveRace

        if let requestedRaceId = raceId, requestedRace == nil {
            return LiveRaceDisplayContext(
                content: .missingRace(requestedRaceId),
                apiState: nil,
                requestedRace: nil,
                archiveDetail: nil,
                mismatchedState: liveStore.state
            )
        }

        if let requestedRace, requestedRace.status == .done {
            return archiveReplayContext(for: requestedRace, fallback: fallback)
        }

        if let state = liveStore.state {
            if raceId == nil || state.race.raceId == raceId {
                let live = PitlineLiveDisplayMapper(snapshot: store.snapshot)
                    .liveRace(from: state, fallback: fallback)
                return LiveRaceDisplayContext(
                    content: .raceCenter(live),
                    apiState: state,
                    requestedRace: requestedRace,
                    archiveDetail: nil,
                    mismatchedState: nil
                )
            }
        }

        if let requestedRace {
            if fallback.raceId == requestedRace.id {
                return LiveRaceDisplayContext(
                    content: .raceCenter(fallback),
                    apiState: nil,
                    requestedRace: requestedRace,
                    archiveDetail: nil,
                    mismatchedState: nil
                )
            }

            let detail = store.repository.raceSessionDetail(
                year: store.snapshot.season.year,
                raceId: requestedRace.id,
                sessionType: "RACE"
            )
            if let archiveReplay = LiveRaceArchiveReplayBuilder(
                race: requestedRace,
                year: store.snapshot.season.year,
                repository: store.repository,
                fallback: fallback
            ).makeLiveRace() {
                return LiveRaceDisplayContext(
                    content: .raceCenter(archiveReplay),
                    apiState: nil,
                    requestedRace: requestedRace,
                    archiveDetail: detail,
                    mismatchedState: nil
                )
            }

            return LiveRaceDisplayContext(
                content: .scopedUnavailable(
                    race: requestedRace,
                    archiveDetail: detail,
                    mismatchedState: liveStore.state
                ),
                apiState: nil,
                requestedRace: requestedRace,
                archiveDetail: detail,
                mismatchedState: liveStore.state
            )
        }

        return LiveRaceDisplayContext(
            content: .raceCenter(fallback),
            apiState: nil,
            requestedRace: nil,
            archiveDetail: nil,
            mismatchedState: nil
        )
    }

    private func archiveReplayContext(for requestedRace: Race, fallback: LiveRace) -> LiveRaceDisplayContext {
        let detail = store.repository.raceSessionDetail(
            year: store.snapshot.season.year,
            raceId: requestedRace.id,
            sessionType: "RACE"
        )
        if let archiveReplay = LiveRaceArchiveReplayBuilder(
            race: requestedRace,
            year: store.snapshot.season.year,
            repository: store.repository,
            fallback: fallback
        ).makeLiveRace() {
            return LiveRaceDisplayContext(
                content: .raceCenter(archiveReplay),
                apiState: nil,
                requestedRace: requestedRace,
                archiveDetail: detail,
                mismatchedState: liveStore.state
            )
        }

        return LiveRaceDisplayContext(
            content: .scopedUnavailable(
                race: requestedRace,
                archiveDetail: detail,
                mismatchedState: liveStore.state
            ),
            apiState: nil,
            requestedRace: requestedRace,
            archiveDetail: detail,
            mismatchedState: liveStore.state
        )
    }

    private func refreshLiveData() {
        Task { await liveStore.refreshOnce() }
    }

    private func toggleTimingRows() {
        withAnimation(Motion.spring) {
            timingExpanded.toggle()
        }
    }

    private func connectionDetail(for context: LiveRaceDisplayContext) -> String {
        if let requestedRace = context.requestedRace,
           let mismatchedState = context.mismatchedState,
           mismatchedState.race.raceId != requestedRace.id {
            return "当前 API: \(mismatchedState.race.name) · 本页锁定 \(requestedRace.name)"
        }
        return liveStore.statusDetail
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
        guard live.eventTypes.contains(where: { $0.id == activeType }) else { return live.events }
        return live.events.filter { $0.type == activeType }
    }

    private func displayedEvents(_ events: [LiveEvent]) -> [LiveEvent] {
        Array(events.prefix(max(initialEventLimit, eventDisplayLimit)))
    }

    private func showMoreEvents(total: Int) {
        withAnimation(Motion.spring) {
            eventDisplayLimit = min(total, max(initialEventLimit, eventDisplayLimit) + eventLimitStep)
        }
    }

    private func showAllEvents(total: Int) {
        withAnimation(Motion.spring) {
            eventDisplayLimit = total
        }
    }

    private func collapseEvents() {
        withAnimation(Motion.spring) {
            eventDisplayLimit = initialEventLimit
        }
    }
}

private struct LiveRaceDisplayContext {
    var content: LiveRaceDisplayContent
    var apiState: PitlineLiveAPIState?
    var requestedRace: Race?
    var archiveDetail: ArchiveRaceSessionDetail?
    var mismatchedState: PitlineLiveAPIState?

    var isLiveAPI: Bool {
        apiState != nil
    }

    var flagLabel: String {
        apiState?.clock.flagState?.displayLabel ?? "GREEN"
    }

    var trackPulse: LiveTrackPulseData? {
        if let apiState {
            return LiveTrackPulseData(state: apiState)
        }
        if let weatherSummary = archiveDetail?.weatherSummary {
            return LiveTrackPulseData(weatherSummary: weatherSummary)
        }
        return nil
    }

    var live: LiveRace? {
        if case .raceCenter(let live) = content {
            return live
        }
        return nil
    }

    var lapSyncKey: LiveRaceLapSyncKey? {
        guard let live else { return nil }
        return LiveRaceLapSyncKey(live: live, isLiveAPI: isLiveAPI)
    }

    var navigationTitle: String {
        switch content {
        case .raceCenter:
            return requestedRace == nil ? "实时 Live" : "赛站 Live"
        case .scopedUnavailable(let race, _, _):
            if case .done = race.effectiveStatus {
                return "赛后档案"
            }
            return "赛站 Live"
        case .missingRace:
            return "赛站 Live"
        }
    }

    var availableSections: [LiveRaceSectionID] {
        var sections: [LiveRaceSectionID] = [.timing]
        if trackPulse != nil {
            sections.append(.trackPulse)
        }
        sections.append(.raceControl)
        sections.append(.insights)
        if apiState != nil {
            sections.append(.strategy)
        }
        return sections
    }
}

private enum LiveRaceDisplayContent {
    case raceCenter(LiveRace)
    case scopedUnavailable(
        race: Race,
        archiveDetail: ArchiveRaceSessionDetail?,
        mismatchedState: PitlineLiveAPIState?
    )
    case missingRace(String)
}

private struct LiveRaceLapSyncKey: Hashable {
    var liveId: String
    var lap: Int
    var totalLaps: Int
    var isLiveAPI: Bool

    init(live: LiveRace, isLiveAPI: Bool) {
        self.liveId = live.id
        self.lap = live.lap
        self.totalLaps = live.totalLaps
        self.isLiveAPI = isLiveAPI
    }
}

struct LiveRaceArchiveReplayBuilder {
    var race: Race
    var year: Int
    var repository: PitlineRepositoryProtocol
    var fallback: LiveRace

    func makeLiveRace() -> LiveRace? {
        guard case .done = race.effectiveStatus else { return nil }

        let classification = repository.raceClassification(year: year, raceId: race.id)
        let detail = repository.raceSessionDetail(year: year, raceId: race.id, sessionType: "RACE")
        let standings = makeStandings(classification: classification, detail: detail)
        guard !standings.isEmpty else { return nil }

        let winner = classification?.results
            .sorted { ($0.classifiedPosition ?? Int.max) < ($1.classifiedPosition ?? Int.max) }
            .first
        let leaderDriver = winner.flatMap { repository.findDriver($0.driverId) }
            ?? repository.findDriver(standings[0].driverId)
            ?? repository.findDriver(fallback.leaderDriverId)
        let leaderTeam = winner.flatMap { repository.findTeam($0.teamId) }
            ?? leaderDriver.flatMap { repository.findTeam($0.teamId) }
            ?? repository.findTeam(fallback.leaderTeamId)
        let totalLaps = resolvedTotalLaps(classification: classification, detail: detail)
        let events = makeEvents(classification: classification, detail: detail)

        return LiveRace(
            id: "\(race.id)-archive-replay",
            raceId: race.id,
            status: "正赛回放",
            lap: totalLaps,
            totalLaps: totalLaps,
            leaderDriverId: leaderDriver?.id ?? standings[0].driverId,
            leaderTeamId: leaderTeam?.id ?? fallback.leaderTeamId,
            tyre: leaderTyre(detail: detail) ?? fallback.tyre,
            gap: winnerGap(from: winner),
            nextUpdate: "2026 本地归档赛果",
            eventTypes: LiveEventTypeCatalog.makeTypes(for: events),
            events: events,
            standings: standings
        )
    }

    private func makeStandings(
        classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?
    ) -> [LiveStanding] {
        let pitStopsByDriver = Dictionary(grouping: detail?.pitStops ?? [], by: \.driverNumber)
        let detailRows = detail?.results
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            .compactMap { result -> LiveStanding? in
                guard let position = result.position,
                      let driver = driver(for: result) else { return nil }
                let driverPitStops = pitStopsByDriver[result.driverNumber] ?? []
                let latestPitStop = driverPitStops.sorted { $0.eventAt < $1.eventAt }.last
                return LiveStanding(
                    position: position,
                    driverId: driver.id,
                    gap: timingGapLabel(position: position, result: result),
                    interval: nil,
                    lapsCompleted: result.lapsCompleted,
                    tyreCompound: result.tyreCompound,
                    pitStops: driverPitStops.isEmpty ? nil : driverPitStops.count,
                    lastPitLap: latestPitStop?.lapNumber,
                    lastPitLaneDuration: latestPitStop?.laneDuration,
                    lastPitStopDuration: latestPitStop?.stopDuration
                )
            } ?? []
        if !detailRows.isEmpty {
            return detailRows
        }

        let classificationRows = classification?.results
            .sorted { ($0.classifiedPosition ?? Int.max) < ($1.classifiedPosition ?? Int.max) }
            .compactMap { result -> LiveStanding? in
                guard let position = result.classifiedPosition else { return nil }
                return LiveStanding(
                    position: position,
                    driverId: result.driverId,
                    gap: position == 1 ? "Winner" : (result.timeOrGap ?? result.status ?? "—"),
                    interval: nil,
                    lapsCompleted: result.lapsCompleted
                )
            } ?? []
        if !classificationRows.isEmpty {
            return classificationRows
        }
        return []
    }

    private func makeEvents(
        classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?
    ) -> [LiveEvent] {
        var replayEvents: [ArchiveReplayEvent] = []
        if let winner = classification?.results
            .sorted(by: { ($0.classifiedPosition ?? Int.max) < ($1.classifiedPosition ?? Int.max) })
            .first {
            replayEvents.append(
                ArchiveReplayEvent(
                    sortKey: "9999-\(race.id)-winner",
                    event: LiveEvent(
                    id: "\(race.id)-winner",
                    type: "system",
                    time: "Finish",
                    label: "冠军确认",
                    detail: "\(PitlineDisplayLocalizer.driverName(winner.driverName) ?? winner.driverName) 赢得 \(race.name)",
                    position: "P1",
                    tone: "#22B573"
                    )
                )
            )
        }

        replayEvents.append(contentsOf: detail?.raceControlEvents.map(replayEvent(from:)) ?? [])
        replayEvents.append(contentsOf: detail?.overtakes.map(replayEvent(from:)) ?? [])
        replayEvents.append(contentsOf: detail?.pitStops.map(replayEvent(from:)) ?? [])
        replayEvents.append(contentsOf: detail?.weatherSamples.map(replayEvent(from:)) ?? [])

        if let weather = detail?.weatherSummary {
            replayEvents.append(
                ArchiveReplayEvent(
                    sortKey: "0000-\(race.id)-weather-summary",
                    event: LiveEvent(
                    id: "\(race.id)-weather",
                    type: "weather",
                    time: "Race",
                    label: "比赛天气",
                    detail: weather.rainfallObserved ? "OpenF1 采样记录到降雨" : "OpenF1 采样未记录降雨",
                    position: "",
                    tone: "#2F6DF6"
                    )
                )
            )
        }

        let events = replayEvents
            .sorted {
                if $0.sortKey == $1.sortKey { return $0.event.id < $1.event.id }
                return $0.sortKey > $1.sortKey
            }
            .map(\.event)

        if events.isEmpty {
            return [
                LiveEvent(
                    id: "\(race.id)-archive-source",
                    type: "system",
                    time: "Archive",
                    label: "赛果归档",
                    detail: "该 Live Replay 基于 2026 本地正赛赛果生成。",
                    position: "",
                    tone: "#2F6DF6"
                )
            ]
        }
        return events
    }

    private func replayEvent(from event: ArchiveOpenF1RaceControlEvent) -> ArchiveReplayEvent {
        let type = eventType(from: event)
        return ArchiveReplayEvent(
            sortKey: event.sortKey,
            event: LiveEvent(
                id: "\(race.id)-control-\(event.id)",
                type: type,
                time: timeLabel(from: event),
                label: eventLabel(from: event),
                detail: event.message ?? "Race control event",
                position: eventPosition(from: event),
                tone: eventTone(for: type, flag: event.flag)
            )
        )
    }

    private func replayEvent(from event: ArchiveOpenF1Overtake) -> ArchiveReplayEvent {
        let overtakingName = shortDriverName(event.overtakingDriverName) ?? "#\(event.overtakingDriverNumber)"
        let overtakenName = shortDriverName(event.overtakenDriverName) ?? "#\(event.overtakenDriverNumber)"
        let position = event.position.map { "P\($0)" } ?? "位置变化"
        return ArchiveReplayEvent(
            sortKey: event.eventAt,
            event: LiveEvent(
                id: "\(race.id)-overtake-\(event.id)",
                type: "overtake",
                time: timeLabel(from: event.eventAt, fallback: "Race"),
                label: "超车",
                detail: "\(overtakingName) 超越 \(overtakenName) 升至 \(position)",
                position: position,
                tone: "#2F6DF6"
            )
        )
    }

    private func replayEvent(from event: ArchiveOpenF1PitStop) -> ArchiveReplayEvent {
        let driverName = shortDriverName(event.driverName) ?? "#\(event.driverNumber)"
        let stopText = event.stopDuration.map { String(format: "停车 %.2fs", $0) }
        let laneText = event.laneDuration.map { String(format: "通道 %.2fs", $0) }
        let detail = [driverName, stopText, laneText]
            .compactMap { $0 }
            .joined(separator: " · ")
        return ArchiveReplayEvent(
            sortKey: event.eventAt,
            event: LiveEvent(
                id: "\(race.id)-pit-\(event.id)",
                type: "pit",
                time: event.lapNumber.map { "Lap \($0)" } ?? timeLabel(from: event.eventAt, fallback: "Pit"),
                label: "进站",
                detail: detail.isEmpty ? "\(driverName) 通过维修区" : detail,
                position: event.lapNumber.map { "L\($0)" } ?? "",
                tone: "#F0B429"
            )
        )
    }

    private func replayEvent(from sample: ArchiveOpenF1WeatherSample) -> ArchiveReplayEvent {
        return ArchiveReplayEvent(
            sortKey: sample.sampleAt,
            event: LiveEvent(
                id: "\(race.id)-weather-sample-\(sample.id)",
                type: "weather",
                time: timeLabel(from: sample.sampleAt, fallback: "Weather"),
                label: "天气采样",
                detail: weatherSampleDetail(sample),
                position: sample.rainfall ? "Rain" : "",
                tone: sample.rainfall ? "#F0B429" : "#20B486"
            )
        )
    }

    private func eventType(from event: ArchiveOpenF1RaceControlEvent) -> String {
        let category = normalized(event.category ?? "")
        let message = normalized(event.message ?? "")
        let flag = normalized(event.flag ?? "")

        if category == "flag" || !flag.isEmpty {
            return flagEventType(flag: flag, message: message)
        }
        if category == "safetycar"
            || message.contains("safetycar")
            || message.contains("virtualsafetycar") {
            return "safety-car"
        }
        if category == "drs" || message.contains("drs") || message.contains("overtakeenabled") || message.contains("overtakedisabled") {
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
        return "race-control"
    }

    private func eventLabel(from event: ArchiveOpenF1RaceControlEvent) -> String {
        let type = eventType(from: event)
        switch type {
        case "finish":
            return openF1FlagLabel(event.flag) ?? "冲线"
        case "red":
            return openF1FlagLabel(event.flag) ?? "红旗"
        case "green":
            return openF1FlagLabel(event.flag) ?? "绿旗"
        case "blue":
            return openF1FlagLabel(event.flag) ?? "蓝旗"
        case "black-white":
            return "黑白旗"
        case "drs":
            return "DRS"
        case "yellow":
            return openF1FlagLabel(event.flag) ?? "黄旗"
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
        if let flag = event.flag, !flag.isEmpty {
            return openF1FlagLabel(flag) ?? flag.uppercased()
        }
        if let category = event.category, !category.isEmpty {
            return openF1CategoryLabel(category) ?? category
        }
        return "赛控通告"
    }

    private func eventPosition(from event: ArchiveOpenF1RaceControlEvent) -> String {
        var parts: [String] = []
        if let driverNumber = event.driverNumber {
            parts.append("车号 #\(driverNumber)")
        }
        if let sector = event.sector {
            parts.append("S\(sector)")
        }
        if let scope = event.scope, !scope.isEmpty, parts.isEmpty {
            parts.append(openF1ScopeLabel(scope) ?? scope)
        }
        return parts.joined(separator: " · ")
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

    private func openF1ScopeLabel(_ scope: String?) -> String? {
        switch normalized(scope ?? "") {
        case "track":
            return "全场"
        case "driver":
            return "车手"
        case "sector":
            return "扇区"
        default:
            return nil
        }
    }

    private func shortDriverName(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return PitlineDisplayLocalizer.driverName(value) ?? value
    }

    private func weatherSampleDetail(_ sample: ArchiveOpenF1WeatherSample) -> String {
        let air = sample.airTemperature.map { String(format: "气温 %.1f°C", $0) }
        let track = sample.trackTemperature.map { String(format: "赛道 %.1f°C", $0) }
        let humidity = sample.humidity.map { String(format: "湿度 %.0f%%", $0) }
        let wind = sample.windSpeed.map { String(format: "风 %.1fm/s", $0) }
        let rain = sample.rainfall ? "降雨" : nil
        let parts = [air, track, humidity, wind, rain].compactMap { $0 }
        return parts.isEmpty ? "OpenF1 weather sample" : parts.joined(separator: " · ")
    }

    private func eventTone(for type: String, flag: String?) -> String {
        if let flag = flag?.uppercased() {
            if flag.contains("YELLOW") { return "#F09A34" }
            if flag.contains("RED") { return "#EF3B4D" }
            if flag.contains("GREEN") { return "#22B573" }
            if flag.contains("BLUE") { return "#2F6DF6" }
        }
        switch type {
        case "pit":
            return "#F0B429"
        case "stewards", "track-limits", "pit-lane", "black-white":
            return "#F0B429"
        case "yellow":
            return "#F09A34"
        case "safety-car":
            return "#F0B429"
        case "penalty":
            return "#EF3B4D"
        case "overtake":
            return "#2F6DF6"
        case "red":
            return "#EF3B4D"
        case "green":
            return "#22B573"
        case "blue", "drs":
            return "#2F6DF6"
        case "session-status", "race-control", "car-event":
            return "#8E96A1"
        case "finish":
            return "#111827"
        default:
            return "#8E96A1"
        }
    }

    private func timeLabel(from event: ArchiveOpenF1RaceControlEvent) -> String {
        if let lap = event.lapNumber {
            return "Lap \(lap)"
        }
        return timeLabel(from: event.eventAt, fallback: "Race")
    }

    private func timeLabel(from value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        if let timeRange = trimmed.range(of: #"T(\d{2}:\d{2})"#, options: .regularExpression) {
            return String(trimmed[timeRange]).replacingOccurrences(of: "T", with: "")
        }
        return trimmed
    }

    private func resolvedTotalLaps(
        classification: ArchiveRaceClassification?,
        detail: ArchiveRaceSessionDetail?
    ) -> Int {
        let classifiedLaps = classification?.results.compactMap(\.lapsCompleted).max()
        let detailLaps = detail?.results.compactMap(\.lapsCompleted).max()
        let statLaps = race.stats.first {
            $0.label.contains("圈")
        }.flatMap { Int($0.value.filter(\.isNumber)) }
        return classifiedLaps ?? detailLaps ?? statLaps ?? fallback.totalLaps
    }

    private func leaderTyre(detail: ArchiveRaceSessionDetail?) -> String? {
        detail?.results
            .sorted { ($0.position ?? Int.max) < ($1.position ?? Int.max) }
            .first
            .flatMap { tyreCode(from: $0.tyreCompound) }
    }

    private func winnerGap(from winner: ArchiveRaceResult?) -> String {
        guard let winner else { return "Winner" }
        if let value = winner.timeOrGap, !value.isEmpty {
            return value
        }
        return "Winner"
    }

    private func timingGapLabel(position: Int, result: ArchiveOpenF1SessionResult) -> String {
        if position == 1 {
            return "Leader"
        }
        if let gap = result.gapToLeader, !gap.isEmpty {
            return openF1GapLabel(gap)
        }
        if let duration = result.duration, !duration.isEmpty {
            return duration
        }
        return statusLabel(for: result)
    }

    private func openF1GapLabel(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "—" }
        let upper = trimmed.uppercased()
        if upper.contains("LAP") {
            return trimmed.hasPrefix("+") ? upper : "+\(upper)"
        }
        if let seconds = Double(trimmed) {
            if seconds == 0 {
                return "0.000s"
            }
            return String(format: "%+.3fs", seconds)
        }
        return trimmed
    }

    private func driver(for result: ArchiveOpenF1SessionResult) -> Driver? {
        let number = "\(result.driverNumber)"
        if let driver = repository.snapshot().drivers.first(where: { $0.number == number }) {
            return driver
        }
        guard let name = result.driverName else { return nil }
        let candidate = normalized(name)
        return repository.snapshot().drivers.first { driver in
            let latin = normalized(driver.latinName)
            let local = normalized(driver.name)
            return latin == candidate
                || local == candidate
                || latin.contains(candidate)
                || candidate.contains(latin)
        }
    }

    private func statusLabel(for result: ArchiveOpenF1SessionResult) -> String {
        if result.dsq { return "DSQ" }
        if result.dns { return "DNS" }
        if result.dnf { return "DNF" }
        return "—"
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

    private func normalized(_ value: String) -> String {
        value
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .replacingOccurrences(of: "[^a-z0-9]+", with: "", options: .regularExpression)
            .lowercased()
    }
}

private struct ArchiveReplayEvent {
    var sortKey: String
    var event: LiveEvent
}

private extension ArchiveOpenF1RaceControlEvent {
    var sortKey: String {
        eventAt
    }
}
