import SwiftUI
import UIKit

/// Driver portrait asset rendered from local headshot artwork when available,
/// with the original SwiftUI helmet composition as a deterministic fallback.
///
/// Performance: removed the always-on `Circle().blur()` halo — `.blur()` is
/// re-rasterized every frame and was the single biggest cost on hero cards.
/// The team color now bleeds through the parent card's gradient instead.
struct DriverAsset: View {
    var team: Team
    var driver: Driver? = nil
    var size: Size = .medium

    enum Size { case small, medium, large, hero }

    private var dimensions: CGFloat {
        switch size {
        case .small: return 38
        case .medium: return 64
        case .large: return 110
        case .hero: return 160
        }
    }

    var body: some View {
        if let assetName = availableHeadshotAsset {
            portrait(assetName: assetName)
        } else {
            helmetFallback
        }
    }

    private var availableHeadshotAsset: String? {
        guard let assetName = driver?.headshotAsset?.trimmingCharacters(in: .whitespacesAndNewlines),
              !assetName.isEmpty,
              UIImage(named: assetName) != nil else {
            return nil
        }
        return assetName
    }

    private func portrait(assetName: String) -> some View {
        Image(assetName)
            .resizable()
            .scaledToFill()
            .frame(width: dimensions, height: dimensions)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .strokeBorder(PTColor.line.opacity(0.14), lineWidth: max(0.5, dimensions * 0.01))
            )
            .compositingGroup()
            .accessibilityLabel("\(driver?.name ?? team.shortName) 头像")
    }

    private var helmetFallback: some View {
        let primary = Color(hexString: team.color) ?? PTColor.primary
        let accent = Color(hexString: team.accent) ?? PTColor.primarySoft

        return ZStack {
            // Helmet shell — top dome
            HelmetShell()
                .fill(primary)
                .overlay(
                    HelmetShell()
                        .stroke(Color.white.opacity(0.4), lineWidth: dimensions * 0.018)
                )

            // Stripe across crown
            HelmetStripe()
                .fill(accent)
                .opacity(0.92)

            // Visor
            HelmetVisor()
                .fill(PTColor.textPrimary.opacity(0.82))
                .overlay(
                    HelmetVisor()
                        .stroke(Color.white.opacity(0.55), lineWidth: dimensions * 0.012)
                )

            // Visor highlight
            HelmetVisorHighlight()
                .fill(Color.white.opacity(0.52))
        }
        .frame(width: dimensions, height: dimensions)
        .compositingGroup()
        .accessibilityLabel("\(team.shortName) 头盔")
    }
}

// MARK: - Shapes

private struct HelmetShell: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.10, y: h * 0.62))
        p.addCurve(
            to: CGPoint(x: w * 0.90, y: h * 0.62),
            control1: CGPoint(x: w * 0.05, y: h * 0.18),
            control2: CGPoint(x: w * 0.95, y: h * 0.18)
        )
        p.addLine(to: CGPoint(x: w * 0.92, y: h * 0.78))
        p.addCurve(
            to: CGPoint(x: w * 0.08, y: h * 0.78),
            control1: CGPoint(x: w * 0.78, y: h * 0.92),
            control2: CGPoint(x: w * 0.22, y: h * 0.92)
        )
        p.closeSubpath()
        return p
    }
}

private struct HelmetStripe: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.18, y: h * 0.36))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.82, y: h * 0.36),
            control: CGPoint(x: w * 0.5, y: h * 0.10)
        )
        p.addLine(to: CGPoint(x: w * 0.82, y: h * 0.46))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.18, y: h * 0.46),
            control: CGPoint(x: w * 0.5, y: h * 0.22)
        )
        p.closeSubpath()
        return p
    }
}

private struct HelmetVisor: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.18, y: h * 0.58))
        p.addCurve(
            to: CGPoint(x: w * 0.82, y: h * 0.58),
            control1: CGPoint(x: w * 0.20, y: h * 0.50),
            control2: CGPoint(x: w * 0.80, y: h * 0.50)
        )
        p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.72))
        p.addCurve(
            to: CGPoint(x: w * 0.14, y: h * 0.72),
            control1: CGPoint(x: w * 0.70, y: h * 0.78),
            control2: CGPoint(x: w * 0.30, y: h * 0.78)
        )
        p.closeSubpath()
        return p
    }
}

private struct HelmetVisorHighlight: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width, h = rect.height
        p.move(to: CGPoint(x: w * 0.24, y: h * 0.62))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.46, y: h * 0.60),
            control: CGPoint(x: w * 0.34, y: h * 0.56)
        )
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.66))
        p.addQuadCurve(
            to: CGPoint(x: w * 0.26, y: h * 0.68),
            control: CGPoint(x: w * 0.36, y: h * 0.66)
        )
        p.closeSubpath()
        return p
    }
}
