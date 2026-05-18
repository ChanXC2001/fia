import SwiftUI

struct RaceScopedLiveUnavailableCard: View {
    @Environment(AppStore.self) private var store

    var race: Race
    var archiveDetail: ArchiveRaceSessionDetail?
    var liveStatusTitle: String
    var liveStatusDetail: String
    var mismatchedState: PitlineLiveAPIState?
    var onOpenRace: () -> Void

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.effectiveStatus)

        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(iconTone.opacity(0.12))
                    Image(systemName: iconName)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(iconTone)
                }
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: PTSpacing.xs) {
                        Text(race.name)
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.82)
                        Spacer(minLength: PTSpacing.xs)
                        StatusBadge(label: meta.label, tone: meta.tone)
                    }

                    Text(scopeMessage)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: PTSpacing.xs) {
                RaceScopedArchiveMetricPill(title: "正赛成绩", value: metricValue(archiveDetail?.results.count))
                RaceScopedArchiveMetricPill(title: "发车格", value: metricValue(archiveDetail?.startingGrid.count))
                RaceScopedArchiveMetricPill(title: "事件", value: metricValue(archiveDetail?.raceControlEvents.count))
                RaceScopedArchiveMetricPill(title: "天气", value: weatherValue)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(liveStatusTitle)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(liveStatusDetail)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onOpenRace) {
                HStack(spacing: 6) {
                    Image(systemName: "flag.checkered")
                        .font(.system(size: 13, weight: .semibold))
                    Text("查看赛站详情")
                        .font(PTFont.footnoteMedium)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(PTColor.textPrimary)
                .padding(.horizontal, PTSpacing.sm)
                .padding(.vertical, 10)
                .background(PTColor.controlFill.opacity(0.7), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )
            }
            .buttonStyle(.pressable)
        }
        .padding(PTSpacing.md)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
        .accessibilityElement(children: .combine)
    }

    private var iconName: String {
        switch race.effectiveStatus {
        case .done:
            return "archivebox.fill"
        case .live:
            return "dot.radiowaves.left.and.right"
        default:
            return "clock.badge.exclamationmark"
        }
    }

    private var iconTone: Color {
        switch race.effectiveStatus {
        case .done:
            return PTColor.textSecondary
        case .live:
            return PTColor.danger
        default:
            return PTColor.primary
        }
    }

    private var scopeMessage: String {
        if let mismatchedState, mismatchedState.race.raceId != race.id {
            return "当前 Live API 正在提供 \(mismatchedState.race.name)。本页已锁定 \(race.name)，不会串用其他赛站的实时圈数、事件或天气。"
        }

        switch race.effectiveStatus {
        case .done:
            if hasArchivePayload {
                return "该赛站已结束，实时流已关闭。这里保留 race-scoped 归档摘要，完整复盘可进入赛站详情查看。"
            }
            return "该赛站已结束，但本地 OpenF1 正赛归档还没有可展示记录。"
        case .live:
            return "该赛站处于进行中状态，但当前没有匹配 raceId 的 Live API 帧。刷新后会继续等待对应赛站数据。"
        case .next, .upcoming, .unknown:
            return "该赛站尚未开始。Live 页面会等待同一个 raceId 的实时状态，不再回退到其他比赛的全局模拟数据。"
        }
    }

    private var hasArchivePayload: Bool {
        guard let archiveDetail else { return false }
        return !archiveDetail.results.isEmpty
            || !archiveDetail.startingGrid.isEmpty
            || !archiveDetail.raceControlEvents.isEmpty
            || archiveDetail.weatherSummary != nil
    }

    private var weatherValue: String {
        archiveDetail?.weatherSummary.map { "\($0.sampleCount)" } ?? "等待"
    }

    private func metricValue(_ count: Int?) -> String {
        guard let count else { return "等待" }
        return count > 0 ? "\(count)" : "--"
    }
}

private struct RaceScopedArchiveMetricPill: View {
    var title: String
    var value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(PTColor.background.opacity(0.34), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}
