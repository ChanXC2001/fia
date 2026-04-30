import SwiftUI

/// Top header with App Store-style large title + profile entry.
struct AppHeader: View {
    var tab: PitlineTab
    var collapsed: Bool
    var onProfileTap: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: collapsed ? .center : .bottom, spacing: PTSpacing.md) {
            VStack(alignment: .leading, spacing: collapsed ? 0 : 3) {
                Text(title)
                    .font(collapsed ? .system(.title2, design: .default).weight(.bold) : PTFont.heroTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                if !collapsed {
                    Text(tagline)
                        .font(PTFont.caption)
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
        .padding(.top, collapsed ? 8 : 18)
        .padding(.bottom, collapsed ? 8 : 14)
        .frame(minHeight: collapsed ? 54 : 92)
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
        case .home: return "Today"
        case .schedule: return "赛程"
        case .standings: return "榜单"
        case .widgets: return "小组件"
        case .profile: return "我的"
        }
    }

    private var tagline: String {
        switch tab {
        case .home: return "精选赛事、关注车手与实时入口"
        case .schedule: return "按阶段浏览整个赛季"
        case .standings: return "车手与车队排名"
        case .widgets: return "为主屏、锁屏和实时活动做准备"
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
