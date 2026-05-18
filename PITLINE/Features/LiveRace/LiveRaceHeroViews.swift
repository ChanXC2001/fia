import SwiftUI

struct LiveRaceStatusHeader: View {
    var race: Race
    var live: LiveRace
    var leader: Driver
    var team: Team
    var currentLap: Int
    var progress: Double
    var flagLabel: String
    var connectionTitle: String
    var connectionDetail: String
    var isLiveAPI: Bool
    var phase: PitlineLiveStore.Phase
    var onRefresh: () -> Void
    var onOpenRace: () -> Void

    var body: some View {
        let palette = TeamPalette(team: team)

        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .center, spacing: PTSpacing.sm) {
                LiveBadge()
                LiveFlagPill(label: flagLabel)
                Spacer(minLength: PTSpacing.xs)
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(PTColor.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(PTColor.controlFill.opacity(0.70), in: Circle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("刷新实时比赛数据")
            }

            VStack(alignment: .leading, spacing: PTSpacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: PTSpacing.xs) {
                    Text(race.name)
                        .font(PTFont.heroTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: PTSpacing.xs)
                    Button(action: onOpenRace) {
                        Image(systemName: "flag.checkered")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(PTColor.primary)
                            .frame(width: 34, height: 34)
                            .background(PTColor.primarySoft.opacity(0.72), in: Circle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("查看赛站详情")
                }

                Text("\(live.status) · Lap \(currentLap)/\(live.totalLaps)")
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }

            HStack(spacing: PTSpacing.sm) {
                LiveRaceHeaderMetric(title: "领先", value: leader.code, detail: team.shortName, tone: palette.primary)
                LiveRaceHeaderMetric(title: "差距", value: live.gap, detail: live.tyre, tone: tyreTone)
                LiveRaceHeaderMetric(title: "数据", value: connectionMetricValue, detail: connectionMetricDetail, tone: phaseTone)
            }

            VStack(alignment: .leading, spacing: 6) {
                RaceProgressBar(progress: progress)
                HStack {
                    Text("进度 \(Int(progress * 100))%")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                    Spacer()
                    Text("\(currentLap) / \(live.totalLaps) 圈")
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                }
            }
        }
        .padding(PTSpacing.lg)
        .background {
            ZStack {
                PTColor.surfaceElevated
                palette.primary.opacity(0.07)
                if isLiveAPI {
                    PTColor.success.opacity(0.045)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(palette.primary.opacity(0.16), lineWidth: 0.8)
        )
        .elevation(2)
        .accessibilityElement(children: .combine)
    }

    private var phaseTone: Color {
        switch phase {
        case .disabled:
            return PTColor.textSecondary
        case .connecting:
            return PTColor.primary
        case .live:
            return PTColor.success
        case .failed:
            return PTColor.warning
        }
    }

    private var tyreTone: Color {
        switch live.tyre.uppercased() {
        case "S": return PTColor.danger
        case "M": return PTColor.amber
        case "H": return PTColor.textPrimary
        case "I": return PTColor.success
        case "W": return PTColor.primary
        default: return PTColor.textSecondary
        }
    }

    private var connectionMetricValue: String {
        guard isLiveAPI else { return "Replay" }
        switch phase {
        case .disabled:
            return "Replay"
        case .connecting:
            return "连接"
        case .live:
            return "API"
        case .failed:
            return "暂缓"
        }
    }

    private var connectionMetricDetail: String {
        let mode = connectionTitle
            .replacingOccurrences(of: "Live API ", with: "")
            .replacingOccurrences(of: "Live ", with: "")
        guard isLiveAPI else { return mode }
        let freshness = connectionDetail
            .split(separator: "·")
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "新鲜度 ", with: "")
        guard let freshness, !freshness.isEmpty else { return mode }
        return "\(mode) · \(freshness)"
    }
}

private struct LiveFlagPill: View {
    var label: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(tone)
                .frame(width: 7, height: 7)
            Text(label)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tone.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(tone.opacity(0.24), lineWidth: 0.7))
    }

