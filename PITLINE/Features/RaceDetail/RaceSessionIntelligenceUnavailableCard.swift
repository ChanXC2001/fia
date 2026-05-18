import SwiftUI

struct RaceSessionIntelligenceUnavailableCard: View {
    var race: Race

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: "赛况档案", meta: "本地归档")

            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                HStack(spacing: PTSpacing.sm) {
                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(PTColor.primary)
                        .frame(width: 42, height: 42)
                        .background(PTColor.primarySoft.opacity(0.72), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("赛后数据待同步")
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                        Text(unavailableMessage)
                            .font(PTFont.footnote)
                            .foregroundStyle(PTColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: PTSpacing.xs) {
                    RaceIntelligencePill(title: "正赛成绩", value: "等待")
                    RaceIntelligencePill(title: "发车格", value: "等待")
                    RaceIntelligencePill(title: "天气", value: "等待")
                }
                .padding(.top, PTSpacing.xs)
            }
            .padding(PTSpacing.md)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var unavailableMessage: String {
        switch race.effectiveStatus {
        case .done:
            return "当前赛站尚未生成完整会话归档，PITLINE 会继续保留赛历、赛道与周末信息。"
        case .live:
            return "比赛进行中先保留实时入口，完整发车格、成绩、赛事控制和天气摘要会写入本地归档后展示。"
        default:
            return "该赛站尚未完赛。OpenF1 会话数据不会从 SwiftUI 直接请求，赛后会通过本地归档呈现。"
        }
    }
}
