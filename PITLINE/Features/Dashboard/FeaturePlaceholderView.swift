import SwiftUI

struct FeaturePlaceholderView: View {
    var feature: HomeFeaturePlaceholderKind

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PTSpacing.xl) {
                VStack(alignment: .leading, spacing: PTSpacing.md) {
                    Image(systemName: feature.systemImage)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(PTColor.primary)
                        .frame(width: 64, height: 64)
                        .background(PTColor.primarySoft.opacity(0.72), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))

                    VStack(alignment: .leading, spacing: PTSpacing.xs) {
                        Text(feature.title)
                            .font(PTFont.pageTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("功能开发中")
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.primary)
                    }
                }

                Text(feature.subtitle)
                    .font(PTFont.body)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: PTSpacing.sm) {
                    PlaceholderInfoRow(
                        systemImage: "checkmark.circle",
                        title: "首页入口已接好",
                        subtitle: "当前可先保留导航入口和模块位置"
                    )
                    PlaceholderInfoRow(
                        systemImage: "arrow.triangle.branch",
                        title: "后续可直接替换",
                        subtitle: "真实功能完成后，把这里替换为对应 Feature 页面"
                    )
                }
                .padding(PTSpacing.md)
                .homeCardSurface()
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.xl)
            .padding(.bottom, PTSpacing.safeBottom + PTSpacing.xl)
        }
        .background(ScreenBackground())
        .navigationTitle(feature.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}

private struct PlaceholderInfoRow: View {
    var systemImage: String
    var title: String
    var subtitle: String

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 38, height: 38)
                .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(subtitle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)，\(subtitle)")
    }
}
