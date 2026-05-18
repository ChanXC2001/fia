import Foundation
import SwiftUI

/// Phase 6A.3 — Render-ready descriptor for a single race marker on the
/// Season Globe. Combines `Race` (status, id, name) with `GeoCatalogEntry`
/// (lat/lng, flag, locale strings, sprint flag) into one Sendable struct
/// the Canvas renderer can iterate over without touching the heavier
/// `Race` value type each frame.
struct GlobeRaceMarker: Identifiable, Hashable, Sendable {
    let id: String                    // matches `Race.id`
    let round: Int
    let roundLabel: String            // "R07"
    let weekendLabelEn: String        // "JUN 12–14" or "OCT 30–NOV 01"
    let weekendLabelZh: String        // "6月12–14日"
    let flagEmoji: String             // "🇪🇸"
    let grandPrixNameZh: String       // "巴塞罗那-加泰罗尼亚大奖赛"
    let grandPrixShortEn: String      // "Barcelona-Catalunya GP"
    let circuitDisplayName: String    // "Circuit de Barcelona-Catalunya"
    let locationDisplay: String       // "Montmeló, Spain"
    let countryShortLabel: String     // "西班牙"
    let cityShortLabel: String        // "马德里"
    let latitude: Double
    let longitude: Double
    let timeZoneIdentifier: String
    let isSprint: Bool
    let status: RaceStatus
    /// Phase 6A.17 — Canonical F1 hex for the winner's team. `nil` for races
    /// that aren't `.done` or where the archive query returned no result.
    let winnerTeamColorHex: String?
    /// Phase 6A.18 — Driver code (e.g. "ANT", "VER") of the P1 finisher.
    /// Surfaces in the selected chip as "R03·ANT" so the done dot reads
    /// as a memory anchor, not just a faded grey marker.
    let winnerDriverCode: String?
    /// Phase 6A.17 — Winner's display name in Chinese, used by accessibility
    /// + the strip chip when the user inspects a done race.
    let winnerDriverNameZh: String?
}

/// Display state for the globe label layer. The underlying race dots and
/// route arcs always remain geographic; this only changes how much label
/// detail is expanded on top of the sphere.
enum GlobeDisplayMode: Hashable {
    case global
    case preview
    case regionFocus(String)
    case stationFocus(String)

    var focusedRegionId: String? {
        if case .regionFocus(let id) = self { return id }
        return nil
    }
}

/// Semantic season segment used to keep dense race regions readable on a
/// phone-sized 3D globe. Clusters do not move race dots; they only aggregate
/// labels until the user focuses the segment.
struct GlobeRegionCluster: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let shortTitle: String
    let markerIds: [String]
    let firstRound: Int
    let lastRound: Int
    let centroidLatitude: Double
    let centroidLongitude: Double

    var subtitle: String {
        firstRound == lastRound
            ? String(format: "R%02d", firstRound)
            : "R\(String(format: "%02d", firstRound))–R\(String(format: "%02d", lastRound))"
    }

    var globeLabel: String {
        "\(title) · \(subtitle)"
    }

    var cardTitle: String {
        "\(title) · \(subtitle)"
    }

    var stationCountLabel: String {
        "\(markerIds.count)站"
    }

    func contains(_ marker: GlobeRaceMarker) -> Bool {
        markerIds.contains(marker.id)
    }
}

extension GlobeRaceMarker {
    /// Visual tier driven by `status`. Mapped to colors in `MarkerStyle`.
    enum Tier: Hashable {
        case live           // currently in broadcast window
        case next           // closest upcoming race (only one at a time)
        case upcomingLater  // not yet, but not the next one
        case done           // already happened
    }