    private var tone: Color {
        switch label.uppercased() {
        case "GREEN":
            return PTColor.success
        case "YELLOW":
            return PTColor.amber
        case "RED":
            return PTColor.danger
        default:
            return PTColor.textSecondary
        }
    }
}

private struct LiveRaceHeaderMetric: View {
    var title: String
    var value: String
    var detail: String
    var tone: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(detail)
                .font(PTFont.label)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.70)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PTSpacing.sm)
        .background(PTColor.background.opacity(0.70), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(tone.opacity(0.18), lineWidth: 0.7)
        )
    }
}

struct LiveTimingBoard: View {
    @Environment(AppStore.self) private var store

    var state: PitlineLiveAPIState?
    var standings: [LiveStanding]
    var currentLap: Int
    var maxVisibleRows: Int
    var isExpanded: Bool = false
    var onToggleExpanded: (() -> Void)? = nil

    var body: some View {
        let rows = timingRows
        let visibleRows = Array(rows.prefix(maxVisibleRows))

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Primary Timing")
                        .font(PTFont.cardTitle)
                        .foregroundStyle(.white)
                    Text("Lap \(currentLap) · Top \(visibleRows.count)")
                        .font(PTFont.caption)
                        .foregroundStyle(.white.opacity(0.58))
                }
                Spacer()
                Text(state == nil ? "SNAPSHOT" : "LIVE")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(state == nil ? .white.opacity(0.72) : .white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background((state == nil ? PTColor.textSecondary : PTColor.danger).opacity(0.90), in: Capsule())
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.sm)

            VStack(spacing: 0) {
                LiveTimingBoardHeaderRow()
                ForEach(visibleRows) { row in
                    LiveTimingBoardRow(row: row)
                }
            }
            .padding(.horizontal, PTSpacing.xs)
            .padding(.bottom, PTSpacing.xs)

