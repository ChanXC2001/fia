import SwiftUI

struct PicksPredictionScreen: View {
    @Environment(AppStore.self) private var store

    var raceId: String
    var seasonYear: Int? = nil

    @State private var picksStore = PicksLocalStore()
    @State private var data: PicksPredictionData?
    @State private var loadedKey: String?
    @State private var didLoad = false
    @State private var selectedKind: PicksSessionKind?
    @State private var draftSelections: [PicksSessionKind: PicksSessionSelection] = [:]
    @State private var pickingSlot: PicksPodiumSlot?
    @State private var showInlineReference = false
    @State private var now = Date()

    private var loadKey: String {
        "\(raceId)|season=\(seasonYear ?? store.selectedSeason)"
    }

    var body: some View {
        Group {
            if loadedKey == loadKey, let data {
                content(data)
            } else {
                EmptyStateView(
                    title: loadedKey == loadKey && didLoad ? "预测赛站不存在" : "正在加载 PITLINE Picks",
                    message: loadedKey == loadKey && didLoad
                        ? "当前本地数据快照中没有找到这个赛站。"
                        : "正在读取本地赛季档案、车手榜与赛段时间。"
                )
                .padding()
                .pitlineBackground()
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(PTColor.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: loadKey) {
            loadData(for: loadKey)
        }
        .task {
            await runClock()
        }
        .onAppear {
            picksStore.reload()
            if let data {
                syncDraftSelections(data: data)
            }
        }
    }

    @ViewBuilder
    private func content(_ data: PicksPredictionData) -> some View {
        let selectedContext = currentContext(in: data)
        let selectedSelection = selectedKind.map { draftSelections[$0, default: .empty] } ?? .empty
        let racePrediction = picksStore.prediction(seasonYear: data.seasonYear, raceId: data.race.id)
        let submittedSession = selectedKind.flatMap { racePrediction?.prediction(for: $0) }

        ScrollView {
            VStack(spacing: PTSpacing.md) {
                PicksRaceContextHeader(
                    race: data.race,
                    selectedContext: selectedContext,
                    now: now
                )

                VStack(alignment: .leading, spacing: PTSpacing.xs) {
                    Text("我的赛前预测")
                        .font(PTFont.sectionTitle)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("开赛前 5 分钟锁定，可在锁定前修改。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if data.sessions.isEmpty {
                    PicksUnavailableCard()
                } else if let selectedContext {
                    PicksSessionSelector(
                        sessions: data.sessions,
                        selection: $selectedKind,
                        prediction: racePrediction,
                        now: now
                    )

                    PicksSessionCompletionStrip(
                        sessions: data.sessions,
                        prediction: racePrediction,
                        draftSelections: draftSelections,
                        selectedKind: selectedKind,
                        now: now
                    )

                    PicksPodiumEditorCard(
                        selection: selectedSelection,
                        drivers: data.drivers,
                        isLocked: selectedContext.isLocked(now: now),
                        onPick: { slot in pickingSlot = slot },
                        onClear: { slot in clearDriver(for: slot, kind: selectedContext.kind) }
                    )

                    VStack(spacing: PTSpacing.sm) {
                        if hasUnsavedChanges(selection: selectedSelection, submittedSession: submittedSession),
                           submittedSession != nil,
                           !selectedContext.isLocked(now: now) {
                            PicksDraftChangeNotice()
                        }

                        Button(action: saveCurrentSelection) {
                            HStack(spacing: PTSpacing.xs) {
                                Image(systemName: selectedContext.isLocked(now: now) ? "lock.fill" : "checkmark.seal.fill")
                                Text(saveButtonTitle(
                                    selection: selectedSelection,
                                    context: selectedContext,
                                    submittedSession: submittedSession
                                ))
                            }
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(canSave(
                                selection: selectedSelection,
                                context: selectedContext,
                                submittedSession: submittedSession
                            ) ? .white : PTColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 52)
                            .background(
                                canSave(
                                    selection: selectedSelection,
                                    context: selectedContext,
                                    submittedSession: submittedSession
                                )
                                    ? PTColor.primary
                                    : PTColor.controlFill,
                                in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                            )
                        }
                        .buttonStyle(.pressable)
                        .disabled(!canSave(
                            selection: selectedSelection,
                            context: selectedContext,
                            submittedSession: submittedSession
                        ))
                        .accessibilityHint(validationMessage(selection: selectedSelection, context: selectedContext))

                        if let submittedSession {
                            PicksSubmittedResultStack(
                                context: selectedContext,
                                prediction: submittedSession,
                                drivers: data.drivers,
                                communityRows: data.communityPlaceholder,
                                isLocked: selectedContext.isLocked(now: now)
                            )
                            .padding(.top, PTSpacing.xs)
                        }

                        Button {
                            withAnimation(Motion.spring) {
                                showInlineReference.toggle()
                            }
                        } label: {
                            Label(showInlineReference ? "收起参考数据" : "查看参考数据", systemImage: "chart.bar.xaxis")
                                .font(PTFont.bodyMedium)
                                .foregroundStyle(PTColor.primary)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                                .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                                        .strokeBorder(PTColor.primary.opacity(0.16), lineWidth: 0.8)
                                )
                        }
                        .buttonStyle(.pressable)

                        if showInlineReference {
                            PicksReferenceInlinePanel(data: data)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                    }
                }
            }
            .padding(.horizontal, PTSpacing.screenEdge)
            .padding(.top, PTSpacing.md)
            .padding(.bottom, PTSpacing.safeBottom + PTSpacing.xl)
        }
        .pitlineBackground()
        .scrollIndicators(.hidden)
        .sheet(item: $pickingSlot) { slot in
            if let selectedKind {
                PicksDriverPickerSheet(
                    slot: slot,
                    drivers: data.drivers,
                    selectedDriverId: draftSelections[selectedKind, default: .empty].driverId(for: slot),
                    unavailableDriverIds: unavailableDriverIds(for: slot, kind: selectedKind),
                    onSelect: { driverId in
                        setDriver(driverId, for: slot, kind: selectedKind)
                    }
                )
            }
        }
    }

    private func makeRepository() -> PitlineRepositoryProtocol {
        guard let seasonYear, seasonYear != store.snapshot.season.year else {
            return store.repository
        }
        return LocalRepository(targetYear: seasonYear)
    }

    @MainActor
    private func loadData(for key: String) {
        didLoad = false
        let repository = makeRepository()
        guard let race = repository.findRace(raceId) else {
            data = nil
            loadedKey = key
            didLoad = true
            return
        }

        let newData = PicksPredictionData.make(
            race: race,
            snapshot: repository.snapshot(),
            repository: repository
        )
        data = newData
        loadedKey = key
        didLoad = true
        syncDraftSelections(data: newData)
    }

    @MainActor
    private func syncDraftSelections(data: PicksPredictionData) {
        picksStore.reload()
        for context in data.sessions {
            draftSelections[context.kind] = picksStore.selection(
                seasonYear: data.seasonYear,
                raceId: data.race.id,
                kind: context.kind
            )
        }
        if selectedKind == nil || !data.sessions.contains(where: { $0.kind == selectedKind }) {
            selectedKind = data.sessions.first { !$0.isLocked(now: now) }?.kind ?? data.sessions.first?.kind
        }
    }

    private func currentContext(in data: PicksPredictionData) -> PicksSessionContext? {
        guard let selectedKind else { return data.sessions.first }
        return data.sessions.first { $0.kind == selectedKind } ?? data.sessions.first
    }

    private func unavailableDriverIds(for slot: PicksPodiumSlot, kind: PicksSessionKind) -> Set<String> {
        let selection = draftSelections[kind, default: .empty]
        let current = selection.driverId(for: slot)
        return Set(selection.selectedDriverIds.filter { $0 != current })
    }

    private func setDriver(_ driverId: String, for slot: PicksPodiumSlot, kind: PicksSessionKind) {
        var selection = draftSelections[kind, default: .empty]
        selection.setDriverId(driverId, for: slot)
        draftSelections[kind] = selection
        pickingSlot = nil
    }

    private func clearDriver(for slot: PicksPodiumSlot, kind: PicksSessionKind) {
        guard let context = data?.sessions.first(where: { $0.kind == kind }),
              !context.isLocked(now: now) else { return }
        var selection = draftSelections[kind, default: .empty]
        selection.setDriverId(nil, for: slot)
        withAnimation(Motion.spring) {
            draftSelections[kind] = selection
        }
    }

    private func hasUnsavedChanges(
        selection: PicksSessionSelection,
        submittedSession: PicksSessionPrediction?
    ) -> Bool {
        guard let submittedSession else { return selection.selectedCount > 0 }
        return selection != submittedSession.selection
    }

    private func canSave(
        selection: PicksSessionSelection,
        context: PicksSessionContext,
        submittedSession: PicksSessionPrediction?
    ) -> Bool {
        picksStore.canSaveSelection(selection, lockDate: context.lockDate, now: now)
            && hasUnsavedChanges(selection: selection, submittedSession: submittedSession)
    }

    private func saveButtonTitle(
        selection: PicksSessionSelection,
        context: PicksSessionContext,
        submittedSession: PicksSessionPrediction?
    ) -> String {
        if context.isLocked(now: now) { return "已锁定" }
        if selection.hasDuplicateDrivers { return "同一车手不可重复" }
        if !selection.isComplete { return "选择完整 Top 3 后保存" }
        if submittedSession != nil {
            return hasUnsavedChanges(selection: selection, submittedSession: submittedSession) ? "保存修改" : "预测已保存"
        }
        return "保存预测"
    }

    private func validationMessage(selection: PicksSessionSelection, context: PicksSessionContext) -> String {
        if context.isLocked(now: now) { return "\(context.kind.label) 已锁定，不能继续修改。" }
        if selection.hasDuplicateDrivers { return "同一个 Session 内，同一车手不能重复选择。" }
        if !selection.isComplete { return "请选择 P1、P2、P3 三个位置。" }
        return "本机保存，锁定前可继续修改。"
    }

    private func saveCurrentSelection() {
        guard let data,
              let selectedKind,
              let context = currentContext(in: data),
              !context.isLocked(now: now) else { return }
        let selection = draftSelections[selectedKind, default: .empty]
        guard picksStore.saveSelection(
            selection,
            seasonYear: data.seasonYear,
            raceId: data.race.id,
            kind: selectedKind,
            lockDate: context.lockDate,
            now: now
        ) else { return }
        withAnimation(Motion.spring) {
            picksStore.reload()
            showInlineReference = false
        }
    }

    private func runClock() async {
        while !Task.isCancelled {
            await MainActor.run { now = Date() }
            try? await Task.sleep(nanoseconds: 30_000_000_000)
        }
    }
}

private struct PicksRaceContextHeader: View {
    var race: Race
    var selectedContext: PicksSessionContext?
    var now: Date

    var body: some View {
        HStack(alignment: .top, spacing: PTSpacing.md) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(PTColor.danger)
                    Text(race.englishName.isEmpty ? race.name : race.englishName)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.74)
                }

                Text("Round \(race.round) · \(race.dateRange)")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: PTSpacing.sm)

            VStack(spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: lockIcon)
                    Text(lockCaption)
                }
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)

                Text(lockValue)
                    .font(PTFont.bodyMedium.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .padding(.horizontal, PTSpacing.sm)
            .padding(.vertical, PTSpacing.xs)
            .frame(minWidth: 92)
            .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                    .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
            )
            .elevation(1)
        }
        .padding(.top, PTSpacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(race.name)，第 \(race.round) 站，\(selectedContext?.lockStatusLabel(now: now) ?? "待选择赛段")")
    }

    private var lockStatus: String {
        selectedContext?.lockStatusLabel(now: now) ?? "待选择"
    }

    private var lockCaption: String {
        lockStatus == "已锁定" ? "已锁定" : "距锁定"
    }

    private var lockIcon: String {
        lockStatus == "已锁定" ? "lock.fill" : "lock.clock"
    }

    private var lockValue: String {
        lockStatus.replacingOccurrences(of: "距锁定 ", with: "")
    }
}

