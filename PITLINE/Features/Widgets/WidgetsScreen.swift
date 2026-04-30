import SwiftUI

/// Tab 4 · Widgets — App Store-style template gallery.
///
/// This screen only plans and previews widget templates. It does not create a
/// WidgetKit or ActivityKit extension in the current phase.
struct WidgetsScreen: View {
    @Environment(AppStore.self) private var store

    @State private var activeCategory = "all"
    @State private var selectedTheme = "white"
    @State private var selectedFamily = "中尺寸"
    @State private var savedTemplates: Set<String> = ["countdown"]
    @State private var selectedObject = ""

    private let categories: [CategoryChipItem] = [
        .init("all", label: "精选", systemImage: "sparkles"),
        .init("home", label: "主屏", systemImage: "apps.iphone"),
        .init("lock", label: "锁屏", systemImage: "lock.iphone"),
        .init("live", label: "Live Activity", systemImage: "waveform.path.ecg"),
        .init("theme", label: "主题", systemImage: "paintpalette")
    ]

    private var featuredTemplate: WidgetTemplate? {
        store.snapshot.widgetTemplates.first(where: { $0.id == "countdown" })
            ?? store.snapshot.widgetTemplates.first
    }

    private var selectedThemeMeta: WidgetTheme? {
        store.snapshot.widgetThemes.first(where: { $0.id == selectedTheme })
            ?? store.snapshot.widgetThemes.first
    }

    private var selectedDriver: Driver? {
        store.snapshot.drivers.first(where: { $0.id == selectedObject })
            ?? store.favoriteDriver
            ?? store.snapshot.drivers.first
    }

    private var selectedObjectBinding: Binding<String> {
        Binding(
            get: { selectedDriver?.id ?? "" },
            set: { selectedObject = $0 }
        )
    }

    private var visibleShelves: [WidgetShelfData] {
        let allShelves = [
            WidgetShelfData(
                id: "home",
                title: "主屏模板",
                meta: "Home Screen",
                templates: templates(where: { $0.type == "主屏" })
            ),
            WidgetShelfData(
                id: "lock",
                title: "锁屏模板",
                meta: "Lock Screen",
                templates: templates(where: { $0.type == "锁屏" && !isLiveActivityTemplate($0) })
            ),
            WidgetShelfData(
                id: "live",
                title: "Live Activity 预览",
                meta: "Live Race",
                templates: templates(where: isLiveActivityTemplate)
            ),
            WidgetShelfData(
                id: "theme",
                title: "主题模板",
                meta: "Style",
                templates: templates(where: { $0.type == "主题" })
            ),
            WidgetShelfData(
                id: "more",
                title: "更多设备",
                meta: "Companion",
                templates: templates(where: { $0.type != "主屏" && $0.type != "锁屏" && $0.type != "主题" && !isLiveActivityTemplate($0) })
            )
        ].filter { !$0.templates.isEmpty }

        if activeCategory == "all" {
            return allShelves
        }
        return allShelves.filter { $0.id == activeCategory }
    }

