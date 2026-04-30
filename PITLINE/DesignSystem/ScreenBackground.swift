import SwiftUI

/// PITLINE page foundation — white, quiet, and native.
struct ScreenBackground: View {
    var body: some View {
        ZStack {
            PTColor.wallpaperTop
            VStack(spacing: 0) {
                PTColor.wallpaperMid.opacity(0.45)
                PTColor.wallpaperBottom.opacity(0.28)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

extension View {
    /// Apply the standard PITLINE screen background.
    func pitlineBackground() -> some View {
        self.background(ScreenBackground())
    }
}
