import SwiftUI

/// Phase 3C — multi-season selector sheet.
///
/// Lets the user switch between any season present in the bundled
/// `PitlineArchive.sqlite`. Calls `AppStore.switchSeason` and dismisses.
/// The user-facing entry point lives in `ProfileScreen`'s preference list.
struct SeasonPickerSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.availableSeasons, id: \.self) { year in
                        Button {
                            store.switchSeason(year)
                            dismiss()
                        } label: {
                            row(for: year)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(accessibilityLabel(for: year))
                    }
                } header: {
                    Text("可用赛季")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                } footer: {
                    Text("数据来自本地 PitlineArchive 档案。切换赛季会重建仪表板与榜单,实时比赛与小组件保持当前赛季的展示。")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("归档赛季")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }

    private func row(for year: Int) -> some View {
        let selected = year == store.selectedSeason
        return HStack(spacing: PTSpacing.md) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(formattedYear(year)) 赛季")
                    .font(PTFont.cardTitle.monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                Text(subtitle(for: year))
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Spacer(minLength: PTSpacing.sm)
            if selected {
                Label("当前", systemImage: "checkmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(PTColor.primary)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(PTColor.textTertiary)
            }
        }
        .contentShape(Rectangle())
        .padding(.vertical, 4)
    }

    private func formattedYear(_ year: Int) -> String {
        // No thousands separators; %d already gives "2026".
        String(format: "%d", year)
    }

    private func subtitle(for year: Int) -> String {
        if year == store.snapshot.season.year {
            return "当前选中 · 第 \(store.snapshot.season.currentRound) 轮 · \(store.snapshot.season.phase)"
        }
        return "归档数据"
    }

    private func accessibilityLabel(for year: Int) -> String {
        let base = "\(formattedYear(year)) 赛季"
        return year == store.selectedSeason ? "\(base),当前选中" : base
    }
}
