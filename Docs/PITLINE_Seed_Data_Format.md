# PITLINE Seed Data Format

This document defines the recommended intermediate seed format before PITLINE generates a SQLite archive.

Seed JSON is not the app runtime model. It is the source format for building `PitlineArchive.seed.sqlite`.

## Directory Layout

```text
DataSeeds/
  catalog/
    drivers.json
    teams.json
    circuits.json
    data_sources.json
    profile_enrichment_2026.json
  seasons/
    2020/
      season.json
      driver_team_seasons.json
      driver_standings.json
      constructor_standings.json
      races.json
      race_results.json
      qualifying_results.json
      sprint_results.json
    2021/
      ...
```

Keep `DataSeeds/` outside the current app runtime resource path until the import pipeline is validated.

## ID Rules

Use stable lowercase IDs that do not depend on yearly branding.

Examples:

```text
drivers:
  max-verstappen
  lewis-hamilton
  charles-leclerc

teams:
  red-bull
  mercedes
  ferrari
  mclaren
  alpine
  racing-bulls

circuits:
  bahrain-international-circuit
  silverstone
  monza
  yas-marina

race_weekends:
  2024-bahrain
  2024-saudi-arabia
```

If a team's commercial name changes, keep the canonical `team_id` stable and store the yearly entrant name in `team_season_identities`.

## Source Records

Every seed file should be traceable.

```json
[
  {
    "id": "jolpica-2024-driver-standings",
    "name": "Jolpica F1 2024 Driver Standings",
    "url": "https://api.jolpi.ca/ergast/f1/2024/driverstandings/",
    "retrievedAt": "2026-04-28T00:00:00Z",
    "trustLevel": "reference",
    "notes": "Historical standings import."
  }
]
```

## Driver Catalog

```json
[
  {
    "id": "max-verstappen",
    "permanentNumber": "1",
    "code": "VER",
    "displayNameZh": "马克斯·维斯塔潘",
    "displayNameEn": "Max Verstappen",
    "givenName": "Max",
    "familyName": "Verstappen",
    "nationality": "Dutch",
    "countryCode": "NL",
    "dateOfBirth": "1997-09-30",
    "birthPlace": "Hasselt, Belgium",
    "headshotUrl": null,
    "headshotAsset": "driver_max-verstappen_portrait",
    "profileUrl": null,
    "wikipediaUrl": null,
    "sourceId": "manual-driver-catalog"
  }
]
```

Catalog fields should not include current points, rank, wins, podiums, or team.

## Team Catalog

```json
[
  {
    "id": "red-bull",
    "displayNameZh": "红牛车队",
    "displayNameEn": "Red Bull Racing",
    "shortName": "Red Bull",
    "code": "RBR",
    "country": "Austria",
    "countryCode": "AT",
    "baseLocation": "Milton Keynes, United Kingdom",
    "primaryColor": "#1E41FF",
    "accentColor": "#FCD700",
    "logoUrl": null,
    "logoAsset": "team_red-bull_logo",
    "profileUrl": null,
    "wikipediaUrl": null,
    "sourceId": "manual-team-catalog"
  }
]
```

Yearly entrant names, engine names, and principal names belong in `team_season_identities`, not here.

## Profile Enrichment Overlay

Current-season profile fields can be kept in an overlay file instead of editing historical catalog rows directly:

```json
{
  "schemaVersion": 1,
  "year": 2026,
  "drivers": {
    "george-russell": {
      "dateOfBirth": "1998-02-15",
      "birthPlace": "King's Lynn",
      "headshotAsset": "driver_george-russell_portrait",
      "profileUrl": "https://www.formula1.com/en/drivers/george-russell",
      "wikipediaUrl": "https://en.wikipedia.org/wiki/George_Russell_(racing_driver)"
    }
  },
  "teams": {
    "mercedes": {
      "fullName": "Mercedes-AMG PETRONAS Formula One Team",
      "baseLocation": "Brackley, United Kingdom",
      "logoAsset": "team_mercedes_logo",
      "profileUrl": "https://www.formula1.com/en/teams/mercedes",
      "wikipediaUrl": "https://en.wikipedia.org/wiki/Mercedes-Benz_in_Formula_One",
      "seasonIdentity": {
        "teamPrincipal": "Toto Wolff",
        "technicalChief": "James Allison",
        "chassisName": "W17",
        "engineName": "Mercedes",
        "firstTeamEntry": 1970
      }
    }
  },
  "circuits": {
    "miami-international-autodrome": {
      "latitude": 25.95806,
      "longitude": -80.23889,
      "corners": 19,
      "trackMapAsset": "circuit_miami-international-autodrome_map",
      "wikipediaUrl": "https://en.wikipedia.org/wiki/Miami_International_Autodrome"
    }
  }
}
```

