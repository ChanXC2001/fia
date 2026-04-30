import SwiftUI

/// Motion tokens — mirrors `app/styles/tokens.css` (--ease-* / --dur-*) and
/// `motion.css` keyframes. Spring parameters are tuned to match cubic-bezier curves.
enum Motion {
    enum Dur {
        static let instant: Double = 0.08
        static let fast:    Double = 0.16
        static let base:    Double = 0.26
        static let slow:    Double = 0.42
        static let page:    Double = 0.52
        static let live:    Double = 0.72
    }

    /// Press feedback used by `.pressable` style — quick snap.
    static let press = Animation.snappy(duration: Dur.fast, extraBounce: 0)

    /// Page entrance (mirrors `--ease-out-expo`).
    static let pageIn = Animation.smooth(duration: Dur.base)

    /// Detail page entrance (300ms in F11).
    static let detailIn = Animation.smooth(duration: 0.30)

    /// Sliding indicator / segmented thumb (mirrors `--ease-spring`).
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.62)

    /// Live progress bar fill (720ms slow expo).
    static let liveFill = Animation.smooth(duration: Dur.live)

    /// Smooth state changes.
    static let smooth = Animation.smooth(duration: Dur.base)
}
