import SwiftUI

enum LiveRaceSectionID: String, CaseIterable, Hashable {
    case timing
    case trackPulse
    case raceControl
    case insights
    case strategy

    var title: String {
        switch self {
        case .timing:
            return "Timing"
        case .trackPulse:
            return "Track"
        case .raceControl:
            return "事件"
        case .insights:
            return "洞察"
        case .strategy:
            return "策略"
        }
    }

    var systemImage: String {
        switch self {
        case .timing:
            return "list.number"
        case .trackPulse:
            return "waveform.path.ecg"
        case .raceControl:
            return "flag.2.crossed.fill"
        case .insights:
            return "chart.xyaxis.line"
        case .strategy:
            return "arrow.triangle.swap"
        }
    }
}

struct LiveRaceSectionRail: View {
    var sections: [LiveRaceSectionID]
    var onSelect: (LiveRaceSectionID) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(sections, id: \.self) { section in
                    Button {
                        onSelect(section)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: section.systemImage)
                                .font(.system(size: 12, weight: .black))
                            Text(section.title)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(PTColor.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(PTColor.surfaceElevated, in: Capsule())
                        .overlay(Capsule().strokeBorder(PTColor.cardStroke, lineWidth: 0.8))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("跳转到\(section.title)模块")
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
        }
        .scrollClipDisabled()
        .accessibilityElement(children: .contain)
    }
}

struct EventFilter: View {
    var types: [LiveEventType]
    var events: [LiveEvent]
    @Binding var selection: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal.decrease.circle.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 34, height: 34)
                    .background(PTColor.primary.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("事件筛选")
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("按 OpenF1 官方字段聚焦时间线")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer(minLength: 8)

                Text(countLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(PTColor.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PTColor.controlFill, in: Capsule())
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(displayTypes, id: \.id) { type in
                        Button {
                            select(type)
                        } label: {
                            EventFilterChip(
                                label: type.label,
                                count: count(for: type),
                                isSelected: selection == type.id
                            )
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel("筛选\(type.label)事件")
                    }
                }
                .padding(.trailing, PTSpacing.screenEdge)
            }
            .scrollClipDisabled()
        }
        .padding(PTSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.8)
        )
        .padding(.horizontal, PTSpacing.screenEdge)
        .elevation(1)
        .accessibilityElement(children: .contain)
    }

    private func select(_ type: LiveEventType) {
        withAnimation(Motion.spring) {
            selection = type.id
        }
    }

    private var countLabel: String {
        "\(events.count) 条记录"
    }

    private var displayTypes: [LiveEventType] {
        types.filter { type in
            type.id == "all" || count(for: type) > 0 || selection == type.id
        }
    }

    private func count(for type: LiveEventType) -> Int {
        if type.id == "all" { return events.count }
        return events.filter { $0.type == type.id }.count
    }
}

private struct EventFilterChip: View {
    var label: String
    var count: Int
    var isSelected: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
            Text("\(count)")
                .font(.system(size: 11, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(isSelected ? Color.white.opacity(0.82) : PTColor.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background((isSelected ? Color.white : PTColor.textSecondary).opacity(isSelected ? 0.18 : 0.10), in: Capsule())
        }
        .font(.system(size: 14, weight: .bold))
        .foregroundStyle(isSelected ? Color.white : PTColor.textPrimary)
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            isSelected ? PTColor.primary : PTColor.controlFill,
            in: Capsule()
        )
        .overlay(
            Capsule()
                .strokeBorder(isSelected ? PTColor.primary.opacity(0.35) : PTColor.cardStroke, lineWidth: 0.8)
        )
        .opacity(count == 0 ? 0.56 : 1)
    }
}

