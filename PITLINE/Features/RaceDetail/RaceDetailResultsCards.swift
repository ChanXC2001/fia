import SwiftUI

struct RaceDetailResultsCard: View {
    var data: RaceDetailData
    @Binding var selection: RaceDetailResultKind

    private var effectiveSelection: RaceDetailResultKind {
        data.availableResultKinds.contains(selection) ? selection : data.availableResultKinds.first ?? .race
    }

    private var selectionBinding: Binding<RaceDetailResultKind> {
        Binding(
            get: { effectiveSelection },
            set: { selection = $0 }
        )
    }

    var body: some View {
        RaceDetailCard(title: "Session Results", meta: "\(data.availableResultKinds.count) sessions") {
            VStack(spacing: PTSpacing.md) {
                RaceDetailResultKindSelector(
                    options: data.availableResultKinds,
                    selection: selectionBinding,
                    rowCounts: resultCounts
                )

                let rows = data.rows(for: effectiveSelection)
                if rows.isEmpty {
                    RaceDetailEmptyInline(
                        systemImage: "list.number",
                        title: "\(effectiveSelection.label)成绩待补齐",
                        message: "本地归档暂未写入该 session 的完整结果。"
                    )
                } else {
                    VStack(spacing: 0) {
                        RaceDetailResultColumnHeader(kind: effectiveSelection)
                            .padding(.bottom, 2)

                        ForEach(rows) { row in
                            RaceDetailResultRowView(row: row, kind: effectiveSelection)

                            if row.id != rows.last?.id {
                                Divider()
                                    .padding(.leading, 50)
                            }
                        }
                    }
                }
            }
        }
    }

    private var resultCounts: [RaceDetailResultKind: Int] {
        Dictionary(uniqueKeysWithValues: data.availableResultKinds.map { kind in
            (kind, data.rows(for: kind).count)
        })
    }
}

private struct RaceDetailResultKindSelector: View {
    var options: [RaceDetailResultKind]
    @Binding var selection: RaceDetailResultKind
    var rowCounts: [RaceDetailResultKind: Int]
    @Namespace private var selectorNamespace

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    RaceDetailResultKindChip(
                        option: option,
                        count: rowCounts[option, default: 0],
                        isSelected: option == selection,
                        namespace: selectorNamespace
                    ) {
                        if option != selection {
                            withAnimation(Motion.spring) {
                                selection = option
                            }
                        }
                    }
                }
            }
            .padding(5)
        }
        .scrollIndicators(.hidden)
        .frame(maxWidth: .infinity)
        .clipShape(Capsule())
        .raceDetailLiquidSelectorTrackSurface()
    }
}

private struct RaceDetailResultKindChip: View {
    var option: RaceDetailResultKind
    var count: Int
    var isSelected: Bool
    var namespace: Namespace.ID
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Capsule()
                    .fill(Color.white.opacity(0.001))
                    .frame(height: 42)

                if isSelected {
                    RaceDetailLiquidSelectionCapsule()
                        .matchedGeometryEffect(id: "raceDetailResultSelection", in: namespace)
                        .offset(y: -1)
                }

                HStack(spacing: 7) {
                    Text(option.label)
                        .font(PTFont.footnoteMedium)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    RaceDetailResultCountBadge(count: count, isSelected: isSelected)
                }
                .foregroundStyle(isSelected ? PTColor.textPrimary : PTColor.textSecondary)
                .padding(.horizontal, 16)
                .frame(minWidth: 86)
                .frame(height: 42)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.label)，\(count) 条结果")
        .accessibilityHint(isSelected ? "当前已选中" : "切换赛段结果")
    }
}

private struct RaceDetailResultCountBadge: View {
    var count: Int
    var isSelected: Bool

    var body: some View {
        Text(verbatim: count.formatted())
            .font(PTFont.caption.monospacedDigit())
            .foregroundStyle(isSelected ? PTColor.primary : PTColor.textTertiary)
            .padding(.horizontal, 7)
            .frame(height: 22)
            .background(countBackground)
            .overlay(countStroke)
    }

    private var countBackground: some View {
        Capsule()
            .fill(isSelected ? PTColor.primarySoft.opacity(0.70) : PTColor.background.opacity(0.74))
    }

    private var countStroke: some View {
        Capsule()
            .strokeBorder(isSelected ? PTColor.primary.opacity(0.10) : PTColor.cardStroke.opacity(0.52), lineWidth: 0.6)
    }
}

private struct RaceDetailLiquidSelectionCapsule: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(.white.opacity(0.16))
            .frame(height: 42)
            .raceDetailLiquidSelectionSurface()
            .shadow(color: .black.opacity(0.10), radius: 14, x: 0, y: 8)
            .shadow(color: PTColor.primary.opacity(0.08), radius: 12, x: 0, y: 3)
    }
}

