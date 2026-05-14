import SwiftUI

/// Phase 6A.5 — Glass-walled stage for `GlobeRendererView`.
///
/// Wraps the renderer in a Liquid Glass "viewport" with an adaptive blue
/// gradient backdrop (light mode) or deep navy (dark mode), then layers
/// the floating control hint and reset button on top.
///
/// The container intentionally owns no race / viewport state — those are
/// passed in from `WidgetsScreen` so this view can be previewed cheaply.
struct SeasonGlobeContainer: View {
    var markers: [GlobeRaceMarker]
    @Binding var selectedRaceId: String?
    @Bindable var viewport: GlobeViewport
    /// Phase 6A.19 — Optional sheet trigger. When provided, a "全屏" pill
    /// appears in the bottom control row that presents `ImmersiveGlobeSheet`.
    @Binding var presentImmersive: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(markers: [GlobeRaceMarker],
         selectedRaceId: Binding<String?>,
         viewport: GlobeViewport,
         presentImmersive: Binding<Bool> = .constant(false)) {
        self.markers = markers
        self._selectedRaceId = selectedRaceId
        self.viewport = viewport
        self._presentImmersive = presentImmersive
    }

    /// Reset focus to the canonical "Atlantic-centered" view.
    private func resetFocus() {
        withAnimation(Motion.spring) {
            viewport.yaw = 0
            viewport.pitch = -0.18
            viewport.autoSpin = true
        }
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                stageBackground
                GlobeRendererView(
                    markers: markers,
                    selectedRaceId: $selectedRaceId,
                    diameter: side - 32,
                    viewport: viewport
                )
                topGradientVeil
                bottomControlRow
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 14)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: - Stage

    @ViewBuilder
    private var stageBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        ZStack {
            // Base gradient — adaptive
            shape.fill(stageGradient)
            // Faint dot grid texture to echo the original reference video
            DotGridOverlay(spacing: 22, dotSize: 1, color: gridDotColor)
                .clipShape(shape)
                .opacity(colorScheme == .dark ? 0.45 : 0.30)
        }
        .overlay(
            shape
                .strokeBorder(stageBorderColor, lineWidth: 0.8)
        )
        .modifier(LiquidGlassStage(cornerRadius: 28))
    }

    private var stageGradient: LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                colors: [
                    Color(hex: 0x0A0D17),
                    Color(hex: 0x070914),
                    Color(hex: 0x05070C),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        return LinearGradient(
            colors: [
                Color.white,
                PTColor.primarySoft.opacity(0.55),
                PTColor.primarySoft.opacity(0.32),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var stageBorderColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : PTColor.primary.opacity(0.12)
    }

    private var gridDotColor: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.10)
            : PTColor.primary.opacity(0.18)
    }

    // MARK: - Veil + controls

    @ViewBuilder
    private var topGradientVeil: some View {
        // Fades the top of the stage into the page background so the
        // AppHeader area below it doesn't feel cropped.
        LinearGradient(
            colors: [
                Color.black.opacity(colorScheme == .dark ? 0.18 : 0.0),
                Color.clear,
            ],
            startPoint: .top,
            endPoint: .center
        )
        .allowsHitTesting(false)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    @ViewBuilder
    private var bottomControlRow: some View {
        HStack(spacing: 10) {
            ControlPill(systemImage: "arrow.counterclockwise", label: "重置") {
                resetFocus()
            }
            ControlPill(
                systemImage: viewport.autoSpin ? "pause.fill" : "play.fill",
                label: viewport.autoSpin ? "暂停" : "自转"
            ) {
                viewport.autoSpin.toggle()
            }
            ControlPill(systemImage: "arrow.up.left.and.arrow.down.right",
                        label: "全屏") {
                presentImmersive = true
            }
            Spacer(minLength: 0)
            LegendChips()
        }
        .padding(.horizontal, 16)
        .accessibilityHidden(reduceMotion)  // Hide secondary chrome from VO when motion-restricted
    }
}

// MARK: - Liquid Glass wrapper modifier

private struct LiquidGlassStage: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(
                .regular.tint(PTColor.primary.opacity(0.04)),
                in: .rect(cornerRadius: cornerRadius)
            )
        } else {
            content.background(
                PTMaterial.hero,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
    }
}

// MARK: - Dot grid

private struct DotGridOverlay: View {
    var spacing: CGFloat
    var dotSize: CGFloat
    var color: Color

    var body: some View {
        Canvas { gc, size in
            var x: CGFloat = 0
            while x < size.width {
                var y: CGFloat = 0
                while y < size.height {
                    let rect = CGRect(x: x - dotSize / 2, y: y - dotSize / 2,
                                      width: dotSize, height: dotSize)
                    gc.fill(Path(ellipseIn: rect), with: .color(color))
                    y += spacing
                }
                x += spacing
            }
        }
    }
}

// MARK: - Control pills

private struct ControlPill: View {
    var systemImage: String
    var label: String
    var action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(label)
                    .font(.system(size: 12, weight: .semibold))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .foregroundStyle(pillForeground)
            .background(pillBackground)
            .overlay(
                Capsule().strokeBorder(pillBorder, lineWidth: 0.6)
            )
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var pillBackground: some View {
        if #available(iOS 26.0, *) {
            Capsule().fill(.ultraThinMaterial)
                .background(Capsule().fill(PTColor.primary.opacity(colorScheme == .dark ? 0.08 : 0.04)))
        } else {
            Capsule().fill(PTMaterial.chip)
        }
    }

    private var pillForeground: Color {
        colorScheme == .dark ? .white.opacity(0.95) : PTColor.primaryStrong
    }

    private var pillBorder: Color {
        colorScheme == .dark ? .white.opacity(0.12) : PTColor.primary.opacity(0.18)
    }
}

private struct LegendChips: View {
    var body: some View {
        HStack(spacing: 8) {
            LegendDot(color: PTColor.primary, label: "下一站")
            LegendDot(color: PTColor.amber, label: "未来")
            LegendDot(color: PTColor.textTertiary, label: "已完赛")
        }
    }
}

private struct LegendDot: View {
    var color: Color
    var label: String

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }
}
