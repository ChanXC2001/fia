import SwiftUI

/// Phase 6B — Compact Season Globe for cross-tab discoverability.
///
/// Embeds in `ScheduleScreen`'s top section as a Liquid-Glass-walled card.
/// Auto-rotates and focuses on the next race; single-tap on any marker
/// opens that race's detail directly. "展开" pushes the user to the full
/// globe on the 更多 tab.
///
/// Visual distinctions from the full globe:
/// * Smaller diameter (220–260pt).
/// * Route arcs disabled — they read as noise at small scale.
/// * Single-tap navigates immediately (no intermediate selected card).
/// * Lightweight header + "展开" CTA in place of the bottom control row.
struct MiniSeasonGlobe: View {
    var races: [Race]
    /// Phase 6A.17 — Optional repository + driver list, used to colour
    /// done-race markers in the winning team's canonical livery.
    var repository: PitlineRepositoryProtocol?
    var drivers: [Driver]
    var year: Int
    /// Diameter of the globe canvas. The container adds ~24pt of chrome.
    var diameter: CGFloat = 220

    @Environment(\.openTab) private var openTab
    @Environment(\.openDestination) private var openDestination
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedRaceId: String?
    @State private var viewport = GlobeViewport(initialYaw: 0, initialPitch: -0.18,
                                                autoSpin: true)

    init(races: [Race],
         repository: PitlineRepositoryProtocol? = nil,
         drivers: [Driver] = [],
         year: Int = 2026,
         diameter: CGFloat = 220) {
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
        guard let next = markers.first(where: { $0.tier == .next }) else {
            return "2026 赛季全球路线"
        }
        return "下一站 · \(next.flagEmoji) \(next.grandPrixNameZh)"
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
                onNavigate: { id in openDestination(.race(id)) },
                singleTapNavigate: true
            )
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)  // strip / list below carry the semantics
        }
        .padding(PTSpacing.md)
        .background(cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.6)
        )
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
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
                }
            }
        }
    }

    @ViewBuilder
    private var cardBackground: some View {
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(.thinMaterial)
                .background(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .fill(PTColor.primary.opacity(colorScheme == .dark ? 0.06 : 0.03))
                )
        } else {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTMaterial.card)
        }
    }
}
