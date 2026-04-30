import SwiftUI

/// Native-feeling segmented control with a sliding capsule thumb.
struct PitlineSegmentedControl<Value: Hashable>: View {
    struct Option: Identifiable {
        var id: Value { value }
        var value: Value
        var label: String
    }

    var options: [Option]
    @Binding var selection: Value
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                let isActive = option.value == selection
                Button {
                    if option.value != selection {
                        withAnimation(Motion.spring) { selection = option.value }
                    }
                } label: {
                    ZStack {
                        if isActive {
                            RoundedRectangle(cornerRadius: PTRadius.pill, style: .continuous)
                                .fill(PTColor.primary)
                                .matchedGeometryEffect(id: "segmentedThumb", in: ns)
                                .shadow(color: PTColor.primary.opacity(0.16), radius: 6, y: 3)
                        }
                        Text(option.label)
                            .font(PTFont.footnoteMedium)
                            .foregroundStyle(isActive ? .white : PTColor.textSecondary)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(option.label)
                .accessibilityHint(isActive ? "当前已选中" : "切换选项")
            }
        }
        .padding(4)
        .background(
            Capsule().fill(PTColor.controlFill)
        )
        .overlay(
            Capsule().strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .frame(height: 44)
    }
}
