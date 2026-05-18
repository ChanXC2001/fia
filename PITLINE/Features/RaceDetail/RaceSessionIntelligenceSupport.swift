import SwiftUI

struct RacePositionBadge: View {
    var label: String
    var color: Color

    var body: some View {
        Text(label)
            .font(.system(size: 12, weight: .heavy, design: .rounded).monospacedDigit())
            .foregroundStyle(color)
            .frame(width: 42, height: 34)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(color.opacity(0.16), lineWidth: 0.7)
            )
    }
}

struct RaceIntelligenceEmptyPane: View {
    var systemImage: String
    var title: String
    var message: String

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(PTColor.textSecondary)
                .frame(width: 38, height: 38)
                .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(message)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, PTSpacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title)，\(message)")
    }
}

struct RaceIntelligencePill: View {
    var title: String
    var value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(PTColor.background.opacity(0.34), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}

extension ArchiveRaceSessionDetail {
    var hasOpenF1Payload: Bool {
        !results.isEmpty || !startingGrid.isEmpty || !raceControlEvents.isEmpty || weatherSummary != nil
    }

    var significantRaceControlEvents: [ArchiveOpenF1RaceControlEvent] {
        let filtered = raceControlEvents.filter { event in
            if event.flag != nil || event.lapNumber != nil || event.driverNumber != nil { return true }
            let text = [event.category, event.message]
                .compactMap { $0?.lowercased() }
                .joined(separator: " ")
            return text.contains("safety")
                || text.contains("virtual")
                || text.contains("drs")
                || text.contains("investigat")
                || text.contains("penalt")
                || text.contains("incident")
        }
        let source = filtered.isEmpty ? raceControlEvents : filtered
        return Array(source.prefix(14))
    }
}

extension ArchiveOpenF1SessionResult {
    var driverDisplayName: String {
        normalizedName(driverName) ?? "#\(driverNumber)"
    }

    var classificationLabel: String {
        if dsq { return "DSQ" }
        if dns { return "DNS" }
        if dnf { return "DNF" }
        if let position { return "P\(position)" }
        return "NC"
    }

    var sessionDeltaLabel: String {
        if dsq { return "取消成绩" }
        if dns { return "未起步" }
        if dnf { return "未完赛" }
        return gapToLeader ?? duration ?? "完赛"
    }

    var resultColor: Color {
        if dnf || dns || dsq { return PTColor.danger }
        switch position ?? 0 {
        case 1: return PTColor.amber
        case 2, 3: return PTColor.primary
        case 4...10: return PTColor.success
        default: return PTColor.textSecondary
        }
    }
}

extension ArchiveOpenF1StartingGridPosition {
    var driverDisplayName: String {
        normalizedName(driverName) ?? "#\(driverNumber)"
    }

    var gridLabel: String {
        if let position { return "P\(position)" }
        return "--"
    }
}

extension ArchiveOpenF1RaceControlEvent {
    var shortTimeLabel: String {
        let parts = eventAt.split(separator: "T")
        guard let timePart = parts.last else { return eventAt }
        return String(timePart.prefix(5))
    }

    var compactMeta: String {
        var parts: [String] = []
        if let flag, !flag.isEmpty { parts.append(flag) }
        if let category, !category.isEmpty { parts.append(category) }
        if let driverName = normalizedName(driverName) {
            parts.append(driverName)
        } else if let driverNumber {
            parts.append("#\(driverNumber)")
        }
        if let sector { parts.append("S\(sector)") }
        return parts.isEmpty ? "Race control" : parts.joined(separator: " · ")
    }

    var eventColor: Color {
        switch flag?.uppercased() {
        case "GREEN": return PTColor.success
        case "YELLOW": return PTColor.amber
        case "RED": return PTColor.danger
        case "CHEQUERED": return PTColor.textPrimary
        default:
            if let category = category?.lowercased(), category.contains("drs") {
                return PTColor.purple
            }
            return PTColor.primary
        }
    }
}

extension ArchiveOpenF1WeatherSummary {
    var subtitle: String {
        let source = "\(sampleCount) samples · OpenF1"
        guard let firstSampleAt, let lastSampleAt else { return source }
        return "\(source) · \(shortTime(firstSampleAt))-\(shortTime(lastSampleAt))"
    }

    func temperatureLabel(average: Double?) -> String {
        guard let average else { return "--" }
        return String(format: "%.1f°C", average)
    }

    func percentLabel(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.0f%%", value)
    }

    func speedLabel(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.1f m/s", value)
    }

    func pressureLabel(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.0f hPa", value)
    }

    private func shortTime(_ value: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
        guard let date else { return value }
        let output = DateFormatter()
        output.locale = Locale(identifier: "zh_Hans_CN")
        output.calendar = Calendar(identifier: .gregorian)
        output.timeZone = .current
        output.dateFormat = "HH:mm"
        return output.string(from: date)
    }
}

func normalizedName(_ value: String?) -> String? {
    guard let value else { return nil }
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
}
