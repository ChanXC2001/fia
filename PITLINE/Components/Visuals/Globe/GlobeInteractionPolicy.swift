import CoreGraphics
import Foundation

enum GlobeMarkerTapAction: Equatable {
    case selectOnly(String)
    case selectAndNavigate(String)
}

enum GlobeInteractionPolicy {
    static func markerTapAction(markerId: String, singleTapNavigate: Bool) -> GlobeMarkerTapAction {
        singleTapNavigate ? .selectAndNavigate(markerId) : .selectOnly(markerId)
    }
}

enum GlobeMarkerHitTester {
    static func nearestMarkerId(
        at point: CGPoint,
        markers: [GlobeRaceMarker],
        viewport: GlobeViewport,
        center: CGPoint,
        radius: CGFloat,
        hitSlop: CGFloat = 22
    ) -> String? {
        guard radius > 0, hitSlop > 0 else { return nil }

        var bestId: String?
        var bestDistance: CGFloat = .infinity

        for marker in markers {
            guard let projected = SphericalProjection.screenPoint(
                latitudeDegrees: marker.latitude,
                longitudeDegrees: marker.longitude,
                yawRadians: viewport.yaw,
                pitchRadians: viewport.pitch,
                center: center,
                radius: Double(radius)
            ) else {
                continue
            }

            let dx = projected.point.x - point.x
            let dy = projected.point.y - point.y
            let distance = sqrt(dx * dx + dy * dy)
            if distance < hitSlop, distance < bestDistance {
                bestDistance = distance
                bestId = marker.id
            }
        }

        return bestId
    }
}
