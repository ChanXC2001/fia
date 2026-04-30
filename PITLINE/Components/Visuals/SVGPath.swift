import SwiftUI
import CoreGraphics
import Foundation

/// Minimal SVG path parser supporting M / L / C / Z (absolute commands only).
/// Sufficient for the F11 track maps: `M18 43 C24 22 45 16 ... Z`.
enum SVGPath {
    private static let pathCache = NSCache<NSString, CachedPath>()
    private static let viewBoxCache = NSCache<NSString, CachedViewBox>()

    static func cachedParse(_ d: String) -> CGPath {
        let key = d as NSString
        if let cached = pathCache.object(forKey: key) {
            return cached.path
        }

        let path = parse(d)
        pathCache.setObject(CachedPath(path), forKey: key)
        return path
    }

    static func cachedViewBox(_ s: String) -> CGRect {
        let key = s as NSString
        if let cached = viewBoxCache.object(forKey: key) {
            return cached.rect
        }

        let rect = parseViewBox(s)
        viewBoxCache.setObject(CachedViewBox(rect), forKey: key)
        return rect
    }

    static func parse(_ d: String) -> CGPath {
        let path = CGMutablePath()
        var i = d.startIndex
        var startPoint = CGPoint.zero

        func skipWhitespace() {
            while i < d.endIndex, d[i].isWhitespace || d[i] == "," { i = d.index(after: i) }
        }

        func readNumber() -> CGFloat? {
            skipWhitespace()
            var s = ""
            if i < d.endIndex, d[i] == "-" { s.append(d[i]); i = d.index(after: i) }
            while i < d.endIndex, (d[i].isNumber || d[i] == ".") {
                s.append(d[i]); i = d.index(after: i)
            }
            return Double(s).map { CGFloat($0) }
        }

        func readPoint() -> CGPoint? {
            guard let x = readNumber(), let y = readNumber() else { return nil }
            return CGPoint(x: x, y: y)
        }

        while i < d.endIndex {
            let c = d[i]
            if c.isWhitespace { i = d.index(after: i); continue }
            i = d.index(after: i)
            switch c {
            case "M":
                if let p = readPoint() {
                    path.move(to: p)
                    startPoint = p
                    while let next = readPoint() {
                        path.addLine(to: next)
                    }
                }
            case "L":
                while let p = readPoint() {
                    path.addLine(to: p)
                }
            case "C":
                while let c1 = readPoint(), let c2 = readPoint(), let p = readPoint() {
                    path.addCurve(to: p, control1: c1, control2: c2)
                }
            case "Z", "z":
                path.addLine(to: startPoint)
                path.closeSubpath()
            default:
                break
            }
        }

        return path
    }

    /// Parse `viewBox="0 0 120 80"` into a CGRect.
    static func parseViewBox(_ s: String) -> CGRect {
        let parts = s.split(separator: " ").compactMap { Double($0) }
        guard parts.count == 4 else { return CGRect(x: 0, y: 0, width: 120, height: 80) }
        return CGRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
    }
}

/// Shape that maps an SVG path string to the local rect.
struct SVGShape: Shape {
    var d: String
    var viewBox: CGRect

    func path(in rect: CGRect) -> Path {
        let raw = SVGPath.cachedParse(d)
        let scaleX = rect.width / viewBox.width
        let scaleY = rect.height / viewBox.height
        let scale = min(scaleX, scaleY)
        let offsetX = (rect.width - viewBox.width * scale) / 2
        let offsetY = (rect.height - viewBox.height * scale) / 2
        var transform = CGAffineTransform.identity
            .translatedBy(x: offsetX - viewBox.minX * scale, y: offsetY - viewBox.minY * scale)
            .scaledBy(x: scale, y: scale)
        guard let scaled = raw.copy(using: &transform) else { return Path(raw) }
        return Path(scaled)
    }
}

private final class CachedPath {
    let path: CGPath

    init(_ path: CGPath) {
        self.path = path
    }
}

private final class CachedViewBox {
    let rect: CGRect

    init(_ rect: CGRect) {
        self.rect = rect
    }
}
