import SwiftUI

struct HomeRaceWeekendCommandCard: View {
    @Environment(AppStore.self) private var store

    var race: Race?
    var info: HomeNextRaceInfo
    var progress: HomeSeasonProgress
    var onOpenRace: () -> Void
    var onOpenSchedule: () -> Void
    var onOpenOverview: () -> Void

    private var statusLabel: String {
        race.map { store.repository.raceStatusMeta($0.effectiveStatus).label } ?? info.statusLabel
    }

    private var statusTone: String {
        race.map { store.repository.raceStatusMeta($0.effectiveStatus).tone } ?? "blue"
    }

    private var title: String {
        race?.name ?? info.chineseName
    }

    private var roundLabel: String {
        race.map { "R\(String(format: "%02d", $0.round))" } ?? info.roundLabel
    }

    private var subtitle: String {
        "\(roundLabel) · \(info.circuitName)"
    }

    private var flagEmoji: String? {
        guard let code = race?.countryFlag, !code.isEmpty else { return nil }
        return CountryFlag.emoji(for: code)
    }

    private var startText: String {
        race?.displayLocalStart ?? info.dateRange
    }

    private var dateRange: String {
        race?.dateRange ?? info.dateRange
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                VStack(alignment: .leading, spacing: PTSpacing.xs) {
                    StatusBadge(label: statusLabel, tone: statusTone)

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if let flagEmoji {
                            Text(flagEmoji)
                                .font(.system(size: 27))
                                .baselineOffset(-1)
                                .accessibilityHidden(true)
                        }

                        Text(title)
                            .font(PTFont.heroTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.72)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(subtitle)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.76)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let race {
                    CircuitAsset(race: race, size: .medium, showsFlag: false)
                        .scaleEffect(0.82)
                        .frame(width: 96, height: 68)
                        .padding(.top, 30)
                        .accessibilityHidden(true)
                }
            }

            VStack(alignment: .leading, spacing: PTSpacing.sm) {
                Text(startText)
                    .font(PTFont.cardTitle.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HomeLargeCountdownView(fixture: race?.countdown, fallbackUnits: info.countdown)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: PTSpacing.sm) {
                HomeInfoChip(title: "赛程窗口", value: dateRange, systemImage: "calendar")
                HomeInfoChip(title: "上届冠军", value: info.previousWinner, systemImage: "trophy.fill")
            }

            HomeSeasonProgressInline(progress: progress)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: PTSpacing.sm) {
                Button(action: onOpenRace) {
                    HomePrimaryButtonLabel(title: "查看赛站", systemImage: "flag.checkered")
                }
                .buttonStyle(.pressable)

                Button(action: onOpenSchedule) {
                    HomeSecondaryButtonLabel(title: "赛程", systemImage: "calendar")
                }
                .buttonStyle(.pressable)

                Button(action: onOpenOverview) {
                    HomeSecondaryButtonLabel(title: "总览", systemImage: "chart.xyaxis.line")
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(PTSpacing.lg)
        .homeCardSurface(radius: PTRadius.hero, fill: PTColor.surfaceElevated, elevation: 2)
        .accessibilityElement(children: .contain)
    }
}

private struct HomeInfoChip: View {
    var title: String
    var value: String
    var systemImage: String

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 22, height: 22)
                .background(PTColor.primarySoft.opacity(0.52), in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(PTFont.label)
                    .foregroundStyle(PTColor.textTertiary)
                Text(value)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 9)
        .background(PTColor.background.opacity(0.82), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
    }
}

private struct HomeCountdownChip: View {
    var unit: HomeCountdownUnit

    var body: some View {
        VStack(spacing: 2) {
            Text(unit.value)
                .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
            Text(unit.label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(PTColor.textSecondary)
        }
        .frame(minWidth: 32)
    }
}

private struct HomeLargeCountdownView: View {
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

