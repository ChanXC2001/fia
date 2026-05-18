import SwiftUI

/// Phase 6B — Compact Season Globe for cross-tab discoverability.
///
/// Embeds in `DashboardScreen` / `ScheduleScreen` as a quiet preview card.
/// Auto-rotates and focuses on the next race, while the full regional lens
/// and dense labels remain on the 更多 tab.
///
/// Visual distinctions from the full globe:
/// * Smaller diameter (190–220pt).
/// * Route arcs disabled — they read as noise at small scale.
/// * Ordinary labels hidden — only the next/live/selected label is shown.
/// * Lightweight header + "展开" CTA in place of the bottom control row.
struct MiniSeasonGlobe: View {
    var races: [Race]
    /// Phase 6A.17 — Optional repository + driver list, used to colour
    /// done-race markers in the winning team's canonical livery.
    var repository: PitlineRepositoryProtocol?
    var drivers: [Driver]
    var year: Int
    /// Diameter of the globe canvas. The container adds ~24pt of chrome.
    var diameter: CGFloat = 200

    @Environment(\.openTab) private var openTab
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedRaceId: String?
    @State private var viewport = GlobeViewport(initialYaw: 0, initialPitch: -0.18,
                                                autoSpin: true)

    init(races: [Race],
         repository: PitlineRepositoryProtocol? = nil,
         drivers: [Driver] = [],
         year: Int = 2026,
         diameter: CGFloat = 200) {
        self.races = races
        self.repository = repository
        self.drivers = drivers
        self.year = year
        self.diameter = diameter
    }

    private var markers: [GlobeRaceMarker] {
        GlobeRaceMarker.build(from: races,
                              repository: repository,
                              year: year,
                              drivers: drivers)
    }

    private var nextRaceLabel: String {
        guard let nextMarker else { return "2026 赛季全球路线" }
        return "\(doneCount)/\(totalCount) 已完成 · 下一站 \(nextMarker.roundLabel) \(nextMarker.countryShortLabel)"
    }

    private var nextMarker: GlobeRaceMarker? {
        markers.first(where: { $0.tier == .next })
    }

    private var doneCount: Int {
        markers.filter { $0.tier == .done }.count
    }

    private var totalCount: Int {
        markers.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            header
            GlobeRendererView(
                markers: markers,
                selectedRaceId: $selectedRaceId,
                diameter: diameter,
                viewport: viewport,
                showsRouteArcs: false,
                displayMode: .preview
            )
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)  // strip / list below carry the semantics
            progressRail
        }
        .padding(PTSpacing.md)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.6)
        )
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .onTapGesture {
            openTab(.widgets)
        }
        .onAppear(perform: applyInitialFocus)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("赛季环球")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(PTColor.textPrimary)
                Text(nextRaceLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                openTab(.widgets)
            } label: {
                HStack(spacing: 4) {
                    Text("展开")
                        .font(.system(size: 12, weight: .semibold))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .heavy))
                }
                .foregroundStyle(PTColor.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(PTColor.primarySoft.opacity(0.55), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("展开完整赛季环球")
        }
    }

    private var progressRail: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("2026 赛季")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(nextMarker.map { "\($0.roundLabel) / \(totalCount)" } ?? "\(doneCount) / \(totalCount)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 4) {
                ForEach(markers.sorted { $0.round < $1.round }) { marker in
                    Capsule()
                        .fill(progressColor(for: marker))
                        .frame(height: marker.id == selectedRaceId ? 7 : 5)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 8)
        }
        .padding(.top, 2)
    }

    private func progressColor(for marker: GlobeRaceMarker) -> Color {
        if marker.id == selectedRaceId { return PTColor.primary }
        switch marker.tier {
        case .live, .next: return PTColor.primary.opacity(0.45)
        case .upcomingLater: return PTColor.amber.opacity(0.38)
        case .done: return PTColor.primary.opacity(0.20)
        }
    }

    private func applyInitialFocus() {
        if let next = markers.first(where: { $0.tier == .next }) {
            selectedRaceId = next.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                let target = GlobeViewport.focus(
                    latitudeDegrees: next.latitude,
                    longitudeDegrees: next.longitude
                )
                withAnimation(.smooth(duration: 0.55)) {
                    viewport.yaw = target.yaw
                    viewport.pitch = target.pitch
                    viewport.zoom = 1
                }
            }
        }
    }

    @ViewBuilder
    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
            .fill(colorScheme == .dark ? PTColor.surface : PTColor.background)
    }
}
