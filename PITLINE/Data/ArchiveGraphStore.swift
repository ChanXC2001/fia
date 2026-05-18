import Foundation

struct ArchiveGraphStore {
    private let connection: SQLiteConnection

    init?(url: URL) {
        guard let connection = SQLiteConnection(url: url) else { return nil }
        self.connection = connection
    }

    func driverCareer(driverId: String) -> ArchiveDriverCareer? {
        guard let driver = loadDriver(driverId: driverId) else { return nil }
        let years = connection.query(
            """
            SELECT year
            FROM driver_season_standings
            WHERE driver_id = ?
            ORDER BY year DESC
            """,
            bind: [.text(driverId)]
        ) { row in
            row.int(0)
        }.compactMap { $0 }

        let seasons = years.map { year in
            ArchiveDriverCareerSeason(
                year: year,
                standing: loadDriverStanding(driverId: driverId, year: year),
                teamStints: loadDriverTeamStints(driverId: driverId, year: year),
                raceStarts: raceStartCount(driverId: driverId, year: year)
            )
        }

        return ArchiveDriverCareer(
            driverId: driver.id,
            driverName: driver.name,
            code: driver.code,
            nationality: driver.nationality,
            firstRace: nil,
            seasons: seasons
        )
    }

    func driverSeason(driverId: String, year: Int) -> ArchiveDriverSeason? {
        guard let driver = loadDriver(driverId: driverId) else { return nil }
        return ArchiveDriverSeason(
            year: year,
            driverId: driver.id,
            driverName: driver.name,
            code: driver.code,
            standing: loadDriverStanding(driverId: driverId, year: year),
            teamStints: loadDriverTeamStints(driverId: driverId, year: year),
            raceResults: loadRaceResults(year: year, driverId: driverId, teamId: nil, raceWeekendId: nil),
            qualifyingResults: loadQualifyingResults(year: year, driverId: driverId, teamId: nil, raceWeekendId: nil),
            sprintResults: loadSprintResults(year: year, driverId: driverId, teamId: nil, raceWeekendId: nil)
        )
    }

    func teamSeason(teamId: String, year: Int) -> ArchiveTeamSeason? {
        guard let team = loadTeam(teamId: teamId) else { return nil }
        let identity = loadTeamIdentity(teamId: teamId, year: year)
        return ArchiveTeamSeason(
            year: year,
            teamId: team.id,
            teamName: team.name,
            entrantName: identity?.entrantName,
            chassisName: identity?.chassisName,
            engineName: identity?.engineName,
            teamPrincipal: identity?.teamPrincipal,
            technicalChief: identity?.technicalChief,
            standing: loadConstructorStanding(teamId: teamId, year: year),
            driverStints: loadTeamDriverStints(teamId: teamId, year: year),
            raceResults: loadRaceResults(year: year, driverId: nil, teamId: teamId, raceWeekendId: nil)
        )
    }

    func raceClassification(year: Int, raceId: String) -> ArchiveRaceClassification? {
        let rawRaceId = normalizedRaceWeekendId(year: year, raceId: raceId)
        let races = connection.query(
            """
            SELECT rw.year,
                   rw.round,
                   rw.id,
                   rw.grand_prix_name_zh,
                   c.id,
                   c.display_name_zh
            FROM race_weekends rw
            JOIN circuits c ON c.id = rw.circuit_id
            WHERE rw.id = ?
            LIMIT 1
            """,
            bind: [.text(rawRaceId)]
        ) { row -> ArchiveRaceClassification? in
            guard let year = row.int(0),
                  let round = row.int(1),
                  let rawRaceId = row.text(2),
                  let raceName = row.text(3),
                  let circuitId = row.text(4),
                  let circuitName = row.text(5) else { return nil }
            return ArchiveRaceClassification(
                year: year,
                raceId: stripYearPrefix(rawRaceId, year: year),
                rawRaceId: rawRaceId,
                round: round,
                raceName: raceName,
                circuitId: circuitId,
                circuitName: circuitName,
                results: loadRaceResults(year: year, driverId: nil, teamId: nil, raceWeekendId: rawRaceId),
                qualifying: loadQualifyingResults(year: year, driverId: nil, teamId: nil, raceWeekendId: rawRaceId),
                sprint: loadSprintResults(year: year, driverId: nil, teamId: nil, raceWeekendId: rawRaceId)
            )
        }.compactMap { $0 }
        return races.first
    }

