import SwiftUI

extension View {
    func homeCardSurface(
        radius: CGFloat = PTRadius.card,
        fill: Color = PTColor.background,
        stroke: Color = PTColor.cardStroke,
        elevation level: Int = 1
    ) -> some View {
        self
            .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(stroke, lineWidth: 0.7)
            )
            .elevation(level)
    }
}

struct HomeSectionTitle: View {
    var title: String
    var actionTitle: String?
    var action: (() -> Void)?

    init(_ title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(PTFont.sectionTitle)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            Spacer(minLength: PTSpacing.sm)

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 3) {
                        Text(actionTitle)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.primary)
                    .lineLimit(1)
                }
                .buttonStyle(.pressable)
            }
        }
    }
}

struct HomeIconBadge: View {
    var systemImage: String
    var accent: Color = PTColor.primary

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: 36, height: 36)
            .background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(accent.opacity(0.12), lineWidth: 0.7)
            )
    }
}