private extension View {
    @ViewBuilder
    func raceDetailLiquidSelectorTrackSurface() -> some View {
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
    func raceDetailLiquidSelectionSurface() -> some View {
        if #available(iOS 26.0, *) {
            self
                .glassEffect(
                    .regular
                        .tint(.white.opacity(0.22))
                        .interactive(),
                    in: .rect(cornerRadius: 22)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.64), lineWidth: 0.8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.8)
                )
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(0.64), lineWidth: 0.8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(PTColor.primary.opacity(0.08), lineWidth: 0.8)
                )
        }
    }
}

private struct RaceDetailResultColumnHeader: View {
    var kind: RaceDetailResultKind

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            Text("排名")
                .frame(width: 38, alignment: .center)

            Text("车手")
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(kind.timeColumnTitle)
                .frame(width: 80, alignment: .trailing)

            Text(kind.valueColumnTitle)
                .frame(width: 40, alignment: .trailing)
        }
        .font(PTFont.label)
        .foregroundStyle(PTColor.textTertiary)
        .padding(.top, 2)
        .padding(.bottom, 6)
    }
}

private struct RaceDetailResultRowView: View {
    var row: RaceDetailResultRow
    var kind: RaceDetailResultKind

    var body: some View {
        HStack(spacing: PTSpacing.sm) {
            RaceDetailRankBadge(position: row.position)
                .frame(width: 38, alignment: .center)

            VStack(alignment: .leading, spacing: 2) {
                Text(row.driverName)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                    .allowsTightening(true)
                Text(row.teamName)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .layoutPriority(1)

            Spacer(minLength: PTSpacing.xs)

            Text(row.timeOrGap)
                .font(PTFont.caption.monospacedDigit())
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .frame(width: 80, alignment: .trailing)

            if kind.usesTyreColumn {
                RaceDetailTyreBadge(code: row.tyre)
                    .frame(width: 40, alignment: .trailing)
            } else {
                Text(row.points ?? "--")
                    .font(PTFont.caption.monospacedDigit())
                    .foregroundStyle(row.points == nil ? PTColor.textTertiary : PTColor.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .frame(width: 40, alignment: .trailing)
            }
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.position)，\(row.driverName)，\(row.teamName)，\(row.timeOrGap)，\(kind.usesTyreColumn ? row.tyre ?? "轮胎未知" : row.points ?? "无积分")")
    }
}

private struct RaceDetailRankBadge: View {
    var position: String

    var body: some View {
        Text(position)
            .font(PTFont.footnoteMedium.monospacedDigit())
            .foregroundStyle(foregroundColor)
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .frame(width: 34, height: 28)
            .background(backgroundShape)
            .overlay(borderShape)
    }

    private var rank: Int? {
        Int(position)
    }

    private var foregroundColor: Color {
        guard let rank else { return PTColor.textSecondary }
        return rank <= 3 ? PTColor.primary : PTColor.textSecondary
    }

    private var backgroundShape: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(backgroundColor)
    }

    private var borderShape: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(borderColor, lineWidth: 0.8)
    }

    private var backgroundColor: Color {
        switch rank {
        case 1:
            return PTColor.primary.opacity(0.14)
        case 2, 3:
            return PTColor.primarySoft.opacity(0.68)
        default:
            return PTColor.controlFill.opacity(0.62)
        }
    }

    private var borderColor: Color {
        guard let rank else { return PTColor.cardStroke }
        return rank <= 3 ? PTColor.primary.opacity(0.28) : PTColor.cardStroke.opacity(0.76)
    }
}

private struct RaceDetailTyreBadge: View {
    var code: String?

    var body: some View {
        Text(code ?? "--")
            .font(PTFont.label.monospacedDigit())
            .foregroundStyle(foregroundColor)
            .frame(width: 30, height: 24)
            .background(backgroundColor, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(strokeColor, lineWidth: 0.8)
            )
    }

    private var normalizedCode: String {
        code?.uppercased() ?? "--"
    }

    private var backgroundColor: Color {
        switch normalizedCode {
        case "S":
            return PTColor.danger.opacity(0.12)
        case "M":
            return PTColor.amber.opacity(0.16)
        case "H":
            return PTColor.controlFill.opacity(0.9)
        case "I":
            return PTColor.success.opacity(0.14)
        case "W":
            return PTColor.primary.opacity(0.12)
        default:
            return PTColor.controlFill.opacity(0.7)
        }
    }

    private var foregroundColor: Color {
        switch normalizedCode {
        case "S": return PTColor.danger
        case "M": return PTColor.amber
        case "H": return PTColor.textPrimary
        case "I": return PTColor.success
        case "W": return PTColor.primary
        default: return PTColor.textTertiary
        }
    }

    private var strokeColor: Color {
        switch normalizedCode {
        case "S": return PTColor.danger.opacity(0.22)
        case "M": return PTColor.amber.opacity(0.28)
        case "H": return PTColor.cardStroke
        case "I": return PTColor.success.opacity(0.22)
        case "W": return PTColor.primary.opacity(0.22)
        default: return PTColor.cardStroke
        }
    }
}