private struct PicksSessionSelector: View {
    var sessions: [PicksSessionContext]
    @Binding var selection: PicksSessionKind?
    var prediction: PicksPrediction?
    var now: Date
    @Namespace private var selectorNamespace

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(sessions) { session in
                    let isSelected = selection == session.kind
                    let isSubmitted = prediction?.prediction(for: session.kind) != nil
                    PicksLiquidSessionChip(
                        title: session.kind.label,
                        isSelected: isSelected,
                        isSubmitted: isSubmitted,
                        namespace: selectorNamespace
                    ) {
                        guard !isSelected else { return }
                        withAnimation(Motion.spring) {
                            selection = session.kind
                        }
                    }
                    .accessibilityLabel("\(session.kind.label)，\(isSubmitted ? "预测已提交" : session.lockStatusLabel(now: now))")
                    .accessibilityHint(isSelected ? "当前已选中" : "切换预测赛段")
                }
            }
            .padding(5)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity)
        .clipShape(Capsule())
        .picksLiquidSelectorTrackSurface()
    }
}

private struct PicksLiquidSessionChip: View {
    var title: String
    var isSelected: Bool
    var isSubmitted: Bool
    var namespace: Namespace.ID
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Capsule()
                    .fill(Color.white.opacity(0.001))
                    .frame(height: 42)

