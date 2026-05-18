import SwiftUI

/// Phase 6A.5 — Host for `GlobeRendererView`.
///
/// Keeps the map itself visually dominant and only overlays the floating
/// control row. The globe renderer already paints the circular sphere,
/// halo, dots and route lines; adding another rounded viewport makes the
/// map read as boxed-in and visually smaller.
///
/// The container intentionally owns no race / viewport state — those are
/// passed in from `WidgetsScreen` so this view can be previewed cheaply.
struct SeasonGlobeContainer: View {
    var markers: [GlobeRaceMarker]
    @Binding var selectedRaceId: String?
    @Bindable var viewport: GlobeViewport
    var displayMode: GlobeDisplayMode
    var regionClusters: [GlobeRegionCluster]
    var onClusterFocus: (GlobeRegionCluster) -> Void
    var onMarkerSelect: (String) -> Void
    var onResetDisplay: () -> Void
    /// Phase 6A.19 — Optional sheet trigger. When provided, a "全屏" pill
    /// appears in the bottom control row that presents `ImmersiveGlobeSheet`.
    @Binding var presentImmersive: Bool

    /// Phase 6E #6 — Persist whether the user has seen the first-time hint.
    /// `@AppStorage` means it survives app restarts and only ever shows once.
    @AppStorage("pitline.globe.hasSeenHint") private var hasSeenHint: Bool = false
    @State private var hintVisible: Bool = false

    init(markers: [GlobeRaceMarker],
         selectedRaceId: Binding<String?>,
         viewport: GlobeViewport,
         displayMode: GlobeDisplayMode = .global,
         regionClusters: [GlobeRegionCluster] = [],
         onClusterFocus: @escaping (GlobeRegionCluster) -> Void = { _ in },
         onMarkerSelect: @escaping (String) -> Void = { _ in },
         onResetDisplay: @escaping () -> Void = {},
         presentImmersive: Binding<Bool> = .constant(false)) {
        self.markers = markers
        self._selectedRaceId = selectedRaceId
        self.viewport = viewport
        self.displayMode = displayMode
        self.regionClusters = regionClusters
        self.onClusterFocus = onClusterFocus
        self.onMarkerSelect = onMarkerSelect
        self.onResetDisplay = onResetDisplay
        self._presentImmersive = presentImmersive
    }

    /// Reset focus to the canonical "Atlantic-centered" view.
    private func resetFocus() {
        withAnimation(Motion.spring) {
            viewport.yaw = 0
            viewport.pitch = -0.18
            viewport.zoom = 1
            viewport.autoSpin = true
            onResetDisplay()
        }
    }

    var body: some View {
        GeometryReader { geo in
            let controlHeight: CGFloat = 38
            let globeDiameter = max(
                240,
                min(geo.size.width - 12, geo.size.height - controlHeight - 2)
            )
            VStack(spacing: 2) {
                ZStack {
                    GlobeRendererView(
                        markers: markers,
                        selectedRaceId: $selectedRaceId,
                        diameter: globeDiameter,
                        viewport: viewport,
                        allowsZoom: true,
                        displayMode: displayMode,
                        regionClusters: regionClusters,
                        onClusterTap: onClusterFocus,
                        onMarkerSelect: onMarkerSelect
                    )
                    if hintVisible {
                        firstTimeHint
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                            .padding(.top, 16)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .frame(height: globeDiameter)

                bottomControlRow
                    .frame(height: controlHeight)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .aspectRatio(0.94, contentMode: .fit)
        .onAppear {
            viewport.zoom = 1
            scheduleHintIfNeeded()
        }
    }

    /// Phase 6E #6 — Floating one-liner that fades in for ~3s on first visit
    /// to teach the basic gesture vocabulary.
    private var firstTimeHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "hand.draw")
                .font(.system(size: 11, weight: .semibold))
            Text("拖动旋转 · 点击查看赛站")
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.55), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.15), lineWidth: 0.5))
        .accessibilityHidden(true)
    }

    private func scheduleHintIfNeeded() {
        guard !hasSeenHint else { return }
        // Fire after a small delay so it doesn't fight the appear animation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(.easeOut(duration: 0.25)) {
                hintVisible = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            withAnimation(.easeIn(duration: 0.45)) {
                hintVisible = false
            }
            hasSeenHint = true
        }
    }

    // MARK: - Controls

    @ViewBuilder
    private var bottomControlRow: some View {
        HStack(spacing: 12) {
            ControlPill(systemImage: "arrow.counterclockwise", label: "重置") {
                resetFocus()
            }
            ControlPill(
                systemImage: viewport.autoSpin ? "pause.fill" : "play.fill",
                label: viewport.autoSpin ? "暂停" : "自转"
            ) {
                viewport.autoSpin.toggle()
            }
            // Phase 6D — use a clearer "viewfinder" glyph for immersive mode.
            ControlPill(systemImage: "viewfinder", label: "全屏") {
                presentImmersive = true
            }
            Spacer(minLength: 0)
            LegendChips()
        }
        .padding(.horizontal, 14)
        .accessibilityElement(children: .contain)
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
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 36, height: 36)
                .foregroundStyle(pillForeground)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var pillForeground: Color {
        colorScheme == .dark ? .white.opacity(0.95) : PTColor.primaryStrong
    }
}

private struct LegendChips: View {
    var body: some View {
        // Keep the current status explicit: "下一站" is clearer than "下一".
        HStack(spacing: 9) {
            LegendDot(color: PTColor.primary,       label: "下一站")
            LegendDot(color: PTColor.amber,         label: "未来")
            LegendDot(color: PTColor.textTertiary,  label: "完赛")
        }
    }
}

private struct LegendDot: View {
    var color: Color
    var label: String

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 5.5, height: 5.5)
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
        }
    }
}