    func raceSessionDetail(year: Int, raceId: String, sessionType: String) -> ArchiveRaceSessionDetail? {
        let rawRaceId = normalizedRaceWeekendId(year: year, raceId: raceId)
        let sessions = connection.query(
            """
            SELECT rw.year,
                   rw.round,
                   rw.id,
                   rw.grand_prix_name_zh,
                   rs.id,
                   rs.session_key,
                   rs.session_type,
                   rs.display_name_zh,
                   rs.start_at,
                   rs.end_at
            FROM race_sessions rs
            JOIN race_weekends rw ON rw.id = rs.race_weekend_id
            WHERE rw.id = ? AND rs.session_type = ?
            LIMIT 1
            """,
            bind: [.text(rawRaceId), .text(sessionType)]
        ) { row -> ArchiveRaceSessionDetail? in
            guard let year = row.int(0),
                  let round = row.int(1),
                  let rawRaceId = row.text(2),
                  let raceName = row.text(3),
                  let sessionId = row.text(4),
                  let resolvedSessionType = row.text(6),
                  let sessionName = row.text(7) else { return nil }
            return ArchiveRaceSessionDetail(
                year: year,
                raceId: stripYearPrefix(rawRaceId, year: year),
                rawRaceId: rawRaceId,
                raceName: raceName,
                round: round,
                sessionId: sessionId,
                sessionKey: row.text(5),
                sessionType: resolvedSessionType,
                sessionName: sessionName,
                startAt: row.text(8),
                endAt: row.text(9),
                results: loadOpenF1SessionResults(raceSessionId: sessionId),
                startingGrid: loadOpenF1StartingGrid(raceWeekendId: rawRaceId),
                pitStops: loadOpenF1PitStops(raceSessionId: sessionId),
                overtakes: loadOpenF1Overtakes(raceSessionId: sessionId),
                raceControlEvents: loadOpenF1RaceControlEvents(raceSessionId: sessionId),
                weatherSamples: loadOpenF1WeatherSamples(raceSessionId: sessionId),
                weatherSummary: loadOpenF1WeatherSummary(raceSessionId: sessionId)
            )
        }.compactMap { $0 }
        return sessions.first
    }

    func circuitHistory(circuitId: String) -> ArchiveCircuitHistory? {
        guard let circuit = loadCircuit(circuitId: circuitId) else { return nil }
        let races = connection.query(
            """
            SELECT rw.year,
                   rw.round,
                   rw.id,
                   rw.grand_prix_name_zh,
                   winner.driver_id,
                   winner_driver.display_name_zh,
                   winner.team_id,
                   winner_team.display_name_zh,
                   pole.driver_id,
                   pole_driver.display_name_zh
            FROM race_weekends rw
            LEFT JOIN race_results winner
              ON winner.race_weekend_id = rw.id
             AND winner.classified_position = 1
            LEFT JOIN drivers winner_driver ON winner_driver.id = winner.driver_id
            LEFT JOIN teams winner_team ON winner_team.id = winner.team_id
            LEFT JOIN qualifying_results pole
              ON pole.race_weekend_id = rw.id
             AND pole.position = 1
            LEFT JOIN drivers pole_driver ON pole_driver.id = pole.driver_id
            WHERE rw.circuit_id = ?
            ORDER BY rw.year DESC, rw.round DESC
            """,
            bind: [.text(circuitId)]
        ) { row -> ArchiveCircuitRaceSummary? in
            guard let year = row.int(0),
                  let round = row.int(1),
                  let rawRaceId = row.text(2),
                  let raceName = row.text(3) else { return nil }
            return ArchiveCircuitRaceSummary(
                year: year,
                round: round,
                raceId: stripYearPrefix(rawRaceId, year: year),
                raceName: raceName,
                winnerDriverId: row.text(4),
                winnerDriverName: row.text(5),
                winnerTeamId: row.text(6),
                winnerTeamName: row.text(7),
                poleDriverId: row.text(8),
                poleDriverName: row.text(9)
            )
        }.compactMap { $0 }

        return ArchiveCircuitHistory(
            circuitId: circuit.id,
            circuitName: circuit.name,
            city: circuit.city,
            country: circuit.country,
            races: races
        )
    }

    // MARK: - Core loaders

    private func loadDriver(driverId: String) -> DriverIdentity? {
        connection.query(
            """
            SELECT id, display_name_zh, code, nationality
            FROM drivers
            WHERE id = ?
            LIMIT 1
            """,
            bind: [.text(driverId)]
        ) { row -> DriverIdentity? in
            guard let id = row.text(0),
                  let name = row.text(1) else { return nil }
            return DriverIdentity(
                id: id,
                name: name,
                code: row.text(2) ?? "",
                nationality: row.text(3) ?? ""
            )
        }.compactMap { $0 }.first
    }