                if isSelected {
                    PicksLiquidSelectionCapsule()
                        .matchedGeometryEffect(id: "picksSessionSelection", in: namespace)
                        .offset(y: -1)
                }

                HStack(spacing: 6) {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 14, weight: .bold))
                    } else if isSubmitted {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(PTColor.primary.opacity(0.72))
                    }

                    Text(title)
                        .font(PTFont.footnoteMedium)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundStyle(isSelected ? .white : PTColor.textPrimary)
                .padding(.horizontal, 14)
                .frame(minWidth: 76)
                .frame(height: 42)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct PicksSessionCompletionStrip: View {
    var sessions: [PicksSessionContext]
    var prediction: PicksPrediction?
    var draftSelections: [PicksSessionKind: PicksSessionSelection]
    var selectedKind: PicksSessionKind?
    var now: Date

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 7) {
                ForEach(sessions) { session in
                    let state = state(for: session)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(state.tint)
                            .frame(width: 7, height: 7)
                        Text(session.kind.shortLabel)
                        Text(state.label)
                            .foregroundStyle(state.tint)
                    }
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(session.kind == selectedKind ? PTColor.textPrimary : PTColor.textSecondary)
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(
                        (session.kind == selectedKind ? PTColor.primarySoft.opacity(0.54) : PTColor.controlFill.opacity(0.42)),
                        in: Capsule()
                    )
                }
            }
        }
        .scrollIndicators(.hidden)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("赛段预测完成状态")
    }

    private func state(for session: PicksSessionContext) -> (label: String, tint: Color) {
        if prediction?.prediction(for: session.kind) != nil {
            return ("已提交", PTColor.success)
        }
        if session.isLocked(now: now) {
            return ("已锁定", PTColor.textTertiary)
        }
        let count = draftSelections[session.kind, default: .empty].selectedCount
        if count == 3 {
            return ("待保存", PTColor.warning)
        }
        return ("\(count)/3", PTColor.primary)
    }
}

