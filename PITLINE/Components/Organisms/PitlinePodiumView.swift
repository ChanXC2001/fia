import SwiftUI

struct PodiumDisplayItem: Identifiable, Hashable {
    var id: String { "\(position)-\(code)" }
    var position: Int
    var code: String
    var name: String?
    var points: String?
    var driver: Driver? = nil
    var team: Team? = nil

    var normalizedCode: String {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "--" : trimmed.uppercased()
    }
}

enum PitlinePodiumStyle {
    case mini
    case compact
    case card
    case hero
}

struct PitlinePodiumView: View {
    var items: [PodiumDisplayItem]
    var style: PitlinePodiumStyle = .card
    var onSelect: ((PodiumDisplayItem) -> Void)?

    var body: some View {
        HStack(alignment: .bottom, spacing: metrics.spacing) {
            ForEach(orderedItems) { item in
                podiumColumn(for: item)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(metrics.contentInsets)
        .frame(minHeight: metrics.minHeight, alignment: .bottom)
        .background(background, in: RoundedRectangle(cornerRadius: metrics.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: metrics.cornerRadius, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(metrics.borderOpacity), lineWidth: 0.8)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var orderedItems: [PodiumDisplayItem] {
        let preferred = [2, 1, 3].compactMap { position in
            items.first { $0.position == position }
        }
        let remaining = items
            .filter { item in !preferred.contains(where: { $0.id == item.id }) }
            .sorted { $0.position < $1.position }
        return preferred + remaining
    }

    @ViewBuilder
    private func podiumColumn(for item: PodiumDisplayItem) -> some View {
        if let onSelect {
            Button {
                onSelect(item)
            } label: {
                PitlinePodiumColumn(item: item, style: style)
            }
            .buttonStyle(.pressable)
        } else {
            PitlinePodiumColumn(item: item, style: style)
        }
    }

    private var background: some ShapeStyle {
        LinearGradient(
            colors: [
                PTColor.background.opacity(0.76),
                PTColor.primarySoft.opacity(metrics.backgroundOpacity),
                PTColor.background.opacity(0.72)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var accessibilityLabel: String {
        orderedItems
            .map { item in "P\(item.position) \(item.normalizedCode)" }
            .joined(separator: "，")
    }

    private var metrics: PitlinePodiumMetrics {
        PitlinePodiumMetrics(style: style)
    }
}

private struct PitlinePodiumColumn: View {
    var item: PodiumDisplayItem
    var style: PitlinePodiumStyle

    private var isLeader: Bool { item.position == 1 }

    var body: some View {
        VStack(spacing: metrics.verticalSpacing) {
            topMark

            VStack(spacing: metrics.labelSpacing) {
                Text(item.normalizedCode)
                    .font(metrics.codeFont(isLeader: isLeader))
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                    .monospaced()

                if metrics.showsName, let name = item.name, !name.isEmpty {
                    Text(name)
                        .font(PTFont.label)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.64)
                }

                if metrics.showsPoints, let points = item.points, !points.isEmpty {
                    Text(points)
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(isLeader ? PTColor.primary : PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
            }
            .frame(minHeight: metrics.labelHeight, alignment: .top)

            podiumBase
        }
        .frame(minHeight: metrics.columnHeight(isLeader: isLeader), alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("P\(item.position)，\(item.normalizedCode)")
    }

    @ViewBuilder
    private var topMark: some View {
        if metrics.showsPortrait, let driver = item.driver, let team = item.team {
            podiumPortrait(driver: driver, team: team)
        } else {
            rankMark
        }
    }

    private func podiumPortrait(driver: Driver, team: Team) -> some View {
        ZStack {
            Circle()
                .fill(portraitHalo)
                .frame(width: metrics.portraitFrame.width + (isLeader ? 20 : 14),
                       height: metrics.portraitFrame.width + (isLeader ? 20 : 14))
                .overlay(
                    Circle()
                        .strokeBorder(positionColor.opacity(isLeader ? 0.20 : 0.10), lineWidth: 0.8)
                )

            DriverAsset(team: team, driver: driver, size: .medium)
                .shadow(color: positionColor.opacity(isLeader ? 0.20 : 0.10), radius: isLeader ? 9 : 5, y: 4)
        }
        .frame(width: metrics.portraitFrame.width, height: metrics.portraitFrame.height, alignment: .center)
    }

    @ViewBuilder
    private var rankMark: some View {
        if isLeader {
            ChampionCrest(size: metrics.crestSize)
        } else {
            Text("P\(item.position)")
                .font(metrics.rankFont)
                .foregroundStyle(positionColor)
                .frame(width: metrics.sideBadgeSize.width, height: metrics.sideBadgeSize.height)
                .background(positionColor.opacity(0.10), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(positionColor.opacity(0.18), lineWidth: 0.7)
                )
        }
    }

    private var podiumBase: some View {
        VStack(spacing: 2) {
            Spacer(minLength: 0)
            baseRankLabel
        }
        .frame(maxWidth: .infinity)
        .frame(height: metrics.baseHeight(position: item.position))
        .background(baseGradient, in: UnevenRoundedRectangle(
            topLeadingRadius: metrics.baseTopRadius,
            bottomLeadingRadius: metrics.baseBottomRadius,
            bottomTrailingRadius: metrics.baseBottomRadius,
            topTrailingRadius: metrics.baseTopRadius,
            style: .continuous
        ))
        .overlay(
            UnevenRoundedRectangle(
                topLeadingRadius: metrics.baseTopRadius,
                bottomLeadingRadius: metrics.baseBottomRadius,
                bottomTrailingRadius: metrics.baseBottomRadius,
                topTrailingRadius: metrics.baseTopRadius,
                style: .continuous
            )
            .strokeBorder(positionColor.opacity(isLeader ? 0.18 : 0.10), lineWidth: 0.8)
        )
        .overlay(alignment: .top) {
            Capsule()
                .fill(Color.white.opacity(isLeader ? 0.58 : 0.42))
                .frame(height: 1)
                .padding(.horizontal, 12)
                .padding(.top, 1)
                .accessibilityHidden(true)
        }
        .shadow(color: positionColor.opacity(isLeader ? 0.18 : 0.06), radius: isLeader ? 10 : 5, y: 5)
    }

    @ViewBuilder
    private var baseRankLabel: some View {
        if isLeader && metrics.showsPortrait {
            HStack(spacing: 4) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 12, weight: .black))
                Text("1")
                    .font(.system(size: 19, weight: .black, design: .rounded).monospacedDigit())
            }
            .foregroundStyle(positionColor)
            .padding(.bottom, 8)
        } else if metrics.showsPortrait {
            Text("\(item.position)")
                .font(.system(size: 18, weight: .black, design: .rounded).monospacedDigit())
                .foregroundStyle(positionColor)
                .padding(.bottom, 8)
        } else {
            Text("P\(item.position)")
                .font(metrics.baseRankFont)
                .foregroundStyle(isLeader ? PTColor.primary : PTColor.textSecondary)
                .lineLimit(1)
        }
    }

    private var baseGradient: LinearGradient {
        switch item.position {
        case 1:
            return LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.98),
                    PTColor.primarySoft.opacity(0.78),
                    PTColor.amber.opacity(0.10)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        case 2:
            return LinearGradient(
                colors: [
                    PTColor.controlFill.opacity(0.84),
                    PTColor.controlFill.opacity(0.62)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        case 3:
            return LinearGradient(
                colors: [
                    PTColor.orange.opacity(0.18),
                    PTColor.orange.opacity(0.08)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        default:
            return LinearGradient(
                colors: [
                    PTColor.controlFill.opacity(0.60),
                    PTColor.controlFill.opacity(0.40)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var portraitHalo: LinearGradient {
        LinearGradient(
            colors: [
                positionColor.opacity(isLeader ? 0.16 : 0.08),
                PTColor.background.opacity(0.74)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var positionColor: Color {
        switch item.position {
        case 1: return PTColor.amber
        case 2: return PTColor.textSecondary
        case 3: return PTColor.orange
        default: return PTColor.textTertiary
        }
    }

    private var metrics: PitlinePodiumMetrics {
        PitlinePodiumMetrics(style: style)
    }
}

struct ChampionCrest: View {
    var size: CGFloat = 42
    var label: String = "1"

    var body: some View {
        ZStack {
            Image(systemName: "laurel.leading")
                .font(.system(size: size * 0.88, weight: .medium))
                .foregroundStyle(laurelGradient)
                .offset(x: -size * 0.48, y: size * 0.02)

            Image(systemName: "laurel.trailing")
                .font(.system(size: size * 0.88, weight: .medium))
                .foregroundStyle(laurelGradient)
                .offset(x: size * 0.48, y: size * 0.02)

            VStack(spacing: 0) {
                Text(label)
                    .font(.system(size: label.count > 1 ? size * 0.56 : size * 0.72, weight: .black, design: .rounded).monospacedDigit())
                    .foregroundStyle(goldGradient)
                    .shadow(color: PTColor.amber.opacity(0.24), radius: 3, y: 1)
                    .minimumScaleFactor(0.72)
                    .lineLimit(1)

                RoundedRectangle(cornerRadius: size * 0.08, style: .continuous)
                    .fill(goldGradient)
                    .frame(width: size * 0.36, height: max(2, size * 0.065))
                    .opacity(0.80)
            }
            .offset(y: -size * 0.02)
        }
        .frame(width: size * 1.62, height: size)
        .accessibilityHidden(true)
    }

    private var goldGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1.00, green: 0.88, blue: 0.48),
                Color(red: 0.98, green: 0.69, blue: 0.16),
                Color(red: 1.00, green: 0.93, blue: 0.62)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var laurelGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1.00, green: 0.89, blue: 0.54),
                Color(red: 0.98, green: 0.70, blue: 0.18),
                Color(red: 1.00, green: 0.86, blue: 0.42)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private struct PitlinePodiumMetrics {
    var style: PitlinePodiumStyle

    var spacing: CGFloat {
        switch style {
        case .mini: return 3
        case .compact: return 5
        case .card: return 8
        case .hero: return 10
        }
    }

    var contentInsets: EdgeInsets {
        switch style {
        case .mini:
            return EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)
        case .compact:
            return EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
        case .card:
            return EdgeInsets(top: 18, leading: 20, bottom: 14, trailing: 20)
        case .hero:
            return EdgeInsets(top: 14, leading: 14, bottom: 12, trailing: 14)
        }
    }

    var minHeight: CGFloat {
        switch style {
        case .mini: return 68
        case .compact: return 112
        case .card: return 216
        case .hero: return 206
        }
    }

    var backgroundOpacity: CGFloat {
        switch style {
        case .mini: return 0.12
        case .compact: return 0.24
        case .card: return 0.34
        case .hero: return 0.42
        }
    }

    var borderOpacity: CGFloat {
        switch style {
        case .mini: return 0.06
        case .compact: return 0.08
        case .card: return 0.10
        case .hero: return 0.12
        }
    }

    var cornerRadius: CGFloat {
        switch style {
        case .mini: return PTRadius.small
        case .compact: return PTRadius.medium
        case .card, .hero: return PTRadius.card
        }
    }

    var verticalSpacing: CGFloat {
        switch style {
        case .mini: return 2
        case .compact: return 4
        case .card: return 7
        case .hero: return 7
        }
    }

    var labelSpacing: CGFloat {
        switch style {
        case .mini: return 1
        case .compact: return 2
        case .card, .hero: return 3
        }
    }

    var labelHeight: CGFloat {
        switch style {
        case .mini: return 16
        case .compact: return 22
        case .card: return 58
        case .hero: return 54
        }
    }

    var showsName: Bool {
        switch style {
        case .mini: return false
        case .compact: return false
        case .card, .hero: return true
        }
    }

    var showsPoints: Bool {
        switch style {
        case .mini: return false
        case .compact: return false
        case .card, .hero: return true
        }
    }

    var crestSize: CGFloat {
        switch style {
        case .mini: return 23
        case .compact: return 30
        case .card: return 38
        case .hero: return 46
        }
    }

    var sideBadgeSize: CGSize {
        switch style {
        case .mini: return CGSize(width: 28, height: 18)
        case .compact: return CGSize(width: 34, height: 24)
        case .card: return CGSize(width: 42, height: 28)
        case .hero: return CGSize(width: 48, height: 30)
        }
    }

    var showsPortrait: Bool {
        switch style {
        case .card, .hero: return true
        case .mini, .compact: return false
        }
    }

    var portraitFrame: CGSize {
        switch style {
        case .hero: return CGSize(width: 76, height: 70)
        case .card: return CGSize(width: 70, height: 64)
        case .compact: return CGSize(width: 48, height: 44)
        case .mini: return CGSize(width: 34, height: 32)
        }
    }

    var baseCrestSize: CGFloat {
        switch style {
        case .hero: return 31
        case .card: return 27
        case .compact: return 23
        case .mini: return 19
        }
    }

    var rankFont: Font {
        switch style {
        case .mini: return .system(size: 10, weight: .heavy, design: .rounded).monospacedDigit()
        case .compact: return .system(size: 12, weight: .heavy, design: .rounded).monospacedDigit()
        case .card: return PTFont.footnoteMedium.monospacedDigit()
        case .hero: return PTFont.bodyMedium.monospacedDigit()
        }
    }

    var baseRankFont: Font {
        switch style {
        case .mini: return .system(size: 8, weight: .heavy, design: .rounded).monospacedDigit()
        case .compact: return .system(size: 10, weight: .heavy, design: .rounded).monospacedDigit()
        case .card: return PTFont.caption.monospacedDigit()
        case .hero: return PTFont.footnoteMedium.monospacedDigit()
        }
    }

    func codeFont(isLeader: Bool) -> Font {
        switch style {
        case .mini:
            return .system(size: isLeader ? 12 : 11, weight: .black, design: .rounded)
        case .compact:
            return .system(size: isLeader ? 17 : 15, weight: .heavy, design: .rounded)
        case .card:
            return .system(size: isLeader ? 22 : 19, weight: .black, design: .rounded)
        case .hero:
            return .system(size: isLeader ? 25 : 21, weight: .black, design: .rounded)
        }
    }

    func columnHeight(isLeader: Bool) -> CGFloat {
        switch style {
        case .mini: return isLeader ? 58 : 50
        case .compact: return isLeader ? 100 : 88
        case .card: return isLeader ? 190 : 166
        case .hero: return isLeader ? 190 : 170
        }
    }

    func baseHeight(position: Int) -> CGFloat {
        switch (style, position) {
        case (.mini, 1): return 28
        case (.mini, 2): return 22
        case (.mini, 3): return 19
        case (.compact, 1): return 42
        case (.compact, 2): return 32
        case (.compact, 3): return 28
        case (.card, 1): return 58
        case (.card, 2): return 46
        case (.card, 3): return 42
        case (.hero, 1): return 60
        case (.hero, 2): return 45
        case (.hero, 3): return 40
        default:
            switch style {
            case .mini: return 18
            case .compact: return 26
            case .card: return 32
            case .hero: return 36
            }
        }
    }

    var baseTopRadius: CGFloat {
        switch style {
        case .mini: return 5
        case .compact: return 8
        case .card: return 11
        case .hero: return 13
        }
    }

    var baseBottomRadius: CGFloat {
        switch style {
        case .mini: return 5
        case .compact: return 6
        case .card: return 9
        case .hero: return 10
        }
    }
}