    private func loadTeam(teamId: String) -> TeamIdentity? {
        connection.query(
            """
            SELECT id, display_name_zh
            FROM teams
            WHERE id = ?
            LIMIT 1
            """,
            bind: [.text(teamId)]
        ) { row -> TeamIdentity? in
            guard let id = row.text(0),
                  let name = row.text(1) else { return nil }
            return TeamIdentity(id: id, name: name)
        }.compactMap { $0 }.first
    }

    private func loadCircuit(circuitId: String) -> CircuitIdentity? {
        connection.query(
            """
            SELECT id, display_name_zh, city, country
            FROM circuits
            WHERE id = ?
            LIMIT 1
            """,
            bind: [.text(circuitId)]
        ) { row -> CircuitIdentity? in
            guard let id = row.text(0),
                  let name = row.text(1) else { return nil }
            return CircuitIdentity(
                id: id,
                name: name,
                city: row.text(2) ?? "",
                country: row.text(3) ?? ""
            )
        }.compactMap { $0 }.first
    }

    private func loadDriverStanding(driverId: String, year: Int) -> ArchiveDriverStanding? {
        connection.query(
            """
            SELECT position, points, wins, podiums, poles, fastest_laps, dnfs
            FROM driver_season_standings
            WHERE year = ? AND driver_id = ?
            LIMIT 1
            """,
            bind: [.int(year), .text(driverId)]
        ) { row -> ArchiveDriverStanding? in
            guard let position = row.int(0) else { return nil }
            return ArchiveDriverStanding(
                position: position,
                points: row.double(1) ?? 0,
                wins: row.int(2) ?? 0,
                podiums: row.int(3) ?? 0,
                poles: row.int(4) ?? 0,
                fastestLaps: row.int(5) ?? 0,
                dnfs: row.int(6) ?? 0
            )
        }.compactMap { $0 }.first
    }

    private func loadConstructorStanding(teamId: String, year: Int) -> ArchiveConstructorStanding? {
        connection.query(
            """
            SELECT position, points, wins, podiums, poles, fastest_laps, dnfs
            FROM constructor_season_standings
            WHERE year = ? AND team_id = ?
            LIMIT 1
            """,
            bind: [.int(year), .text(teamId)]
        ) { row -> ArchiveConstructorStanding? in
            guard let position = row.int(0) else { return nil }
            return ArchiveConstructorStanding(
                position: position,
                points: row.double(1) ?? 0,
                wins: row.int(2) ?? 0,
                podiums: row.int(3) ?? 0,
                poles: row.int(4) ?? 0,
                fastestLaps: row.int(5) ?? 0,
                dnfs: row.int(6) ?? 0
            )
        }.compactMap { $0 }.first
    }

    private func loadTeamIdentity(teamId: String, year: Int) -> TeamSeasonIdentity? {
        connection.query(
            """
            SELECT entrant_name, chassis_name, engine_name, team_principal, technical_chief
            FROM team_season_identities
            WHERE year = ? AND team_id = ?
            LIMIT 1
            """,
            bind: [.int(year), .text(teamId)]
        ) { row -> TeamSeasonIdentity? in
            TeamSeasonIdentity(
                entrantName: row.text(0),
                chassisName: row.text(1),
                engineName: row.text(2),
                teamPrincipal: row.text(3),
                technicalChief: row.text(4)
            )
        }.compactMap { $0 }.first
    }

    private func loadDriverTeamStints(driverId: String, year: Int) -> [ArchiveDriverTeamStint] {
        loadDriverTeamStints(sqlSuffix: "dts.year = ? AND dts.driver_id = ?",
                             bind: [.int(year), .text(driverId)])
    }

    private func loadTeamDriverStints(teamId: String, year: Int) -> [ArchiveDriverTeamStint] {
        loadDriverTeamStints(sqlSuffix: "dts.year = ? AND dts.team_id = ?",
                             bind: [.int(year), .text(teamId)])
    }

