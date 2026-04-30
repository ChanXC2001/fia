import SwiftUI

/// Numeric display that plays a slide-in transition each time the value changes.
/// Mirrors F11 `Odometer.jsx` + `motion.css` `.odometer-cell`.
struct Odometer: View {
    var value: Int
    var font: Font = PTFont.heroNumber

    var body: some View {
        Text("\(value)")
            .font(font)
            .foregroundStyle(PTColor.textPrimary)
            .contentTransition(.numericText(value: Double(value)))
            .id(value)
            .transition(.asymmetric(
                insertion: .move(edge: .top).combined(with: .opacity),
                removal: .move(edge: .bottom).combined(with: .opacity)
            ))
            .animation(.smooth(duration: Motion.Dur.base), value: value)
    }
}
