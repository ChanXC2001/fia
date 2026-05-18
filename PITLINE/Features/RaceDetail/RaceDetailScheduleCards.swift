import SwiftUI

struct RaceDetailWeekendScheduleCard: View {
    var sessions: [RaceDetailSessionItem]

    var body: some View {
        RaceDetailCard(title: "Weekend Schedule", meta: "\(sessions.count) sessions") {
            if sessions.isEmpty {
                RaceDetailEmptyInline(
                    systemImage: "calendar",
                    title: "Session 时间待公布",
                    message: "该赛站暂未写入完整比赛周末时间。"
                )
            } else {
                RaceDetailWeekendTimeline(
                    groups: sessionGroups,
                    activeId: activeSessionId
                )
            }
        }
    }

    private var activeSessionId: String? {
        sessions.first { $0.statusTone == "live" || $0.statusTone == "soon" }?.id
            ?? sessions.first { $0.statusTone != "done" }?.id
            ?? sessions.first?.id
    }

    private var sessionGroups: [RaceDetailSessionDayGroup] {
        var groups: [RaceDetailSessionDayGroup] = []
        for session in sessions {
            if let index = groups.firstIndex(where: { $0.id == session.day }) {
                groups[index].sessions.append(session)
            } else {
                groups.append(RaceDetailSessionDayGroup(id: session.day, title: session.day, sessions: [session]))
            }
        }
        return groups
    }
}

private struct RaceDetailSessionDayGroup: Identifiable {
    var id: String
    var title: String
    var sessions: [RaceDetailSessionItem]
}

private struct RaceDetailWeekendTimeline: View {
    var groups: [RaceDetailSessionDayGroup]
    var activeId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.title)
                        .font(PTFont.label)
                        .foregroundStyle(PTColor.textTertiary)

                    VStack(spacing: 0) {
                        ForEach(Array(group.sessions.enumerated()), id: \.element.id) { index, session in
                            RaceDetailWeekendTimelineRow(
                                session: session,
                                isActive: session.id == activeId,
                                isLast: index == group.sessions.count - 1
                            )
                        }
                    }
                }
            }
        }
    }
}

private struct RaceDetailWeekendTimelineRow: View {
    var session: RaceDetailSessionItem
    var isActive: Bool
    var isLast: Bool

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            VStack(spacing: 0) {
                Circle()
                    .fill(isActive ? PTColor.primary : PTColor.background)
                    .overlay(
                        Circle()
                            .strokeBorder(isActive ? PTColor.primary : PTColor.primary.opacity(0.22), lineWidth: 1.6)
                    )
                    .frame(width: 12, height: 12)
                if !isLast {
                    Rectangle()
                        .fill(PTColor.primary.opacity(0.14))
                        .frame(width: 1, height: 24)
                }
            }
            .frame(width: 14, alignment: .top)
            .frame(minHeight: 46, alignment: .top)

            VStack(alignment: .leading, spacing: 2) {
                Text(session.title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text(session.statusLabel)
                    .font(PTFont.label)
                    .foregroundStyle(statusColor)
                    .lineLimit(1)
            }

            Spacer(minLength: PTSpacing.xs)

            VStack(alignment: .trailing, spacing: 2) {
                Text(session.weekday)
                    .font(PTFont.label)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)

                Text(startTime(session.time))
                    .font(PTFont.footnoteMedium.monospacedDigit())
                    .foregroundStyle(isActive ? PTColor.primary : PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
        }
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 8)
        .frame(minHeight: 48)
        .background(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .fill(isActive ? PTColor.primarySoft.opacity(0.48) : PTColor.controlFill.opacity(0.22))
        )
    }

    private var statusColor: Color {
        switch session.statusTone {
        case "done": return PTColor.success
        case "live": return PTColor.danger
        case "soon": return PTColor.orange
        default: return PTColor.textSecondary
        }
    }

    private func startTime(_ value: String) -> String {
        value.components(separatedBy: " - ").first ?? value
    }
}
