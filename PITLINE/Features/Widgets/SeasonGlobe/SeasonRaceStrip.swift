import SwiftUI

/// Phase 6A.6 — 22-race horizontal scroller. Each chip mirrors a compact form
/// of `SelectedRaceCard` and acts as a redundant input vector for the globe:
/// tap a chip to focus the globe on that race + populate the detail card.
///
/// Keyboard / VoiceOver users use this strip as the primary navigation —
/// the globe is decorative for them.
struct SeasonRaceStrip: View {
    var markers: [GlobeRaceMarker]
    @Binding var selectedRaceId: String?
    var onFocus: (GlobeRaceMarker) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PTSpacing.sm) {
                    ForEach(markers) { marker in
                        SeasonRaceChip(
                            marker: marker,
                            isSelected: marker.id == selectedRaceId
                        ) {
                            selectedRaceId = marker.id
                            onFocus(marker)
                        }
                        .id(marker.id)
                    }
                }
                .padding(.horizontal, PTSpacing.screenEdge)
                .padding(.vertical, 4)
            }
            .onChange(of: selectedRaceId) { _, newId in
                guard let newId else { return }
                withAnimation(Motion.spring) {
                    proxy.scrollTo(newId, anchor: .center)
                }
            }
        }
    }
}

/// Compact race card chip used in the horizontal strip. Reads `R07 · JUN 12–14`
/// in the same typographic rhythm as `SelectedRaceCard`.
struct SeasonRaceChip: View {
    var marker: GlobeRaceMarker
    var isSelected: Bool
    var action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button {
            action()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(marker.roundLabel)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(roundTextColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(roundBgColor, in: Capsule())
                    statusDot
                }
                Text(marker.weekendLabelEn)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    Text(marker.flagEmoji).font(.system(size: 14))
                    Text(marker.grandPrixShortEn)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                }
            }
            .frame(width: 140, alignment: .leading)
            .padding(.horizontal, PTSpacing.sm)
            .padding(.vertical, PTSpacing.sm)
            .background(chipBackground)
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isSelected ? 1.4 : 0.6)
            )
            .clipShape(RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(marker.roundLabel),\(marker.grandPrixNameZh)")
        .accessibilityValue("\(marker.weekendLabelZh),\(marker.locationDisplay)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var statusDot: some View {
        Circle()
            .fill(statusColor)
            .frame(width: 6, height: 6)
            .overlay(
                Circle()
                    .stroke(statusColor.opacity(0.35), lineWidth: 2)
                    .scaleEffect(marker.pulses && isSelected ? 1.6 : 1.0)
                    .opacity(marker.pulses && isSelected ? 0.6 : 0)
                    .animation(.easeOut(duration: 1.0).repeatForever(autoreverses: false),
                               value: isSelected)
            )
    }

    @ViewBuilder
    private var chipBackground: some View {
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .fill(.thinMaterial)
                .background(
                    RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                        .fill(isSelected
                              ? PTColor.primary.opacity(0.10)
                              : PTColor.primary.opacity(colorScheme == .dark ? 0.04 : 0.02))
                )
        } else {
            if isSelected {
                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                    .fill(PTColor.primarySoft.opacity(0.6))
            } else {
                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                    .fill(PTMaterial.chip)
            }
        }
    }

    private var borderColor: Color {
        if isSelected { return PTColor.primary.opacity(0.45) }
        return PTColor.cardStroke
    }

    private var roundTextColor: Color {
        switch marker.tier {
        case .next, .live: return .white
        default: return PTColor.primaryStrong
        }
    }

    private var roundBgColor: Color {
        switch marker.tier {
        case .live: return PTColor.live
        case .next: return PTColor.primary
        default: return PTColor.primarySoft.opacity(0.5)
        }
    }

    private var statusColor: Color {
        switch marker.tier {
        case .live: return PTColor.live
        case .next: return PTColor.primary
        case .upcomingLater: return PTColor.amber
        case .done: return PTColor.textTertiary
        }
    }
}
