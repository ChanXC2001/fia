import SwiftUI

/// Small label tag with leading dot — used for hero card tags like "当前焦点".
/// Mirrors F11 `.pill-dot`.
struct PillDot: View {
    var label: String
    var tone: Color = PTColor.primary

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(tone)
                .frame(width: 6, height: 6)
            Text(label)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textPrimary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.6), lineWidth: 0.5))
    }
}

/// LIVE indicator with pulsing dot — used on Hero entries and modal headers.
struct LiveBadge: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.white)
                .frame(width: 6, height: 6)
                .opacity(pulse && !reduceMotion ? 0.6 : 1)
                .scaleEffect(pulse && !reduceMotion ? 0.7 : 1)
            Text("LIVE")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(PTColor.danger, in: Capsule())
        .shadow(color: PTColor.danger.opacity(0.28), radius: 6, y: 2)
        .onAppear {
            guard !reduceMotion else {
                pulse = false
                return
            }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .onChange(of: reduceMotion) { _, reduceMotion in
            pulse = false
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .onDisappear {
            pulse = false
        }
    }
}
