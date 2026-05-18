import SwiftUI

/// PITLINE page foundation — white, quiet, and native.
struct ScreenBackground: View {
    var body: some View {
        PTColor.pageBackground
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
