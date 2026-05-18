import SwiftUI

struct RaceStartingGridPane: View {
    var positions: [ArchiveOpenF1StartingGridPosition]

    var body: some View {
        if positions.isEmpty {
            RaceIntelligenceEmptyPane(
                systemImage: "rectangle.grid.1x2",
                title: "发车格待补齐",
                message: "OpenF1 发车格使用排位赛 session key 查询；当前赛站暂未写入可展示记录。"
            )
        } else {
            VStack(spacing: 0) {
                ForEach(positions) { position in
                    RaceStartingGridRow(position: position)

                    if position.id != positions.last?.id {
                        Divider().padding(.leading, 50)
                    }
                }
            }
        }
    }
}

private struct RaceStartingGridRow: View {
    var position: ArchiveOpenF1StartingGridPosition

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            RacePositionBadge(label: position.gridLabel, color: gridColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(position.driverDisplayName)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(position.teamName ?? "#\(position.driverNumber)")
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: PTSpacing.sm)

            Text("#\(position.driverNumber)")
                .font(PTFont.mono)
                .foregroundStyle(PTColor.textTertiary)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(position.gridLabel)，\(position.driverDisplayName)，\(position.teamName ?? "")")
    }

    private var gridColor: Color {
        switch position.position ?? 0 {
        case 1: return PTColor.purple
        case 2, 3: return PTColor.primary
        case 4...10: return PTColor.mint
        default: return PTColor.textSecondary
        }
    }
}

struct RaceSessionResultsPane: View {
    var results: [ArchiveOpenF1SessionResult]

    var body: some View {
        if results.isEmpty {
            RaceIntelligenceEmptyPane(
                systemImage: "list.number",
                title: "正赛成绩待补齐",
                message: "该赛站暂时没有可展示的 session result 记录。"
            )
        } else {
            VStack(spacing: 0) {
                ForEach(results) { result in
                    RaceSessionResultRow(result: result)

                    if result.id != results.last?.id {
                        Divider().padding(.leading, 50)
                    }
                }
            }
        }
    }
}

private struct RaceSessionResultRow: View {
    var result: ArchiveOpenF1SessionResult

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            RacePositionBadge(label: result.classificationLabel, color: result.resultColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(result.driverDisplayName)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(result.teamName ?? "#\(result.driverNumber)")
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: PTSpacing.sm)

            VStack(alignment: .trailing, spacing: 2) {
                Text(result.sessionDeltaLabel)
                    .font(PTFont.mono)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let lapsCompleted = result.lapsCompleted {
                    Text("\(lapsCompleted) 圈")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(result.classificationLabel)，\(result.driverDisplayName)，\(result.sessionDeltaLabel)")
    }
}

struct RaceControlTimelinePane: View {
    var events: [ArchiveOpenF1RaceControlEvent]

    var body: some View {
        if events.isEmpty {
            RaceIntelligenceEmptyPane(
                systemImage: "flag.checkered",
                title: "赛事控制待补齐",
                message: "该赛站暂时没有可展示的 race control 事件。"
            )
        } else {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(events) { event in
                    RaceControlTimelineRow(event: event, isLast: event.id == events.last?.id)
                }
            }
        }
    }
}

private struct RaceControlTimelineRow: View {
    var event: ArchiveOpenF1RaceControlEvent
    var isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.sm) {
            VStack(spacing: 0) {
                Circle()
                    .fill(event.eventColor)
                    .frame(width: 11, height: 11)
                    .padding(.top, 14)
                if !isLast {
                    Rectangle()
                        .fill(PTColor.line.opacity(0.28))
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 16)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: PTSpacing.xs) {
                    Text(event.shortTimeLabel)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                    if let lapNumber = event.lapNumber {
                        Text("L\(lapNumber)")
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.primary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(PTColor.primary.opacity(0.10), in: Capsule())
                    }
                }

                Text(event.message ?? event.category ?? "Race control")
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                Text(event.compactMeta)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
            }
            .padding(.vertical, 10)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(event.shortTimeLabel)，\(event.message ?? event.category ?? "Race control")，\(event.compactMeta)")
    }
}