private struct PicksLiquidSelectionCapsule: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(PTColor.primary)
            .frame(height: 42)
            .picksLiquidSelectionSurface()
            .shadow(color: PTColor.primary.opacity(0.20), radius: 14, x: 0, y: 8)
            .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 3)
    }
}

private extension View {
    @ViewBuilder
    func picksLiquidSelectorTrackSurface() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(PTColor.primary.opacity(0.055)),
                    in: .rect(cornerRadius: 28)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.55), lineWidth: 0.7)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.075), radius: 18, x: 0, y: 9)
                .shadow(color: PTColor.primary.opacity(0.08), radius: 10, x: 0, y: 3)
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .background(PTColor.controlFill.opacity(0.42), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(.white.opacity(0.52), lineWidth: 0.7)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.045), radius: 12, x: 0, y: 5)
        }
    }

    @ViewBuilder
    func picksLiquidSelectionSurface() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(PTColor.primary.opacity(0.34))
                        .interactive(),
                    in: .rect(cornerRadius: 22)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.48), lineWidth: 0.8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
                )
        } else {
            self
                .background(PTColor.primary, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.42), lineWidth: 0.8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
                )
        }
    }
}

private struct PicksDraftChangeNotice: View {
    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            Image(systemName: "pencil.circle.fill")
                .foregroundStyle(PTColor.warning)
            Text("当前选择有未保存修改")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, PTSpacing.sm)
        .frame(minHeight: 34)
        .background(PTColor.warning.opacity(0.10), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct PicksSubmittedBanner: View {
    var context: PicksSessionContext
    var prediction: PicksSessionPrediction
    var isLocked: Bool

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: isLocked ? "lock.fill" : "checkmark.circle.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isLocked ? PTColor.warning : PTColor.success)
                .frame(width: 38, height: 38)
                .background((isLocked ? PTColor.warning : PTColor.success).opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("预测已提交")
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(isLocked ? "\(context.kind.label) 已锁定，等待结果。" : "可在锁定前继续修改。")
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
            }

            Spacer(minLength: PTSpacing.sm)

            Text(Self.timeLabel(prediction.updatedAt))
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textTertiary)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background, stroke: PTColor.success.opacity(0.16))
        .accessibilityElement(children: .combine)
    }

    private static func timeLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_Hans_CN")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "MM/dd HH:mm"
        return formatter.string(from: date)
    }
}

private struct PicksPodiumEditorCard: View {
    var selection: PicksSessionSelection
    var drivers: [PicksDriverChoice]
    var isLocked: Bool
    var onPick: (PicksPodiumSlot) -> Void
    var onClear: (PicksPodiumSlot) -> Void

    var body: some View {
        VStack(spacing: PTSpacing.sm) {
            ForEach(PicksPodiumSlot.allCases) { slot in
                let driver = selection.driverId(for: slot).flatMap(driverChoice)
                PicksPodiumSlotRow(
                    slot: slot,
                    driver: driver,
                    isLocked: isLocked,
                    onPick: { onPick(slot) },
                    onClear: { onClear(slot) }
                )
            }
        }
    }

    private func driverChoice(_ driverId: String) -> PicksDriverChoice? {
        drivers.first { $0.driver.id == driverId }
    }
}

private struct PicksPodiumSlotRow: View {
    var slot: PicksPodiumSlot
    var driver: PicksDriverChoice?
    var isLocked: Bool
    var onPick: () -> Void
    var onClear: () -> Void

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Text(slot.label)
                .font(PTFont.cardTitle)
                .foregroundStyle(slotColor)
                .frame(width: 42, height: 42)
                .background(slotColor.opacity(0.13), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))

            if let driver {
                PicksDriverAvatar(choice: driver, size: .medium)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: PTSpacing.xs) {
                        Text(driver.driver.name)
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .layoutPriority(1)

                        Spacer(minLength: 0)

                        Text("#\(driver.driver.number)")
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)

                        Text(PicksNationalityFlag.emoji(for: driver.driver.nationality))
                            .font(PTFont.caption)
                    }

                    Text(driver.teamName)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)

                    HStack(spacing: PTSpacing.xs) {
                        PicksMiniStatPill(text: "积分 \(driver.driver.points)")
                        PicksMiniStatPill(text: "排名 \(driver.driver.rank)")
                    }
                }
            } else {
                PicksEmptyPodiumSlotVisual(slotColor: slotColor, isLocked: isLocked)
                    .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            }

            Spacer(minLength: PTSpacing.sm)

            if driver != nil && !isLocked {
                Button(action: onClear) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(PTColor.textTertiary.opacity(0.72))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空 \(slot.label)")
            } else if !isLocked {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(PTColor.textTertiary.opacity(0.62))
            }

            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(slotColor)
                .frame(width: 4)
                .padding(.vertical, 8)
        }
        .padding(PTSpacing.sm)
        .frame(minHeight: 100)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.cardStroke, lineWidth: 0.7)
        )
        .elevation(1)
        .contentShape(RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .onTapGesture {
            guard !isLocked else { return }
            onPick()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(slot.label)，\(driver?.driver.name ?? "未选择")")
        .accessibilityHint(isLocked ? "已锁定，不能修改" : driver == nil ? "点按选择车手" : "点按更换车手")
    }

    private var slotColor: Color {
        switch slot {
        case .p1: return PTColor.amber
        case .p2: return PTColor.primary
        case .p3: return PTColor.coral
        }
    }
}

