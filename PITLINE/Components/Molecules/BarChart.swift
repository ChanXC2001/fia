import SwiftUI

/// Per-round points bar chart — used on Standings & Driver detail.
/// Mirrors F11 `BarChart.jsx`.
struct BarChartView: View {
    var values: [Int]
    var height: CGFloat = 120
    var teamColor: Color = PTColor.primary

    var body: some View {
        let topValue = Swift.max(values.max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(values.indices, id: \.self) { idx in
                let h = (Double(values[idx]) / Double(topValue))
                VStack(spacing: 4) {
                    Spacer()
                    if values[idx] > 0 {
                        Text("\(values[idx])")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(PTColor.textSecondary)
                    }
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(teamColor)
                        .frame(height: Swift.max(8, height * h))
                }
            }
        }
        .frame(height: height)
        .padding(.vertical, 8)
    }
}