    private func loadDriverTeamStints(sqlSuffix: String,
                                      bind: [SQLiteConnection.BindValue]) -> [ArchiveDriverTeamStint] {
        connection.query(
            """
            SELECT dts.driver_id,
                   d.display_name_zh,
                   dts.team_id,
                   t.display_name_zh,
                   dts.year,
                   dts.round_start,
                   dts.round_end,
                   dts.role,
                   dts.car_number
            FROM driver_team_seasons dts
            JOIN drivers d ON d.id = dts.driver_id
            JOIN teams t ON t.id = dts.team_id
            WHERE \(sqlSuffix)
            ORDER BY dts.year DESC,
                     COALESCE(dts.round_start, 0) ASC,
                     d.display_name_en ASC
            """,
            bind: bind
        ) { row -> ArchiveDriverTeamStint? in
            guard let driverId = row.text(0),
                  let driverName = row.text(1),
                  let teamId = row.text(2),
                  let teamName = row.text(3),
                  let year = row.int(4) else { return nil }
            return ArchiveDriverTeamStint(
                driverId: driverId,
                driverName: driverName,
                teamId: teamId,
                teamName: teamName,
                year: year,
                roundStart: row.int(5),
                roundEnd: row.int(6),
                role: row.text(7) ?? "race",
                carNumber: row.text(8)
            )
        }.compactMap { $0 }
    }

    private func raceStartCount(driverId: String, year: Int) -> Int {
        connection.query(
            """
            SELECT COUNT(*)
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            WHERE rw.year = ? AND rr.driver_id = ?
            """,
            bind: [.int(year), .text(driverId)]
        ) { row in
            row.int(0) ?? 0
        }.first ?? 0
    }

    // MARK: - Result loaders

    private func loadRaceResults(year: Int,
                                 driverId: String?,
                                 teamId: String?,
                                 raceWeekendId: String?) -> [ArchiveRaceResult] {
        var conditions = ["rw.year = ?"]
        var bind: [SQLiteConnection.BindValue] = [.int(year)]
        appendFilter(column: "rr.driver_id", value: driverId, conditions: &conditions, bind: &bind)
        appendFilter(column: "rr.team_id", value: teamId, conditions: &conditions, bind: &bind)
        appendFilter(column: "rr.race_weekend_id", value: raceWeekendId, conditions: &conditions, bind: &bind)

        return connection.query(
            """
            SELECT rr.id,
                   rw.year,
                   rw.round,
                   rw.id,
                   rw.grand_prix_name_zh,
                   c.id,
                   c.display_name_zh,
                   rr.driver_id,
                   d.display_name_zh,
                   rr.team_id,
                   t.display_name_zh,
                   rr.classified_position,
                   rr.grid_position,
                   rr.points,
                   rr.laps_completed,
                   rr.status,
                   rr.time_or_gap,
                   rr.fastest_lap_rank,
                   rr.fastest_lap_time
            FROM race_results rr
            JOIN race_weekends rw ON rw.id = rr.race_weekend_id
            JOIN circuits c ON c.id = rw.circuit_id
            JOIN drivers d ON d.id = rr.driver_id
            JOIN teams t ON t.id = rr.team_id
            WHERE \(conditions.joined(separator: " AND "))
            ORDER BY rw.round ASC,
                     rr.classified_position IS NULL ASC,
                     rr.classified_position ASC,
                     d.display_name_en ASC
            """,
            bind: bind
        ) { row -> ArchiveRaceResult? in
            guard let id = row.text(0),
                  let year = row.int(1),
                  let round = row.int(2),
                  let rawRaceId = row.text(3),
                  let raceName = row.text(4),
                  let circuitId = row.text(5),
                  let circuitName = row.text(6),
                  let driverId = row.text(7),
                  let driverName = row.text(8),
                  let teamId = row.text(9),
                  let teamName = row.text(10) else { return nil }
            return ArchiveRaceResult(
                id: id,
                year: year,
                round: round,
                raceId: stripYearPrefix(rawRaceId, year: year),
                rawRaceId: rawRaceId,
                raceName: raceName,
                circuitId: circuitId,
                circuitName: circuitName,
                driverId: driverId,
                driverName: driverName,
                teamId: teamId,
                teamName: teamName,
                classifiedPosition: row.int(11),
                gridPosition: row.int(12),
                points: row.double(13) ?? 0,
                lapsCompleted: row.int(14),
                status: row.text(15),
                timeOrGap: row.text(16),
                fastestLapRank: row.int(17),
                fastestLapTime: row.text(18)
            )
        }.compactMap { $0 }
    }