private struct PicksEmptyPodiumSlotVisual: View {
    var slotColor: Color
    var isLocked: Bool

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            ZStack {
                Circle()
                    .fill(slotColor.opacity(0.10))
                Image(systemName: isLocked ? "lock.fill" : "person.crop.circle.badge.plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(slotColor.opacity(isLocked ? 0.34 : 0.72))
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(slotColor.opacity(0.18))
                    .frame(width: 112, height: 10)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(PTColor.controlFill.opacity(0.72))
                    .frame(width: 150, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct PicksMiniStatPill: View {
    var text: String

    var body: some View {
        Text(text)
            .font(PTFont.caption.monospacedDigit())
            .foregroundStyle(PTColor.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(PTColor.controlFill.opacity(0.52), in: Capsule())
            .lineLimit(1)
    }
}

private struct PicksSubmittedResultStack: View {
    var context: PicksSessionContext
    var prediction: PicksSessionPrediction
    var drivers: [PicksDriverChoice]
    var communityRows: [PicksCommunityPlaceholderRow]
    var isLocked: Bool

    var body: some View {
        VStack(spacing: PTSpacing.md) {
            VStack(spacing: PTSpacing.sm) {
                Image(systemName: isLocked ? "lock.fill" : "checkmark")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 62, height: 62)
                    .background(isLocked ? PTColor.warning : PTColor.success, in: Circle())
                    .shadow(color: (isLocked ? PTColor.warning : PTColor.success).opacity(0.22), radius: 12, y: 6)

                Text("预测已提交")
                    .font(PTFont.sectionTitle)
                    .foregroundStyle(PTColor.textPrimary)

                Text(isLocked ? "\(context.kind.label) 已锁定，等待结果。" : "可在锁定前继续修改")
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, PTSpacing.sm)

            PicksSubmittedPredictionCard(
                prediction: prediction,
                drivers: drivers
            )

            PicksCommunityPlaceholderCard(rows: communityRows)

            PicksFutureTeaserCard()
        }
        .accessibilityElement(children: .contain)
    }
}

private struct PicksSubmittedPredictionCard: View {
    var prediction: PicksSessionPrediction
    var drivers: [PicksDriverChoice]

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            Text("你的预测")
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)

            VStack(spacing: PTSpacing.sm) {
                ForEach(PicksPodiumSlot.allCases) { slot in
                    PicksSubmittedPredictionRow(
                        slot: slot,
                        driver: prediction.selection.driverId(for: slot).flatMap(driverChoice)
                    )
                }
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }

    private func driverChoice(_ driverId: String) -> PicksDriverChoice? {
        drivers.first { $0.driver.id == driverId }
    }
}

private struct PicksSubmittedPredictionRow: View {
    var slot: PicksPodiumSlot
    var driver: PicksDriverChoice?

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Text(slot.label)
                .font(PTFont.bodyMedium.monospacedDigit())
                .foregroundStyle(slotColor)
                .frame(width: 38, height: 38)
                .background(slotColor.opacity(0.16), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))

            if let driver {
                PicksDriverAvatar(choice: driver, size: .small)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: PTSpacing.xs) {
                        Text(driver.driver.name)
                            .font(PTFont.bodyMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                        Text("#\(driver.driver.number)")
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)
                        Text(PicksNationalityFlag.emoji(for: driver.driver.nationality))
                            .font(PTFont.caption)
                    }
                    Text(driver.teamName)
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .lineLimit(1)
                }
            } else {
                Text("未选择")
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var slotColor: Color {
        switch slot {
        case .p1: return PTColor.amber
        case .p2: return PTColor.textTertiary
        case .p3: return PTColor.coral
        }
    }
}

private struct PicksReferenceInlinePanel: View {
    var data: PicksPredictionData

