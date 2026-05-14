import SwiftUI

/// Phase 6A.6 — Card that appears below the globe when a race is selected.
/// Layout mirrors the reference screenshot the user supplied:
///
///     R07 · JUN 12–14
///     🇪🇸 巴塞罗那-加泰罗尼亚大奖赛
///     Barcelona-Catalunya GP
///
///     ─────────────────
///     赛道  Circuit de Barcelona-Catalunya
///     地点  Montmeló, Spain
///     [查看赛事详情 →]
struct SelectedRaceCard: View {
    var marker: GlobeRaceMarker
    var onOpenDetail: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            header
            Divider().opacity(0.5)
            metaRows
            actionButton
        }
        .padding(PTSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.8)
        )
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(marker.roundLabel) \(marker.grandPrixNameZh)")
        .accessibilityValue("\(marker.weekendLabelZh),\(marker.locationDisplay),\(statusLabel)")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(marker.roundLabel)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .foregroundStyle(PTColor.primaryStrong)
                    .background(PTColor.primarySoft.opacity(0.6),
                                in: Capsule())
                Text("·").foregroundStyle(.tertiary)
                Text(marker.weekendLabelEn)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                statusBadge
            }
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(marker.flagEmoji)
                    .font(.system(size: 22))
                Text(marker.grandPrixNameZh)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(PTColor.textPrimary)
            }
            Text(marker.grandPrixShortEn)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
            if marker.isSprint {
                sprintChip
            }
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 4) {
            Circle().fill(statusColor).frame(width: 6, height: 6)
            Text(statusLabel)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(statusColor)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(statusColor.opacity(0.10), in: Capsule())
    }

    private var sprintChip: some View {
        HStack(spacing: 4) {
            Image(systemName: "bolt.fill").font(.system(size: 9, weight: .heavy))
            Text("短跑周").font(.system(size: 11, weight: .semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .foregroundStyle(PTColor.amber)
        .background(PTColor.amber.opacity(0.14), in: Capsule())
    }

    // MARK: - Meta rows

    private var metaRows: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            metaRow(label: "赛道", value: marker.circuitDisplayName)
            metaRow(label: "地点", value: marker.locationDisplay)
            metaRow(label: "时区", value: marker.timeZoneIdentifier)
            // Phase 6A.18 — Done races show their winner inline.
            if marker.tier == .done, let winner = marker.winnerDriverNameZh {
                metaRow(label: "冠军",
                        value: marker.winnerDriverCode.map { "\($0) · \(winner)" } ?? winner)
            }
        }
    }

    @ViewBuilder
    private func metaRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .leading)
            Text(value)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(PTColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Action

    private var actionButton: some View {
        Button(action: onOpenDetail) {
            HStack(spacing: 6) {
                Text("查看赛事详情")
                    .font(.system(size: 14, weight: .semibold))
                Image(systemName: "arrow.right")
                    .font(.system(size: 12, weight: .bold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .foregroundStyle(.white)
            .background(PTColor.primary, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Style helpers

    @ViewBuilder
    private var cardBackground: some View {
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(.regularMaterial)
                .background(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .fill(PTColor.primary.opacity(colorScheme == .dark ? 0.06 : 0.03))
                )
        } else {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTMaterial.card)
        }
    }

    private var statusLabel: String {
        switch marker.tier {
        case .live: return "正在比赛"
        case .next: return "下一站"
        case .upcomingLater: return "即将开始"
        case .done: return "已完赛"
        }
    }

    private var statusColor: Color {
        switch marker.tier {
        case .live: return PTColor.live
        case .next: return PTColor.primary
        case .upcomingLater: return PTColor.amber
        case .done: return PTColor.textTertiary
        }
    }
}