            if rows.count > visibleRows.count || isExpanded {
                Button(action: toggleExpanded) {
                    HStack(spacing: 6) {
                        Text(isExpanded ? "收起至 Top 8" : "展开 Top \(min(rows.count, 20))")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .black))
                    }
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.horizontal, PTSpacing.md)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.055), in: Capsule())
                }
                .buttonStyle(.pressable)
                .padding(.horizontal, PTSpacing.md)
                .padding(.bottom, PTSpacing.md)
            }
        }
        .background(
            LinearGradient(
                colors: [Color(hex: 0x111827), Color(hex: 0x0B1018)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
        )
        .elevation(2)
        .accessibilityElement(children: .contain)
    }

    private func toggleExpanded() {
        onToggleExpanded?()
    }

    private var timingRows: [LiveTimingRowModel] {
        if let state, !state.topStandings.isEmpty {
            return state.topStandings.compactMap(rowModel(from:))
                .sorted { $0.position < $1.position }
        }
        return standings.compactMap(rowModel(from:))
            .sorted { $0.position < $1.position }
    }

    private func rowModel(from standing: LiveStanding) -> LiveTimingRowModel? {
        guard let driver = store.repository.findDriver(standing.driverId),
              let team = store.repository.findTeam(driver.teamId) else {
            return nil
        }
        return LiveTimingRowModel(
            id: standing.driverId,
            position: standing.position,
            accent: Color(hexString: team.color) ?? PTColor.primary,
            driverCode: driver.code,
            gap: standing.position == 1 ? "Leader" : standing.gap,
            interval: standing.position == 1 ? "--" : (standing.interval ?? "--"),
            tyre: tyreCode(from: standing.tyreCompound),
            pitStops: standing.pitStops,
            stintNumber: nil,
            tyreAgeLaps: nil,
            lastPitLap: standing.lastPitLap,
            lastPitDuration: standing.lastPitStopDuration ?? standing.lastPitLaneDuration,
            lapLabel: standing.lapsCompleted.map { "L\($0)" } ?? "--",
            status: nil
        )
    }

    private func rowModel(from row: PitlineLiveAPIState.DriverState) -> LiveTimingRowModel? {
        guard let position = row.position else { return nil }
        let driver = driver(for: row)
        let team = team(for: row, driver: driver)
        return LiveTimingRowModel(
            id: "\(row.driverNumber ?? position)-\(row.driverName)",
            position: position,
            accent: team.flatMap { Color(hexString: $0.color) } ?? PTColor.primary,
            driverCode: driver?.code ?? fallbackCode(for: row.driverName),
            gap: position == 1 ? "Leader" : (row.gapToLeader ?? row.interval ?? "--"),
            interval: position == 1 ? "--" : (row.interval ?? "--"),
            tyre: tyreCode(from: row.tyreCompound),
            pitStops: row.pitStops,
            stintNumber: row.stintNumber,
            tyreAgeLaps: row.tyreAgeLaps,
            lastPitLap: row.lastPitLap,
            lastPitDuration: row.lastPitStopDuration ?? row.lastPitLaneDuration ?? row.lastPitDuration,
            lapLabel: row.lapsCompleted.map { "L\($0)" } ?? "--",
            status: statusLabel(from: row.status)
        )
    }

    private func driver(for row: PitlineLiveAPIState.DriverState) -> Driver? {
        let candidate = normalized(row.driverName)
        return store.snapshot.drivers.first { driver in
            let latin = normalized(driver.latinName)
            let local = normalized(driver.name)
            return latin == candidate
                || local == candidate
                || latin.contains(candidate)
                || candidate.contains(latin)
        }
    }

    private func team(for row: PitlineLiveAPIState.DriverState, driver: Driver?) -> Team? {
        if let driver {
            return store.repository.findTeam(driver.teamId)
        }
        guard let teamName = row.teamName else { return nil }
        let candidate = normalized(teamName)
        return store.snapshot.teams.first { team in
            [team.name, team.shortName, team.fullName ?? "", team.code]
                .map(normalized)
                .contains(candidate)
        }
    }

    private func fallbackCode(for name: String) -> String {
        let tokens = name.split(separator: " ")
        let source = tokens.last ?? tokens.first ?? Substring(name)
        return String(source.prefix(3)).uppercased()
    }

    private func statusLabel(from status: String?) -> String? {
        guard let status, !status.isEmpty else { return nil }
        let normalizedStatus = status.lowercased()
        if normalizedStatus == "running" { return nil }
        if normalizedStatus.contains("retired") { return "RET" }
        return status.uppercased()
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

private struct LiveTimingRowModel: Identifiable {
    var id: String
    var position: Int
    var accent: Color
    var driverCode: String
    var gap: String
    var interval: String
    var tyre: String?
    var pitStops: Int?
    var stintNumber: Int?
    var tyreAgeLaps: Int?
    var lastPitLap: Int?
    var lastPitDuration: Double?
    var lapLabel: String
    var status: String?
}

private struct LiveTimingBoardHeaderRow: View {
    var body: some View {
        HStack(spacing: 8) {
            Text("P").frame(width: 28, alignment: .leading)
            Text("DRIVER").frame(width: 52, alignment: .leading)
            Text("GAP").frame(maxWidth: .infinity, alignment: .trailing)
            Text("INT").frame(width: 44, alignment: .trailing)
            Text("LAP").frame(width: 32, alignment: .center)
            Text("TYRE").frame(width: 34, alignment: .center)
            Text("PIT").frame(width: 36, alignment: .trailing)
        }
        .font(.system(size: 10, weight: .bold, design: .rounded))
        .foregroundStyle(.white.opacity(0.42))
        .padding(.horizontal, PTSpacing.xs)
        .padding(.vertical, 7)
    }
}

private struct LiveTimingBoardRow: View {
    var row: LiveTimingRowModel

    var body: some View {
        HStack(spacing: 8) {
            Text("\(row.position)")
                .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.78))
                .frame(width: 28, alignment: .leading)

            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(row.accent)
                    .frame(width: 3, height: 22)
                Text(row.driverCode)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .frame(width: 52, alignment: .leading)

            Text(row.gap)
                .font(.system(size: 13, weight: .semibold, design: .monospaced).monospacedDigit())
                .foregroundStyle(.white.opacity(row.position == 1 ? 0.92 : 0.78))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(maxWidth: .infinity, alignment: .trailing)

            Text(row.interval)
                .font(.system(size: 12, weight: .medium, design: .monospaced).monospacedDigit())
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(1)
                .minimumScaleFactor(0.70)
                .frame(width: 44, alignment: .trailing)

            Text(row.lapLabel)
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.55))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .frame(width: 32, alignment: .center)

            if let tyre = row.tyre {
                TyreBadge(compound: tyre)
                    .scaleEffect(0.78)
                    .frame(width: 34)
            } else {
                Text("--")
                    .font(PTFont.caption)
                    .foregroundStyle(.white.opacity(0.35))
                    .frame(width: 34)
            }

            Text(pitLabel)
                .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(pitTone)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(width: 36, alignment: .trailing)
        }
        .padding(.horizontal, PTSpacing.xs)
        .padding(.vertical, 8)
        .background(row.position <= 3 ? Color.white.opacity(0.075) : Color.white.opacity(0.035),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.vertical, 2)
    }

    private var pitLabel: String {
        if let status = row.status { return status }
        if let duration = row.lastPitDuration {
            return duration < 10 ? String(format: "%.1fs", duration) : "\(Int(duration.rounded()))s"
        }
        guard let pitStops = row.pitStops else { return "--" }
        return "\(pitStops)"
    }

    private var pitTone: Color {
        if row.status != nil { return PTColor.danger }
        if row.lastPitDuration != nil {
            return PTColor.amber
        }
        guard let pitStops = row.pitStops, pitStops > 0 else {
            return .white.opacity(0.36)
        }
        return PTColor.amber
    }
}

