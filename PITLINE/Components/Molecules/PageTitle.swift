import SwiftUI

/// Large screen title with English subtitle (e.g. 赛程 / 2026 SEASON).
struct PageTitle: View {
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(PTFont.pageTitle)
                .foregroundStyle(PTColor.textPrimary)
            Text(subtitle)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(PTColor.textTertiary)
                .tracking(2)
        }
    }
}