    private func units(_ values: [HomeCountdownUnit]) -> some View {
        HStack(spacing: PTSpacing.lg) {
            ForEach(values.prefix(3)) { unit in
                VStack(spacing: 4) {
                    Text(unit.value)
                        .font(.system(size: 32, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(unit.label)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(PTColor.textSecondary)
                }
                .frame(minWidth: 44)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("倒计时 \(values.map { "\($0.value)\($0.label)" }.joined(separator: " "))")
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

private struct HomeSeasonProgressInline: View {
    var progress: HomeSeasonProgress

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: PTSpacing.xs) {
                Text(progress.title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                Text("R\(String(format: "%02d", progress.currentRound))")
                    .font(PTFont.statSmall)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text("/ \(progress.totalRounds)")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)

                Spacer(minLength: PTSpacing.sm)

                Text(progress.completedText)
                    .font(PTFont.label)
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            HStack(spacing: 3) {
                ForEach(1...progress.totalRounds, id: \.self) { round in
                    Capsule()
                        .fill(color(for: round))
                        .frame(maxWidth: .infinity)
                        .frame(height: round == progress.currentRound ? 6 : 4)
                }
            }
        }
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 8)
        .background(PTColor.background.opacity(0.82), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(progress.title)，\(progress.completedText)，\(progress.currentRoundText)")
    }

    private func color(for round: Int) -> Color {
        if round == progress.currentRound {
            return PTColor.primary
        }
        if round <= progress.completedRounds {
            return PTColor.primary.opacity(0.42)
        }
        return PTColor.primarySoft.opacity(0.86)
    }
}

private struct HomePrimaryButtonLabel: View {
    var title: String
    var systemImage: String

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .bold))
            Text(title)
                .font(PTFont.footnoteMedium)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(PTColor.primary, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .shadow(color: PTColor.primary.opacity(0.18), radius: 10, y: 5)
    }
}

private struct HomeSecondaryButtonLabel: View {
    var title: String
    var systemImage: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
            Text(title)
                .font(PTFont.footnoteMedium)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .foregroundStyle(PTColor.primary)
        .frame(minWidth: 68)
        .padding(.vertical, 12)
        .padding(.horizontal, PTSpacing.xs)
        .background(PTColor.primarySoft.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}

struct HomeWeekendActionsSection: View {
    var actions: [HomeActionEntry]
    var prediction: HomePredictionsPreview
    var onSelect: (HomeActionEntry) -> Void

    private var primaryAction: HomeActionEntry? {
        actions.first { $0.destination == .predictions } ?? actions.first
    }

    private var secondaryActions: [HomeActionEntry] {
        guard let primaryAction else { return actions }
        return actions.filter { $0.id != primaryAction.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HomeSectionTitle("我的赛周动作")

            VStack(spacing: PTSpacing.sm) {
                if let primaryAction {
                    HomePrimaryActionRow(
                        action: primaryAction,
                        status: prediction.status,
                        onSelect: { onSelect(primaryAction) }
                    )
                }

                HStack(spacing: PTSpacing.sm) {
                    ForEach(secondaryActions.prefix(3)) { action in
                        HomeCompactActionButton(action: action) {
                            onSelect(action)
                        }
                    }
                }
            }
            .padding(PTSpacing.md)
            .homeCardSurface(fill: PTColor.background)
        }
    }
}

private struct HomePrimaryActionRow: View {
    var action: HomeActionEntry
    var status: String
    var onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: action.systemImage)

                VStack(alignment: .leading, spacing: 2) {
                    Text(action.title)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(action.subtitle)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                }

                Spacer(minLength: PTSpacing.xs)

                Text(status)
                    .font(PTFont.label)
                    .foregroundStyle(PTColor.success)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(PTColor.success.opacity(0.12), in: Capsule())
            }
            .padding(PTSpacing.sm)
            .background(PTColor.primarySoft.opacity(0.24), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                    .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(action.title)，\(action.subtitle)，\(status)")
    }
}

private struct HomeCompactActionButton: View {
    var action: HomeActionEntry
    var onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: PTSpacing.xs) {
                HomeIconBadge(systemImage: action.systemImage)
                Text(action.title)
                    .font(PTFont.label)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .padding(.vertical, PTSpacing.xs)
            .background(PTColor.controlFill.opacity(0.34), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(action.title)，\(action.subtitle)")
    }
}

struct NextRaceHeroCard: View {
    @Environment(AppStore.self) private var store

    var race: Race?
    var info: HomeNextRaceInfo
    var onOpen: () -> Void

    @ViewBuilder
    var body: some View {
        if let race {
            raceHero(race)
        } else {
            fallbackHero
        }
    }

