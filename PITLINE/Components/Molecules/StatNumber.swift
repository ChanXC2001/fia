import SwiftUI

/// Top-aligned label + large number (mirrors F11 `.stat-number`).
struct StatNumber: View {
    var label: String
    var value: String
    var emphasize: Bool = false

    init(label: String, value: String, emphasize: Bool = false) {
        self.label = label
        self.value = value
        self.emphasize = emphasize
    }

    init(label: String, value: Int, emphasize: Bool = false) {
        self.init(label: label, value: "\(value)", emphasize: emphasize)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
            Text(value)
                .font(emphasize ? PTFont.largeNumber : PTFont.statMedium)
                .foregroundStyle(PTColor.textPrimary)
        }
    }
}
