import SwiftUI

struct ScheduleFilterBar: View {
    var years: [Int]
    @Binding var selectedYear: Int
    @Binding var selectedStatus: ScheduleTimelineStatus

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            ScheduleYearSelector(
                years: years,
                selectedYear: $selectedYear
            )
            .frame(width: 136)

            ScheduleStatusSelector(selectedStatus: $selectedStatus)
                .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 2)
    }
}

struct ScheduleYearSelector: View {
    var years: [Int]
    @Binding var selectedYear: Int

    var body: some View {
        Menu {
            ForEach(years, id: \.self) { year in
                Button {
                    select(year)
                } label: {
                    ScheduleMenuItemLabel(
                        title: "\(PitlineDisplayLocalizer.year(year)) 赛季",
                        isSelected: year == selectedYear
                    )
                }
            }
        } label: {
            ScheduleGlassTrigger(title: "\(PitlineDisplayLocalizer.year(selectedYear)) 赛季")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "选择赛季年份，当前 \(PitlineDisplayLocalizer.year(selectedYear)) 赛季"))
    }

    private func select(_ year: Int) {
        withAnimation(Motion.smooth) {
            selectedYear = year
        }
    }
}

struct ScheduleStatusSelector: View {
    @Binding var selectedStatus: ScheduleTimelineStatus

    var body: some View {
        HStack(spacing: 2) {
            ForEach(ScheduleTimelineStatus.filterOptions, id: \.self) { status in
                Button {
                    select(status)
                } label: {
                    Text(status.title)
                        .font(PTFont.label)
                        .foregroundStyle(status == selectedStatus ? .white : PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(status == selectedStatus ? PTColor.primary : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .scheduleGlassCapsule()
        .accessibilityLabel(Text(verbatim: "选择赛程状态，当前 \(selectedStatus.title)"))
    }

    private func select(_ status: ScheduleTimelineStatus) {
        withAnimation(Motion.smooth) {
            selectedStatus = status
        }
    }
}

private struct ScheduleGlassTrigger: View {
    var title: String

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Text(verbatim: title)
                .font(PTFont.footnoteMedium.monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .layoutPriority(1)

            Image(systemName: "chevron.down")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(PTColor.primary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .center)
        .contentShape(Capsule())
        .scheduleGlassCapsule()
    }
}

private struct ScheduleMenuItemLabel: View {
    var title: String
    var isSelected: Bool

    var body: some View {
        Text(verbatim: "\(isSelected ? "✓" : " ")  \(title)")
            .font(PTFont.footnoteMedium)
            .foregroundStyle(PTColor.textPrimary)
            .frame(minWidth: 108, alignment: .leading)
    }
}

private extension View {
    @ViewBuilder
    func scheduleGlassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(PTColor.primary.opacity(0.07))
                        .interactive(),
                    in: .rect(cornerRadius: PTRadius.pill)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.46), lineWidth: 0.6)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.46), lineWidth: 0.6)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
                .elevation(1)
        }
    }
}
