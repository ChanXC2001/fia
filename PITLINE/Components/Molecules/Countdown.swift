import SwiftUI

/// Countdown unit display (天 / 时 / 分).
/// Prefers the structured `targetAt` timestamp added by the data seed pipeline,
/// then falls back to the legacy display fields when a target is unavailable.
struct CountdownView: View {
    var fixture: CountdownFixture
    var compact: Bool = false

    var body: some View {
        if let targetDate = fixture.targetDate {
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                units(Self.values(until: targetDate, from: context.date))
            }
        } else {
            units(.init(days: fixture.days, hours: fixture.hours, minutes: fixture.minutes))
        }
    }

    private func units(_ values: CountdownValues) -> some View {
        HStack(spacing: compact ? 8 : 12) {
            unit(values.days, label: "天")
            unit(values.hours, label: "时")
            unit(values.minutes, label: "分")
        }
    }

    private func unit(_ value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(compact
                      ? .system(size: 18, weight: .bold, design: .rounded).monospacedDigit()
                      : .system(size: 26, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
            Text(label)
                .font(.system(size: compact ? 10 : 11, weight: .medium))
                .foregroundStyle(PTColor.textSecondary)
        }
        .frame(minWidth: compact ? 32 : 40)
    }

    private static func values(until targetDate: Date, from now: Date) -> CountdownValues {
        let remaining = max(0, Int(targetDate.timeIntervalSince(now)))
        let days = remaining / 86_400
        let hours = (remaining % 86_400) / 3_600
        let minutes = (remaining % 3_600) / 60

        return CountdownValues(
            days: String(format: "%02d", days),
            hours: String(format: "%02d", hours),
            minutes: String(format: "%02d", minutes)
        )
    }
}

private struct CountdownValues {
    var days: String
    var hours: String
    var minutes: String
}