    private func raceHero(_ race: Race) -> some View {
        let meta = store.repository.raceStatusMeta(race.effectiveStatus)
        let length = race.stats.first(where: { $0.label == "赛道长度" })
        let laps = race.stats.first(where: { $0.label == "比赛圈数" })
        let isLiveSeason = store.snapshot.season.phase == "赛季进行中"
        let eyebrow: String = {
            guard isLiveSeason else { return "归档赛季首站" }
            switch race.effectiveStatus {
            case .done:
                return "上一场大奖赛"
            case .live:
                return "正在比赛"
            case .next, .upcoming, .unknown:
                return "下一站大奖赛"
            }
        }()

        return FeaturedHeroCard(
            eyebrow: eyebrow,
            title: race.name,
            subtitle: "第 \(String(format: "%02d", race.round)) 站 · \(race.displayLocation)",
            actionTitle: "查看赛站",
            accent: PTColor.primary,
            action: onOpen
        ) {
            CircuitAsset(race: race, size: .medium)
                .padding(8)
                .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )
        } footer: {
            VStack(spacing: PTSpacing.md) {
                Text(race.displayLocalStart)
                    .font(PTFont.cardTitle.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(race.displayLocalStart)

                HStack(spacing: PTSpacing.sm) {
                    StatusBadge(label: meta.label, tone: meta.tone)
                    Text(race.dateRange)
                        .font(PTFont.footnoteMedium.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer()
                }

                CountdownView(fixture: race.countdown, compact: false)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 10) {
                    HeroInfoPill(label: "地点", value: race.displayLocation)
                    if let length, let laps {
                        HeroInfoPill(label: "赛道", value: "\(length.value)\(length.unit) · \(laps.value) 圈")
                    }
                }
            }
        }
    }

    private var fallbackHero: some View {
        FeaturedHeroCard(
            eyebrow: "\(info.statusLabel)大奖赛",
            title: info.chineseName,
            subtitle: "\(info.roundLabel) · \(info.location)",
            actionTitle: "查看赛站",
            accent: PTColor.primary,
            action: onOpen
        ) {
            Image(systemName: "flag.checkered")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 120, height: 80)
                .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
                )
        } footer: {
            VStack(spacing: PTSpacing.md) {
                Text(info.roundLabel)
                    .font(PTFont.cardTitle.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: PTSpacing.sm) {
                    StatusBadge(label: info.statusLabel, tone: "blue")
                    Text(info.dateRange)
                        .font(PTFont.footnoteMedium.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                    Spacer()
                }
            }
        }
    }
}

private struct HeroInfoPill: View {
    var label: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(value)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .allowsTightening(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(PTColor.controlFill.opacity(0.58), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label)，\(value)")
    }
}

struct SeasonProgressCard: View {
    var progress: HomeSeasonProgress
    var onOpenOverview: (() -> Void)?

    init(progress: HomeSeasonProgress, onOpenOverview: (() -> Void)? = nil) {
        self.progress = progress
        self.onOpenOverview = onOpenOverview
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(progress.title)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text(progress.completedText)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 3) {
                    Text(progress.currentRoundText)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                    Text(String(format: "%02d", progress.currentRound))
                        .font(PTFont.statSmall)
                        .foregroundStyle(PTColor.textPrimary)
                }
            }

            HStack(spacing: 3) {
                ForEach(1...progress.totalRounds, id: \.self) { round in
                    Capsule()
                        .fill(color(for: round))
                        .frame(maxWidth: .infinity)
                        .frame(height: round == progress.currentRound ? 8 : 6)
                        .overlay {
                            if round == progress.currentRound {
                                Text(String(format: "%02d", round))
                                    .font(.system(size: 8, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .minimumScaleFactor(0.6)
                            }
                        }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(progress.completedText)，\(progress.currentRoundText)")

            if let onOpenOverview {
                Button(action: onOpenOverview) {
                    HStack(spacing: 6) {
                        Image(systemName: "chart.xyaxis.line")
                            .font(.system(size: 12, weight: .semibold))
                        Text("查看赛季总览")
                    }
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(PTColor.primarySoft.opacity(0.64), in: Capsule())
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }

    private func color(for round: Int) -> Color {
        if round == progress.currentRound {
            return PTColor.primary
        }
        if round <= progress.completedRounds {
            return PTColor.primary.opacity(0.42)
        }
        return PTColor.primarySoft.opacity(0.86)
    }
}

struct WeekendActionsGrid: View {
    var actions: [HomeActionEntry]
    var onSelect: (HomeActionEntry) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: PTSpacing.sm),
        GridItem(.flexible(), spacing: PTSpacing.sm)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: PTSpacing.sm) {
            ForEach(actions) { action in
                HomeActionCard(action: action) {
                    onSelect(action)
                }
            }
        }
    }
}

private struct HomeActionCard: View {
    var action: HomeActionEntry
    var onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: PTSpacing.sm) {
                HomeIconBadge(systemImage: action.systemImage)

                VStack(alignment: .leading, spacing: 3) {
                    Text(action.title)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(action.subtitle)
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                }

                Spacer(minLength: PTSpacing.xs)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(PTColor.textTertiary)
            }
            .padding(PTSpacing.sm)
            .frame(minHeight: 84, alignment: .leading)
            .homeCardSurface(fill: PTColor.background)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(action.title)，\(action.subtitle)")
    }
}
