import Foundation

/// Pulls a partial `PitlineSnapshot` (season + drivers + teams + races) out
/// of the bundled `PitlineArchive.sqlite`. UI-only sections of the snapshot
/// (`liveRace`, `user`, `widgetTemplates`, `quickActions`, etc.) are NOT
/// covered here — `LocalRepository` keeps those from the JSON shell.
///
/// SQLite race IDs carry a year prefix (`2026-australia`); JSON convention
/// drops it (`australia`). This loader strips the year prefix on read so
/// downstream consumers (e.g. `LiveRace.raceId = "japan"`) keep working.
struct SQLiteSnapshotLoader {

    struct LoadResult {
        var season: Season
        var teams: [Team]
        var drivers: [Driver]
        var races: [Race]
    }

    private let connection: SQLiteConnection
    private let now: Date

    init?(url: URL, now: Date = Date()) {
        guard let connection = SQLiteConnection(url: url) else { return nil }
        self.connection = connection
        self.now = now
    }

    /// Load the four core collections for a single season. Returns `nil` if
    /// the season row is missing — callers fall back to the JSON snapshot.
    func load(year: Int) -> LoadResult? {
        guard let season = loadSeason(year: year) else { return nil }
        let teams = loadTeams(year: year)
        let teamLookup = Dictionary(uniqueKeysWithValues: teams.map { ($0.id, $0) })
        let drivers = loadDrivers(year: year, teamLookup: teamLookup)
        let races = loadRaces(year: year)
        return LoadResult(season: season, teams: teams, drivers: drivers, races: races)
    }

    // MARK: - Seasons

    private func loadSeason(year: Int) -> Season? {
        let rows = connection.query(
            """
            SELECT year, current_round, completed_rounds, total_rounds, phase
            FROM seasons WHERE year = ? LIMIT 1
            """,
            bind: [.int(year)]
        ) { row -> Season? in
            guard let yearValue = row.int(0),
                  let phaseRaw = row.text(4) else { return nil }
            return Season(
                year: yearValue,
                currentRound: row.int(1) ?? 0,
                completedRounds: row.int(2) ?? 0,
                totalRounds: row.int(3) ?? 0,
                phase: localizePhase(phaseRaw)
            )
        }
        return rows.compactMap { $0 }.first
    }

    private func localizePhase(_ raw: String) -> String {
        switch raw {
        case "in-progress": return "赛季进行中"
        case "completed":   return "赛季已结束"
        case "upcoming":    return "即将开始"
        default:            return raw
        }
    }

    // MARK: - Teams

    private func loadTeams(year: Int) -> [Team] {
        connection.query(
            """
            SELECT t.id,
                   c.position,
                   t.display_name_zh,
                   t.short_name,
                   t.code,
                   t.country,
                   COALESCE(tsi.primary_color, t.primary_color) AS color,
                   COALESCE(tsi.accent_color, t.accent_color) AS accent,
                   c.points,
                   c.wins,
                   c.podiums
            FROM teams t
            JOIN constructor_season_standings c
              ON c.team_id = t.id AND c.year = ?
            LEFT JOIN team_season_identities tsi
              ON tsi.team_id = t.id AND tsi.year = c.year
            ORDER BY c.position ASC
            """,
            bind: [.int(year)]
        ) { row -> Team? in
            guard let id = row.text(0),
                  let rank = row.int(1),
                  let name = row.text(2) else { return nil }
            return Team(
                id: id,
                rank: rank,
                name: name,
                shortName: row.text(3) ?? name,
                code: row.text(4) ?? "",
                country: row.text(5) ?? "",
                color: row.text(6) ?? "#000000",
                accent: row.text(7) ?? "#000000",
                points: Int(row.double(8) ?? 0),
                wins: row.int(9) ?? 0,
                podiums: row.int(10) ?? 0,
                trend: 0,
                recent: []
            )
        }.compactMap { $0 }
    }

    // MARK: - Drivers

