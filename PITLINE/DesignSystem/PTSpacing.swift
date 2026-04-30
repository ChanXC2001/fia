import SwiftUI

/// PITLINE spacing — 4 / 8 base grid per whitepaper §8.6.
enum PTSpacing {
    static let xxs: CGFloat = 4
    static let xs:  CGFloat = 8
    static let sm:  CGFloat = 12
    static let md:  CGFloat = 16
    static let lg:  CGFloat = 20
    static let xl:  CGFloat = 24
    static let xxl: CGFloat = 32
    static let xxxl: CGFloat = 40

    /// Standard horizontal screen edge inset.
    static let screenEdge: CGFloat = 16
    /// Bottom breathing room inside a tab content.
    static let safeBottom: CGFloat = 20
}