struct LiveRaceInsightGrid: View {
    var live: LiveRace
    var state: PitlineLiveAPIState?
    var leader: Driver?
    var progress: Double

    var body: some View {
        LazyVGrid(columns: columns, spacing: PTSpacing.sm) {
            LiveInsightTile(
                title: "领先差距",
                value: p2Gap,
                detail: "P2 距离领先",
                systemImage: "timer",
                tone: PTColor.primary
            )
            LiveInsightTile(
                title: "进站窗口",
                value: pitSummary,
                detail: "前排策略状态",
                systemImage: "wrench.and.screwdriver.fill",
                tone: PTColor.amber
            )
            LiveInsightTile(
                title: "比赛进度",
                value: "\(Int(progress * 100))%",
                detail: "当前赛程完成度",
                systemImage: "chart.line.uptrend.xyaxis",
                tone: PTColor.success
            )
            LiveInsightTile(
                title: "最新事件",
                value: latestEventTitle,
                detail: latestEventDetail,
                systemImage: "bolt.fill",
                tone: PTColor.danger
            )
        }
    }

    private var columns: [GridItem] {
        [GridItem(.flexible()), GridItem(.flexible())]
    }

    private var p2Gap: String {
        if let p2 = state?.topStandings.first(where: { $0.position == 2 }) {
            return p2.gapToLeader ?? p2.interval ?? "--"
        }
        return live.standings.first(where: { $0.position == 2 })?.gap ?? "--"
    }

    private var pitSummary: String {
        guard let rows = state?.topStandings, !rows.isEmpty else { return "等待" }
        let pitCount = rows.filter { ($0.pitStops ?? 0) > 0 }.count
        return pitCount > 0 ? "\(pitCount) 位" : "未开启"
    }

    private var latestEventTitle: String {
        let source = state?.latestEvent?.category ?? live.events.first?.label ?? "等待"
        return source.isEmpty ? "等待" : source
    }

    private var latestEventDetail: String {
        state?.latestEvent?.message ?? live.events.first?.detail ?? "等待下一条 Race Control"
    }
}

struct LiveStrategySnapshot: View {
    var state: PitlineLiveAPIState

    var body: some View {
        let rows = strategyRows

        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Strategy & Stints")
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("轮胎、胎龄、进站与最近窗口")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer()

                Text("\(rows.count) cars")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(PTColor.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PTColor.controlFill, in: Capsule())
            }