    private func loadQualifyingResults(year: Int,
                                       driverId: String?,
                                       teamId: String?,
                                       raceWeekendId: String?) -> [ArchiveQualifyingResult] {
        var conditions = ["rw.year = ?"]
        var bind: [SQLiteConnection.BindValue] = [.int(year)]
        appendFilter(column: "qr.driver_id", value: driverId, conditions: &conditions, bind: &bind)
        appendFilter(column: "qr.team_id", value: teamId, conditions: &conditions, bind: &bind)
        appendFilter(column: "qr.race_weekend_id", value: raceWeekendId, conditions: &conditions, bind: &bind)

        return connection.query(
            """
            SELECT qr.id,
                   rw.year,
                   rw.round,
                   rw.id,
                   rw.grand_prix_name_zh,
                   qr.driver_id,
                   d.display_name_zh,
                   qr.team_id,
                   t.display_name_zh,
                   qr.position,
                   qr.q1,
                   qr.q2,
                   qr.q3
            FROM qualifying_results qr
            JOIN race_weekends rw ON rw.id = qr.race_weekend_id
            JOIN drivers d ON d.id = qr.driver_id
            JOIN teams t ON t.id = qr.team_id
            WHERE \(conditions.joined(separator: " AND "))
            ORDER BY rw.round ASC,
                     qr.position IS NULL ASC,
                     qr.position ASC,
                     d.display_name_en ASC
            """,
            bind: bind
        ) { row -> ArchiveQualifyingResult? in
            guard let id = row.text(0),
                  let year = row.int(1),
                  let round = row.int(2),
                  let rawRaceId = row.text(3),
                  let raceName = row.text(4),
                  let driverId = row.text(5),
                  let driverName = row.text(6),
                  let teamId = row.text(7),
                  let teamName = row.text(8) else { return nil }
            return ArchiveQualifyingResult(
                id: id,
                year: year,
                round: round,
                raceId: stripYearPrefix(rawRaceId, year: year),
                rawRaceId: rawRaceId,
                raceName: raceName,
                driverId: driverId,
                driverName: driverName,
                teamId: teamId,
                teamName: teamName,
                position: row.int(9),
                q1: row.text(10),
                q2: row.text(11),
                q3: row.text(12)
            )
        }.compactMap { $0 }
    }

    private func loadSprintResults(year: Int,
                                   driverId: String?,
                                   teamId: String?,
                                   raceWeekendId: String?) -> [ArchiveSprintResult] {
        var conditions = ["rw.year = ?"]
        var bind: [SQLiteConnection.BindValue] = [.int(year)]
        appendFilter(column: "sr.driver_id", value: driverId, conditions: &conditions, bind: &bind)
        appendFilter(column: "sr.team_id", value: teamId, conditions: &conditions, bind: &bind)
        appendFilter(column: "sr.race_weekend_id", value: raceWeekendId, conditions: &conditions, bind: &bind)

        return connection.query(
            """
            SELECT sr.id,
                   rw.year,
                   rw.round,
                   rw.id,
                   rw.grand_prix_name_zh,
                   sr.driver_id,
                   d.display_name_zh,
                   sr.team_id,
                   t.display_name_zh,
                   sr.position,
                   sr.points,
                   sr.laps_completed,
                   sr.status,
                   sr.time_or_gap
            FROM sprint_results sr
            JOIN race_weekends rw ON rw.id = sr.race_weekend_id
            JOIN drivers d ON d.id = sr.driver_id
            JOIN teams t ON t.id = sr.team_id
            WHERE \(conditions.joined(separator: " AND "))
            ORDER BY rw.round ASC,
                     sr.position IS NULL ASC,
                     sr.position ASC,
                     d.display_name_en ASC
            """,
            bind: bind
        ) { row -> ArchiveSprintResult? in
            guard let id = row.text(0),
                  let year = row.int(1),
                  let round = row.int(2),
                  let rawRaceId = row.text(3),
                  let raceName = row.text(4),
                  let driverId = row.text(5),
                  let driverName = row.text(6),
                  let teamId = row.text(7),
                  let teamName = row.text(8) else { return nil }
            return ArchiveSprintResult(
                id: id,
                year: year,
                round: round,
                raceId: stripYearPrefix(rawRaceId, year: year),
                rawRaceId: rawRaceId,
                raceName: raceName,
                driverId: driverId,
                driverName: driverName,
                teamId: teamId,
                teamName: teamName,
                position: row.int(9),
                points: row.double(10) ?? 0,
                lapsCompleted: row.int(11),
                status: row.text(12),
                timeOrGap: row.text(13)
            )
        }.compactMap { $0 }
    }

    // MARK: - OpenF1 session intelligence loaders