    var body: some View {
        VStack(spacing: PTSpacing.md) {
            HStack {
                Text("预测参考")
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                Spacer()
                Text("本地数据")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
            }

            PicksReferenceCard(title: "近三站正赛领奖台", meta: data.recentRacePodiums.isEmpty ? "暂无" : "本地归档") {
                if data.recentRacePodiums.isEmpty {
                    Text("当前本地档案没有可展示的近三站正赛领奖台。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(data.recentRacePodiums) { row in
                        PicksPodiumReferenceLine(
                            title: row.title,
                            meta: row.meta,
                            podium: row.podium
                        )
                    }
                }
            }

            PicksReferenceCard(title: "同一赛道过去三年领奖台", meta: data.circuitReference.isEmpty ? "暂无" : "本地归档") {
                if data.circuitReference.isEmpty {
                    Text("当前本地档案没有可展示的同赛道历史记录。")
                        .font(PTFont.footnote)
                        .foregroundStyle(PTColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(data.circuitReference) { row in
                        PicksPodiumReferenceLine(
                            title: row.year,
                            meta: row.raceName,
                            podium: row.podium
                        )
                    }
                }
            }

            HStack(alignment: .top, spacing: PTSpacing.sm) {
                PicksCompactReferenceCard(
                    title: "车手积分榜 Top 5",
                    rows: data.driverReference.map {
                        PicksCompactReferenceRow(
                            rank: $0.driver.rank,
                            logo: .driver(PicksDriverChoice(driver: $0.driver, team: $0.team)),
                            title: $0.driver.name,
                            value: $0.driver.points
                        )
                    }
                )
                PicksCompactReferenceCard(
                    title: "车队积分榜 Top 5",
                    rows: data.teamReference.map {
                        PicksCompactReferenceRow(
                            rank: $0.team.rank,
                            logo: .team($0.team),
                            title: $0.team.shortName,
                            value: $0.team.points
                        )
                    }
                )
            }

            PicksRecentStatusStrip(rows: data.driverReference)
        }
        .padding(PTSpacing.md)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.12), lineWidth: 0.8)
        )
        .elevation(1)
    }
}

private struct PicksReferenceChip: View {
    var text: String
    var tint: Color

    var body: some View {
        Text(text)
            .font(PTFont.caption.monospacedDigit())
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
    }
}

private struct PicksPodiumReferenceLine: View {
    var title: String
    var meta: String
    var podium: [PicksReferencePodiumEntry]

    var body: some View {
        HStack(spacing: PTSpacing.xs) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                Text(meta)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                    .lineLimit(1)
            }
            .frame(width: 116, alignment: .leading)

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                ForEach(podium) { entry in
                    PicksPodiumReferenceChip(entry: entry)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)，\(podium.map { "\($0.slot.label) \($0.driverCode)" }.joined(separator: "，"))")
    }
}

private struct PicksPodiumReferenceChip: View {
    var entry: PicksReferencePodiumEntry

    var body: some View {
        HStack(spacing: 3) {
            Text(entry.slot.label)
                .foregroundStyle(slotColor)
            Text(entry.driverCode)
                .foregroundStyle(PTColor.textPrimary)
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.72)
        .frame(width: 56, height: 30)
        .background(PTColor.controlFill.opacity(0.56), in: RoundedRectangle(cornerRadius: PTRadius.small, style: .continuous))
    }

    private var slotColor: Color {
        switch entry.slot {
        case .p1: return PTColor.amber
        case .p2: return PTColor.primary
        case .p3: return PTColor.coral
        }
    }
}

private struct PicksCompactReferenceRow: Identifiable {
    var id: Int { rank }
    var rank: Int
    var logo: PicksCompactReferenceLogo
    var title: String
    var value: Int

    var valueLabel: String { "\(value)" }
}

private enum PicksCompactReferenceLogo {
    case driver(PicksDriverChoice)
    case team(Team)
}

private struct PicksCompactReferenceCard: View {
    var title: String
    var rows: [PicksCompactReferenceRow]

    private var maxValue: CGFloat {
        CGFloat(max(1, rows.map(\.value).max() ?? 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            Text(title)
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            VStack(spacing: 7) {
                ForEach(rows) { row in
                    HStack(alignment: .center, spacing: PTSpacing.xs) {
                        Text("\(row.rank)")
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)
                            .frame(width: 12, alignment: .leading)
                        PicksCompactReferenceLogoView(logo: row.logo)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: PTSpacing.xs) {
                                Text(row.title)
                                    .font(PTFont.caption)
                                    .foregroundStyle(PTColor.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.62)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                Text(row.valueLabel)
                                    .font(PTFont.caption.monospacedDigit())
                                    .foregroundStyle(PTColor.textSecondary)
                                    .frame(width: 26, alignment: .trailing)
                            }

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(PTColor.controlFill.opacity(0.7))
                                    Capsule()
                                        .fill(PTColor.primary)
                                        .frame(width: max(8, min(proxy.size.width, CGFloat(row.value) / maxValue * proxy.size.width)))
                                }
                            }
                            .frame(height: 4)
                        }
                    }
                }
            }
        }
        .padding(PTSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(PTColor.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
    }
}

private struct PicksCompactReferenceLogoView: View {
    var logo: PicksCompactReferenceLogo

