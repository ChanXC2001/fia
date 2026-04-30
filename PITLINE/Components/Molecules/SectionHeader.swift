import SwiftUI

/// Section heading with optional trailing action button.
/// Mirrors F11 `SectionHeader.jsx`.
struct SectionHeader: View {
    var title: String
    var action: String? = nil
    var meta: String? = nil
    var onAction: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(PTFont.sectionTitle)
                .foregroundStyle(PTColor.textPrimary)
            Spacer()
            if let action {
                Button {
                    onAction?()
                } label: {
                    HStack(spacing: 2) {
                        Text(action)
                            .font(PTFont.footnoteMedium)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(PTColor.primary)
                }
                .buttonStyle(.pressable)
            } else if let meta {
                Text(meta).font(PTFont.footnote).foregroundStyle(PTColor.textSecondary)
            }
        }
        .padding(.horizontal, PTSpacing.screenEdge)
        .padding(.top, PTSpacing.lg)
        .padding(.bottom, PTSpacing.xs)
    }
}
