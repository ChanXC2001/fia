import SwiftUI

/// Tab 5 · Profile — native settings-style preferences and favorite context.
struct ProfileScreen: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openDestination) private var openDestination
    @Environment(\.openTab) private var openTab

    @State private var raceReminder = true
    @State private var liveActivityPreview = true
    @State private var showSeasonPicker = false
    @State private var picksStore = PicksLocalStore()
    @State private var ratingsStore = PostRaceRatingLocalStore()

    var body: some View {
        ScrollAwareScreen(tab: .profile) {
            VStack(spacing: PTSpacing.xl) {
                ProfileIdentityHeader(
                    user: store.snapshot.user,
                    season: store.snapshot.season
                )
                .padding(.horizontal, PTSpacing.screenEdge)

                if let driver = store.favoriteDriver, let team = store.favoriteTeam {
                    FavoriteFocusSection(driver: driver, team: team) {
                        openDestination(.driver(driver.id))
                    } onTeamOpen: {
                        openDestination(.team(team.id))
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                // Phase 3C: archive-season selector entry. Hidden when the
                // bundled SQLite archive is unreachable so the row never
                // shows an empty list.
                if !store.availableSeasons.isEmpty {
                    SeasonArchiveSection(
                        currentYear: store.selectedSeason,
                        availableYears: store.availableSeasons.count
                    ) {
                        showSeasonPicker = true
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                }

                ProfilePicksSection(
                    participatedCount: picksStore.participatedRaceCount,
                    latestTitle: latestPredictionTitle,
                    nextRace: store.nextRace,
                    onOpen: openPicks
                )
                .padding(.horizontal, PTSpacing.screenEdge)

                ProfilePostRaceRatingsSection(
                    ratedCount: ratingsStore.ratedRaceCount,
                    latestTitle: latestRatingTitle,
                    onOpen: openLatestRating
                )
                .padding(.horizontal, PTSpacing.screenEdge)

                PreferenceListSection(
                    nextRace: store.nextRace,
                    favoriteDriver: store.favoriteDriver,
                    favoriteTeam: store.favoriteTeam,
                    raceReminder: $raceReminder,
                    liveActivityPreview: $liveActivityPreview,
                    openWidgets: { openTab(.widgets) },
                    openSchedule: { openTab(.schedule) },
                    openStandings: { openTab(.standings) }
                )
                .padding(.horizontal, PTSpacing.screenEdge)

                AppInfoSection(source: store.snapshot.source)
                    .padding(.horizontal, PTSpacing.screenEdge)
            }
        }
        .sheet(isPresented: $showSeasonPicker) {
            SeasonPickerSheet()
                .environment(store)
        }
        .onAppear {
            picksStore.reload()
            ratingsStore.reload()
        }
    }

    private var latestPredictionTitle: String {
        guard let latest = picksStore.latestPrediction else { return "暂无提交" }
        return store.repository.findRace(latest.raceId)?.name ?? "最近预测"
    }

    private func openPicks() {
        guard let race = store.nextRace else {
            openDestination(.featurePlaceholder(.predictions))
            return
        }
        openDestination(.picksPrediction(year: store.selectedSeason, raceId: race.id))
    }

    private var latestRatingTitle: String {
        guard let latest = ratingsStore.latestRating else { return "暂无提交" }
        let repository: PitlineRepositoryProtocol = latest.seasonYear == store.snapshot.season.year
            ? store.repository
            : LocalRepository(targetYear: latest.seasonYear)
        return repository.findRace(latest.raceId)?.name ?? "最近评分"
    }

    private func openLatestRating() {
        guard let latest = ratingsStore.latestRating else {
            openDestination(.featurePlaceholder(.postRaceRatings))
            return
        }
        openDestination(.postRaceRating(year: latest.seasonYear, raceId: latest.raceId))
    }
}

private struct SeasonArchiveSection: View {
    var currentYear: Int
    var availableYears: Int
    var onOpen: () -> Void

    var body: some View {
        DetailSectionCard(title: "归档赛季", meta: "本地档案") {
            ProfileActionRow(
                systemImage: "books.vertical.fill",
                title: "切换归档赛季",
                    subtitle: "当前 \(PitlineDisplayLocalizer.year(currentYear)) · 共 \(availableYears) 个赛季可用",
                trailing: "选择",
                action: onOpen
            )
        }
    }
}

private struct ProfilePicksSection: View {
    var participatedCount: Int
    var latestTitle: String
    var nextRace: Race?
    var onOpen: () -> Void

    var body: some View {
        DetailSectionCard(title: "我的预测", meta: "本地模式") {
            ProfileActionRow(
                systemImage: "checkmark.seal.fill",
                title: "PITLINE Picks",
                subtitle: subtitle,
                trailing: nextRace == nil ? "暂无" : "打开",
                action: onOpen
            )
        }
    }

    private var subtitle: String {
        let base = "本地模式 · 已参与 \(participatedCount) 场 · 最近 \(latestTitle)"
        guard let nextRace else { return base }
        return "\(base) · 下一站 \(nextRace.name)"
    }
}

private struct ProfilePostRaceRatingsSection: View {
    var ratedCount: Int
    var latestTitle: String
    var onOpen: () -> Void

    var body: some View {
        DetailSectionCard(title: "赛后评分", meta: "本地模式") {
            ProfileActionRow(
                systemImage: "star.bubble.fill",
                title: "Fan Review",
                subtitle: "本地模式 · 已评价 \(ratedCount) 场 · 最近 \(latestTitle)",
                trailing: ratedCount == 0 ? "暂无" : "打开",
                action: onOpen
            )
        }
    }
}

private struct ProfileIdentityHeader: View {
    var user: UserPreference
    var season: Season

    var body: some View {
        HStack(alignment: .center, spacing: PTSpacing.md) {
            ZStack {
                Circle()
                    .fill(PTColor.primary)
                    .frame(width: 86, height: 86)
                Image(systemName: "person.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(user.name)
                    .font(PTFont.heroTitle)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(user.handle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                Text(verbatim: "\(PitlineDisplayLocalizer.seasonLabel(season.year)) · 第 \(season.currentRound) 轮")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(user.name)，\(user.handle)，\(PitlineDisplayLocalizer.seasonLabel(season.year))第 \(season.currentRound) 轮"))
    }
}

private struct FavoriteFocusSection: View {
    var driver: Driver
    var team: Team
    var onDriverOpen: () -> Void
    var onTeamOpen: () -> Void

    var body: some View {
        DetailSectionCard(title: "当前关注", meta: "已收藏") {
            VStack(spacing: 0) {
                StoreListRow(
                    title: driver.name,
                    subtitle: "\(team.shortName) · #\(driver.number) · \(driver.nationality)",
                    meta: "车手榜 P\(driver.rank) · \(driver.points) 分",
                    trailingTitle: "查看",
                    action: onDriverOpen
                ) {
                    DriverAsset(team: team, driver: driver, size: .medium)
                }

                Divider().padding(.leading, 70)

                StoreListRow(
                    title: team.name,
                    subtitle: team.displayCountryAndCode,
                    meta: "车队榜 P\(team.rank) · \(team.points) 分",
                    trailingTitle: "车队",
                    action: onTeamOpen
                ) {
                    TeamAsset(team: team, size: .medium)
                }
            }
        }
    }
}

private struct PreferenceListSection: View {
    var nextRace: Race?
    var favoriteDriver: Driver?
    var favoriteTeam: Team?
    @Binding var raceReminder: Bool
    @Binding var liveActivityPreview: Bool
    var openWidgets: () -> Void
    var openSchedule: () -> Void
    var openStandings: () -> Void

    var body: some View {
        DetailSectionCard(title: "偏好与设备", meta: "本机设置") {
            VStack(spacing: 0) {
                ProfileActionRow(
                    systemImage: "square.grid.2x2.fill",
                    title: "小组件",
                    subtitle: "比赛倒计时、车手排名、锁屏模板",
                    trailing: "管理",
                    action: openWidgets
                )

                Divider().padding(.leading, 50)

                ProfileActionRow(
                    systemImage: "trophy.fill",
                    title: "榜单关注",
                    subtitle: favoriteSummary,
                    trailing: "查看",
                    action: openStandings
                )

                Divider().padding(.leading, 50)

                ProfileToggleRow(
                    systemImage: "bell.fill",
                    title: "赛程提醒",
                    subtitle: nextRaceSummary,
                    isOn: $raceReminder
                )

                Divider().padding(.leading, 50)

                ProfileToggleRow(
                    systemImage: "waveform.path.ecg",
                    title: "实时活动预览",
                    subtitle: "比赛中圈数、领跑者与差距视图",
                    isOn: $liveActivityPreview
                )

                Divider().padding(.leading, 50)

                ProfileActionRow(
                    systemImage: "calendar",
                    title: "赛季赛程",
                    subtitle: "查看下一站与完整赛历",
                    trailing: "打开",
                    action: openSchedule
                )
            }
        }
    }

    private var favoriteSummary: String {
        if let favoriteDriver, let favoriteTeam {
            return "\(favoriteDriver.name) · \(favoriteTeam.shortName)"
        }
        return "未设置关注对象"
    }

    private var nextRaceSummary: String {
        guard let nextRace else { return "暂无下一站比赛" }
        return "\(nextRace.name) · \(nextRace.displayLocalStart)"
    }
}

private struct ProfileActionRow: View {
    var systemImage: String
    var title: String
    var subtitle: String
    var trailing: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PTSpacing.sm) {
                ProfileIcon(systemImage: systemImage)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: PTSpacing.sm)

                HStack(spacing: 4) {
                    Text(trailing)
                        .font(PTFont.footnoteMedium)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(PTColor.primary)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(title)，\(subtitle)，\(trailing)")
    }
}

private struct ProfileToggleRow: View {
    var systemImage: String
    var title: String
    var subtitle: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            ProfileIcon(systemImage: systemImage)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
            }
            .accessibilityHidden(true)

            Spacer(minLength: PTSpacing.sm)

            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(PTColor.primary)
                .accessibilityLabel("\(title)，\(subtitle)")
                .accessibilityValue(isOn ? "开启" : "关闭")
        }
        .padding(.vertical, 12)
    }
}

private struct ProfileIcon: View {
    var systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(PTColor.primary)
            .frame(width: 38, height: 38)
            .background(PTColor.controlFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct AppInfoSection: View {
    var source: DataSource

    var body: some View {
        DetailSectionCard(title: "关于 PITLINE") {
            VStack(spacing: 0) {
                DetailInfoRow(
                    systemImage: "checkmark.seal.fill",
                    title: "本地数据快照",
                    subtitle: source.label,
                    trailing: source.updatedAt
                )

                Divider().padding(.leading, 50)

                DetailInfoRow(
                    systemImage: "info.circle.fill",
                    title: "非官方说明",
                    subtitle: "PITLINE 是独立赛车赛事伴侣 App，不隶属于 Formula One 相关公司、任何车队或车手。"
                )
            }
        }
    }
}

#Preview("Profile") {
    ProfileScreen()
        .environment(AppStore())
}