    var body: some View {
        Group {
            switch logo {
            case .driver(let choice):
                PicksDriverAvatar(choice: choice, size: .tiny)
            case .team(let team):
                TeamAsset(team: team, size: .xSmall)
            }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

private struct PicksRecentStatusStrip: View {
    var rows: [PicksDriverReferenceRow]

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            Text("近期状态")
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)

            ScrollView(.horizontal) {
                HStack(spacing: PTSpacing.sm) {
                    ForEach(rows) { row in
                        VStack(spacing: 6) {
                            PicksDriverAvatar(choice: PicksDriverChoice(driver: row.driver, team: row.team), size: .small)
                            Text(row.driver.code)
                                .font(PTFont.caption.monospacedDigit())
                                .foregroundStyle(PTColor.textPrimary)
                            HStack(spacing: 3) {
                                ForEach(Array(row.driver.recent.prefix(3).enumerated()), id: \.offset) { _, value in
                                    Text(value)
                                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                                        .foregroundStyle(value.uppercased().hasPrefix("P1") ? PTColor.success : PTColor.textSecondary)
                                        .frame(width: 18, height: 18)
                                        .background(PTColor.controlFill.opacity(0.52), in: Circle())
                                }
                            }
                        }
                        .frame(width: 58)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(PTSpacing.sm)
        .background(PTColor.surface.opacity(0.72), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
    }
}

private struct PicksCommunityPlaceholderCard: View {
    var rows: [PicksCommunityPlaceholderRow]

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text("大家的选择")
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                Spacer()
                Text("示例样本 · 非实时")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PTColor.primarySoft.opacity(0.72), in: Capsule())
            }

            HStack {
                Text("Top3 入选率")
                    .font(PTFont.footnoteMedium)
                    .foregroundStyle(PTColor.textSecondary)
                Spacer()
                Text("演示样本")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PTColor.controlFill.opacity(0.42), in: Capsule())
            }

            VStack(spacing: PTSpacing.sm) {
                ForEach(rows) { row in
                    HStack(spacing: PTSpacing.sm) {
                        Text("\(row.rank)")
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.driverCode)
                                .font(PTFont.footnoteMedium.monospacedDigit())
                                .foregroundStyle(PTColor.textPrimary)
                            Text(row.driverName)
                                .font(PTFont.caption)
                                .foregroundStyle(PTColor.textTertiary)
                                .lineLimit(1)
                        }
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(PTColor.controlFill)
                                Capsule()
                                    .fill(PTColor.primary)
                                    .frame(width: max(8, proxy.size.width * CGFloat(row.top3Rate) / 100))
                            }
                        }
                        .frame(height: 7)
                        Text("\(row.top3Rate)%")
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.textSecondary)
                            .frame(width: 42, alignment: .trailing)
                    }
                }
            }

            Text("以上为本地占位样本，用于展示未来统计形态，不代表真实用户数据。")
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct PicksFutureTeaserCard: View {
    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(PTColor.primary)
                .frame(width: 40, height: 40)
                .background(PTColor.primarySoft.opacity(0.72), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            Text("赛后评分可获得 PITLINE Points，用于解锁主题色与小组件样式。")
                .font(PTFont.footnoteMedium)
                .foregroundStyle(PTColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background, stroke: PTColor.primary.opacity(0.14))
    }
}

private struct PicksUnavailableCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            Label("预测赛段待公布", systemImage: "calendar.badge.exclamationmark")
                .font(PTFont.bodyMedium)
                .foregroundStyle(PTColor.textPrimary)
            Text("当前本地快照没有可预测的排位赛、冲刺赛或正赛时间。")
                .font(PTFont.footnote)
                .foregroundStyle(PTColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct PicksDriverPickerSheet: View {
    var slot: PicksPodiumSlot
    var drivers: [PicksDriverChoice]
    var selectedDriverId: String?
    var unavailableDriverIds: Set<String>
    var onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedTeamFilter = "全部"

    private var filteredDrivers: [PicksDriverChoice] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return drivers.filter { choice in
            let matchesQuery = query.isEmpty
                || choice.driver.name.localizedCaseInsensitiveContains(query)
                || choice.driver.latinName.localizedCaseInsensitiveContains(query)
                || choice.driver.code.localizedCaseInsensitiveContains(query)
                || choice.teamName.localizedCaseInsensitiveContains(query)
            let matchesTeam = selectedTeamFilter == "全部"
                || choice.teamName == selectedTeamFilter
            return matchesQuery && matchesTeam
        }
    }

    private var teamFilters: [String] {
        let teams = Array(Set(drivers.map(\.teamName))).sorted()
        return ["全部"] + teams
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PTSpacing.sm) {
                    TextField("搜索车手", text: $searchText)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .font(PTFont.body)
                        .padding(PTSpacing.sm)
                        .background(PTColor.controlFill.opacity(0.48), in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
                        .padding(.horizontal, PTSpacing.screenEdge)
                        .padding(.top, PTSpacing.sm)

                    ScrollView(.horizontal) {
                        HStack(spacing: PTSpacing.xs) {
                            ForEach(teamFilters, id: \.self) { filter in
                                Button {
                                    withAnimation(Motion.spring) {
                                        selectedTeamFilter = filter
                                    }
                                } label: {
                                    Text(filter)
                                        .font(PTFont.caption)
                                        .foregroundStyle(selectedTeamFilter == filter ? .white : PTColor.textPrimary)
                                        .padding(.horizontal, 12)
                                        .frame(height: 30)
                                        .background(
                                            selectedTeamFilter == filter ? PTColor.primary : PTColor.background,
                                            in: Capsule()
                                        )
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(selectedTeamFilter == filter ? PTColor.primary : PTColor.cardStroke, lineWidth: 0.7)
                                        )
                                }
                                .buttonStyle(.pressable)
                            }
                        }
                        .padding(.horizontal, PTSpacing.screenEdge)
                    }
                    .scrollIndicators(.hidden)

                    LazyVStack(spacing: PTSpacing.sm) {
                        ForEach(filteredDrivers) { choice in
                            let isUnavailable = unavailableDriverIds.contains(choice.driver.id)
                            Button {
                                onSelect(choice.driver.id)
                                dismiss()
                            } label: {
                                PicksDriverPickerRow(
                                    choice: choice,
                                    isSelected: choice.driver.id == selectedDriverId,
                                    isUnavailable: isUnavailable
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(isUnavailable)
                        }
                    }
                    .padding(.horizontal, PTSpacing.screenEdge)
                    .padding(.bottom, PTSpacing.safeBottom)
                }
            }
            .pitlineBackground()
            .navigationTitle("选择车手")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("关闭")
                }
            }
        }
        .presentationDetents([.large])
    }
}