struct LiveEventDigest: View {
    var events: [LiveEvent]
    var activeType: String

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "waveform.and.magnifyingglass")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(primaryTone)
                    .frame(width: 34, height: 34)
                    .background(primaryTone.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Live Event Brief")
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("赛控、超车、进站与天气采样")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer(minLength: 8)

                Text(activeLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(primaryTone)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(primaryTone.opacity(0.12), in: Capsule())
            }

            HStack(alignment: .top, spacing: PTSpacing.sm) {
                latestCard
                VStack(spacing: PTSpacing.sm) {
                    LiveEventDigestMetric(
                        title: "当前筛选",
                        value: "\(filteredEvents.count)",
                        detail: "条事件",
                        tone: PTColor.primary
                    )
                    LiveEventDigestMetric(
                        title: "判定密度",
                        value: "\(raceControlCount)",
                        detail: "关键事件",
                        tone: PTColor.amber
                    )
                }
                .frame(width: 108)
            }
        }
        .padding(PTSpacing.md)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(primaryTone.opacity(0.16), lineWidth: 0.8)
        )
        .elevation(1)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var latestCard: some View {
        if let event = headlineEvent {
            let tone = Color(hexString: event.tone) ?? primaryTone
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(tone)
                        .frame(width: 8, height: 8)
                    Text(event.time)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(PTColor.textSecondary)
                    Spacer()
                    if !event.position.isEmpty, event.position != "-" {
                        Text(event.position)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(tone)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(tone.opacity(0.12), in: Capsule())
                    }
                }

                Text(event.label)
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Text(event.detail)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.78)
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .padding(PTSpacing.sm)
            .background(tone.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(tone.opacity(0.16), lineWidth: 0.7)
            )
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("暂无事件")
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                Text("当前筛选没有 Race Control、天气或系统事件。")
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .padding(PTSpacing.sm)
            .background(PTColor.background.opacity(0.66), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var activeLabel: String {
        LiveEventTypeCatalog.label(for: activeType)
    }

    private var primaryTone: Color {
        guard let event = headlineEvent else { return PTColor.primary }
        return Color(hexString: event.tone) ?? PTColor.primary
    }

    private var headlineEvent: LiveEvent? {
        filteredEvents.first(where: { $0.type != "system" }) ?? filteredEvents.first
    }

    private var filteredEvents: [LiveEvent] {
        if activeType == "all" { return events }
        return events.filter { $0.type == activeType }
    }

    private var raceControlCount: Int {
        events.filter { $0.type != "system" && $0.type != "weather" }.count
    }
}

private struct LiveEventDigestMetric: View {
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
                .font(.system(size: 22, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
            Text(detail)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(tone.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tone.opacity(0.14), lineWidth: 0.7)
        )
    }
}

