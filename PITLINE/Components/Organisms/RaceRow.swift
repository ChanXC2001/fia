import SwiftUI

/// Schedule list row — date box + race info + mini track + chevron.
struct RaceRow: View {
    @Environment(AppStore.self) private var store
    var race: Race
    var onOpen: () -> Void = {}

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.effectiveStatus)
        let length = race.stats.first(where: { $0.label == "赛道长度" })
        let laps = race.stats.first(where: { $0.label == "比赛圈数" })

        Button(action: onOpen) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(race.dateRange)
                        .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(PTColor.textPrimary)
                    Text("第 \(String(format: "%02d", race.round)) 站")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(PTColor.textSecondary)
                }
                .frame(width: 96, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(CountryFlag.emoji(for: race.countryFlag))
                            .font(.system(size: 14))
                        Text(race.name)
                            .font(PTFont.cardTitle)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                    }
                    Text(race.circuit)
                        .font(.system(size: 11))
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                    if let length, let laps {
                        Text("\(length.value)\(length.unit) · \(laps.value) 圈")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(PTColor.textTertiary)
                    }
                    StatusBadge(label: meta.label, tone: meta.tone)
                }

                Spacer(minLength: 4)
                CircuitAsset(race: race, size: .mini)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PTColor.textTertiary)
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.vertical, 14)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(race.name)，\(race.dateRange)，\(race.circuit)，\(meta.label)")
    }
}

/// Compact race card for the Dashboard "下一场比赛" entry.
struct RaceSnapshotCard: View {
    @Environment(AppStore.self) private var store
    var race: Race
    var onOpen: () -> Void = {}

    var body: some View {
        let meta = store.repository.raceStatusMeta(race.effectiveStatus)

        Button(action: onOpen) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(CountryFlag.emoji(for: race.countryFlag))
                            .font(.system(size: 18))
                        StatusBadge(label: meta.label, tone: meta.tone)
                    }
                    Text(race.name)
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(race.displayLocalStart)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                }
                Spacer()
                CountdownView(fixture: race.countdown, compact: true)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PTColor.textTertiary)
            }
            .padding(PTSpacing.md)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(race.name)，\(race.displayLocalStart)，\(meta.label)")
    }
}

struct SessionRow: View {
    @Environment(AppStore.self) private var store
    var session: Session

    var body: some View {
        let meta = store.repository.sessionStatusMeta(session.effectiveStatus)

        HStack(spacing: 12) {
            Text(session.type)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 42, height: 28)
                .background(typeBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(session.name).font(PTFont.bodyMedium).foregroundStyle(PTColor.textPrimary)
                Text(session.displayDate).font(.system(size: 11)).foregroundStyle(PTColor.textSecondary)
            }
            Spacer()
            Text(session.displayTime).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundStyle(PTColor.textPrimary)
            StatusBadge(label: meta.label, tone: meta.tone)
        }
        .padding(.horizontal, PTSpacing.md)
        .padding(.vertical, 12)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(session.name)，\(session.displayDate)，\(session.displayTime)，\(meta.label)")
    }

    private var typeBackground: Color {
        switch session.type {
        case "RACE": return PTColor.danger
        case "Q": return PTColor.purple
        case "SPR", "SQ": return PTColor.coral
        default: return PTColor.primary
        }
    }
}

struct SettingRow: View {
    var icon: String
    var title: String
    var subtitle: String
    var active: Bool = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(active ? .white : PTColor.primary)
                    .frame(width: 36, height: 36)
                    .background(active ? PTColor.primary : Color.white.opacity(0.6),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(PTFont.bodyMedium).foregroundStyle(PTColor.textPrimary)
                    Text(subtitle).font(PTFont.footnote).foregroundStyle(PTColor.textSecondary).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PTColor.textTertiary)
            }
            .padding(.horizontal, PTSpacing.md)
            .padding(.vertical, 12)
            .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(title)，\(subtitle)")
    }
}
