import CoreGraphics
import Foundation

/// Phase 6A.3 — Pure math for projecting geographic coordinates onto a 2D
/// canvas via orthographic projection of a rotated unit sphere.
///
/// Conventions
/// -----------
/// * Latitude  in degrees, +90 = North pole, -90 = South pole.
/// * Longitude in degrees, +180 = anti-meridian east, -180 = west.
/// * Sphere unit radius = 1. Caller scales to the target rendering radius.
/// * Camera looks down the +Z axis at the origin (orthographic).
/// * `GlobeRotation` is applied to the world before projection: first yaw
///   (rotate about Y, longitudinal spin), then pitch (rotate about X, tilt
///   toward/away from the camera).
///
/// All helpers are `@inlinable` so the hot path stays small.
enum SphericalProjection {

    /// Convert geographic coordinates to a unit-sphere point in 3D.
    @inlinable
    static func unitVector(latitudeDegrees lat: Double,
                           longitudeDegrees lng: Double) -> SIMD3<Double> {
        let phi = lat * .pi / 180          // latitude in radians
        let theta = lng * .pi / 180        // longitude in radians
        let cosPhi = cos(phi)
        let x = cosPhi * sin(theta)
        let y = sin(phi)
        let z = cosPhi * cos(theta)
        return SIMD3(x, y, z)
    }

    /// Rotate a unit-sphere point by yaw (Y axis) then pitch (X axis).
    /// Both inputs are in radians.
    @inlinable
    static func rotate(_ v: SIMD3<Double>, yaw: Double, pitch: Double) -> SIMD3<Double> {
        let cy = cos(yaw), sy = sin(yaw)
        // Yaw about Y: (x,z) rotates, y unchanged.
        let x1 = v.x * cy + v.z * sy
        let y1 = v.y
        let z1 = -v.x * sy + v.z * cy

        let cp = cos(pitch), sp = sin(pitch)
        // Pitch about X: (y,z) rotates, x unchanged.
        let x2 = x1
        let y2 = y1 * cp - z1 * sp
        let z2 = y1 * sp + z1 * cp
        return SIMD3(x2, y2, z2)
    }

    /// Project a rotated unit-sphere point to canvas coordinates.
    ///
    /// - Parameters:
    ///   - rotated: the unit vector after rotation. The `z` component is the
    ///     depth: > 0 means the point faces the camera.
    ///   - center: canvas-space centre of the globe.
    ///   - radius: rendered globe radius in points.
    /// - Returns: 2D point in canvas coordinates. Note: callers must check
    ///   `rotated.z > 0` themselves to decide if the point is visible (front
    ///   hemisphere).
    @inlinable
    static func project(rotated: SIMD3<Double>,
                        center: CGPoint,
                        radius: Double) -> CGPoint {
        CGPoint(
            x: center.x + CGFloat(rotated.x * radius),
            // Canvas y axis points down; sphere y points up — flip.
            y: center.y - CGFloat(rotated.y * radius)
        )
    }

    /// Convenience: full lat/lng → screen pipeline. Returns nil for the back
    /// hemisphere (so callers can early-skip).
    @inlinable
    static func screenPoint(latitudeDegrees lat: Double,
                            longitudeDegrees lng: Double,
                            yawRadians yaw: Double,
                            pitchRadians pitch: Double,
                            center: CGPoint,
                            radius: Double,
                            cullBackface: Bool = true) -> (point: CGPoint, depth: Double)? {
        let v = unitVector(latitudeDegrees: lat, longitudeDegrees: lng)
        let r = rotate(v, yaw: yaw, pitch: pitch)
        if cullBackface && r.z <= 0 { return nil }
        return (project(rotated: r, center: center, radius: radius), r.z)
    }
}