            LiveStrategySummaryStrip(rows: rows)

            VStack(spacing: 7) {
                ForEach(rows) { row in
                    LiveStrategyRow(row: row)
                }
            }
        }
        .padding(PTSpacing.md)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
        .accessibilityElement(children: .contain)
    }

    private var strategyRows: [LiveStrategyRowModel] {
        state.topStandings.prefix(8).map { row in
            LiveStrategyRowModel(
                id: "\(row.driverNumber ?? row.position ?? 0)-\(row.driverName)",
                position: row.position,
                driverCode: driverCode(from: row.driverName),
                tyre: tyreCode(from: row.tyreCompound),
                stintLabel: row.stintNumber.map { "S\($0)" } ?? "--",
                tyreAgeLabel: row.tyreAgeLaps.map { "\($0)L" } ?? "--",
                tyreAgeLaps: row.tyreAgeLaps,
                pitStops: row.pitStops,
                pitLabel: pitLabel(for: row),
                lastPitLabel: lastPitLabel(for: row),
                hasStrategyData: hasStrategyData(row),
                isRecentlyPitted: row.lastPitLap != nil
            )
        }
    }

    private func driverCode(from name: String) -> String {
        let tokens = name.split(separator: " ")
        let source = tokens.last ?? tokens.first ?? Substring(name)
        return String(source.prefix(3)).uppercased()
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

    private func pitLabel(for row: PitlineLiveAPIState.DriverState) -> String {
        guard let pitStops = row.pitStops else {
            return hasStrategyData(row) ? "未进站" : "等待"
        }
        if pitStops == 0 { return "未进站" }
        return pitStops == 1 ? "1 stop" : "\(pitStops) stops"
    }

    private func lastPitLabel(for row: PitlineLiveAPIState.DriverState) -> String {
        guard let lap = row.lastPitLap else {
            return hasStrategyData(row) ? "等待窗口" : "无数据"
        }
        if let duration = row.lastPitStopDuration {
            return String(format: "L%d · 停车 %.2fs", lap, duration)
        }
        if let duration = row.lastPitLaneDuration {
            return String(format: "L%d · 通道 %.2fs", lap, duration)
        }
        if let duration = row.lastPitDuration {
            return String(format: "L%d · %.2fs", lap, duration)
        }
        return "L\(lap)"
    }

    private func hasStrategyData(_ row: PitlineLiveAPIState.DriverState) -> Bool {
        row.tyreCompound != nil || row.stintNumber != nil || row.pitStops != nil || row.lastPitLap != nil
    }
}

private struct LiveStrategyRowModel: Identifiable {
    var id: String
    var position: Int?
    var driverCode: String
    var tyre: String?
    var stintLabel: String
    var tyreAgeLabel: String
    var tyreAgeLaps: Int?
    var pitStops: Int?
    var pitLabel: String
    var lastPitLabel: String
    var hasStrategyData: Bool
    var isRecentlyPitted: Bool
}

private struct LiveStrategySummaryStrip: View {
    var rows: [LiveStrategyRowModel]

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            LiveStrategyMetricPill(
                title: "已进站",
                value: "\(pittedCount)/\(knownCount)",
                detail: "前排样本",
                tone: PTColor.amber
            )
            LiveStrategyMetricPill(
                title: "轮胎组合",
                value: compoundLabel,
                detail: "当前可见",
                tone: PTColor.primary
            )
            LiveStrategyMetricPill(
                title: "最新胎龄",
                value: freshestTyreLabel,
                detail: "最短 stint",
                tone: PTColor.success
            )
        }
    }

    private var knownRows: [LiveStrategyRowModel] {
        rows.filter { $0.hasStrategyData }
    }

    private var knownCount: Int {
        max(knownRows.count, rows.count)
    }

    private var pittedCount: Int {
        rows.filter { ($0.pitStops ?? 0) > 0 }.count
    }

    private var compoundLabel: String {
        let compounds = Array(Set(rows.compactMap(\.tyre))).sorted()
        return compounds.isEmpty ? "--" : compounds.joined(separator: "/")
    }

    private var freshestTyreLabel: String {
        guard let age = rows.compactMap(\.tyreAgeLaps).min() else { return "--" }
        return "\(age)L"
    }
}

