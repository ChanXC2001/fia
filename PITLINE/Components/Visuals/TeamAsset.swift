import SwiftUI

/// Team identity tile — rounded square with team code + colored underline.
/// Mirrors F11 `TeamAsset` (no real logo; abstract identity).
struct TeamAsset: View {
    var team: Team
    var size: Size = .medium

    enum Size { case small, medium, large }

    private var dim: CGFloat {
        switch size { case .small: return 40; case .medium: return 64; case .large: return 100 }
    }

    var body: some View {
        let primary = Color(hexString: team.color) ?? PTColor.primary
        let accent = Color(hexString: team.accent) ?? PTColor.primarySoft

        ZStack {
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
        .frame(width: dim, height: dim)
        .accessibilityLabel(team.shortName)
    }
}