    /// Builds markers for the 22 races. The "next" race is computed
    /// dynamically from `effectiveStatus` to honour the Phase 2D clock-aware
    /// contract — we don't trust the static snapshot status alone.
    ///
    /// Phase 6A.17 — When `repository` is provided, done races get their
    /// winner team's canonical F1 colour + the P1 driver code attached so
    /// the renderer can paint them in team-livery hues instead of grey.
    static func build(from races: [Race],
                      catalog: GeoCatalog = .shared,
                      repository: PitlineRepositoryProtocol? = nil,
                      year: Int = 2026,
                      drivers: [Driver] = []) -> [GlobeRaceMarker] {
        // Identify the next race id: the upcoming race with the smallest
        // (raceStartDate - now). If none, leave nextId nil.
        let now = Date()
        let nextId: String? = races
            .filter { $0.effectiveStatus == .upcoming }
            .compactMap { race -> (String, TimeInterval)? in
                guard let date = race.raceStartDate else { return nil }
                let delta = date.timeIntervalSince(now)
                guard delta >= 0 else { return nil }
                return (race.id, delta)
            }
            .min(by: { $0.1 < $1.1 })?.0

        // Cache driver-id → driver lookup so we don't scan the array per race.
        let driverIndex: [String: Driver] = Dictionary(
            uniqueKeysWithValues: drivers.map { ($0.id, $0) }
        )

        return races.compactMap { race in
            let entry = race.circuitId.flatMap(catalog.entry(for:))
            // Coordinates: prefer catalog (Wikipedia-sourced), fall back to
            // race fields. Both are degrees.
            let lat = entry?.latitude ?? race.circuitLatitude ?? .nan
            let lng = entry?.longitude ?? race.circuitLongitude ?? .nan
            guard !lat.isNaN, !lng.isNaN else { return nil }

            let status: RaceStatus = race.id == nextId
                ? .next
                : race.effectiveStatus

            let weekendEn = Self.weekendLabelEn(from: race.dateRange)
            let weekendZh = Self.weekendLabelZh(from: race.dateRange)

            // Phase 6A.17 — winner lookup for done races.
            var winnerTeamColorHex: String? = nil
            var winnerDriverCode: String? = nil
            var winnerDriverNameZh: String? = nil
            if status == .done, let repository {
                if let classification = repository.raceClassification(year: year, raceId: race.id),
                   let winner = classification.results.first(where: { $0.classifiedPosition == 1 })
                                ?? classification.results.first {
                    winnerDriverNameZh = winner.driverName
                    winnerDriverCode = driverIndex[winner.driverId]?.code
                    winnerTeamColorHex = CanonicalTeamColor.hex(for: winner.teamId)
                }
            }

            return GlobeRaceMarker(
                id: race.id,
                round: race.round,
                roundLabel: String(format: "R%02d", race.round),
                weekendLabelEn: weekendEn,
                weekendLabelZh: weekendZh,
                flagEmoji: entry?.flagEmoji ?? flagEmoji(for: race.countryFlag),
                grandPrixNameZh: entry?.grandPrixNameZh ?? race.name,
                grandPrixShortEn: entry?.grandPrixShortEn ?? race.englishName,
                circuitDisplayName: entry?.circuitNameEn ?? race.circuit,
                locationDisplay: Self.locationDisplay(entry: entry, race: race),
                countryShortLabel: Self.countryShortLabel(entry: entry, race: race),
                cityShortLabel: Self.cityShortLabel(entry: entry, race: race),
                latitude: lat,
                longitude: lng,
                timeZoneIdentifier: entry?.timeZoneIdentifier
                    ?? race.timeZoneIdentifier
                    ?? "UTC",
                isSprint: entry?.isSprint ?? false,
                status: status,
                winnerTeamColorHex: winnerTeamColorHex,
                winnerDriverCode: winnerDriverCode,
                winnerDriverNameZh: winnerDriverNameZh
            )
        }
    }

    private static func locationDisplay(entry: GeoCatalogEntry?, race: Race) -> String {
        if let entry { return "\(entry.cityEn), \(entry.countryEn)" }
        if !race.city.isEmpty { return "\(race.city), \(race.country)" }
        return race.country
    }

    private static func countryShortLabel(entry: GeoCatalogEntry?, race: Race) -> String {
        if let entry { return entry.countryZh }
        return PitlineDisplayLocalizer.country(race.country)
            ?? PitlineDisplayLocalizer.country(race.countryFlag)
            ?? race.country
    }

    private static func cityShortLabel(entry: GeoCatalogEntry?, race: Race) -> String {
        if let entry { return entry.cityZh }
        return PitlineDisplayLocalizer.raceCity(
            city: race.city,
            country: race.country,
            countryCode: race.countryFlag
        )
    }