    private func loadOpenF1SessionResults(raceSessionId: String) -> [ArchiveOpenF1SessionResult] {
        connection.query(
            """
            SELECT osr.id,
                   osr.driver_number,
                   (
                       SELECT COALESCE(
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_session_id = osr.race_session_id
                                 AND roster.driver_number = osr.driver_number
                               LIMIT 1
                           ),
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               JOIN race_sessions race_session ON race_session.id = roster.race_session_id
                               WHERE roster.race_weekend_id = osr.race_weekend_id
                                 AND roster.driver_number = osr.driver_number
                                 AND race_session.session_type = 'RACE'
                               LIMIT 1
                           ),
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_weekend_id = osr.race_weekend_id
                                 AND roster.driver_number = osr.driver_number
                               LIMIT 1
                           )
                       )
                   ),
                   (
                       SELECT COALESCE(
                           (
                               SELECT roster.team_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_session_id = osr.race_session_id
                                 AND roster.driver_number = osr.driver_number
                               LIMIT 1
                           ),
                           (
                               SELECT roster.team_name
                               FROM openf1_session_driver_rosters roster
                               JOIN race_sessions race_session ON race_session.id = roster.race_session_id
                               WHERE roster.race_weekend_id = osr.race_weekend_id
                                 AND roster.driver_number = osr.driver_number
                                 AND race_session.session_type = 'RACE'
                               LIMIT 1
                           ),
                           (
                               SELECT roster.team_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_weekend_id = osr.race_weekend_id
                                 AND roster.driver_number = osr.driver_number
                               LIMIT 1
                           )
                       )
                   ),
                   osr.position,
                   osr.duration,
                   osr.gap_to_leader,
                   osr.laps_completed,
                   (
                       SELECT stint.compound
                       FROM openf1_stints stint
                       WHERE stint.race_session_id = osr.race_session_id
                         AND stint.driver_number = osr.driver_number
                         AND stint.compound IS NOT NULL
                       ORDER BY stint.lap_end IS NULL ASC,
                                stint.lap_end DESC,
                                stint.stint_number DESC
                       LIMIT 1
                   ),
                   osr.dnf,
                   osr.dns,
                   osr.dsq
            FROM openf1_session_results osr
            WHERE osr.race_session_id = ?
            ORDER BY osr.position IS NULL ASC,
                     osr.position ASC,
                     osr.driver_number ASC
            """,
            bind: [.text(raceSessionId)]
        ) { row -> ArchiveOpenF1SessionResult? in
            guard let id = row.text(0),
                  let driverNumber = row.int(1) else { return nil }
            return ArchiveOpenF1SessionResult(
                id: id,
                driverNumber: driverNumber,
                driverName: row.text(2),
                teamName: row.text(3),
                position: row.int(4),
                duration: row.text(5),
                gapToLeader: row.text(6),
                lapsCompleted: row.int(7),
                tyreCompound: row.text(8),
                dnf: (row.int(9) ?? 0) == 1,
                dns: (row.int(10) ?? 0) == 1,
                dsq: (row.int(11) ?? 0) == 1
            )
        }.compactMap { $0 }
    }

    private func loadOpenF1StartingGrid(raceWeekendId: String) -> [ArchiveOpenF1StartingGridPosition] {
        connection.query(
            """
            SELECT grid.id,
                   grid.driver_number,
                   (
                       SELECT COALESCE(
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_session_id = grid.race_session_id
                                 AND roster.driver_number = grid.driver_number
                               LIMIT 1
                           ),
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               JOIN race_sessions race_session ON race_session.id = roster.race_session_id
                               WHERE roster.race_weekend_id = grid.race_weekend_id
                                 AND roster.driver_number = grid.driver_number
                                 AND race_session.session_type = 'RACE'
                               LIMIT 1
                           ),
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_weekend_id = grid.race_weekend_id
                                 AND roster.driver_number = grid.driver_number
                               LIMIT 1
                           )
                       )
                   ),
                   (
                       SELECT COALESCE(
                           (
                               SELECT roster.team_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_session_id = grid.race_session_id
                                 AND roster.driver_number = grid.driver_number
                               LIMIT 1
                           ),
                           (
                               SELECT roster.team_name
                               FROM openf1_session_driver_rosters roster
                               JOIN race_sessions race_session ON race_session.id = roster.race_session_id
                               WHERE roster.race_weekend_id = grid.race_weekend_id
                                 AND roster.driver_number = grid.driver_number
                                 AND race_session.session_type = 'RACE'
                               LIMIT 1
                           ),
                           (
                               SELECT roster.team_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_weekend_id = grid.race_weekend_id
                                 AND roster.driver_number = grid.driver_number
                               LIMIT 1
                           )
                       )
                   ),
                   grid.position
            FROM openf1_starting_grids grid
            WHERE grid.race_weekend_id = ?
            ORDER BY grid.position IS NULL ASC,
                     grid.position ASC,
                     grid.driver_number ASC
            """,
            bind: [.text(raceWeekendId)]
        ) { row -> ArchiveOpenF1StartingGridPosition? in
            guard let id = row.text(0),
                  let driverNumber = row.int(1) else { return nil }
            return ArchiveOpenF1StartingGridPosition(
                id: id,
                driverNumber: driverNumber,
                driverName: row.text(2),
                teamName: row.text(3),
                position: row.int(4)
            )
        }.compactMap { $0 }
    }