    private func loadDrivers(year: Int, teamLookup: [String: Team]) -> [Driver] {
        connection.query(
            """
            SELECT d.id,
                   s.position,
                   d.permanent_number,
                   d.display_name_zh,
                   d.display_name_en,
                   d.code,
                   d.nationality,
                   dts.team_id,
                   s.points,
                   s.wins,
                   s.podiums,
                   s.poles,
                   s.dnfs
            FROM drivers d
            JOIN driver_season_standings s
              ON s.driver_id = d.id AND s.year = ?
            LEFT JOIN driver_team_seasons dts
              ON dts.driver_id = d.id AND dts.year = s.year
            ORDER BY s.position ASC
            """,
            bind: [.int(year)]
        ) { row -> Driver? in
            guard let id = row.text(0),
                  let rank = row.int(1),
                  let name = row.text(3),
                  let latin = row.text(4) else { return nil }
            let teamId = row.text(7) ?? teamLookup.values.first?.id ?? ""
            return Driver(
                id: id,
                rank: rank,
                number: row.text(2) ?? "—",
                name: name,
                latinName: latin,
                code: row.text(5) ?? "",
                nationality: row.text(6) ?? "",
                teamId: teamId,
                points: Int(row.double(8) ?? 0),
                wins: row.int(9) ?? 0,
                podiums: row.int(10) ?? 0,
                poles: row.int(11) ?? 0,
                dnfs: row.int(12) ?? 0,
                trend: 0,
                seasonPoints: [],
                recent: []
            )
        }.compactMap { $0 }
    }

    // MARK: - Races

    private func loadRaces(year: Int) -> [Race] {
        // First read race weekends + circuit join.
        let weekendRows = connection.query(
            """
            SELECT rw.id,
                   rw.round,
                   rw.status,
                   rw.country_code,
                   rw.grand_prix_name_zh,
                   rw.grand_prix_name_en,
                   c.display_name_zh,
                   c.city,
                   c.country,
                   rw.weekend_start_at,
                   rw.weekend_end_at,
                   rw.race_start_at,
                   rw.time_zone_identifier,
                   c.length_km,
                   c.race_laps,
                   c.track_map_path,
                   c.track_map_view_box
            FROM race_weekends rw
            JOIN circuits c ON c.id = rw.circuit_id
            WHERE rw.year = ?
            ORDER BY rw.round ASC
            """,
            bind: [.int(year)]
        ) { row -> RaceWeekendRow? in
            guard let rawId = row.text(0),
                  let round = row.int(1),
                  let statusText = row.text(2),
                  let nameZh = row.text(4),
                  let nameEn = row.text(5) else { return nil }
            return RaceWeekendRow(
                rawId: rawId,
                round: round,
                statusText: statusText,
                countryCode: row.text(3) ?? "",
                nameZh: nameZh,
                nameEn: nameEn,
                circuitName: row.text(6) ?? "",
                city: row.text(7) ?? "",
                country: row.text(8) ?? "",
                weekendStartIso: row.text(9),
                weekendEndIso: row.text(10),
                raceStartIso: row.text(11),
                timeZoneIdentifier: row.text(12),
                lengthKm: row.double(13),
                raceLaps: row.int(14),
                trackMapPath: row.text(15),
                trackMapViewBox: row.text(16)
            )
        }.compactMap { $0 }

        // Then sessions for those weekends in one shot.
        let sessions = loadSessions(year: year)
        let sessionsByWeekend = Dictionary(grouping: sessions, by: \.weekendId)

        return weekendRows.map { row in
            let displayId = stripYearPrefix(row.rawId, year: year)
            let raceStartAt = row.raceStartIso.map { PitlineInstant(iso8601: $0) }
            let weekendStartAt = row.weekendStartIso.map { PitlineInstant(iso8601: $0) }
            let weekendEndAt = row.weekendEndIso.map { PitlineInstant(iso8601: $0) }
            let raceSessions = sessionsByWeekend[row.rawId] ?? []
            return Race(
                id: displayId,
                round: row.round,
                status: RaceStatus(rawValue: row.statusText),
                countryFlag: row.countryCode.lowercased(),
                name: row.nameZh,
                englishName: row.nameEn,
                circuit: row.circuitName,
                city: row.city,
                country: row.country,
                dateRange: derivedDateRange(start: weekendStartAt?.date,
                                            end: weekendEndAt?.date),
                localStart: "",
                timezone: row.timeZoneIdentifier ?? "UTC",
                timeZoneIdentifier: row.timeZoneIdentifier,
                weekendStartAt: weekendStartAt,
                weekendEndAt: weekendEndAt,
                raceStartAt: raceStartAt,
                weather: "",
                countdown: deriveCountdown(target: raceStartAt?.date),
                stats: deriveStats(lengthKm: row.lengthKm, laps: row.raceLaps),
                sessions: raceSessions.map(\.session),
                trackMap: deriveTrackMap(path: row.trackMapPath,
                                          viewBox: row.trackMapViewBox)
            )
        }
    }

