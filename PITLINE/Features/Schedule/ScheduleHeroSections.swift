import SwiftUI

struct ScheduleNextRaceHeroCard: View {
    var info: ScheduleNextRaceInfo
    var onOpenRace: () -> Void
    var onRemind: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: PTSpacing.xs) {
                    Text(info.statusLabel)
                        .font(PTFont.label)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(PTColor.primary, in: Capsule())

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(CountryFlag.emoji(for: info.countryCode))
                            .font(.system(size: 26))
                            .baselineOffset(-1)
                            .accessibilityHidden(true)

                        Text(info.chineseName)
                            .font(PTFont.heroTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.70)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Text("\(info.roundLabel) · \(info.circuitName)")
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.72)

                    Text(info.raceStartText)
                        .font(PTFont.cardTitle.monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.76)
                        .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                CircuitAsset(race: info.race, size: .medium, showsFlag: false)
                    .scaleEffect(0.82)
                    .frame(width: 104, height: 76)
                    .padding(.top, 30)
                    .accessibilityHidden(true)
            }

            HStack(alignment: .center, spacing: PTSpacing.md) {
                ScheduleCountdownStrip(fixture: info.race.countdown, fallbackUnits: info.countdown)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Label(info.weather, systemImage: "sun.max.fill")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.amber)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
            }
            .padding(.horizontal, PTSpacing.sm)
            .padding(.vertical, 9)
            .background(PTColor.background.opacity(0.78), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))

            HStack(spacing: PTSpacing.xs) {
                Button(action: onOpenRace) {
                    ScheduleHeroButtonLabel(title: "查看赛站", style: .primary)
                }
                .buttonStyle(.pressable)

                Button(action: onRemind) {
                    ScheduleHeroButtonLabel(title: "提醒我", systemImage: "bell", style: .secondary)
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(.horizontal, PTSpacing.md)
        .padding(.vertical, PTSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [PTColor.background, PTColor.primarySoft.opacity(0.34)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.16), lineWidth: 1)
        )
        .elevation(2)
        .accessibilityElement(children: .contain)
    }
}

struct ScheduleRoundRail: View {
    var progress: HomeSeasonProgress
    var onOpenOverview: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: PTSpacing.xs) {
                Text(progress.title)
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(progress.completedText)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)

                Spacer(minLength: PTSpacing.sm)

                Button(action: { onOpenOverview?() }) {
                    Text("赛季总览")
                        .font(PTFont.label)
                        .foregroundStyle(PTColor.primary)
                }
                .buttonStyle(.plain)
                .disabled(onOpenOverview == nil)
            }

            HStack(spacing: 3) {
                ForEach(1...max(progress.totalRounds, 1), id: \.self) { round in
                    Capsule()
                        .fill(color(for: round))
                        .frame(maxWidth: .infinity)
                        .frame(height: round == progress.currentRound ? 7 : 4)
                }
            }

            HStack {
                Text("R01")
                Spacer()
                Text("当前 R\(String(format: "%02d", progress.currentRound))")
                Spacer()
                Text("R\(String(format: "%02d", progress.totalRounds))")
            }
            .font(PTFont.label.monospacedDigit())
            .foregroundStyle(PTColor.textTertiary)
        }
        .padding(.horizontal, PTSpacing.md)
        .padding(.vertical, 10)
        .homeCardSurface(fill: PTColor.background)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.title)，\(progress.completedText)，当前 R\(String(format: "%02d", progress.currentRound))")
    }

    private func color(for round: Int) -> Color {
        if round == progress.currentRound {
            return PTColor.primary
        }
        if round <= progress.completedRounds {
            return PTColor.primary.opacity(0.42)
        }
        return PTColor.primarySoft.opacity(0.78)
    }
}

struct ScheduleWeekendSessionStrip: View {
    var sessions: [ScheduleSessionPreview]
    var onOpenRace: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeSectionTitle("本周末赛程")

            Button(action: onOpenRace) {
                ScheduleSessionPreviewRow(sessions: sessions)
                    .padding(PTSpacing.sm)
                    .homeCardSurface(fill: PTColor.background)
            }
            .buttonStyle(.pressable)
        }
    }
}

private struct ScheduleHeroButtonLabel: View {
    enum Style {
        case primary
        case secondary
    }

    var title: String
    var systemImage: String? = nil
    var style: Style

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
            }
            Text(title)
                .font(PTFont.footnoteMedium)
        }
        .foregroundStyle(style == .primary ? .white : PTColor.primary)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, minHeight: 34)
        .padding(.horizontal, 10)
        .background(background, in: Capsule())
    }

    private var background: AnyShapeStyle {
        switch style {
        case .primary:
            return AnyShapeStyle(PTColor.primary)
        case .secondary:
            return AnyShapeStyle(PTColor.primarySoft.opacity(0.65))
        }
    }
}

private struct ScheduleCountdownStrip: View {
    var fixture: CountdownFixture?
    var fallbackUnits: [HomeCountdownUnit]

