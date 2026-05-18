import SwiftUI

/// Phase 6F #12 — Round-axis "jog wheel" beneath the globe.
///
/// Drags a thumb through the 22 rounds in chronological order. Each tick
/// snaps to a round; releasing the thumb leaves the thumb at the selected
/// round. The host's `selectedRaceId` binding updates on every tick so the
/// globe rotates to focus and the bottom card stays in sync.
///
/// This is not a true wall-clock time machine — the snapshot's status
/// fields stay authoritative — but it gives the user a fast linear way to
/// walk through the season.
struct SeasonTimeSlider: View {
    var markers: [GlobeRaceMarker]
    @Binding var selectedRaceId: String?
    var onFocus: (GlobeRaceMarker) -> Void = { _ in }

    @State private var dragRound: Int?
    @Environment(\.colorScheme) private var colorScheme

    private var sortedMarkers: [GlobeRaceMarker] {
        markers.sorted { $0.round < $1.round }
    }

    private var currentRound: Int {
        if let id = selectedRaceId, let m = markers.first(where: { $0.id == id }) {
            return m.round
        }
        return sortedMarkers.first?.round ?? 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            slider
        }
        .padding(.horizontal, PTSpacing.lg)
        .padding(.vertical, PTSpacing.sm)
        .background(background)
        .clipShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.6)
        )
    }

    private var header: some View {
        HStack {
            Text("赛季时间游标")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(PTColor.textPrimary)
            Spacer()
            if let current = sortedMarkers.first(where: { $0.round == currentRound }) {
                Text("\(current.roundLabel) · \(current.weekendLabelEn)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var slider: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let count = max(sortedMarkers.count, 1)
            let step = width / CGFloat(count - 1)
            let active = dragRound ?? currentRound
            let thumbX = CGFloat(active - 1) * step

            ZStack(alignment: .leading) {
                // Track: tick marks per round
                HStack(spacing: 0) {
                    ForEach(sortedMarkers) { m in
                        let isPast = m.round < active
                        let isCurrent = m.round == active
                        Rectangle()
                            .fill(tickColor(isCurrent: isCurrent, isPast: isPast, tier: m.tier))
                            .frame(width: 2, height: isCurrent ? 16 : (isPast ? 10 : 7))
                            .frame(maxWidth: .infinity)
                    }
                }
                // Thumb
                Circle()
                    .fill(PTColor.primary)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                    .shadow(color: PTColor.primary.opacity(0.45), radius: 4, y: 1)
                    .offset(x: thumbX - 7)
            }
            .contentShape(Rectangle())
            .frame(maxHeight: .infinity)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let raw = Double(value.location.x / step) + 1
                        let snapped = max(1, min(sortedMarkers.count, Int(raw.rounded())))
                        if dragRound != snapped {
                            dragRound = snapped
                            applyRound(snapped)
                        }
                    }
                    .onEnded { _ in dragRound = nil }
            )
        }
        .frame(height: 22)
        .sensoryFeedback(.selection, trigger: currentRound)
    }

    private func applyRound(_ round: Int) {
        guard let target = sortedMarkers.first(where: { $0.round == round }) else { return }
        withAnimation(Motion.spring) {
            selectedRaceId = target.id
            onFocus(target)
        }
    }

    private func tickColor(isCurrent: Bool, isPast: Bool, tier: GlobeRaceMarker.Tier) -> Color {
        if isCurrent { return PTColor.primary }
        if isPast { return PTColor.textTertiary.opacity(0.55) }
        return PTColor.amber.opacity(0.7)
    }

    @ViewBuilder
    private var background: some View {
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(.thinMaterial)
                .background(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .fill(PTColor.primary.opacity(colorScheme == .dark ? 0.05 : 0.02))
                )
        } else {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTMaterial.card)
        }
    }
}