private struct PicksDriverPickerRow: View {
    var choice: PicksDriverChoice
    var isSelected: Bool
    var isUnavailable: Bool

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            PicksDriverAvatar(choice: choice, size: .medium)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: PTSpacing.xs) {
                    Text(choice.driver.name)
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text("#\(choice.driver.number)")
                        .font(PTFont.caption.monospacedDigit())
                        .foregroundStyle(PTColor.textSecondary)
                    Text(PicksNationalityFlag.emoji(for: choice.driver.nationality))
                        .font(PTFont.caption)
                }
                Text(choice.teamName)
                    .font(PTFont.footnote)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                HStack(spacing: PTSpacing.xs) {
                    Text("\(choice.driver.points) 分")
                    Text("排名 \(choice.driver.rank)")
                }
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textTertiary)
            }
            Spacer(minLength: PTSpacing.sm)
            Image(systemName: isSelected ? "checkmark.circle.fill" : isUnavailable ? "minus.circle" : "circle")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(isSelected ? PTColor.primary : isUnavailable ? PTColor.textTertiary : PTColor.line)
        }
        .padding(PTSpacing.sm)
        .background(PTColor.background, in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(isSelected ? PTColor.primary : PTColor.cardStroke, lineWidth: isSelected ? 1.4 : 0.7)
        )
        .opacity(isUnavailable ? 0.48 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(choice.driver.name)，\(choice.teamName)，\(isUnavailable ? "已在本 Session 选择" : "可选择")")
    }
}

private struct PicksReferenceCard<Content: View>: View {
    var title: String
    var meta: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            HStack {
                Text(title)
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                Spacer()
                Text(meta)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
            }
            VStack(spacing: 0) {
                content()
            }
        }
        .padding(PTSpacing.md)
        .homeCardSurface(fill: PTColor.background)
    }
}

private struct PicksDriverAvatar: View {
    enum Size {
        case tiny
        case small
        case medium

        var value: CGFloat {
            switch self {
            case .tiny: return 24
            case .small: return 44
            case .medium: return 56
            }
        }
    }

    var choice: PicksDriverChoice
    var size: Size

    var body: some View {
        Group {
            if let team = choice.team {
                DriverAsset(team: team, driver: choice.driver, size: driverAssetSize)
                    .scaleEffect(assetScale)
            } else {
                Circle()
                    .fill(PTColor.primarySoft.opacity(0.72))
                    .overlay(
                        Text(choice.driver.code)
                            .font(PTFont.caption.monospacedDigit())
                            .foregroundStyle(PTColor.primary)
                    )
            }
        }
        .frame(width: size.value, height: size.value)
        .accessibilityHidden(true)
    }

    private var driverAssetSize: DriverAsset.Size {
        switch size {
        case .tiny, .small: return .small
        case .medium: return .medium
        }
    }

    private var assetScale: CGFloat {
        switch size {
        case .tiny: return 24 / 38
        case .small, .medium: return 1
        }
    }
}

private enum PicksNationalityFlag {
    private static let iso3ToIso2: [String: String] = [
        "ARG": "AR",
        "AUS": "AU",
        "BRA": "BR",
        "CAN": "CA",
        "ESP": "ES",
        "FIN": "FI",
        "FRA": "FR",
        "GBR": "GB",
        "GER": "DE",
        "ITA": "IT",
        "JPN": "JP",
        "MEX": "MX",
        "MON": "MC",
        "NED": "NL",
        "NZL": "NZ",
        "POL": "PL",
        "THA": "TH",
        "USA": "US"
    ]

    static func emoji(for nationality: String) -> String {
        let upper = nationality.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if let iso2 = iso3ToIso2[upper] {
            return CountryFlag.emoji(for: iso2)
        }
        if upper.count == 2 {
            return CountryFlag.emoji(for: upper)
        }
        return nationality
    }
}

#Preview("Picks Prediction") {
    NavigationStack {
        PicksPredictionScreen(raceId: "canada")
            .environment(AppStore())
    }
}
