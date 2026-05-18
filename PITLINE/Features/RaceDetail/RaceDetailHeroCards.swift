import SwiftUI

struct RaceDetailUpcomingHeroCard: View {
    var data: RaceDetailData
    var onRemind: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    StatusBadge(label: data.statusLabel, tone: data.statusTone)

                    Text(data.race.englishName)
                        .font(PTFont.heroTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.74)

                    Text(data.race.name)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.74)

                    Text("第 \(String(format: "%02d", data.race.round)) 站")
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textSecondary)
                        .monospacedDigit()

                    Text("\(data.race.displayLocation) \(CountryFlag.emoji(for: data.race.countryFlag))")
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(dateRangeLabel)
                        .font(PTFont.footnoteMedium.monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                RaceDetailTrackTile(race: data.race, size: .medium)
                    .frame(width: 136, height: 104)
            }

            RaceDetailCountdownCard(fixture: data.race.countdown, fallbackUnits: data.countdown)
                .padding(.top, 2)

            HStack(spacing: PTSpacing.xs) {
                RaceDetailHeroInfoPill(title: data.race.displayTimeReference, value: data.localRaceStartLabel)
                RaceDetailHeroInfoPill(title: "赛道时区", value: data.circuitRaceStartLabel)
            }

            Button(action: onRemind) {
                RaceDetailButtonLabel(title: "设置比赛提醒", systemImage: "bell", style: .primary)
            }
            .buttonStyle(.pressable)
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [
                    PTColor.background,
                    PTColor.primarySoft.opacity(0.34),
                    PTColor.background
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
        )
        .elevation(2)
        .accessibilityElement(children: .contain)
    }

    private var dateRangeLabel: String {
        let trimmed = data.race.dateRange.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return data.race.displayLocalStart }
        return trimmed
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: ".", with: "/")
    }
}

struct RaceDetailFinishedHeroCard: View {
    var data: RaceDetailData
    var onOpenResults: () -> Void
    var onRate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.md) {
                VStack(alignment: .leading, spacing: 6) {
                    StatusBadge(label: data.statusLabel, tone: data.statusTone)

                    Text(data.race.englishName)
                        .font(PTFont.heroTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)

                    Text(data.race.name)
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.74)

                    Text("Round \(String(format: "%02d", data.race.round)) · \(data.race.dateRange)")
                        .font(PTFont.footnoteMedium.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                RaceDetailTrophyTile()
                    .frame(width: 116, height: 104)
            }

            if !data.podium.isEmpty {
                RaceDetailPodiumStrip(items: data.podium)
            } else {
                RaceDetailEmptyInline(
                    systemImage: "trophy",
                    title: "赛果待补齐",
                    message: "本地归档暂未写入该站 podium 数据。"
                )
            }

            HStack(spacing: PTSpacing.xs) {
                Button(action: onOpenResults) {
                    RaceDetailButtonLabel(title: "查看完整赛果", systemImage: "list.number", style: .primary)
                }
                .buttonStyle(.pressable)

                Button(action: onRate) {
                    RaceDetailButtonLabel(title: "赛后评分", systemImage: "star", style: .secondary)
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [
                    PTColor.background,
                    PTColor.primarySoft.opacity(0.28),
                    PTColor.background
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.hero, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
        )
        .elevation(2)
        .accessibilityElement(children: .contain)
    }
}

private struct RaceDetailHeroInfoPill: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(PTFont.label)
                .foregroundStyle(PTColor.textTertiary)
            Text(value)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PTSpacing.sm)
        .padding(.vertical, 8)
        .background(PTColor.background.opacity(0.54), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
        )
    }
}

struct RaceDetailTrackTile: View {
    var race: Race
    var size: CircuitAsset.Size

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .fill(PTColor.background.opacity(0.36))
                    .overlay(
                        RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                            .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.7)
                    )

                ZStack {
                    CircuitAsset(race: race, size: size)
                        .frame(width: assetSize.width, height: assetSize.height)
                        .scaleEffect(scale(in: proxy.size))
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
            }
            .clipShape(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        }
        .accessibilityLabel("\(race.name) 赛道图")
    }

    private var assetSize: CGSize {
        switch size {
        case .mini:
            return CGSize(width: 56, height: 40)
        case .medium:
            return CGSize(width: 120, height: 80)
        case .large:
            return CGSize(width: 320, height: 200)
        }
    }

    private func scale(in container: CGSize) -> CGFloat {
        guard assetSize.width > 0, assetSize.height > 0 else { return 1 }
        return min(container.width / assetSize.width, container.height / assetSize.height, 1) * 0.92
    }
}

struct RaceDetailButtonLabel: View {
    enum Style {
        case primary
        case secondary
    }

    var title: String
    var systemImage: String? = nil
    var style: Style

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(title)
                .font(PTFont.footnoteMedium)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .foregroundStyle(style == .primary ? .white : PTColor.primary)
        .frame(maxWidth: .infinity, minHeight: 38)
        .padding(.horizontal, 10)
        .background(background, in: Capsule())
    }

    private var background: AnyShapeStyle {
        switch style {
        case .primary:
            return AnyShapeStyle(PTColor.primary)
        case .secondary:
            return AnyShapeStyle(PTColor.primarySoft.opacity(0.72))
        }
    }
}

struct RaceDetailCountdownCard: View {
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
                        .font(PTFont.largeNumber)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                    Text(unit.label)
                        .font(PTFont.label)
                        .foregroundStyle(PTColor.textSecondary)
                }
                .frame(maxWidth: .infinity)

                if unit.id != units.last?.id {
                    Divider()
                        .frame(height: 34)
                }
            }
        }
        .padding(.vertical, PTSpacing.xs)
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

struct RaceDetailPodiumStrip: View {
    var items: [RaceDetailPodiumItem]

    var body: some View {
        PitlinePodiumView(items: podiumItems, style: .hero)
    }

    private var podiumItems: [PodiumDisplayItem] {
        items.map { item in
            PodiumDisplayItem(
                position: item.position,
                code: item.driverCode,
                name: item.driverName,
                points: item.points ?? item.teamName,
                driver: item.driver,
                team: item.team
            )
        }
    }
}

private struct RaceDetailTrophyTile: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .fill(PTColor.primarySoft.opacity(0.44))
                .overlay(
                    RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.12), lineWidth: 0.8)
                )

            Image(systemName: "trophy.fill")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [PTColor.primary, PTColor.amber],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Image(systemName: "laurel.leading")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(PTColor.primary.opacity(0.22))
                .offset(x: -25)

            Image(systemName: "laurel.trailing")
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(PTColor.primary.opacity(0.22))
                .offset(x: 25)
        }
        .accessibilityLabel("赛果奖杯")
    }
}

struct RaceDetailEmptyInline: View {
    var systemImage: String
    var title: String
    var message: String

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.sm) {
            HomeIconBadge(systemImage: systemImage, accent: PTColor.textSecondary)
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PTSpacing.sm)
        .background(PTColor.controlFill.opacity(0.36), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }
}