    private func loadOpenF1PitStops(raceSessionId: String) -> [ArchiveOpenF1PitStop] {
        connection.query(
            """
            SELECT pit.id,
                   pit.event_at,
                   pit.driver_number,
                   (
                       SELECT roster.full_name
                       FROM openf1_session_driver_rosters roster
                       WHERE roster.race_session_id = pit.race_session_id
                         AND roster.driver_number = pit.driver_number
                       LIMIT 1
                   ),
                   (
                       SELECT roster.team_name
                       FROM openf1_session_driver_rosters roster
                       WHERE roster.race_session_id = pit.race_session_id
                         AND roster.driver_number = pit.driver_number
                       LIMIT 1
                   ),
                   pit.lap_number,
                   pit.lane_duration,
                   pit.stop_duration
            FROM openf1_pit_stops pit
            WHERE pit.race_session_id = ?
            ORDER BY pit.event_at ASC,
                     pit.id ASC
            """,
            bind: [.text(raceSessionId)]
        ) { row -> ArchiveOpenF1PitStop? in
            guard let id = row.text(0),
                  let eventAt = row.text(1),
                  let driverNumber = row.int(2) else { return nil }
            return ArchiveOpenF1PitStop(
                id: id,
                eventAt: eventAt,
                driverNumber: driverNumber,
                driverName: row.text(3),
                teamName: row.text(4),
                lapNumber: row.int(5),
                laneDuration: row.double(6),
                stopDuration: row.double(7)
            )
        }.compactMap { $0 }
    }

    private func loadOpenF1Overtakes(raceSessionId: String) -> [ArchiveOpenF1Overtake] {
        connection.query(
            """
            SELECT overtake.id,
                   overtake.event_at,
                   overtake.overtaking_driver_number,
                   overtaking.full_name,
                   overtaking.team_name,
                   overtake.overtaken_driver_number,
                   overtaken.full_name,
                   overtaken.team_name,
                   overtake.position
            FROM openf1_overtakes overtake
            LEFT JOIN openf1_session_driver_rosters overtaking
              ON overtaking.race_session_id = overtake.race_session_id
             AND overtaking.driver_number = overtake.overtaking_driver_number
            LEFT JOIN openf1_session_driver_rosters overtaken
              ON overtaken.race_session_id = overtake.race_session_id
             AND overtaken.driver_number = overtake.overtaken_driver_number
            WHERE overtake.race_session_id = ?
            ORDER BY overtake.event_at ASC,
                     overtake.id ASC
            """,
            bind: [.text(raceSessionId)]
        ) { row -> ArchiveOpenF1Overtake? in
            guard let id = row.text(0),
                  let eventAt = row.text(1),
                  let overtakingDriverNumber = row.int(2),
                  let overtakenDriverNumber = row.int(5) else { return nil }
            return ArchiveOpenF1Overtake(
                id: id,
                eventAt: eventAt,
                overtakingDriverNumber: overtakingDriverNumber,
                overtakingDriverName: row.text(3),
                overtakingTeamName: row.text(4),
                overtakenDriverNumber: overtakenDriverNumber,
                overtakenDriverName: row.text(6),
                overtakenTeamName: row.text(7),
                position: row.int(8)
            )
        }.compactMap { $0 }
    }

    private func loadOpenF1RaceControlEvents(raceSessionId: String) -> [ArchiveOpenF1RaceControlEvent] {
        connection.query(
            """
            SELECT event.id,
                   event.event_at,
                   event.category,
                   event.message,
                   event.flag,
                   event.scope,
                   event.driver_number,
                   (
                       SELECT COALESCE(
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_session_id = event.race_session_id
                                 AND roster.driver_number = event.driver_number
                               LIMIT 1
                           ),
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               JOIN race_sessions race_session ON race_session.id = roster.race_session_id
                               WHERE roster.race_weekend_id = event.race_weekend_id
                                 AND roster.driver_number = event.driver_number
                                 AND race_session.session_type = 'RACE'
                               LIMIT 1
                           ),
                           (
                               SELECT roster.full_name
                               FROM openf1_session_driver_rosters roster
                               WHERE roster.race_weekend_id = event.race_weekend_id
                                 AND roster.driver_number = event.driver_number
                               LIMIT 1
                           )
                       )
                   ),
                   event.lap_number,
                   event.sector,
                   event.qualifying_phase
            FROM openf1_race_control_events event
            WHERE event.race_session_id = ?
            ORDER BY event.event_at ASC,
                     event.id ASC
            """,
            bind: [.text(raceSessionId)]
        ) { row -> ArchiveOpenF1RaceControlEvent? in
            guard let id = row.text(0),
                  let eventAt = row.text(1) else { return nil }
            return ArchiveOpenF1RaceControlEvent(
                id: id,
                eventAt: eventAt,
                category: row.text(2),
                message: row.text(3),
                flag: row.text(4),
                scope: row.text(5),
                driverNumber: row.int(6),
                driverName: row.text(7),
                lapNumber: row.int(8),
                sector: row.int(9),
                qualifyingPhase: row.text(10)
            )
        }.compactMap { $0 }
    }

