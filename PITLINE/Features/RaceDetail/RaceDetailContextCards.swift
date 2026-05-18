import SwiftUI

struct RaceDetailPostRaceActionsCard: View {
    var data: RaceDetailData
    var onRate: () -> Void
    var onPrediction: () -> Void

    @State private var ratingStore = PostRaceRatingLocalStore()

    var body: some View {
        RaceDetailCard(title: "Post Race", meta: rating == nil ? "本地模式" : "已提交") {
            VStack(spacing: PTSpacing.xs) {
                RaceDetailCompactActionButton(
                    title: "赛后评分",
                    subtitle: ratingSubtitle,
                    systemImage: rating == nil ? "star" : "checkmark.seal.fill",
                    action: onRate
                )
                RaceDetailCompactActionButton(
                    title: "预测结果",
                    subtitle: "后续查看预测命中情况",
                    systemImage: "chart.line.uptrend.xyaxis",
                    action: onPrediction
                )
            }
        }
        .onAppear {
            ratingStore.reload()
        }
    }

    private var rating: PostRaceRating? {
        ratingStore.rating(seasonYear: data.seasonYear, raceId: data.race.id)
    }

    private var ratingSubtitle: String {
        guard let rating else {
            return "为这场比赛打分并选择本站最佳车手"
        }
        return "已评分 · \(rating.raceScore.averageScoreLabel) · 可继续修改"
    }
}

private struct RaceDetailCompactActionButton: View {
    var title: String
    var subtitle: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: systemImage)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(subtitle)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: PTSpacing.xs)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PTColor.primary)
            }
            .padding(PTSpacing.sm)
            .background(PTColor.controlFill.opacity(0.32), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        }
        .buttonStyle(.pressable)
    }
}
