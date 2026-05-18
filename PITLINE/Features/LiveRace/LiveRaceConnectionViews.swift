import SwiftUI

struct LiveConnectionBanner: View {
    var title: String
    var detail: String
    var isLiveAPI: Bool
    var phase: PitlineLiveStore.Phase
    var onRefresh: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.14))
                Image(systemName: iconName)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(statusColor)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(PTFont.bodyMedium)
                    .foregroundStyle(PTColor.textPrimary)
                Text(detail)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(PTColor.textPrimary)
                    .frame(width: 34, height: 34)
                    .background(.thinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 0.5))
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("刷新实时比赛数据")
        }
        .padding(PTSpacing.md)
        .background(PTColor.surfaceElevated, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(statusColor.opacity(isLiveAPI ? 0.28 : 0.14), lineWidth: 0.8)
        )
        .elevation(1)
    }

    private var iconName: String {
        switch phase {
        case .disabled:
            return "tray.full"
        case .connecting:
            return "antenna.radiowaves.left.and.right"
        case .live:
            return "dot.radiowaves.left.and.right"
        case .failed:
            return "exclamationmark.triangle.fill"
        }
    }

    private var statusColor: Color {
        switch phase {
        case .disabled:
            return PTColor.textSecondary
        case .connecting:
            return PTColor.primary
        case .live:
            return PTColor.success
        case .failed:
            return PTColor.amber
        }
    }
}

struct LiveTrackPulseData: Hashable {
    var airTemperature: Double?
    var trackTemperature: Double?
    var humidity: Double?
    var pressure: Double?
    var rainfallObserved: Bool?
    var windDirection: Int?
    var windSpeed: Double?
    var sampleCount: Int?

    init(state: PitlineLiveAPIState) {
        airTemperature = state.weather?.airTemperature
        trackTemperature = state.weather?.trackTemperature
        humidity = state.weather?.humidity
        pressure = state.weather?.pressure
        rainfallObserved = state.weather?.rainfallObserved
        windDirection = state.weather?.windDirection
        windSpeed = state.weather?.windSpeed
        sampleCount = state.weather?.sampleCount
    }

    init(weatherSummary: ArchiveOpenF1WeatherSummary) {
        airTemperature = weatherSummary.airTemperatureAverage
        trackTemperature = weatherSummary.trackTemperatureAverage
        humidity = weatherSummary.humidityAverage
        pressure = weatherSummary.pressureAverage
        rainfallObserved = weatherSummary.rainfallObserved
        windSpeed = weatherSummary.windSpeedAverage
        sampleCount = weatherSummary.sampleCount
    }

    var summary: String {
        "气温 \(temperatureLabel(airTemperature)) · 赛道 \(temperatureLabel(trackTemperature)) · 湿度 \(humidityLabel(humidity)) · 气压 \(pressureLabel(pressure)) · 风 \(windLabel(windSpeed)) · 风向 \(windDirectionLabel(windDirection))"
    }

    var metrics: [LiveTrackPulseMetric] {
        [
            LiveTrackPulseMetric(
                id: "air",
                title: "气温",
                value: temperatureLabel(airTemperature),
                systemImage: "thermometer.medium",
                tone: PTColor.orange
            ),
            LiveTrackPulseMetric(
                id: "track",
                title: "赛道",
                value: temperatureLabel(trackTemperature),
                systemImage: "road.lanes",
                tone: PTColor.danger
            ),
            LiveTrackPulseMetric(
                id: "humidity",
                title: "湿度",
                value: humidityLabel(humidity),
                systemImage: rainfallObserved == true ? "cloud.rain.fill" : "humidity.fill",
                tone: rainfallObserved == true ? PTColor.primary : PTColor.mint
            ),
            LiveTrackPulseMetric(
                id: "pressure",
                title: "气压",
                value: pressureLabel(pressure),
                systemImage: "barometer",
                tone: PTColor.primary
            ),
            LiveTrackPulseMetric(
                id: "wind",
                title: "风",
                value: windLabel(windSpeed),
                systemImage: "wind",
                tone: PTColor.purple
            ),
            LiveTrackPulseMetric(
                id: "wind-direction",
                title: "风向",
                value: windDirectionLabel(windDirection),
                systemImage: "location.north.line.fill",
                tone: PTColor.textSecondary
            )
        ]
    }

    private func temperatureLabel(_ value: Double?) -> String {
        guard let value else { return "--°C" }
        return String(format: "%.1f°C", value)
    }

    private func humidityLabel(_ value: Double?) -> String {
        guard let value else { return "--%" }
        return String(format: "%.0f%%", value)
    }

    private func pressureLabel(_ value: Double?) -> String {
        guard let value else { return "--hPa" }
        return String(format: "%.0fhPa", value)
    }

