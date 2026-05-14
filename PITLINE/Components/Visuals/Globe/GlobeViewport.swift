import Foundation
import SwiftUI

/// Phase 6A.3 — Mutable viewport state for the Season Globe. Drives the
/// rendering rotation, drag interactions, auto-spin, and "focus on race"
/// transitions.
///
/// Conventions match `SphericalProjection`: yaw rotates about Y (longitudinal
/// spin), pitch rotates about X (tilt). Both stored in radians.
///
/// The viewport never reaches into the renderer — it's just a value type
/// owned by a `@State`. The renderer reads `yaw`/`pitch` each frame and
/// `TimelineView` re-renders.
@Observable
final class GlobeViewport {
    /// Yaw in radians. +yaw spins the world east-to-west (so the camera sees
    /// the surface rotate west-to-east, mirroring the real Earth).
    var yaw: Double

    /// Pitch in radians. Clamped to ±70° to avoid looking past the poles.
    /// The clamp uses a self-equality guard so a single external mutation
    /// triggers at most one inner re-set — without the guard, didSet would
    /// recurse forever under `@Observable`.
    var pitch: Double {
        didSet {
            let lim = GlobeViewport.maxPitch
            let clamped = pitch > lim ? lim : (pitch < -lim ? -lim : pitch)
            if pitch != clamped { pitch = clamped }
        }
    }

    /// Whether the auto-spin TimelineView should keep advancing `yaw`. Set
    /// to `false` while the user is actively dragging, then back to `true`
    /// on touch up (caller decides — most screens leave this `true`).
    var autoSpin: Bool

    /// Auto-spin speed in radians per second. ~0.06 ≈ a full turn every 105s.
    var spinSpeed: Double = 0.06

    /// Phase 6F #11 — Pinch zoom factor. 1.0 = unit globe; 2.5 = max pinch-in.
    /// Multiplies the rendering radius (not the geometry), so markers and
    /// chips stay at constant pt size while the sphere appears larger.
    /// Clamped to [1.0, 2.5] so users can't lose the globe off-screen.
    var zoom: Double {
        didSet {
            let lim = (GlobeViewport.minZoom, GlobeViewport.maxZoom)
            let clamped = zoom > lim.1 ? lim.1 : (zoom < lim.0 ? lim.0 : zoom)
            if zoom != clamped { zoom = clamped }
        }
    }
    static let minZoom: Double = 1.0
    static let maxZoom: Double = 2.5

    /// Last clock tick the viewport advanced its yaw, in `Date.now` seconds.
    /// `nil` means "next frame is the first". Used to compute dt.
    private(set) var lastAdvance: Date?

    init(initialYaw: Double = 0, initialPitch: Double = -0.18, autoSpin: Bool = true,
         zoom: Double = 1.0) {
        self.yaw = initialYaw
        self.pitch = initialPitch
        self.autoSpin = autoSpin
        self.zoom = zoom
    }

    static let maxPitch: Double = .pi / 180 * 70

    // MARK: - Drag

    /// Translate a finger drag (in points) to yaw/pitch deltas.
    /// Empirically: 1pt of horizontal drag ≈ 0.5° of yaw.
    func applyDrag(translation: CGSize, sensitivity: Double = 0.0087) {
        yaw -= translation.width * sensitivity
        pitch -= translation.height * sensitivity
    }

    // MARK: - Auto-spin

    /// Advance yaw by `dt * spinSpeed`. Caller should pass elapsed wall-clock
    /// seconds. Skip if `autoSpin == false`.
    func advance(by dt: Double) {
        guard autoSpin else { return }
        yaw += dt * spinSpeed
        wrapYaw()
    }

    /// Keep yaw in the range (-π, π] so floating-point error doesn't grow.
    private func wrapYaw() {
        let twoPi = 2 * Double.pi
        if yaw > .pi { yaw -= twoPi }
        else if yaw <= -.pi { yaw += twoPi }
    }

    // MARK: - Focus

    /// Compute target (yaw, pitch) that places a (lat, lng) at the centre
    /// of the visible hemisphere. Caller animates from current values to
    /// these with their preferred `Animation`.
    static func focus(latitudeDegrees lat: Double, longitudeDegrees lng: Double) -> (yaw: Double, pitch: Double) {
        // Yaw: spin so the target longitude rotates to face camera.
        let targetYaw = -lng * .pi / 180
        // Pitch: tilt so the target latitude is at centre — but clamp to avoid
        // looking past the poles.
        let targetPitch = min(max(lat * .pi / 180, -maxPitch), maxPitch)
        return (targetYaw, targetPitch)
    }

    /// Snap (no animation) to a focus target.
    func focus(latitudeDegrees lat: Double, longitudeDegrees lng: Double) {
        let target = Self.focus(latitudeDegrees: lat, longitudeDegrees: lng)
        yaw = target.yaw
        pitch = target.pitch
    }
}