    var body: some View {
        ScrollAwareScreen(tab: .widgets) {
            VStack(spacing: PTSpacing.xl) {
                CategoryChipStrip(items: categories, selection: $activeCategory)

                if let featuredTemplate {
                    WidgetFeaturedHero(
                        template: featuredTemplate,
                        theme: selectedThemeMeta,
                        saved: savedTemplates.contains(featuredTemplate.id)
                    ) {
                        toggleSaved(featuredTemplate)
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                ForEach(visibleShelves) { shelf in
                    WidgetTemplateShelf(
                        shelf: shelf,
                        savedTemplates: savedTemplates,
                        onToggle: toggleSaved
                    )
                }

                WidgetPreferencePanel(
                    drivers: Array(store.snapshot.drivers.prefix(8)),
                    themes: store.snapshot.widgetThemes,
                    selectedDriver: selectedDriver,
                    selectedObject: selectedObjectBinding,
                    selectedTheme: $selectedTheme,
                    selectedFamily: $selectedFamily
                )
                .padding(.horizontal, PTSpacing.screenEdge)
            }
        }
    }

    private func templates(where predicate: (WidgetTemplate) -> Bool) -> [WidgetTemplate] {
        store.snapshot.widgetTemplates.filter(predicate)
    }

    private func isLiveActivityTemplate(_ template: WidgetTemplate) -> Bool {
        template.id.localizedCaseInsensitiveContains("live")
            || template.name.contains("实时")
            || template.description.contains("比赛中")
    }

    private func toggleSaved(_ template: WidgetTemplate) {
        withAnimation(Motion.spring) {
            if savedTemplates.contains(template.id) {
                savedTemplates.remove(template.id)
            } else {
                savedTemplates.insert(template.id)
            }
        }
    }
}

private struct WidgetShelfData: Identifiable {
    var id: String
    var title: String
    var meta: String
    var templates: [WidgetTemplate]
}

private struct WidgetFeaturedHero: View {
    var template: WidgetTemplate
    var theme: WidgetTheme?
    var saved: Bool
    var onToggle: () -> Void

    var body: some View {
        FeaturedHeroCard(
            eyebrow: "精选模板",
            title: template.name,
            subtitle: "\(template.description)\n\(template.type) · \(template.size)",
            actionTitle: saved ? "已收藏" : "收藏",
            accent: themeAccent,
            action: onToggle
        ) {
            WidgetPreviewCluster(template: template, theme: theme)
        } footer: {
            HStack(spacing: PTSpacing.xs) {
                WidgetCapabilityPill(systemImage: "square.grid.2x2", title: template.type)
                WidgetCapabilityPill(systemImage: "rectangle.inset.filled", title: template.size)
                WidgetCapabilityPill(systemImage: "paintpalette", title: theme?.name ?? "默认")
            }
        }
    }

    private var themeAccent: Color {
        guard let tone = theme?.tone else { return PTColor.primary }
        return Color(hexString: tone) ?? PTColor.primary
    }
}

private struct WidgetPreviewCluster: View {
    var template: WidgetTemplate
    var theme: WidgetTheme?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            PreviewWidget(wide: true, tone: template.tone)
                .frame(width: 146)
                .accessibilityHidden(true)

            PreviewWidget(compact: true, tone: template.tone + 1)
                .frame(width: 82)
                .offset(x: 8, y: 16)
                .accessibilityHidden(true)
        }
        .frame(width: 154, height: 126)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(template.name) 预览")
    }
}

private struct WidgetCapabilityPill: View {
    var systemImage: String
    var title: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
            Text(title)
                .font(PTFont.caption)
                .lineLimit(1)
        }
        .foregroundStyle(PTColor.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(PTColor.controlFill, in: Capsule())
    }
}

private struct WidgetTemplateShelf: View {
    var shelf: WidgetShelfData
    var savedTemplates: Set<String>
    var onToggle: (WidgetTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            SectionHeader(title: shelf.title, meta: "\(shelf.templates.count) 个 · \(shelf.meta)")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PTSpacing.sm) {
                    ForEach(shelf.templates) { template in
                        WidgetTemplateCard(
                            template: template,
                            saved: savedTemplates.contains(template.id)
                        ) {
                            onToggle(template)
                        }
                    }
                }
                .padding(.horizontal, PTSpacing.screenEdge)
            }
            .scrollClipDisabled()
        }
    }
}

private struct WidgetTemplateCard: View {
    var template: WidgetTemplate
    var saved: Bool
    var onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                PreviewWidget(compact: true, tone: template.tone)
                    .frame(width: 160)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(template.name)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(template.description)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(2)
                    Text("\(template.type) · \(template.size)")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                        .lineLimit(1)
                }

                CapsuleCTALabel(title: saved ? "已收藏" : "收藏", style: saved ? .subtle : .secondary)
            }
            .frame(width: 184, alignment: .leading)
            .padding(PTSpacing.sm)
            .background(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .fill(PTColor.surfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(saved ? PTColor.primary.opacity(0.45) : PTColor.cardStroke, lineWidth: saved ? 1.2 : 0.7)
            )
            .elevation(saved ? 2 : 1)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(template.name), \(template.type), \(saved ? "已收藏" : "未收藏")")
    }
}

