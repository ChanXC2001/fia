import SwiftUI

/// Render a 2-letter country code as a flag emoji (e.g. "AU" → 🇦🇺).
/// Uses the regional indicator codepoint trick — works because every iOS device
/// has the country flag glyphs in the system font.
enum CountryFlag {
    static func emoji(for code: String) -> String {
        let upper = code.uppercased()
        var s = ""
        for scalar in upper.unicodeScalars where (65...90).contains(Int(scalar.value)) {
            s.unicodeScalars.append(Unicode.Scalar(127397 + Int(scalar.value))!)
        }
        return s.isEmpty ? code : s
    }
}

struct FlagText: View {
    var code: String
    var size: CGFloat = 28

    var body: some View {
        Text(CountryFlag.emoji(for: code))
            .font(.system(size: size))
    }
}