    private func windLabel(_ value: Double?) -> String {
        guard let value else { return "--m/s" }
        return String(format: "%.1fm/s", value)
    }

    private func windDirectionLabel(_ value: Int?) -> String {
        guard let value else { return "--°" }
        return "\(value)°"
    }
}

struct LiveTrackPulseMetric: Identifiable {
    var id: String
    var title: String
    var value: String
    var systemImage: String
    var tone: Color
}

struct LiveTrackPulseStrip: View {
    var pulse: LiveTrackPulseData

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(PTColor.primary)
                    .frame(width: 34, height: 34)
                    .background(PTColor.primary.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Track Pulse")
                        .font(PTFont.bodyMedium)
                        .foregroundStyle(PTColor.textPrimary)
                    Text("赛道环境快照")
                        .font(PTFont.caption)
                        .foregroundStyle(PTColor.textSecondary)
                }

                Spacer(minLength: 8)

                Text(sampleLabel)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(pulse.rainfallObserved == true ? PTColor.primary : PTColor.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        (pulse.rainfallObserved == true ? PTColor.primary : PTColor.controlFill).opacity(0.14),
                        in: Capsule()
                    )
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(pulse.metrics) { metric in
                    LiveTrackMetricChip(metric: metric)
                }
            }

            Text(pulse.summary)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(PTColor.textSecondary)
                .lineLimit(2)
                .minimumScaleFactor(0.82)
        }
        .padding(PTSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    PTColor.surfaceElevated,
                    PTColor.primarySoft.opacity(0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous)
                .strokeBorder(PTColor.primary.opacity(0.14), lineWidth: 0.8)
        )
        .elevation(1)
        .accessibilityElement(children: .combine)
    }

    private var sampleLabel: String {
        if pulse.rainfallObserved == true {
            return "有雨"
        }
        guard let sampleCount = pulse.sampleCount, sampleCount > 0 else {
            return "天气"
        }
        return "\(sampleCount) 次采样"
    }
}

private struct LiveTrackMetricChip: View {
    var metric: LiveTrackPulseMetric

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: metric.systemImage)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(metric.tone)
                .frame(width: 30, height: 30)
                .background(metric.tone.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(metric.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PTColor.textSecondary)
                Text(metric.value)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .background(PTColor.background.opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(metric.tone.opacity(0.14), lineWidth: 0.7)
        )
    }
}

struct LiveAPITelemetryGrid: View {
    var state: PitlineLiveAPIState

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            LiveTelemetryTile(
                label: "赛道状态",
                value: state.clock.flagState?.displayLabel ?? "GREEN",
                systemImage: "flag.fill",
                tone: flagColor
            )
            LiveTelemetryTile(
                label: "数据年龄",
                value: state.clock.freshnessSeconds.map { "\($0)s" } ?? "--",
                systemImage: "timer",
                tone: PTColor.primary
            )
            LiveTelemetryTile(
                label: "气温",
                value: temperatureLabel(state.weather?.airTemperature),
                systemImage: "thermometer.medium",
                tone: PTColor.amber
            )
            LiveTelemetryTile(
                label: "赛道温度",
                value: temperatureLabel(state.weather?.trackTemperature),
                systemImage: "road.lanes",
                tone: PTColor.danger
            )
            LiveTelemetryTile(
                label: state.weather?.rainfallObserved == true ? "湿度 · 有雨" : "湿度",
                value: humidityLabel(state.weather?.humidity),
                systemImage: state.weather?.rainfallObserved == true
                    ? "cloud.rain.fill"
                    : "humidity.fill",
                tone: state.weather?.rainfallObserved == true
                    ? PTColor.primary
                    : PTColor.textSecondary
            )
            LiveTelemetryTile(
                label: "风速",
                value: windLabel(state.weather?.windSpeed),
                systemImage: "wind",
                tone: PTColor.textSecondary
            )
        }
    }

    private var flagColor: Color {
        switch state.clock.flagState {
        case .green:
            return PTColor.success
        case .yellow:
            return PTColor.amber
        case .red:
            return PTColor.danger
        case .other, .none:
            return PTColor.textSecondary
        }
    }

    private func temperatureLabel(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.1f°C", value)
    }

    private func humidityLabel(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.0f%%", value)
    }

    private func windLabel(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.1f m/s", value)
    }
}

private struct LiveTelemetryTile: View {
    var label: String
    var value: String
    var systemImage: String
    var tone: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tone)
                .frame(width: 30, height: 30)
                .background(tone.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(PTFont.caption)
                    .foregroundStyle(PTColor.textSecondary)
                Text(value)
                    .font(.system(size: 16, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(PTColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PTRadius.card, style: .continuous).strokeBorder(Color.white.opacity(0.5), lineWidth: 0.5))
    }
}
