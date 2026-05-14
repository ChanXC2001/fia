import SwiftUI

/// Tab 4 · 更多 — Season Globe (Phase 6A).
///
/// Renamed from "小组件" to "更多" in Phase 6A. The old App Store-style
/// widget template gallery has been retired; the underlying
/// `widgetTemplates` / `widgetThemes` snapshot fields remain bundled
/// because the future Widget Extension target (Phase 4+) will read them.
///
/// This screen now hosts the 2026 Season Globe: a SwiftUI `Canvas`-based
/// 3D dot globe with one marker per Grand Prix, a selected-race card,
/// and a horizontal 22-race strip. All assets bundled, no network calls,
/// honours Reduce Motion and Dynamic Type.
struct WidgetsScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination

    @State private var selectedRaceId: String?
    @State private var viewport = GlobeViewport()
    @State private var presentImmersive = false

    private var markers: [GlobeRaceMarker] {
        GlobeRaceMarker.build(
            from: store.snapshot.races,
            repository: store.repository,
            year: store.snapshot.season.year,
            drivers: store.snapshot.drivers
        )
    }

    /// Default-selected marker: prefer `.next`, then `.live`, then first.
    private var defaultSelection: GlobeRaceMarker? {
        if let next = markers.first(where: { $0.tier == .next }) { return next }
        if let live = markers.first(where: { $0.tier == .live }) { return live }
        return markers.first
    }

    var body: some View {
        ScrollAwareScreen(tab: .widgets) {
            VStack(spacing: PTSpacing.lg) {
                SeasonGlobeContainer(
                    markers: markers,
                    selectedRaceId: $selectedRaceId,
                    viewport: viewport,
                    presentImmersive: $presentImmersive
                )
                .padding(.horizontal, PTSpacing.screenEdge)
                .accessibilityHidden(true)  // Decorative; strip carries semantics

                if let selectedMarker {
                    SelectedRaceCard(
                        marker: selectedMarker,
                        onOpenDetail: { openDestination(.race(selectedMarker.id)) }
                    )
                    .padding(.horizontal, PTSpacing.screenEdge)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                SeasonRaceStrip(
                    markers: markers,
                    selectedRaceId: $selectedRaceId,
                    onFocus: focusOnRace
                )

                // Visually hidden but VoiceOver-readable summary so screen
                // readers can browse the 22-race list linearly.
                SeasonGlobeAccessibilityList(markers: markers)
            }
            .animation(Motion.spring, value: selectedRaceId)
        }
        .onAppear(perform: applyInitialSelectionIfNeeded)
        .fullScreenCover(isPresented: $presentImmersive) {
            ImmersiveGlobeSheet(markers: markers, isPresented: $presentImmersive)
        }
    }

    private var selectedMarker: GlobeRaceMarker? {
        guard let id = selectedRaceId else { return nil }
        return markers.first(where: { $0.id == id })
    }

    private func applyInitialSelectionIfNeeded() {
        guard selectedRaceId == nil, let defaultMarker = defaultSelection else { return }
        selectedRaceId = defaultMarker.id
        // Animate the globe to the default marker after the first frame so
        // the spin doesn't fight the focus animation.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            focusOnRace(defaultMarker)
        }
    }

    private func focusOnRace(_ marker: GlobeRaceMarker) {
        let target = GlobeViewport.focus(
            latitudeDegrees: marker.latitude,
            longitudeDegrees: marker.longitude
        )
        withAnimation(.smooth(duration: 0.55)) {
            viewport.yaw = target.yaw
            viewport.pitch = target.pitch
        }
    }
}

/// Phase 6A.7 — Linear, accessibility-only mirror of the 22 race markers.
/// Visually `.frame(height: 0)` and clipped so it doesn't take layout
/// space, but VoiceOver still reads it. Lets blind users browse the
/// season without depending on the globe's spatial interaction.
struct SeasonGlobeAccessibilityList: View {
    var markers: [GlobeRaceMarker]
    @Environment(\.openDestination) private var openDestination

    var body: some View {
        VStack(spacing: 0) {
            ForEach(markers) { marker in
                Button {
                    openDestination(.race(marker.id))
                } label: {
                    EmptyView()
                }
                .accessibilityLabel("\(marker.roundLabel) \(marker.grandPrixNameZh)")
                .accessibilityValue("\(marker.weekendLabelZh),\(marker.locationDisplay)")
                .accessibilityAddTraits(.isButton)
            }
        }
        .frame(height: 0)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("2026 赛季 22 场比赛列表")
    }
}
