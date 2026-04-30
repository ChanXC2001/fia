import SwiftUI

/// A track map rendered from the SVG path stored in the data snapshot.
/// Uses a 3-layer composition: halo (blur + low alpha) + base (mid) + glow (high).
struct CircuitAsset: View {
    var race: Race
    var size: Size = .medium

    enum Size {
        case mini      // 56x40 — list rows
        case medium    // 120x80 — schedule hero
        case large     // full width — race detail hero
    }

    var body: some View {
        let map = race.trackMap ?? TrackMap(
            path: "M18 45 C30 24 57 20 74 30 C96 42 102 60 82 64 C61 68 35 62 18 45 Z",
            sourceImage: nil,
            viewBox: "0 0 120 80"
        )
        let viewBox = SVGPath.cachedViewBox(map.viewBox)

        ZStack {
            SVGShape(d: map.path, viewBox: viewBox)
                .stroke(PTColor.primary.opacity(0.18), style: StrokeStyle(lineWidth: lineWidth + 6, lineCap: .round, lineJoin: .round))
                .blur(radius: blurRadius)
            SVGShape(d: map.path, viewBox: viewBox)
                .stroke(PTColor.primary.opacity(0.45), style: StrokeStyle(lineWidth: lineWidth + 1, lineCap: .round, lineJoin: .round))
            SVGShape(d: map.path, viewBox: viewBox)
                .stroke(PTColor.primaryStrong, style: StrokeStyle(lineWidth: lineWidth - 1, lineCap: .round, lineJoin: .round))
        }
        .frame(width: width, height: height)
        .overlay(alignment: .topTrailing) {
            if size != .mini {
                Text(CountryFlag.emoji(for: race.countryFlag))
                    .font(.system(size: size == .large ? 28 : 18))
                    .padding(6)
            }
        }
    }

    private var lineWidth: CGFloat {
        switch size { case .mini: return 2.4; case .medium: return 3.6; case .large: return 4.5 }
    }
    private var blurRadius: CGFloat {
        switch size { case .mini: return 2; case .medium: return 4; case .large: return 6 }
    }
    private var width: CGFloat {
        switch size { case .mini: return 56; case .medium: return 120; case .large: return 320 }
    }
    private var height: CGFloat {
        switch size { case .mini: return 40; case .medium: return 80; case .large: return 200 }
    }
}
