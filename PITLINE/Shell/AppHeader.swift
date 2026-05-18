import SwiftUI

/// Top header with App Store-style large title + profile entry.
struct AppHeader: View {
    var tab: PitlineTab
    var collapsed: Bool
    var taglineOverride: String?
    var onProfileTap: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: collapsed ? .center : .bottom, spacing: PTSpacing.md) {
            VStack(alignment: .leading, spacing: collapsed ? 0 : 3) {
                Text(title)
                    .font(collapsed ? .system(.title2, design: .default).weight(.bold) : PTFont.pageTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                if !collapsed {
                    Text(tagline)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            Spacer()
            if let onProfileTap {
                Button(action: onProfileTap) {
                    profileAvatar
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("打开个人中心")
            } else {
                profileAvatar
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, PTSpacing.screenEdge)
        .padding(.top, collapsed ? 8 : 20)
        .padding(.bottom, collapsed ? 8 : 16)
        .frame(minHeight: collapsed ? 54 : 98)
        .background(
            PTColor.background
                .opacity(collapsed ? 0.96 : 1.0)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(PTColor.line.opacity(collapsed ? 0.18 : 0.0))
                        .frame(height: 0.5)
                }
            .ignoresSafeArea(edges: .top)
        )
        .animation(.snappy(duration: Motion.Dur.base), value: collapsed)
    }

    private var title: String {
        switch tab {
        case .home: return "今日"
        case .schedule: return "赛程"
        case .standings: return "榜单"
        case .widgets: return "更多"
        case .profile: return "我的"
        }
    }

    private var tagline: String {
        if let taglineOverride { return taglineOverride }
        switch tab {
        case .home: return "下一站、关注与赛周行动"
        case .schedule: return "浏览当前赛季的分站安排"
        case .standings: return "查看当前赛季的车手与车队竞争格局"
        case .widgets: return "2026 赛季 22 站环球路线"
        case .profile: return "关注偏好与设备设置"
        }
    }

    private var profileAvatar: some View {
        ZStack {
            Circle()
                .fill(PTColor.primary)
                .frame(width: 36, height: 36)
                .overlay(
                    Image(systemName: "person.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                )
                .shadow(color: PTColor.primary.opacity(0.20), radius: 8, y: 4)
        }
        .frame(width: 44, height: 44)
        .contentShape(Circle())
    }
}

struct LogoMark: View {
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 0) {
            Text("PIT")
                .font(.system(size: compact ? 22 : 26, weight: .heavy))
                .foregroundStyle(PTColor.textPrimary)
                .tracking(1)
            Text("LINE")
                .font(.system(size: compact ? 22 : 26, weight: .heavy))
                .italic()
                .foregroundStyle(PTColor.primaryStrong)
                .tracking(1)
        }
    }
}
