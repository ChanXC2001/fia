import SwiftUI

/// Live race lap-count fill bar. Smooth fill animation matches `--dur-live: 720ms`.
struct RaceProgressBar: View {
    var progress: Double // 0.0 - 1.0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.thinMaterial)
                Capsule()
                    .fill(PTColor.primaryStrong)
                    .frame(width: max(8, geo.size.width * progress))
                    .animation(Motion.liveFill, value: progress)
            }
        }
        .frame(height: 10)
    }
}