    /// Convert ISO-3166 alpha-2 code like "AU" to a flag emoji 🇦🇺. Used as
    /// fallback when GeoCatalog is missing.
    static func flagEmoji(for code: String) -> String {
        let upper = code.uppercased()
        guard upper.count == 2 else { return "🏁" }
        let base: UInt32 = 127397
        var s = ""
        for scalar in upper.unicodeScalars {
            if let combined = UnicodeScalar(base + scalar.value) {
                s.unicodeScalars.append(combined)
            }
        }
        return s.isEmpty ? "🏁" : s
    }

    // MARK: - Weekend label formatting

    /// Convert a `dateRange` like "06 - 08 Mar" or "06 - 08 March" to
    /// "MAR 06–08" (uppercased English month + day range). Falls back to the
    /// input on failure.
    static func weekendLabelEn(from dateRange: String) -> String {
        guard let parsed = parseDateRange(dateRange) else { return dateRange }
        let monthEn = englishMonthShort(parsed.startMonth)
        if parsed.endMonth == parsed.startMonth {
            return "\(monthEn) \(twoDigits(parsed.startDay))–\(twoDigits(parsed.endDay))"
        }
        let endMonthEn = englishMonthShort(parsed.endMonth)
        return "\(monthEn) \(twoDigits(parsed.startDay))–\(endMonthEn) \(twoDigits(parsed.endDay))"
    }

    static func weekendLabelZh(from dateRange: String) -> String {
        guard let parsed = parseDateRange(dateRange) else { return dateRange }
        if parsed.endMonth == parsed.startMonth {
            return "\(parsed.startMonth)月\(parsed.startDay)–\(parsed.endDay)日"
        }
        return "\(parsed.startMonth)月\(parsed.startDay)日–\(parsed.endMonth)月\(parsed.endDay)日"
    }

    /// Parses dateRange strings like "06 - 08 Mar" / "30 Oct - 01 Nov" /
    /// "27 - 29 Mar" into integer month/day pairs. Months can be 3-letter
    /// or full English names. Returns nil on parse failure.
    static func parseDateRange(_ raw: String) -> (startDay: Int, startMonth: Int,
                                                  endDay: Int, endMonth: Int)? {
        let s = raw.trimmingCharacters(in: .whitespaces)
        let parts = s.components(separatedBy: " - ").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2 else { return nil }
        // Each side: either "06" or "30 Oct" or "08 Mar"
        let left = parts[0].split(separator: " ").map(String.init)
        let right = parts[1].split(separator: " ").map(String.init)
        guard !left.isEmpty, !right.isEmpty else { return nil }
        guard let endDay = Int(right[0]) else { return nil }
        // Right side must include a month name.
        guard right.count >= 2, let endMonth = monthNumber(right[1]) else { return nil }
        guard let startDay = Int(left[0]) else { return nil }
        let startMonth: Int
        if left.count >= 2, let m = monthNumber(left[1]) {
            startMonth = m
        } else {
            startMonth = endMonth
        }
        return (startDay, startMonth, endDay, endMonth)
    }

    private static func monthNumber(_ s: String) -> Int? {
        let key = s.lowercased().prefix(3)
        switch key {
        case "jan": return 1; case "feb": return 2; case "mar": return 3
        case "apr": return 4; case "may": return 5; case "jun": return 6
        case "jul": return 7; case "aug": return 8; case "sep": return 9
        case "oct": return 10; case "nov": return 11; case "dec": return 12
        default: return nil
        }
    }

    private static func englishMonthShort(_ month: Int) -> String {
        ["JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC"][max(0, min(11, month - 1))]
    }

    private static func twoDigits(_ n: Int) -> String { String(format: "%02d", n) }
}

extension GlobeRegionCluster {
    private struct Definition {
        let id: String
        let title: String
        let shortTitle: String
        let rounds: ClosedRange<Int>
    }

    private static let semanticDefinitions: [Definition] = [
        .init(id: "europe-leg", title: "欧洲赛段", shortTitle: "欧洲", rounds: 6...14),
        .init(id: "americas-leg", title: "美洲赛段", shortTitle: "美洲", rounds: 17...20),
        .init(id: "middle-east-finale", title: "中东收官", shortTitle: "中东", rounds: 21...22),
    ]

