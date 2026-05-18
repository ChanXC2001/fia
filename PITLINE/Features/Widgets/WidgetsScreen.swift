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
    @State private var focusedRegionClusterId: String?
    @State private var viewport = GlobeViewport()
    @State private var presentImmersive = false
    @State private var markerCache: [GlobeRaceMarker] = []
    @State private var markerCacheKey: String = ""
    /// Phase 6F #13 — `.searchable` text. Empty = no filter; non-empty
    /// filters the strip and surfaces a top-of-list result panel.
    @State private var searchText: String = ""

    private var markers: [GlobeRaceMarker] {
        if !markerCache.isEmpty, markerCacheKey == markerSourceKey {
            return markerCache
        }
        return buildMarkers()
    }

    private var markerSourceKey: String {
        let raceKey = store.snapshot.races
            .map { race in
                [
                    race.id,
                    String(race.round),
                    "\(race.status)",
                    "\(race.effectiveStatus)",
                    race.raceStartAt?.iso8601 ?? "legacy"
                ].joined(separator: ":")
            }
            .joined(separator: "|")
        return "\(store.snapshot.season.year)#\(store.snapshot.drivers.count)#\(raceKey)"
    }

    private func buildMarkers() -> [GlobeRaceMarker] {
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
        ScrollAwareScreen(
            tab: .widgets,
            taglineOverride: seasonRouteTagline,
            bottomPadding: PTSpacing.safeBottom + 112
        ) {
            VStack(spacing: PTSpacing.lg) {
                SeasonGlobeContainer(
                    markers: markers,
                    selectedRaceId: $selectedRaceId,
                    viewport: viewport,
                    displayMode: globeDisplayMode,
                    regionClusters: regionClusters,
                    onClusterFocus: focusOnRegionCluster,
                    onMarkerSelect: selectMarkerOnCurrentViewport,
                    onResetDisplay: resetGlobeDisplay,
                    presentImmersive: $presentImmersive
                )
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(PTColor.background)
                )
                // Keep the globe module aligned with the selected-race card.
                // The backing must sit inside this inset, otherwise it spans
                // the full scroll width and reads as a page section.
                .padding(.horizontal, PTSpacing.screenEdge)
                .accessibilityElement(children: .contain)

                if let selectedMarker {
                    SelectedRaceCard(
                        marker: selectedMarker,
                        onOpenDetail: { openDestination(.race(selectedMarker.id)) }
                    )
                    .padding(.horizontal, PTSpacing.screenEdge)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                } else if let selectedRegionCluster {
                    SelectedRegionClusterCard(
                        cluster: selectedRegionCluster,
                        markers: markers.filter { selectedRegionCluster.contains($0) },
                        onSelectMarker: { marker in
                            selectedRaceId = marker.id
                            focusOnRace(marker, clearRegionFocus: false)
                        }
                    )
                    .padding(.horizontal, PTSpacing.screenEdge)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                }

                // Phase 6F #12 — Round-axis jog wheel below the card.
                SeasonTimeSlider(
                    markers: markers,
                    selectedRaceId: $selectedRaceId,
                    onFocus: { marker in focusOnRace(marker) }
                )
                .padding(.horizontal, PTSpacing.screenEdge)

                // Phase 6F #13 — Filtered strip via `.searchable`. When the
                // search text matches nothing, fall back to all markers so
                // the user always sees the season.
                let filtered = filteredMarkers
                SeasonRaceStrip(
                    markers: filtered.isEmpty ? markers : filtered,
                    selectedRaceId: $selectedRaceId,
                    onFocus: { marker in focusOnRace(marker) }
                )

                // Visually hidden but VoiceOver-readable summary so screen
                // readers can browse the 22-race list linearly.
                SeasonGlobeAccessibilityList(markers: markers)
            }
            .animation(Motion.spring, value: selectedRaceId)
        }
        .onAppear {
            refreshMarkerCacheIfNeeded()
            applyInitialSelectionIfNeeded()
        }
        .onChange(of: markerSourceKey) { _, _ in
            refreshMarkerCacheIfNeeded()
            applyInitialSelectionIfNeeded()
        }
        .fullScreenCover(isPresented: $presentImmersive) {
            ImmersiveGlobeSheet(markers: markers, isPresented: $presentImmersive)
        }
        .searchable(text: $searchText, prompt: "搜索赛站 / 车手 / 国家")
    }

    /// Phase 6F #13 — Case-insensitive substring match across the marker
    /// metadata users are likely to type: round label (R05 / R5 / 05),
    /// short name (Canadian / 加拿大), city (Montreal / 蒙特利尔), winner
    /// driver code or name (ANT / 安东内利).
    private var filteredMarkers: [GlobeRaceMarker] {
        let needle = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return [] }
        return markers.filter { marker in
            let hay = [
                marker.roundLabel,
                String(marker.round),
                String(format: "%02d", marker.round),
                marker.grandPrixShortEn,
                marker.grandPrixNameZh,
                marker.circuitDisplayName,
                marker.locationDisplay,
                marker.winnerDriverCode ?? "",
                marker.winnerDriverNameZh ?? "",
            ]
            return hay.contains { $0.lowercased().contains(needle) }
        }
    }

    private var selectedMarker: GlobeRaceMarker? {
        guard let id = selectedRaceId else { return nil }
        return markers.first(where: { $0.id == id })
    }

    private var regionClusters: [GlobeRegionCluster] {
        GlobeRegionCluster.semanticClusters(from: markers)
    }

    private var selectedRegionCluster: GlobeRegionCluster? {
        guard let id = focusedRegionClusterId else { return nil }
        return regionClusters.first(where: { $0.id == id })
    }

    private var globeDisplayMode: GlobeDisplayMode {
        if let focusedRegionClusterId {
            return .regionFocus(focusedRegionClusterId)
        }
        if let selectedRaceId {
            return .stationFocus(selectedRaceId)
        }
        return .global
    }

    private var seasonRouteTagline: String {
        let doneCount = markers.filter { $0.tier == .done }.count
        let totalCount = markers.count
        if let next = markers.first(where: { $0.tier == .next }) {
            return "\(doneCount)站完赛 · 下一站\(next.countryShortLabel) · \(next.roundLabel)"
        }
        if let live = markers.first(where: { $0.tier == .live }) {
            return "\(doneCount)站完赛 · 正在\(live.countryShortLabel) · \(live.roundLabel)"
        }
        return "\(doneCount)/\(totalCount)站完赛 · 赛季路线"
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

    private func refreshMarkerCacheIfNeeded() {
        let key = markerSourceKey
        guard key != markerCacheKey || markerCache.isEmpty else { return }
        let nextMarkers = buildMarkers()
        markerCache = nextMarkers
        markerCacheKey = key
        if let selectedRaceId,
           !nextMarkers.contains(where: { $0.id == selectedRaceId }) {
            self.selectedRaceId = nil
        }
    }

    private func focusOnRace(_ marker: GlobeRaceMarker, clearRegionFocus: Bool = true) {
        if clearRegionFocus {
            focusedRegionClusterId = nil
        }
        let target = GlobeViewport.focus(
            latitudeDegrees: marker.latitude,
            longitudeDegrees: marker.longitude
        )
        withAnimation(.smooth(duration: 0.55)) {
            viewport.yaw = target.yaw
            viewport.pitch = target.pitch
            viewport.zoom = 1
        }
    }

    private func focusOnRegionCluster(_ cluster: GlobeRegionCluster) {
        let target = GlobeViewport.focus(
            latitudeDegrees: cluster.centroidLatitude,
            longitudeDegrees: cluster.centroidLongitude
        )
        withAnimation(.smooth(duration: 0.55)) {
            selectedRaceId = nil
            focusedRegionClusterId = cluster.id
            viewport.yaw = target.yaw
            viewport.pitch = target.pitch
            // Keep the embedded globe fully round. The "lens" is expressed
            // through expanded labels and leader lines, not by growing the
            // sphere past the Canvas bounds.
            viewport.zoom = 1
            viewport.autoSpin = false
        }
    }

    private func resetGlobeDisplay() {
        focusedRegionClusterId = nil
    }

    private func selectMarkerOnCurrentViewport(_ id: String) {
        selectedRaceId = id
        viewport.autoSpin = false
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
