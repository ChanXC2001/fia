import SwiftUI

struct CategoryChipItem: Identifiable, Hashable {
    var id: String
    var label: String
    var systemImage: String

    init(_ id: String, label: String, systemImage: String) {
        self.id = id
        self.label = label
        self.systemImage = systemImage
    }
}

struct CategoryChipStrip: View {
    var items: [CategoryChipItem]
    @Binding var selection: String

    // Phase 2E fix 2E-DT-1: at default Dynamic Type all chips fit on a single
    // line; at AX sizes they overflow horizontally. `.automatic` indicators
    // surface the scroll affordance in the latter case so the trailing chip
    // (e.g. "实时") is reachable instead of looking clipped.
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(items) { item in
                    Button {
                        withAnimation(Motion.smooth) {
                            selection = item.id
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: item.systemImage)
                                .font(.system(size: 14, weight: .semibold))
                            Text(item.label)
                                .font(PTFont.footnoteMedium)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundStyle(selection == item.id ? .white : PTColor.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .frame(minHeight: 44)
                        .background(chipBackground(isSelected: selection == item.id), in: Capsule())
                        .overlay(Capsule().strokeBorder(PTColor.cardStroke, lineWidth: 0.7))
                        .elevation(selection == item.id ? 1 : 0)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(item.label)
                    .accessibilityHint(selection == item.id ? "当前已选中" : "切换分类")
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
        }
        .scrollIndicators(.automatic, axes: .horizontal)
        .scrollClipDisabled()
    }

    private func chipBackground(isSelected: Bool) -> AnyShapeStyle {
        if isSelected {
            return AnyShapeStyle(PTColor.primary)
        }
        return AnyShapeStyle(PTColor.background)
    }
}

enum CapsuleCTAStyle {
    case primary
    case secondary
    case subtle
}

struct CapsuleCTALabel: View {
    var title: String
    var style: CapsuleCTAStyle = .secondary

    var body: some View {
        Text(title)
            .font(.system(.subheadline, design: .default).weight(.bold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(minHeight: 34)
            .background(background, in: Capsule())
    }

    private var foreground: Color {
        switch style {
        case .primary: return .white
        case .secondary, .subtle: return PTColor.primary
        }
    }

    private var background: AnyShapeStyle {
        switch style {
        case .primary:
            return AnyShapeStyle(PTColor.primary)
        case .secondary:
            return AnyShapeStyle(PTColor.controlFill)
        case .subtle:
            return AnyShapeStyle(PTColor.primarySoft.opacity(0.65))
        }
    }
}

struct FeaturedHeroCard<Visual: View, Footer: View>: View {
    var eyebrow: String
    var title: String
    var subtitle: String
    var actionTitle: String
    var accent: Color = PTColor.primary
    var action: () -> Void
    @ViewBuilder var visual: () -> Visual
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                HStack(alignment: .top, spacing: PTSpacing.md) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(eyebrow)
                            .font(PTFont.caption)
                            .foregroundStyle(accent)
                        Text(title)
                            .font(PTFont.heroTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                        Text(subtitle)
                            .font(PTFont.footnote)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: PTSpacing.sm)
                    visual()
                }

                footer()

                HStack {
                    CapsuleCTALabel(title: actionTitle, style: .primary)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PTSpacing.lg)
            .background(
                RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                    .fill(PTColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(2)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(eyebrow)，\(title)，\(subtitle)，\(actionTitle)")
    }
}

struct HorizontalStatsStrip: View {
    var items: [StatItem]

    struct StatItem: Identifiable, Hashable {
        var id: String { label }
        var label: String
        var value: String
        var footnote: String?
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(items) { item in
                    VStack(spacing: 3) {
                        Text(item.label)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textTertiary)
                        Text(item.value)
                            .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                        if let footnote = item.footnote {
                            Text(footnote)
                                .font(PTFont.caption)
                                .foregroundStyle(PTColor.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(width: 104)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(statAccessibilityLabel(item))

                    if item.id != items.last?.id {
                        Divider()
                            .frame(height: 44)
                    }
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
        }
        .scrollClipDisabled()
    }

    private func statAccessibilityLabel(_ item: StatItem) -> String {
        if let footnote = item.footnote {
            return "\(item.label)，\(item.value)，\(footnote)"
        }
        return "\(item.label)，\(item.value)"
    }
}

struct StoreListRow<Icon: View>: View {
    var title: String
    var subtitle: String
    var meta: String?
    var trailingTitle: String
    var trailingStyle: CapsuleCTAStyle = .secondary
    var action: () -> Void
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                icon()
                    .frame(width: 58, height: 58)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(2)
                    if let meta {
                        Text(meta)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textTertiary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: PTSpacing.sm)
                CapsuleCTALabel(title: trailingTitle, style: trailingStyle)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(rowAccessibilityLabel)
    }

    private var rowAccessibilityLabel: String {
        if let meta {
            return "\(title)，\(subtitle)，\(meta)，\(trailingTitle)"
        }
        return "\(title)，\(subtitle)，\(trailingTitle)"
    }
}

struct AppDetailHeader<Visual: View>: View {
    var meta: String
    var title: String
    var subtitle: String
    var actionTitle: String?
    var accent: Color = PTColor.primary
    var action: (() -> Void)?
    @ViewBuilder var visual: () -> Visual

    var body: some View {
        HStack(alignment: .center, spacing: PTSpacing.md) {
            visual()

            VStack(alignment: .leading, spacing: 7) {
                Text(meta)
                    .font(PTFont.caption)
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Text(title)
                    .font(PTFont.heroTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                Text(subtitle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                if let actionTitle, let action {
                    Button(action: action) {
                        CapsuleCTALabel(title: actionTitle, style: .primary)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(actionTitle)
                    .padding(.top, 3)
                }
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct DetailSectionCard<Content: View>: View {
    var title: String
    var meta: String?
    @ViewBuilder var content: () -> Content

    init(title: String, meta: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.meta = meta
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: title, meta: meta)

            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.vertical, PTSpacing.xs)
            .background(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .fill(PTColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
    }
}

struct DetailInfoRow: View {
    var systemImage: String
    var title: String
    var subtitle: String
    var trailing: String? = nil
    var accent: Color = PTColor.primary

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 38, height: 38)
                .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: PTSpacing.sm)

            if let trailing {
                Text(trailing)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(infoAccessibilityLabel)
    }

    private var infoAccessibilityLabel: String {
        if let trailing {
            return "\(title)，\(subtitle)，\(trailing)"
        }
        return "\(title)，\(subtitle)"
    }
}

struct DetailLinkRow: View {
    var systemImage: String
    var title: String
    var subtitle: String
    var urlString: String
    var accent: Color = PTColor.primary

    var body: some View {
        if let url = URL(string: urlString) {
            Link(destination: url) {
                rowContent
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title)，\(subtitle)，打开链接")
        } else {
            rowContent
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(title)，\(subtitle)")
        }
    }

    private var rowContent: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(accent)
                .frame(width: 38, height: 38)
                .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: PTSpacing.sm)

            Image(systemName: "arrow.up.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(PTColor.textSecondary)
        }
        .padding(.vertical, 10)
    }
}