    static func semanticClusters(from markers: [GlobeRaceMarker]) -> [GlobeRegionCluster] {
        semanticDefinitions.compactMap { definition in
            let members = markers
                .filter { definition.rounds.contains($0.round) }
                .sorted { $0.round < $1.round }
            guard members.count >= 2 else { return nil }
            let centroid = sphericalCentroid(for: members)
            return GlobeRegionCluster(
                id: definition.id,
                title: definition.title,
                shortTitle: definition.shortTitle,
                markerIds: members.map(\.id),
                firstRound: members.first?.round ?? definition.rounds.lowerBound,
                lastRound: members.last?.round ?? definition.rounds.upperBound,
                centroidLatitude: centroid.latitude,
                centroidLongitude: centroid.longitude
            )
        }
    }

    private static func sphericalCentroid(
        for markers: [GlobeRaceMarker]
    ) -> (latitude: Double, longitude: Double) {
        let vectors = markers.map {
            SphericalProjection.unitVector(
                latitudeDegrees: $0.latitude,
                longitudeDegrees: $0.longitude
            )
        }
        let sum = vectors.reduce(SIMD3<Double>(0, 0, 0)) { partial, vector in
            SIMD3<Double>(
                partial.x + vector.x,
                partial.y + vector.y,
                partial.z + vector.z
            )
        }
        let length = max(0.000_001, sqrt(sum.x * sum.x + sum.y * sum.y + sum.z * sum.z))
        let unit = SIMD3<Double>(sum.x / length, sum.y / length, sum.z / length)
        let latitude = asin(unit.y) * 180 / .pi
        let longitude = atan2(unit.x, unit.z) * 180 / .pi
        return (latitude, longitude)
    }
}

extension GlobeRaceMarker {
    var tier: Tier {
        switch status {
        case .live: return .live
        case .next: return .next
        case .upcoming: return .upcomingLater
        case .done: return .done
        case .unknown: return .upcomingLater
        }
    }

    /// Whether this marker should pulse. Only `.next` and `.live` pulse.
    var pulses: Bool { tier == .next || tier == .live }

    /// Phase 6A.9 — Priority used by the globe renderer when placing
    /// round-number chips. Higher values paint first and reserve overlap
    /// space. The selected marker always wins.
    func labelPriority(isSelected: Bool) -> Int {
        if isSelected { return 100 }
        return tier.labelPriority
    }

    /// Whether this marker should display its round-number chip at all.
    /// Done markers stay label-free to avoid clutter near the live race.
    var carriesLabel: Bool { tier != .done }

    /// Main globe chip for selected/live/next markers. Compact round chips
    /// alone are ambiguous; this form answers "which place is R05?" inline.
    var globeHeroLabel: String {
        "\(compactRoundLabel) · \(countryShortLabel)"
    }

    var compactRoundLabel: String {
        roundLabel + (isSprint ? "⚡" : "")
    }

    static func clusterDisplayLabel(primaryRound: Int, allRounds: [Int]) -> String {
        let sorted = allRounds.sorted()
        guard let first = sorted.first, let last = sorted.last else {
            return String(format: "R%02d", primaryRound)
        }
        if sorted.count == 1 {
            return String(format: "R%02d", first)
        }
        if last - first + 1 == sorted.count {
            return "R\(String(format: "%02d", first))–R\(String(format: "%02d", last))"
        }
        return "R\(String(format: "%02d", primaryRound)) 等\(sorted.count)站"
    }
}

extension GlobeRaceMarker.Tier {
    /// Higher = paint earlier in the label pass. `.done` is 0 because it
    /// has no label anyway (see `carriesLabel`).
    var labelPriority: Int {
        switch self {
        case .live:          return 50
        case .next:          return 40
        case .upcomingLater: return 20
        case .done:          return 0
        }
    }

    /// Whether a chip in this tier should be exempted from overlap rejection
    /// (i.e. always render even if it would collide with another chip).
    var isLabelHero: Bool {
        self == .live || self == .next
    }
}