struct LiveEventImpactCard: View {
    var events: [LiveEvent]
    var activeType: String

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: impact.systemImage)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(impact.tone)
                    .frame(width: 34, height: 34)
                    .background(impact.tone.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("事件影响")
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(impact.scope)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer(minLength: 8)

                Text(eventCountLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(PTColor.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(PTColor.controlFill, in: Capsule())
            }

            if let event {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: PTSpacing.sm) {
                        Text(event.label)
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Spacer(minLength: PTSpacing.xs)
                        Text(event.time)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(PTColor.textSecondary)
                    }

                    Text(event.detail)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.78)

                    HStack(spacing: PTSpacing.sm) {
                        LiveEventImpactMetric(title: "本轮影响", value: impact.title, tone: impact.tone)
                        LiveEventImpactMetric(title: "关注对象", value: focusLabel(for: event), tone: PTColor.primary)
                    }
                }
                .padding(PTSpacing.sm)
                .background(impact.tone.opacity(0.075), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(impact.tone.opacity(0.14), lineWidth: 0.7)
                )
            } else {
                HStack(spacing: 12) {
                    Image(systemName: "scope")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(PTColor.textSecondary)
                        .frame(width: 30, height: 30)
                        .background(PTColor.controlFill, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("当前筛选暂无事件")
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                        Text("切回全部，或等待下一条 Race Control。")
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(PTSpacing.sm)
                .background(PTColor.background.opacity(0.66), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .padding(PTSpacing.md)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(impact.tone.opacity(0.14), lineWidth: 0.8)
        )
        .elevation(1)
        .accessibilityElement(children: .contain)
    }

    private var event: LiveEvent? {
        events.first
    }

    private var eventCountLabel: String {
        "\(events.count) 条"
    }

    private var impact: LiveEventImpact {
        LiveEventImpact(type: event?.type ?? activeType)
    }

    private func focusLabel(for event: LiveEvent) -> String {
        if !event.position.isEmpty, event.position != "-" {
            return event.position
        }
        switch event.type {
        case "weather":
            return "Track"
        case "system":
            return "Gateway"
        default:
            return "全场"
        }
    }
}

private struct LiveEventImpactMetric: View {
    var title: String
    var value: String
    var tone: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
            Text(value)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(tone.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct LiveEventImpact {
    var type: String

    var title: String {
        switch type {
        case "red":
            return "比赛中断"
        case "green":
            return "赛段恢复"
        case "blue":
            return "套圈提示"
        case "black-white":
            return "赛道警告"
        case "drs":
            return "DRS 状态"
        case "stewards":
            return "赛会调查"
        case "track-limits":
            return "圈速删除"
        case "session-status":
            return "赛段状态"
        case "pit-lane":
            return "维修区通告"
        case "race-control":
            return "赛控通告"
        case "car-event":
            return "车辆事件"
        case "finish":
            return "完赛确认"
        case "yellow":
            return "局部减速"
        case "safety-car":
            return "队列重组"
        case "pit":
            return "窗口开启"
        case "overtake":
            return "位置变化"
        case "penalty":
            return "成绩风险"
        case "weather":
            return "环境变量"
        case "system":
            return "链路健康"
        default:
            return "持续观察"
        }
    }

    var scope: String {
        switch type {
        case "red":
            return "关注暂停、重启和策略重置"
        case "green":
            return "关注恢复比赛后的速度与间距"
        case "blue":
            return "关注慢车让车和被套圈流量"
        case "black-white":
            return "关注驾驶警告、赛道限制和后续判罚"
        case "drs":
            return "关注 DRS 启停、追击窗口和直道超车"
        case "stewards":
            return "关注调查结论、罚秒和赛后名次"
        case "track-limits":
            return "关注圈速删除、赛道限制和可能罚秒"
        case "session-status":
            return "关注赛段开始、结束和暂停恢复"
        case "pit-lane":
            return "关注维修区开放、关闭和出入站规则"
        case "race-control":
            return "关注赛控通告对比赛流程的影响"
        case "car-event":
            return "关注车辆状态、事故记录和赛会判定"
        case "finish":
            return "关注最终成绩、罚秒与赛后确认"
        case "yellow":
            return "关注扇区速度、DRS 与安全车概率"
        case "safety-car":
            return "关注进站窗口、轮胎温度与重启位置"
        case "pit":
            return "关注 undercut / overcut 和出站流量"
        case "overtake":
            return "关注位置变化后的冠军差距"
        case "penalty":
            return "关注赛后名次和时间罚秒"
        case "weather":
            return "关注气温、赛道温度、风和降雨"
        case "system":
            return "关注 Live API 新鲜度与边界状态"
        default:
            return "结合 Timing 与 Strategy 判断影响"
        }
    }

    var systemImage: String {
        switch type {
        case "red", "yellow", "green", "blue", "black-white", "finish", "safety-car":
            return "flag.fill"
        case "stewards", "track-limits", "session-status", "race-control", "car-event":
            return "doc.text.magnifyingglass"
        case "drs":
            return "bolt.car.fill"
        case "pit-lane":
            return "arrow.left.arrow.right"
        case "pit":
            return "wrench.and.screwdriver.fill"
        case "overtake":
            return "arrow.up.arrow.down"
        case "penalty":
            return "exclamationmark.triangle.fill"
        case "weather":
            return "cloud.sun.fill"
        case "system":
            return "antenna.radiowaves.left.and.right"
        default:
            return "scope"
        }
    }

    var tone: Color {
        switch type {
        case "yellow", "black-white", "safety-car", "pit", "track-limits", "pit-lane", "stewards":
            return PTColor.amber
        case "red":
            return PTColor.danger
        case "green":
            return PTColor.success
        case "blue", "drs":
            return PTColor.primary
        case "finish":
            return PTColor.textPrimary
        case "overtake", "weather":
            return PTColor.primary
        case "session-status", "race-control", "car-event":
            return PTColor.textSecondary
        case "penalty":
            return PTColor.danger
        case "system":
            return PTColor.textSecondary
        default:
            return PTColor.success
        }
    }
}

struct EventTimeline: View {
    var events: [LiveEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if events.isEmpty {
                LiveEventEmptyState()
            } else {
                ForEach(events, id: \.id) { event in
                    EventTimelineRow(event: event)
                        .transition(.asymmetric(
                            insertion: .move(edge: .leading).combined(with: .opacity),
                            removal: .opacity
                        ))
                }
            }
        }
        .padding(.vertical, 8)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .specularRim()
        .animation(Motion.spring, value: events.count)
    }
}

struct LiveEventTimelineControls: View {
    var visibleCount: Int
    var totalCount: Int
    var onShowMore: () -> Void
    var onShowAll: () -> Void
    var onCollapse: () -> Void

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("已显示 \(visibleCount) / \(totalCount) 条")
                    .font(PTFont.footnoteMedium.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                Text("OpenF1 官方字段全量归档")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                if visibleCount < totalCount {
                    Button(action: onShowMore) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .black))
                    }
                    .frame(width: 34, height: 34)
                    .background(PTColor.controlFill, in: Circle())
                    .accessibilityLabel("继续展开更多事件")

                    Button(action: onShowAll) {
                        Image(systemName: "text.line.last.and.arrowtriangle.forward")
                            .font(.system(size: 12, weight: .black))
                    }
                    .frame(width: 34, height: 34)
                    .background(PTColor.primarySoft, in: Circle())
                    .accessibilityLabel("展开全部事件")
                }

                if visibleCount > 30 {
                    Button(action: onCollapse) {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 12, weight: .black))
                    }
                    .frame(width: 34, height: 34)
                    .background(PTColor.controlFill, in: Circle())
                    .accessibilityLabel("收起事件列表")
                }
            }
            .foregroundStyle(PTColor.textPrimary)
            .buttonStyle(.pressable)
        }
        .padding(.horizontal, PTSpacing.md)
        .padding(.vertical, PTSpacing.sm)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.8)
        )
        .elevation(1)
    }
}

private struct LiveEventEmptyState: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 30, height: 30)
                .background(PTColor.controlFill, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("没有匹配事件")
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text("切回全部，或等待下一条 Race Control。")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PTSpacing.md)
        .padding(.vertical, PTSpacing.sm)
    }
}
