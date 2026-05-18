import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A track map rendered from the SVG path stored in the data snapshot.
/// Uses a 3-layer composition: halo (blur + low alpha) + base (mid) + glow (high).
struct CircuitAsset: View {
    var race: Race
    var size: Size = .medium
    var showsFlag: Bool = true

    enum Size {
        case mini      // 56x40 — list rows
        case medium    // 120x80 — schedule hero
        case large     // full width — race detail hero
    }

    var body: some View {
        let map = CircuitTrackCatalog.map(for: race)

        ZStack {
            if let sourceImage = map.sourceImage,
               hasImageAsset(sourceImage) {
                Image(sourceImage)
                    .resizable()
                    .scaledToFit()
            } else {
                vectorTrack(map: map)
            }
        }
        .frame(width: width, height: height)
        .overlay(alignment: .topTrailing) {
            if showsFlag, size != .mini {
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

    private func hasImageAsset(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIImage(named: name) != nil
        #else
        return false
        #endif
    }

    private func vectorTrack(map: TrackMap) -> some View {
        let viewBox = SVGPath.cachedViewBox(map.viewBox)
        return ZStack {
            SVGShape(d: map.path, viewBox: viewBox)
                .stroke(PTColor.primary.opacity(0.18), style: StrokeStyle(lineWidth: lineWidth + 6, lineCap: .round, lineJoin: .round))
                .blur(radius: blurRadius)
            SVGShape(d: map.path, viewBox: viewBox)
                .stroke(PTColor.primary.opacity(0.45), style: StrokeStyle(lineWidth: lineWidth + 1, lineCap: .round, lineJoin: .round))
            SVGShape(d: map.path, viewBox: viewBox)
                .stroke(PTColor.primaryStrong, style: StrokeStyle(lineWidth: lineWidth - 1, lineCap: .round, lineJoin: .round))
        }
    }
}

private enum CircuitTrackCatalog {
    private static let placeholderPath = "M18 45 C30 24 57 20 74 30 C96 42 102 60 82 64 C61 68 35 62 18 45 Z"
    private static let viewBox = "0 0 120 80"

    static func map(for race: Race) -> TrackMap {
        let sourceImage = race.trackMap?.sourceImage
        if let existing = race.trackMap,
           existing.path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
           existing.path != placeholderPath {
            return existing
        }

        if let id = race.circuitId?.lowercased(), let path = pathByCircuitId[id] {
            return TrackMap(path: path, sourceImage: sourceImage, viewBox: viewBox)
        }

        return race.trackMap ?? TrackMap(path: placeholderPath, sourceImage: sourceImage, viewBox: viewBox)
    }

    private static let pathByCircuitId: [String: String] = [
        "albert-park-grand-prix-circuit": "M18 45 C24 26 39 19 55 23 C67 26 69 38 81 37 C95 36 105 47 100 60 C94 74 69 70 58 61 C49 54 42 60 31 56 C22 53 15 54 18 45 Z",
        "shanghai-international-circuit": "M24 44 C18 28 34 16 52 21 C69 25 70 41 56 44 C44 47 36 37 47 31 C61 23 88 27 98 42 C110 62 87 72 66 66 C51 62 37 61 25 55 C18 52 19 47 24 44 Z",
        "suzuka-circuit": "M15 44 C28 23 47 22 57 39 C64 51 76 60 91 55 C105 49 102 31 86 27 C72 23 61 34 52 47 C42 62 26 61 15 44 Z",
        "miami-international-autodrome": "M16 47 C25 28 46 20 62 28 C73 34 76 47 91 46 C104 45 109 57 99 66 C84 78 62 65 47 61 C33 57 20 61 16 47 Z",
        "circuit-gilles-villeneuve": "M13 48 C23 34 35 29 49 31 C61 33 66 43 80 41 C96 38 106 49 102 62 C99 72 84 70 71 63 C59 57 45 59 33 55 C23 52 16 55 13 48 Z",
        "circuit-de-monaco": "M18 46 L30 29 L46 32 L53 23 L69 27 L76 39 L94 36 L103 49 L96 63 L78 59 L68 70 L51 61 L37 66 L24 56 Z",
        "circuit-de-barcelona-catalunya": "M15 49 C22 28 43 20 62 25 C78 29 87 38 100 38 C110 39 111 51 101 59 C88 70 69 64 57 56 C47 49 37 63 25 59 C17 56 12 54 15 49 Z",
        "red-bull-ring": "M18 51 C24 31 44 25 60 32 C72 38 82 29 96 35 C108 40 103 56 90 61 C74 67 61 55 47 58 C33 62 20 62 18 51 Z",
        "silverstone-circuit": "M13 46 L30 29 L48 35 L61 22 L78 31 L103 28 L96 45 L108 58 L89 67 L70 59 L55 68 L34 58 L20 61 Z",
        "circuit-de-spa-francorchamps": "M10 51 C21 26 48 18 66 29 C82 38 84 24 100 31 C116 39 108 61 90 65 C70 70 61 50 45 58 C30 66 13 65 10 51 Z",
        "hungaroring": "M15 50 C20 31 38 23 54 30 C68 36 61 51 73 55 C88 61 106 50 102 36 C98 23 77 20 61 24 C43 29 33 47 22 57 C16 63 12 57 15 50 Z",
        "circuit-zandvoort": "M16 45 C21 27 42 21 57 30 C70 38 77 27 92 33 C106 39 105 57 91 63 C76 71 63 58 50 55 C36 52 21 61 16 45 Z",
        "autodromo-nazionale-monza": "M13 53 L25 30 C35 16 60 19 73 31 L104 58 C94 71 71 68 54 58 L30 67 C19 68 10 61 13 53 Z",
        "madring": "M15 43 L34 23 L55 24 L67 35 L86 28 L104 42 L98 59 L78 55 L63 69 L43 59 L25 64 Z",
        "baku-city-circuit": "M16 55 L16 28 L35 28 L35 18 L54 18 L54 42 L78 42 L78 27 L103 27 L103 60 L76 60 L76 51 L48 51 L48 67 L27 67 Z",
        "marina-bay-street-circuit": "M14 56 L24 33 L39 34 L44 22 L63 25 L67 39 L85 34 L103 45 L97 60 L80 58 L75 70 L57 63 L42 67 L31 53 Z",
        "circuit-of-the-americas": "M13 50 L25 25 L39 39 L51 24 L65 43 L79 29 L106 37 L98 52 L108 65 L88 68 L69 56 L51 62 L32 54 Z",
        "aut-dromo-hermanos-rodr-guez": "M12 50 C20 30 41 23 58 30 C72 36 73 47 87 46 L106 45 L106 60 L89 66 L72 58 L54 64 L35 58 L20 63 Z",
        "aut-dromo-jos-carlos-pace": "M18 49 C23 31 45 22 63 29 C78 35 85 51 99 48 C112 45 110 62 97 67 C77 75 68 54 51 59 C36 64 21 63 18 49 Z",
        "las-vegas-strip-circuit": "M10 52 L20 31 L84 31 L108 45 L100 59 L34 59 L26 70 L12 64 Z",
        "lusail-international-circuit": "M16 47 C25 26 46 20 63 29 C75 36 76 51 91 49 C105 47 109 59 99 67 C83 80 59 63 45 61 C31 59 19 62 16 47 Z",
        "yas-marina-circuit": "M14 50 C22 28 40 22 54 29 C66 35 62 46 76 48 L102 50 L102 64 L82 67 L67 58 L52 66 L33 58 L20 63 Z"
    ]
}
