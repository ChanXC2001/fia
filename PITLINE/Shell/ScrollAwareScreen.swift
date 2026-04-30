import SwiftUI

/// A scrollable screen that emits a scroll-offset binding so the AppHeader
/// can collapse past the 32 pt threshold (mirrors F11 `SHRINK_THRESHOLD`).
///
/// Performance:
/// - We threshold the @State writes (only flip when crossing the boundary),
///   so we are not re-rendering on every scroll frame.
/// - Use scrollTargetBehavior + onScrollGeometryChange (iOS 18+) when available,
///   fall back to PreferenceKey otherwise.
struct ScrollAwareScreen<Content: View>: View {
    @Environment(\.openTab) private var openTab

    var tab: PitlineTab
    @ViewBuilder var content: () -> Content

    @State private var collapsed = false
    private let shrinkThreshold: CGFloat = 32

    var body: some View {
        VStack(spacing: 0) {
            AppHeader(tab: tab, collapsed: collapsed) {
                openTab(.profile)
            }

            ScrollView {
                content()
                    .padding(.bottom, PTSpacing.lg)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self,
                                    of: { $0.contentOffset.y > shrinkThreshold },
                                    action: { _, isCollapsed in
                if collapsed != isCollapsed {
                    withAnimation(.smooth(duration: Motion.Dur.base)) {
                        collapsed = isCollapsed
                    }
                }
            })
        }
    }
}