private struct WidgetPreferencePanel: View {
    var drivers: [Driver]
    var themes: [WidgetTheme]
    var selectedDriver: Driver?
    @Binding var selectedObject: String
    @Binding var selectedTheme: String
    @Binding var selectedFamily: String

    var body: some View {
        DetailSectionCard(title: "模板偏好", meta: selectedDriver?.code) {
            VStack(alignment: .leading, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: PTSpacing.sm) {
                    PreferenceLabel(title: "默认关注")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PTSpacing.xs) {
                            ForEach(drivers) { driver in
                                WidgetDriverChip(
                                    driver: driver,
                                    isActive: selectedObject == driver.id
                                ) {
                                    withAnimation(Motion.smooth) {
                                        selectedObject = driver.id
                                    }
                                }
                            }
                        }
                    }
                    .scrollClipDisabled()
                }

                Divider()

                VStack(alignment: .leading, spacing: PTSpacing.sm) {
                    PreferenceLabel(title: "预览尺寸")
                    PitlineSegmentedControl(
                        options: [
                            .init(value: "小尺寸", label: "小"),
                            .init(value: "中尺寸", label: "中"),
                            .init(value: "大尺寸", label: "大")
                        ],
                        selection: $selectedFamily
                    )
                    .frame(maxWidth: 210)
                }

                Divider()

                VStack(alignment: .leading, spacing: PTSpacing.sm) {
                    PreferenceLabel(title: "主题")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: PTSpacing.xs), GridItem(.flexible(), spacing: PTSpacing.xs)], spacing: PTSpacing.xs) {
                        ForEach(themes) { theme in
                            WidgetThemeTile(
                                theme: theme,
                                isActive: selectedTheme == theme.id
                            ) {
                                withAnimation(Motion.smooth) {
                                    selectedTheme = theme.id
                                }
                            }
                        }
                    }
                }
            }
            .padding(.vertical, PTSpacing.sm)
        }
    }
}

private struct PreferenceLabel: View {
    var title: String

    var body: some View {
        Text(title)
            .font(PTFont.caption)
            .foregroundStyle(PTColor.textTertiary)
    }
}

private struct WidgetDriverChip: View {
    var driver: Driver
    var isActive: Bool
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                Text(driver.code)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(isActive ? .white : PTColor.textPrimary)
                    .lineLimit(1)
                Text(driver.name)
                    .font(PTFont.caption)
                    .foregroundStyle(isActive ? .white.opacity(0.82) : PTColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(width: 76)
            .padding(.vertical, 10)
            .background(isActive ? AnyShapeStyle(PTColor.primary) : AnyShapeStyle(PTColor.controlFill),
                        in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(isActive ? PTColor.primary.opacity(0.25) : PTColor.cardStroke, lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(driver.name)，\(isActive ? "当前关注" : "设为关注")")
    }
}

private struct WidgetThemeTile: View {
    var theme: WidgetTheme
    var isActive: Bool
    var onTap: () -> Void

    var body: some View {
        let tone = Color(hexString: theme.tone) ?? PTColor.primary

        Button(action: onTap) {
            HStack(spacing: PTSpacing.xs) {
                Circle()
                    .fill(tone)
                    .frame(width: 20, height: 20)
                    .overlay(Circle().strokeBorder(PTColor.cardStroke, lineWidth: 0.7))

                VStack(alignment: .leading, spacing: 1) {
                    Text(theme.name)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(theme.description)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(PTSpacing.sm)
            .background(isActive ? PTColor.primarySoft.opacity(0.72) : PTColor.controlFill,
                        in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(isActive ? tone.opacity(0.45) : PTColor.cardStroke, lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(theme.name)，\(theme.description)，\(isActive ? "当前主题" : "切换主题")")
    }
}

#Preview("Widgets") {
    WidgetsScreen()
        .environment(AppStore())
}
