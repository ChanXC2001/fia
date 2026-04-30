import SwiftUI

/// 4-up grid of icon entry tiles. Single-select, drives an "insight" panel.
struct QuickActionGrid: View {
    var actions: [QuickAction]
    @Binding var selection: String

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(actions) { action in
                QuickActionTile(action: action, isSelected: selection == action.id) {
                    withAnimation(Motion.smooth) { selection = action.id }
                }
            }
        }
    }
}

private struct QuickActionTile: View {
    var action: QuickAction
    var isSelected: Bool
    var onTap: () -> Void

    private var tone: Color { Color(hexString: action.tone) ?? PTColor.primary }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: PTIcon.resolve(action.icon))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(tone, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: tone.opacity(0.32), radius: 8, y: 4)

                VStack(alignment: .leading, spacing: 2) {
                    Text(action.label).font(PTFont.cardTitle).foregroundStyle(PTColor.textPrimary)
                    Text(action.sublabel).font(PTFont.caption).foregroundStyle(PTColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(PTSpacing.sm)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(isSelected ? tone.opacity(0.55) : PTColor.cardStroke,
                                  lineWidth: isSelected ? 1.6 : 0.5)
            )
            .elevation(isSelected ? 2 : 1)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(action.label)，\(action.sublabel)")
        .accessibilityHint(isSelected ? "当前已选中" : "切换面板")
    }

}
