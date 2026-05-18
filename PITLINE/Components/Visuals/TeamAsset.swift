import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Team identity tile. Uses bundled official logo assets when available,
/// then falls back to an abstract code mark for historical or missing teams.
struct TeamAsset: View {
    var team: Team
    var size: Size = .medium

    enum Size { case xSmall, small, medium, large }

    private var dim: CGFloat {
        switch size {
        case .xSmall: return 30
        case .small: return 40
        case .medium: return 64
        case .large: return 100
        }
    }

    var body: some View {
        let primary = Color(hexString: team.color) ?? PTColor.primary
        let accent = Color(hexString: team.accent) ?? PTColor.primarySoft

        ZStack {
            if let logoAsset = team.logoAsset,
               imageExists(logoAsset) {
                Image(logoAsset)
                    .resizable()
                    .scaledToFit()
                    .padding(dim * 0.10)
            } else {
                RoundedRectangle(cornerRadius: dim * 0.22, style: .continuous)
                    .fill(primary)
                    .overlay(
                        RoundedRectangle(cornerRadius: dim * 0.22, style: .continuous)
                            .fill(accent.opacity(0.14))
                    )
                    .shadow(color: primary.opacity(0.32), radius: 8, y: 4)

                VStack(spacing: 4) {
                    Text(team.code)
                        .font(.system(size: dim * 0.32, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .tracking(1)
                    Capsule()
                        .fill(accent)
                        .frame(width: dim * 0.45, height: dim * 0.06)
                }
            }
        }
        .frame(width: dim, height: dim)
        .accessibilityLabel(team.shortName)
    }

    private func imageExists(_ name: String) -> Bool {
        #if canImport(UIKit)
        UIImage(named: name) != nil
        #else
        false
        #endif
    }
}
