import SwiftUI

struct DriverSeasonPointsChart: View {
    var rows: [DriverDetailSeasonRow]

    private let plotHeight: CGFloat = 164
    private let columnWidth: CGFloat = 38
    private let columnSpacing: CGFloat = 8

    private var sortedRows: [DriverDetailSeasonRow] {
        rows.sorted { $0.year < $1.year }
    }

    private var maxPoints: Double {
        max(rows.map(\.points).max() ?? 1, 1)
    }

    private var contentWidth: CGFloat {
        let count = CGFloat(sortedRows.count)
        let gaps = CGFloat(max(sortedRows.count - 1, 0))
        return count * columnWidth + gaps * columnSpacing
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                DriverSeasonPointsYAxis(maxPoints: maxPoints, plotHeight: plotHeight)
                    .padding(.top, 36)

                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(spacing: 6) {
                        HStack(alignment: .bottom, spacing: columnSpacing) {
                            ForEach(sortedRows) { row in
                                DriverSeasonColumnHeader(row: row)
                                    .frame(width: columnWidth)
                            }
                        }
                        .frame(height: 34, alignment: .bottom)

                        HStack(alignment: .bottom, spacing: columnSpacing) {
                            ForEach(Array(sortedRows.enumerated()), id: \.element.id) { index, row in
                                DriverSeasonPointsColumn(
                                    row: row,
                                    maxPoints: maxPoints,
                                    index: index
                                )
                                .frame(width: columnWidth, height: plotHeight)
                            }
                        }
                        .frame(width: contentWidth, height: plotHeight)

                        HStack(alignment: .top, spacing: columnSpacing) {
                            ForEach(sortedRows) { row in
                                DriverSeasonXAxisItem(row: row)
                                    .frame(width: columnWidth)
                            }
                        }
                    }
                    .frame(width: contentWidth)
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [
                    PTColor.surfaceElevated.opacity(0.96),
                    PTColor.primarySoft.opacity(0.22),
                    PTColor.surfaceElevated.opacity(0.88)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke.opacity(0.70), lineWidth: 0.7)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        guard let best = sortedRows.max(by: { $0.points < $1.points }) else {
            return "年度积分柱形图，暂无数据"
        }
        return "年度积分柱形图，最高 \(best.year) \(best.pointsLabel)"
    }
}

private struct DriverSeasonPointsYAxis: View {
    var maxPoints: Double
    var plotHeight: CGFloat

    private var labels: [String] {
        [
            axisLabel(maxPoints),
            axisLabel(maxPoints / 2),
            "0"
        ]
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text("积分")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.textTertiary)
                .frame(height: 14)

            VStack(alignment: .trailing, spacing: 0) {
                Text(labels[0])
                Spacer(minLength: 0)
                Text(labels[1])
                Spacer(minLength: 0)
                Text(labels[2])
            }
            .font(.system(size: 9, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundStyle(PTColor.textTertiary)
            .frame(width: 30, height: plotHeight)
        }
    }

    private func axisLabel(_ value: Double) -> String {
        "\(Int(value.rounded()))"
    }
}

private struct DriverSeasonColumnHeader: View {
    var row: DriverDetailSeasonRow

    var body: some View {
        VStack(spacing: 2) {
            Text(row.pointsLabel)
                .font(.system(size: 9, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.58)

            Text(row.positionLabel)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(PTColor.primary)
                .lineLimit(1)
        }
        .accessibilityHidden(true)
    }
}

private struct DriverSeasonPointsColumn: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false

    var row: DriverDetailSeasonRow
    var maxPoints: Double
    var index: Int

    private var ratio: Double {
        guard maxPoints > 0 else { return 0 }
        return min(max(row.points / maxPoints, 0), 1)
    }

    private var isBestSeason: Bool {
        abs(row.points - maxPoints) < 0.001 && row.points > 0
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                PTColor.surfaceElevated.opacity(0.90),
                                PTColor.primarySoft.opacity(0.72)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 22)
                    .overlay(
                        Capsule()
                            .strokeBorder(PTColor.cardStroke.opacity(0.68), lineWidth: 0.7)
                    )

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                PTColor.primary.opacity(0.98),
                                PTColor.primary.opacity(0.72)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(
                        width: 22,
                        height: max(8, proxy.size.height * CGFloat(isVisible || reduceMotion ? ratio : 0))
                    )
                    .shadow(color: PTColor.primary.opacity(0.20), radius: 8, y: 4)
                    .overlay(alignment: .top) {
                        if isBestSeason {
                            Circle()
                                .fill(.white)
                                .frame(width: 7, height: 7)
                                .padding(.top, 5)
                                .shadow(color: PTColor.primary.opacity(0.24), radius: 3, y: 1)
                        }
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(PitlineDisplayLocalizer.year(row.year))，\(row.teamName)，\(row.positionLabel)，\(row.pointsLabel)"))
        .onAppear(perform: reveal)
    }

    private func reveal() {
        guard !isVisible else { return }
        if reduceMotion {
            isVisible = true
        } else {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.78).delay(Double(index) * 0.045)) {
                isVisible = true
            }
        }
    }
}

private struct DriverSeasonXAxisItem: View {
    var row: DriverDetailSeasonRow

    var body: some View {
        VStack(spacing: 3) {
            DriverSeasonTeamLogo(team: row.team, fallbackName: row.teamName)
                .frame(width: 24, height: 22)

            Text(verbatim: shortYear)
                .font(.system(size: 10, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
        }
        .accessibilityHidden(true)
    }

    private var shortYear: String {
        PitlineDisplayLocalizer.shortYear(row.year)
    }
}