    var body: some View {
        if let targetDate = fixture?.targetDate {
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                units(Self.values(until: targetDate, from: context.date))
            }
        } else if let fixture {
            units([
                .init(value: fixture.days, label: "天"),
                .init(value: fixture.hours, label: "时"),
                .init(value: fixture.minutes, label: "分")
            ])
        } else {
            units(fallbackUnits)
        }
    }

    private func units(_ units: [HomeCountdownUnit]) -> some View {
        HStack(spacing: 0) {
            ForEach(units) { unit in
                VStack(spacing: 2) {
                    Text(unit.value)
                        .font(.system(size: 24, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.primary)
                    Text(unit.label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(PTColor.textSecondary)
                }
                .frame(minWidth: 34)

                if unit.id != units.last?.id {
                    Divider()
                        .frame(height: 26)
                        .padding(.horizontal, 2)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("倒计时 \(units.map { "\($0.value)\($0.label)" }.joined(separator: " "))")
    }

    private static func values(until targetDate: Date, from now: Date) -> [HomeCountdownUnit] {
        let remaining = max(0, Int(targetDate.timeIntervalSince(now)))
        let days = remaining / 86_400
        let hours = (remaining % 86_400) / 3_600
        let minutes = (remaining % 3_600) / 60

        return [
            .init(value: String(format: "%02d", days), label: "天"),
            .init(value: String(format: "%02d", hours), label: "时"),
            .init(value: String(format: "%02d", minutes), label: "分")
        ]
    }
}

private struct ScheduleSessionPreviewRow: View {
    var sessions: [ScheduleSessionPreview]

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            ForEach(sessions) { session in
                VStack(spacing: 2) {
                    Image(systemName: session.name == "Race" ? "flag.checkered" : "timer")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(PTColor.primary)
                    Text(session.name)
                        .font(.system(size: 10, weight: .bold, design: .default))
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(session.time)
                        .font(.system(size: 9, weight: .medium, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.66)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(.white.opacity(0.42), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.6)
                )
            }
        }
    }
}

struct ScheduleArchiveSummaryCard: View {
    var summary: ScheduleArchiveSummary
    var onOpen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: PTSpacing.xs) {
                    Text(summary.title)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(summary.racesText)
                        .font(PTFont.statSmall)
                        .foregroundStyle(PTColor.primary)
                }

                Spacer()

                ScheduleTrackTile(size: .medium, countryCode: "ae")
                    .frame(width: 92, height: 68)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(summary.driversChampion)
                Text(summary.constructorsChampion)
                Text(summary.finalRound)
            }
            .font(PTFont.footnote)
            .foregroundStyle(PTColor.textSecondary)

            Button(action: onOpen) {
                ScheduleHeroButtonLabel(title: "查看赛季总览", style: .primary)
            }
            .buttonStyle(.pressable)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(radius: PTRadius.hero, fill: PTColor.background, stroke: PTColor.primary.opacity(0.12), elevation: 2)
    }
}

struct ScheduleEmptyStatusCard: View {
    var title: String
    var message: String

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeIconBadge(systemImage: "line.3.horizontal.decrease.circle")
            Text(title)
                .font(PTFont.cardTitle)
                .foregroundStyle(PTColor.textPrimary)
            Text(message)
                .font(PTFont.footnote)
                .foregroundStyle(PTColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

struct ScheduleTrackTile: View {
    enum Size {
        case medium
        case large
    }

    var size: Size
    var countryCode: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTColor.primarySoft.opacity(size == .large ? 0.16 : 0.20))
            ScheduleTrackOutline()
                .stroke(PTColor.primary.opacity(0.13), style: StrokeStyle(lineWidth: size == .large ? 5 : 4, lineCap: .round, lineJoin: .round))
                .blur(radius: 2)
                .padding(size == .large ? 14 : 10)
            ScheduleTrackOutline()
                .stroke(PTColor.primaryStrong.opacity(size == .large ? 0.64 : 0.78), style: StrokeStyle(lineWidth: size == .large ? 2.2 : 1.9, lineCap: .round, lineJoin: .round))
                .padding(size == .large ? 14 : 10)
        }
        .overlay(alignment: .topTrailing) {
            Text(CountryFlag.emoji(for: countryCode))
                .font(.system(size: size == .large ? 17 : 13))
                .padding(size == .large ? 8 : 5)
        }
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.12), lineWidth: 0.7)
        )
        .accessibilityHidden(true)
    }
}

private struct ScheduleTrackOutline: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: w * 0.12, y: h * 0.62))
        path.addCurve(to: CGPoint(x: w * 0.28, y: h * 0.24), control1: CGPoint(x: w * 0.19, y: h * 0.58), control2: CGPoint(x: w * 0.16, y: h * 0.28))
        path.addCurve(to: CGPoint(x: w * 0.63, y: h * 0.20), control1: CGPoint(x: w * 0.41, y: h * 0.10), control2: CGPoint(x: w * 0.54, y: h * 0.10))
        path.addCurve(to: CGPoint(x: w * 0.88, y: h * 0.44), control1: CGPoint(x: w * 0.78, y: h * 0.36), control2: CGPoint(x: w * 0.86, y: h * 0.26))
        path.addCurve(to: CGPoint(x: w * 0.62, y: h * 0.74), control1: CGPoint(x: w * 0.90, y: h * 0.67), control2: CGPoint(x: w * 0.74, y: h * 0.77))
        path.addCurve(to: CGPoint(x: w * 0.34, y: h * 0.58), control1: CGPoint(x: w * 0.49, y: h * 0.70), control2: CGPoint(x: w * 0.46, y: h * 0.50))
        path.addCurve(to: CGPoint(x: w * 0.12, y: h * 0.62), control1: CGPoint(x: w * 0.25, y: h * 0.72), control2: CGPoint(x: w * 0.17, y: h * 0.76))
        return path
    }
}
