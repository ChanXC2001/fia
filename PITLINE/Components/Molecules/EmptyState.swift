import SwiftUI

struct EmptyStateView: View {
    var title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(PTFont.cardTitle)
                .foregroundStyle(PTColor.textPrimary)
            if let message {
                Text(message)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(PTSpacing.xl)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
        .accessibilityElement(children: .combine)
    }
}
