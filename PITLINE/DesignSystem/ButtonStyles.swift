import SwiftUI

/// Pressable style — provides the iOS-feeling tap-down scale.
/// Apply with `.buttonStyle(.pressable)`.
struct PressableStyle: ButtonStyle {
    var scale: CGFloat = 0.972
    var dimOnPress: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(dimOnPress && configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: Motion.Dur.fast), value: configuration.isPressed)
    }
}

/// Stronger press — for tab-bar-style elements.
struct PressableTabStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.955 : 1)
            .animation(.snappy(duration: Motion.Dur.fast), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { .init() }
    static var pressableDim: PressableStyle { .init(dimOnPress: true) }
}

extension ButtonStyle where Self == PressableTabStyle {
    static var pressableTab: PressableTabStyle { .init() }
}