private struct LiveStrategyMetricPill: View {
    var title: String
    var value: String
    var detail: String
    var tone: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 15, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(detail)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(tone.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tone.opacity(0.14), lineWidth: 0.7)
        )
    }
}

private struct LiveStrategyRow: View {
    var row: LiveStrategyRowModel

    var body: some View {
        HStack(spacing: 10) {
            Text(positionLabel)
                .font(.system(size: 11, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(row.isRecentlyPitted ? PTColor.amber : PTColor.primary)
                .frame(width: 30, height: 30)
                .background((row.isRecentlyPitted ? PTColor.amber : PTColor.primary).opacity(0.12), in: Circle())

            Text(row.driverCode)
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .frame(width: 42, alignment: .leading)

            if let tyre = row.tyre {
                TyreBadge(compound: tyre)
                    .scaleEffect(0.82)
                    .frame(width: 34)
            } else {
                Text("--")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                    .frame(width: 34)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("\(row.stintLabel) · \(row.tyreAgeLabel)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                Text("胎龄")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 2) {
                Text(row.pitLabel)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(PTColor.textPrimary)
                Text(row.lastPitLabel)
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(width: 76, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(rowBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(row.isRecentlyPitted ? PTColor.amber.opacity(0.18) : Color.clear, lineWidth: 0.7)
        )
        .opacity(row.hasStrategyData ? 1 : 0.74)
    }

    private var positionLabel: String {
        guard let position = row.position else { return "--" }
        return "P\(position)"
    }

    private var rowBackground: Color {
        row.isRecentlyPitted ? PTColor.amber.opacity(0.08) : PTColor.background.opacity(0.58)
    }
}

private struct LiveInsightTile: View {
    var title: String
    var value: String
    var detail: String
    var systemImage: String
    var tone: Color

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            HStack {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tone)
                    .frame(width: 26, height: 26)
                    .background(tone.opacity(0.12), in: Circle())
                Spacer()
            }
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.70)
            Text(detail)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(2)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
        .padding(PTSpacing.sm)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}

struct HeroBlock: View {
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

struct StandingsStrip: View {
    @Environment(AppStore.self) private var store
    var standings: [LiveStanding]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(standings, id: \.driverId) { item in
                    if let driver = store.repository.findDriver(item.driverId),
                       let team = store.repository.findTeam(driver.teamId) {
                        StandingTile(position: item.position,
                                     driver: driver,
                                     team: team,
                                     gap: item.gap,
                                     interval: item.interval,
                                     lapsCompleted: item.lapsCompleted)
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
    var interval: String? = nil
    var lapsCompleted: Int? = nil

    var body: some View {
        HStack(spacing: 10) {
            Text("P\(position)")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(positionColor, in: Circle())
            DriverAsset(team: team, driver: driver, size: .small)
            VStack(alignment: .leading, spacing: 2) {
                Text(driver.code).font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(PTColor.textPrimary)
                Text(gap).font(.system(size: 11, weight: .medium).monospacedDigit()).foregroundStyle(PTColor.textSecondary)
                if showsSecondLine {
                    HStack(spacing: 6) {
                        if let interval, position > 1 {
                            Text(interval)
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundStyle(PTColor.primary)
                        }
                        if let lapsCompleted {
                            Text("L\(lapsCompleted)")
                                .font(.system(size: 10, weight: .medium).monospacedDigit())
                                .foregroundStyle(PTColor.textSecondary.opacity(0.7))
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5))
    }

    private var showsSecondLine: Bool {
        (interval != nil && position > 1) || lapsCompleted != nil
    }

    private var positionColor: Color {
        switch position {
        case 1: return Color(hex: 0xC8A04A)
        case 2: return Color(hex: 0x8E96A1)
        case 3: return Color(hex: 0xB57644)
        default: return PTColor.textSecondary
        }
    }
}
