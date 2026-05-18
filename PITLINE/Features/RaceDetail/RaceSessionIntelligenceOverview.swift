import SwiftUI

struct RaceSessionIntelligenceHero: View {
    var detail: ArchiveRaceSessionDetail

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack(alignment: .top, spacing: PTSpacing.sm) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("R\(detail.round) · \(detail.sessionName)")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textTertiary)
                        .textCase(.uppercase)
                    Text(detail.raceName)
                        .font(PTFont.sectionTitle)
                        .foregroundStyle(PTColor.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.86)
                }

                Spacer(minLength: PTSpacing.sm)

                StatusBadge(label: "已归档", tone: "done")
            }

            HStack(spacing: PTSpacing.xs) {
                RaceIntelligencePill(title: "成绩", value: "\(detail.results.count)")
                RaceIntelligencePill(title: "发车格", value: "\(detail.startingGrid.count)")
                RaceIntelligencePill(title: "事件", value: "\(detail.raceControlEvents.count)")
                RaceIntelligencePill(title: "天气", value: detail.weatherSummary.map { "\($0.sampleCount)" } ?? "--")
            }
        }
        .padding(PTSpacing.md)
        .background(
            LinearGradient(
                colors: [
                    PTColor.primarySoft.opacity(0.72),
                    PTColor.surface.opacity(0.74),
                    PTColor.mint.opacity(0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.medium, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.10), lineWidth: 0.8)
        )
    }
}

struct RaceSessionOverviewPane: View {
    var detail: ArchiveRaceSessionDetail

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.md) {
            if detail.results.isEmpty,
               detail.weatherSummary == nil,
               detail.significantRaceControlEvents.isEmpty {
                RaceIntelligenceEmptyPane(
                    systemImage: "tray",
                    title: "会话档案为空",
                    message: "该正赛 session 已建立索引，但详细 OpenF1 归档尚未写入。"
                )
            } else if !detail.results.isEmpty {
                RacePodiumPreview(results: Array(detail.results.prefix(3)))
            }

            if let weather = detail.weatherSummary {
                RaceWeatherSummaryView(weather: weather)
            }

            if !detail.significantRaceControlEvents.isEmpty {
                RaceControlCompactPreview(events: Array(detail.significantRaceControlEvents.prefix(3)))
            }
        }
    }
}

private struct RacePodiumPreview: View {
    var results: [ArchiveOpenF1SessionResult]

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            Text("领奖台")
                .font(PTFont.cardTitle)
                .foregroundStyle(PTColor.textPrimary)

            PitlinePodiumView(items: podiumItems, style: .compact)
        }
    }

    private var podiumItems: [PodiumDisplayItem] {
        results.compactMap { result in
            guard let position = result.position else { return nil }
            return PodiumDisplayItem(
                position: position,
                code: driverCode(for: result),
                name: result.driverDisplayName,
                points: result.teamName
            )
        }
    }

    private func driverCode(for result: ArchiveOpenF1SessionResult) -> String {
        guard let driverName = result.driverName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !driverName.isEmpty else {
            return String(result.driverNumber)
        }
        let source = driverName.split(separator: " ").last.map(String.init) ?? driverName
        return String(source.prefix(3)).uppercased()
    }
}

private struct RaceWeatherSummaryView: View {
    var weather: ArchiveOpenF1WeatherSummary

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.sm) {
            HStack {
                Label("天气摘要", systemImage: weather.rainfallObserved ? "cloud.rain.fill" : "cloud.sun.fill")
                    .font(PTFont.cardTitle)
                    .foregroundStyle(PTColor.textPrimary)
                Spacer()
                Text("\(weather.sampleCount) samples")
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textTertiary)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: PTSpacing.xs), count: 2), spacing: PTSpacing.xs) {
                RaceWeatherMetric(title: "空气", value: weather.temperatureLabel(average: weather.airTemperatureAverage))
                RaceWeatherMetric(title: "赛道", value: weather.temperatureLabel(average: weather.trackTemperatureAverage))
                RaceWeatherMetric(title: "湿度", value: weather.percentLabel(weather.humidityAverage))
                RaceWeatherMetric(title: "风速", value: weather.speedLabel(weather.windSpeedAverage))
            }

            Text(weather.rainfallObserved ? "检测到降雨采样" : "未检测到降雨采样")
                .font(PTFont.footnote)
                .foregroundStyle(weather.rainfallObserved ? PTColor.primary : PTColor.textSecondary)
        }
        .padding(.top, PTSpacing.xs)
    }
}

private struct RaceWeatherMetric: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(PTFont.caption)
                .foregroundStyle(PTColor.textTertiary)
            Text(value)
                .font(PTFont.statSmall)
                .foregroundStyle(PTColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, PTSpacing.xs)
        .padding(.horizontal, PTSpacing.sm)
        .background(PTColor.controlFill.opacity(0.56), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct RaceControlCompactPreview: View {
    var events: [ArchiveOpenF1RaceControlEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: PTSpacing.xs) {
            Text("关键事件")
                .font(PTFont.cardTitle)
                .foregroundStyle(PTColor.textPrimary)

            ForEach(events) { event in
                HStack(alignment: .top, spacing: PTSpacing.sm) {
                    Circle()
                        .fill(event.eventColor)
                        .frame(width: 8, height: 8)
                        .padding(.top, 7)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.message ?? event.category ?? "Race control")
                            .font(PTFont.footnoteMedium)
                            .foregroundStyle(PTColor.textPrimary)
                            .lineLimit(2)
                        Text(event.compactMeta)
                            .font(PTFont.caption)
                            .foregroundStyle(PTColor.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
        }
    }
}