The archive builder merges this file into SQLite when present. It stores asset names only; original artwork stays in the app asset catalog or bundled resources.

## Driver-Team Season Mapping

```json
[
  {
    "id": "2024-max-verstappen-red-bull-race",
    "driverId": "max-verstappen",
    "teamId": "red-bull",
    "year": 2024,
    "roundStart": 1,
    "roundEnd": 24,
    "role": "race",
    "carNumber": "1",
    "sourceId": "jolpica-2024-entry-list"
  }
]
```

This table is required because a driver can change teams, skip races, or appear as a substitute.

## Driver Standings

```json
[
  {
    "id": "2024-driver-standings-1",
    "year": 2024,
    "driverId": "max-verstappen",
    "position": 1,
    "points": 437,
    "wins": 9,
    "podiums": 14,
    "poles": 8,
    "fastestLaps": 3,
    "dnfs": 2,
    "classifiedFinishes": 22,
    "sourceId": "jolpica-2024-driver-standings"
  }
]
```

This is the data source for year-selectable driver standings and historical driver detail sections.

## Constructor Standings

```json
[
  {
    "id": "2024-constructor-standings-1",
    "year": 2024,
    "teamId": "mclaren",
    "position": 1,
    "points": 666,
    "wins": 6,
    "podiums": 21,
    "poles": 8,
    "fastestLaps": 7,
    "dnfs": 1,
    "sourceId": "jolpica-2024-constructor-standings"
  }
]
```

This is the data source for year-selectable constructor standings and historical team detail sections.

## Race Weekend

```json
[
  {
    "id": "2024-bahrain",
    "year": 2024,
    "round": 1,
    "circuitId": "bahrain-international-circuit",
    "meetingKey": null,
    "grandPrixNameZh": "巴林大奖赛",
    "grandPrixNameEn": "Bahrain Grand Prix",
    "countryCode": "BH",
    "status": "done",
    "weekendStartAt": "2024-02-29T00:00:00Z",
    "weekendEndAt": "2024-03-02T23:59:59Z",
    "raceStartAt": "2024-03-02T15:00:00Z",
    "timeZoneIdentifier": "Asia/Bahrain",
    "officialUrl": null,
    "sourceId": "jolpica-2024-races"
  }
]
```

Always keep display date text separate from ISO timestamps. Display text can be generated later.

## Race Session

```json
[
  {
    "id": "2024-bahrain-race",
    "raceWeekendId": "2024-bahrain",
    "sessionKey": null,
    "sessionType": "race",
    "displayNameZh": "正赛",
    "displayNameEn": "Race",
    "startAt": "2024-03-02T15:00:00Z",
    "endAt": null,
    "timeZoneIdentifier": "Asia/Bahrain",
    "status": "done",
    "sourceId": "jolpica-2024-races"
  }
]
```

Use typed values for `sessionType` and `status` when this reaches Swift models.

## Race Result

```json
[
  {
    "id": "2024-bahrain-result-max-verstappen",
    "raceWeekendId": "2024-bahrain",
    "driverId": "max-verstappen",
    "teamId": "red-bull",
    "classifiedPosition": 1,
    "gridPosition": 1,
    "points": 26,
    "lapsCompleted": 57,
    "status": "finished",
    "timeOrGap": "1:31:44.742",
    "fastestLapRank": 1,
    "fastestLapTime": "1:32.608",
    "sourceId": "jolpica-2024-results"
  }
]
```

`status` should preserve source detail, but UI behavior should eventually use a normalized enum.

## Import Validation Rules

The archive build process should reject a seed set when:

- A standing references an unknown driver or team.
- A race references an unknown circuit.
- A result references a driver-team pairing that does not exist for that year.
- Two drivers share the same final standing position for a season.
- Two teams share the same final constructor position for a season.
- A race has duplicate `year + round`.
- ISO dates fail parsing.
- Required source IDs are missing.

The process should warn, but not necessarily fail, when:

- A driver has no headshot URL.
- A team has no logo URL.
- A circuit has no track map.
- A race session has no end time.
- A source is manual rather than API-derived.

## Current App Adapter

Until the UI is ready for year-selectable archive queries, the repository can assemble the existing `PitlineSnapshot` like this:

```text
selectedYear = latest season
drivers = drivers joined with driver_season_standings and active driver_team_seasons
teams = teams joined with constructor_season_standings
races = race_weekends joined with circuits and race_sessions
contentCards = product fixtures or generated editorial summaries
widgetTemplates = product fixtures
liveRace = mock/live cache fixture
```

This keeps current UI stable while the data source changes underneath.
