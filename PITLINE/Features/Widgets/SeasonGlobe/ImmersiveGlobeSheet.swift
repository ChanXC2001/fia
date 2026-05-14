import SwiftUI

/// Phase 6A.19 — Full-screen "immersive" globe presentation.
///
/// We considered a true AR/RealityKit experience but the team-color +
/// route-arc visual language already lives in `GlobeRendererView`, so this
/// sheet just maximises that canvas to fill the screen, dims everything
/// else, and offers a single "完成" dismiss button.
///
/// Why a sheet over a navigation push: the immersive view is a viewing
/// mode, not a destination — it doesn't deserve a place in any tab's
/// back stack and the dismiss gesture should be one drag, not a chrome tap.
struct ImmersiveGlobeSheet: View {
    var markers: [GlobeRaceMarker]
    @Binding var isPresented: Bool

    @Environment(\.openDestination) private var openDestination
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedRaceId: String?
    @State private var viewport = GlobeViewport(initialYaw: 0, initialPitch: -0.18,
                                                autoSpin: true)

    private var selectedMarker: GlobeRaceMarker? {
        guard let id = selectedRaceId else { return nil }
        return markers.first(where: { $0.id == id })
    }

    var body: some View {
        ZStack {
            background.ignoresSafeArea()

            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height) - 24
                ZStack {
                    GlobeRendererView(
                        markers: markers,
                        selectedRaceId: $selectedRaceId,
                        diameter: side,
                        viewport: viewport,
                        showsRouteArcs: true
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            VStack {
                topBar
                Spacer()
                if let marker = selectedMarker {
                    selectedSummary(marker: marker)
                        .padding(.horizontal, PTSpacing.lg)
                        .padding(.bottom, 24)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
        .preferredColorScheme(.dark)  // immersive mode looks best dark
        .onAppear(perform: applyInitialSelection)
        .animation(Motion.spring, value: selectedRaceId)
    }

    private var background: some View {
        LinearGradient(
            colors: [
                Color(hex: 0x0A0D17),
                Color(hex: 0x05070C),
                Color(hex: 0x02030A),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var topBar: some View {
        HStack {
            Text("2026 赛季 · 沉浸")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08), in: Capsule())
            Spacer()
            Button {
                isPresented = false
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .heavy))
                    Text("完成")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.12), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("退出沉浸模式")
        }
        .padding(.horizontal, PTSpacing.lg)
        .padding(.top, 8)
    }

    private func selectedSummary(marker: GlobeRaceMarker) -> some View {
        Button {
            isPresented = false
            // Defer the navigation slightly so the sheet dismisses cleanly
            // before the push lands.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                openDestination(.race(marker.id))
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(marker.roundLabel)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(PTColor.primary, in: Capsule())
                        Text(marker.weekendLabelEn)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    HStack(spacing: 6) {
                        Text(marker.flagEmoji).font(.system(size: 18))
                        Text(marker.grandPrixNameZh)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    if let winner = marker.winnerDriverNameZh {
                        Text("冠军 · \(winner)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.white)
            }
            .foregroundStyle(.white)
            .padding(PTSpacing.md)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func applyInitialSelection() {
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
}
