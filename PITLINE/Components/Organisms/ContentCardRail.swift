import SwiftUI

/// Horizontal scroll rail of "为你推荐" cards.
struct ContentCardRail: View {
    var cards: [ContentCard]
    @Binding var selection: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(cards) { card in
                    Button {
                        withAnimation(Motion.smooth) {
                            selection = card.id
                        }
                    } label: {
                        ContentCardView(card: card, isSelected: selection == card.id)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(card.type)，\(card.title)，\(card.subtitle)，\(card.meta)")
                    .accessibilityHint(selection == card.id ? "当前已选中" : "切换推荐内容")
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
        }
        .scrollClipDisabled()
    }
}

private struct ContentCardView: View {
    var card: ContentCard
    var isSelected: Bool

    private var tone: Color { Color(hexString: card.tone) ?? PTColor.textPrimary }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(card.type)
                .font(.system(size: 10, weight: .heavy))
                .tracking(2)
                .foregroundStyle(.white)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Color.white.opacity(0.18), in: Capsule())
            Spacer()
            Text(card.title).font(PTFont.cardTitle).foregroundStyle(.white)
            Text(card.subtitle).font(PTFont.footnote).foregroundStyle(.white.opacity(0.78))
            Text(card.meta).font(PTFont.caption).foregroundStyle(.white.opacity(0.6))
        }
        .frame(width: 200, height: 150, alignment: .leading)
        .padding(14)
        .background(
            ZStack {
                tone
                Color.white.opacity(0.06)
            }
            .clipShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(Color.white.opacity(isSelected ? 0.6 : 0.18), lineWidth: 1)
        )
        .elevation(isSelected ? 2 : 1)
        .scaleEffect(isSelected ? 1.0 : 0.98)
    }
}
