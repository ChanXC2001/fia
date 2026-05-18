import SwiftUI

struct LockScreenPreview: View {
    var race: Race
    var currentLap: Int
    var totalLaps: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("5月3日 周六").font(PTFont.caption).foregroundStyle(.white.opacity(0.7))
            Text("9:41").font(.system(size: 26, weight: .light)).foregroundStyle(.white)
            Spacer().frame(height: 6)
            VStack(alignment: .leading, spacing: 4) {
                LiveBadge()
                Text(race.name).font(PTFont.cardTitle).foregroundStyle(.white)
                Text("LAP \(currentLap)/\(totalLaps)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(8)
            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 200)
        .background(
            Color(hex: 0x1B2430),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .elevation(2)
    }
}

struct DynamicIslandPreview: View {
    var team: Team
    var driver: Driver? = nil
    var currentLap: Int
    var totalLaps: Int

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                LiveBadge()
                Spacer()
                Text("DYNAMIC ISLAND")
                    .font(.system(size: 9, weight: .heavy)).tracking(1)
                    .foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Text("LAP \(currentLap)/\(totalLaps)")
                .font(.system(size: 18, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            DriverAsset(team: team, driver: driver, size: .small)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .center)
        .frame(height: 200)
        .background(
            Color(hex: 0x0A0A0A),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
        .elevation(2)
    }
}

struct AutoStartCard: View {
    @Binding var autoStart: Bool

    var body: some View {
        GlassCard(weight: .thin) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动开始实时活动").font(PTFont.cardTitle).foregroundStyle(PTColor.textPrimary)
                    Text("比赛开始前 10 分钟自动开启,比赛结束后自动收起。")
                        .font(PTFont.footnote).foregroundStyle(PTColor.textSecondary)
                }
                Spacer()
                Toggle("自动开始实时活动", isOn: $autoStart)
                    .labelsHidden()
                    .tint(PTColor.primary)
                    .accessibilityLabel("自动开始实时活动")
                    .accessibilityValue(autoStart ? "开启" : "关闭")
            }
        }
    }
}

struct LiveRaceSupportCard: View {
    @Binding var autoStart: Bool
    var onOpenRace: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                Image(systemName: "iphone.radiowaves.left.and.right")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 36, height: 36)
                    .background(PTColor.primarySoft.opacity(0.72), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text("系统体验")
                        .font(PTFont.cardTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("Live Activity、赛站详情和回放入口保留在辅助区，比赛中优先展示排名与事件。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()
                .overlay(PTColor.line.opacity(0.20))

            Toggle(isOn: $autoStart) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自动开始实时活动")
                        .font(PTFont.footnoteMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("比赛开始前 10 分钟自动开启，比赛结束后自动收起。")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                }
            }
            .tint(PTColor.primary)
            .accessibilityLabel("自动开始实时活动")
            .accessibilityValue(autoStart ? "开启" : "关闭")

            Button(action: onOpenRace) {
                HStack(spacing: PTSpacing.xs) {
                    Image(systemName: "flag.checkered")
                        .font(.system(size: 13, weight: .bold))
                    Text("查看赛站详情")
                        .font(PTFont.footnoteMedium)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(PTColor.textPrimary)
                .padding(.horizontal, PTSpacing.sm)
                .padding(.vertical, 11)
                .background(PTColor.controlFill.opacity(0.68), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            }
            .buttonStyle(.pressable)
        }
        .padding(PTSpacing.md)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
    }
}