    private func loadSessions(year: Int) -> [WeekendSession] {
        connection.query(
            """
            SELECT rs.race_weekend_id,
                   rs.session_type,
                   rs.display_name_zh,
                   rs.start_at,
                   rs.end_at,
                   rs.status
            FROM race_sessions rs
            JOIN race_weekends rw ON rw.id = rs.race_weekend_id
            WHERE rw.year = ?
            ORDER BY rw.round ASC, rs.start_at ASC
            """,
            bind: [.int(year)]
        ) { row -> WeekendSession? in
            guard let weekendId = row.text(0),
                  let type = row.text(1),
                  let name = row.text(2),
                  let statusText = row.text(5) else { return nil }
            // Phase 2D semantic: when structured startAt/endAt exist,
            // session.displayDate/displayTime read from them and ignore the
            // legacy `date`/`time` strings, so we leave the legacy slots
            // empty.
            let startIso = row.text(3)
            let endIso = row.text(4)
            let session = Session(
                type: type,
                name: name,
                date: "",
                time: "",
                startAt: startIso.map { PitlineInstant(iso8601: $0) },
                endAt: endIso.map { PitlineInstant(iso8601: $0) },
                status: RaceSessionStatus(rawValue: statusText)
            )
            return WeekendSession(weekendId: weekendId, session: session)
        }.compactMap { $0 }
    }

    // MARK: - Helpers

    private func stripYearPrefix(_ rawId: String, year: Int) -> String {
        let prefix = "\(year)-"
        if rawId.hasPrefix(prefix) {
            return String(rawId.dropFirst(prefix.count))
        }
        return rawId
    }

    private func derivedDateRange(start: Date?, end: Date?) -> String {
        guard let start, let end else { return "" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "MM.dd"
        return "\(formatter.string(from: start)) - \(formatter.string(from: end))"
    }

    private func deriveCountdown(target: Date?) -> CountdownFixture {
        guard let target else {
            return CountdownFixture(days: "--", hours: "--", minutes: "--",
                                    targetAt: nil)
        }
        let remaining = max(0, Int(target.timeIntervalSince(now)))
        let days = remaining / 86_400
        let hours = (remaining % 86_400) / 3_600
        let minutes = (remaining % 3_600) / 60
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return CountdownFixture(
            days: String(format: "%02d", days),
            hours: String(format: "%02d", hours),
            minutes: String(format: "%02d", minutes),
            targetAt: PitlineInstant(iso8601: formatter.string(from: target))
        )
    }

    private func deriveStats(lengthKm: Double?, laps: Int?) -> [RaceStat] {
        var stats: [RaceStat] = []
        if let lengthKm {
            stats.append(RaceStat(label: "赛道长度",
                                  value: String(format: "%.3f", lengthKm),
                                  unit: "km"))
        }
        if let laps {
            stats.append(RaceStat(label: "比赛圈数",
                                  value: "\(laps)",
                                  unit: "圈"))
        }
        return stats
    }

    private func deriveTrackMap(path: String?, viewBox: String?) -> TrackMap? {
        guard let path else { return nil }
        return TrackMap(path: path, sourceImage: nil, viewBox: viewBox ?? "0 0 100 100")
    }
}

// MARK: - Internal row carriers

private struct RaceWeekendRow {
    let rawId: String
    let round: Int
    let statusText: String
    let countryCode: String
    let nameZh: String
    let nameEn: String
    let circuitName: String
    let city: String
    let country: String
    let weekendStartIso: String?
    let weekendEndIso: String?
    let raceStartIso: String?
    let timeZoneIdentifier: String?
    let lengthKm: Double?
    let raceLaps: Int?
    let trackMapPath: String?
    let trackMapViewBox: String?
}

private struct WeekendSession {
    let weekendId: String
    let session: Session
}