    private func loadOpenF1WeatherSamples(raceSessionId: String) -> [ArchiveOpenF1WeatherSample] {
        connection.query(
            """
            SELECT id,
                   sample_at,
                   air_temperature,
                   track_temperature,
                   humidity,
                   pressure,
                   rainfall,
                   wind_direction,
                   wind_speed
            FROM openf1_weather_samples
            WHERE race_session_id = ?
            ORDER BY sample_at ASC,
                     id ASC
            """,
            bind: [.text(raceSessionId)]
        ) { row -> ArchiveOpenF1WeatherSample? in
            guard let id = row.text(0),
                  let sampleAt = row.text(1) else { return nil }
            return ArchiveOpenF1WeatherSample(
                id: id,
                sampleAt: sampleAt,
                airTemperature: row.double(2),
                trackTemperature: row.double(3),
                humidity: row.double(4),
                pressure: row.double(5),
                rainfall: (row.int(6) ?? 0) == 1,
                windDirection: row.int(7),
                windSpeed: row.double(8)
            )
        }.compactMap { $0 }
    }

    private func loadOpenF1WeatherSummary(raceSessionId: String) -> ArchiveOpenF1WeatherSummary? {
        connection.query(
            """
            SELECT COUNT(*),
                   MIN(sample_at),
                   MAX(sample_at),
                   MIN(air_temperature),
                   MAX(air_temperature),
                   AVG(air_temperature),
                   MIN(track_temperature),
                   MAX(track_temperature),
                   AVG(track_temperature),
                   AVG(humidity),
                   AVG(pressure),
                   MAX(rainfall),
                   AVG(wind_speed)
            FROM openf1_weather_samples
            WHERE race_session_id = ?
            """,
            bind: [.text(raceSessionId)]
        ) { row -> ArchiveOpenF1WeatherSummary? in
            guard let sampleCount = row.int(0), sampleCount > 0 else { return nil }
            return ArchiveOpenF1WeatherSummary(
                sampleCount: sampleCount,
                firstSampleAt: row.text(1),
                lastSampleAt: row.text(2),
                airTemperatureMin: row.double(3),
                airTemperatureMax: row.double(4),
                airTemperatureAverage: row.double(5),
                trackTemperatureMin: row.double(6),
                trackTemperatureMax: row.double(7),
                trackTemperatureAverage: row.double(8),
                humidityAverage: row.double(9),
                pressureAverage: row.double(10),
                rainfallObserved: (row.int(11) ?? 0) == 1,
                windSpeedAverage: row.double(12)
            )
        }.compactMap { $0 }.first
    }

    // MARK: - Helpers

    private func appendFilter(column: String,
                              value: String?,
                              conditions: inout [String],
                              bind: inout [SQLiteConnection.BindValue]) {
        guard let value else { return }
        conditions.append("\(column) = ?")
        bind.append(.text(value))
    }

    private func normalizedRaceWeekendId(year: Int, raceId: String) -> String {
        let prefix = "\(year)-"
        return raceId.hasPrefix(prefix) ? raceId : "\(prefix)\(raceId)"
    }

    private func stripYearPrefix(_ rawId: String, year: Int) -> String {
        let prefix = "\(year)-"
        if rawId.hasPrefix(prefix) {
            return String(rawId.dropFirst(prefix.count))
        }
        return rawId
    }
}

private struct DriverIdentity {
    var id: String
    var name: String
    var code: String
    var nationality: String
}

private struct TeamIdentity {
    var id: String
    var name: String
}

private struct CircuitIdentity {
    var id: String
    var name: String
    var city: String
    var country: String
}

private struct TeamSeasonIdentity {
    var entrantName: String?
    var chassisName: String?
    var engineName: String?
    var teamPrincipal: String?
    var technicalChief: String?
}
